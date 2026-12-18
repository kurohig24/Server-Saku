import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:serversaku/data/ai_ops_models.dart';
import 'package:serversaku/data/store.dart';
import 'package:serversaku/services/agent_supervision_service.dart';
import 'package:serversaku/services/agent_tasks_service.dart';
import 'package:serversaku/services/ai_usage_service.dart';
import 'package:serversaku/services/mcp_config_parser.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('McpConfigParser', () {
    test('membersihkan komentar dan trailing comma JSONC', () {
      const raw = r'''
{
  // komentar baris
  "$schema": "https://opencode.ai/config.json", // URL di string aman
  "mcp": {
    "servers": {
      /* blok */
      "fs": {
        "type": "local",
        "command": ["npx", "-y", "server-fs", "/tmp"],
        "environment": {"TOKEN": "a//b"},
        "enabled": true,
      },
    },
  },
}
''';
      final config = McpConfigParser.decode(raw);
      expect(config['\$schema'], 'https://opencode.ai/config.json');
      final servers = McpConfigParser.parseServers(config);
      expect(servers, hasLength(1));
      expect(servers.first.name, 'fs');
      expect(servers.first.transport, McpTransport.local);
      expect(servers.first.command, 'npx');
      expect(servers.first.args, ['-y', 'server-fs', '/tmp']);
      expect(servers.first.env['TOKEN'], 'a//b');
      expect(servers.first.enabled, isTrue);
    });

    test('membaca bentuk V2 dan server remote', () {
      final config = McpConfigParser.decode(
        jsonEncode({
          'mcp': {
            'servers': {
              'remote': {
                'type': 'remote',
                'url': 'https://mcp.example.com/mcp',
                'headers': {'Authorization': 'Bearer x'},
                'tools': {
                  'include': ['search'],
                  'exclude': ['delete'],
                },
              },
              'disabled': {
                'type': 'remote',
                'url': 'https://off.example.com/mcp',
                'enabled': false,
              },
            },
          },
        }),
      );
      expect(McpConfigParser.usesV2(config), isTrue);
      final servers = McpConfigParser.parseServers(config);
      expect(servers.map((s) => s.name), ['disabled', 'remote']);
      final remote = servers.firstWhere((s) => s.name == 'remote');
      expect(remote.transport, McpTransport.remote);
      expect(remote.url, 'https://mcp.example.com/mcp');
      expect(remote.headers['Authorization'], 'Bearer x');
      expect(remote.includeTools, ['search']);
      expect(remote.excludeTools, ['delete']);
      expect(servers.firstWhere((s) => s.name == 'disabled').enabled, isFalse);
    });

    test('upsert dan remove mempertahankan bentuk V1 serta kunci lain', () {
      final config = <String, dynamic>{
        'model': 'anthropic/claude-sonnet',
        'mcp': {
          'legacy': {
            'type': 'local',
            'command': 'npx legacy-server',
            'timeout': 30,
          },
        },
      };
      final server = const McpServerConfig(
        name: 'legacy',
        source: 'opencode',
        transport: McpTransport.local,
        command: 'node',
        args: ['server.js', 'arg with space'],
        env: {'A': '1'},
        enabled: false,
      );
      McpConfigParser.upsert(config, server);
      expect(McpConfigParser.usesV2(config), isFalse);
      expect(config['model'], 'anthropic/claude-sonnet');
      final legacy = (config['mcp'] as Map)['legacy'] as Map;
      expect(legacy['command'], ['node', 'server.js', 'arg with space']);
      expect(legacy['timeout'], 30);
      expect(legacy['enabled'], isFalse);

      McpConfigParser.setEnabled(config, 'legacy', true);
      expect(((config['mcp'] as Map)['legacy'] as Map)['enabled'], isTrue);

      final newServer = const McpServerConfig(
        name: 'fresh',
        source: 'opencode',
        transport: McpTransport.remote,
        url: 'https://mcp.example.com/mcp',
      );
      McpConfigParser.upsert(config, newServer);
      expect((config['mcp'] as Map).containsKey('fresh'), isTrue);
      expect(McpConfigParser.serverMap(config), hasLength(2));

      McpConfigParser.remove(config, 'legacy');
      expect((config['mcp'] as Map).containsKey('legacy'), isFalse);
      expect(McpConfigParser.serverMap(config), hasLength(1));
    });

    test('config tanpa mcp membuat bentuk V2 mcp.servers', () {
      final config = <String, dynamic>{'model': 'x'};
      McpConfigParser.upsert(
        config,
        const McpServerConfig(
          name: 'remote',
          source: 'opencode',
          transport: McpTransport.remote,
          url: 'https://example.com/mcp',
        ),
      );
      final mcp = config['mcp'] as Map;
      expect(mcp['servers'], isA<Map>());
      expect((mcp['servers'] as Map).containsKey('remote'), isTrue);
      expect(McpConfigParser.usesV2(config), isTrue);
    });

    test('splitCommandLine menghormati tanda kutip', () {
      expect(
        McpConfigParser.splitCommandLine(
          'npx -y server-fs "/tmp/my folder" --name \'a b\'',
        ),
        ['npx', '-y', 'server-fs', '/tmp/my folder', '--name', 'a b'],
      );
      expect(McpConfigParser.quoteArg('plain'), 'plain');
      expect(McpConfigParser.quoteArg('dua kata'), '"dua kata"');
    });
  });

  group('AiUsageService', () {
    test('estimasi token dan biaya model', () {
      expect(estimateTokens(''), 0);
      expect(estimateTokens('abcd'), 1);
      expect(estimateTokens('abcde'), 2);
      expect(AiUsageService.priceFor('anthropic/claude-sonnet-4').inputPerMillion, 3);
      expect(
        AiUsageService.estimateCost(
          'claude-sonnet',
          inputTokens: 1000000,
          outputTokens: 1000000,
        ),
        18,
      );
      expect(AiUsageService.formatTokens(1500), '1.5K');
      expect(AiUsageService.formatTokens(2500000), '2.50M');
      expect(AiUsageService.formatCost(0), '\$0.00');
      expect(AiUsageService.formatCost(1.234), '\$1.23');
    });

    test('ringkasan per periode, model, agen, dan harian', () {
      final now = DateTime(2026, 12, 19, 12);
      final records = [
        AiUsageRecord(
          id: '1',
          time: DateTime(2026, 12, 19, 9),
          agent: 'opencode',
          model: 'm-a',
          inputTokens: 100,
          outputTokens: 50,
          costUsd: 0.5,
        ),
        AiUsageRecord(
          id: '2',
          time: DateTime(2026, 12, 18, 9),
          agent: 'hermes',
          model: 'm-b',
          inputTokens: 200,
          outputTokens: 100,
          costUsd: 1.0,
        ),
        AiUsageRecord(
          id: '3',
          time: DateTime(2026, 12, 10, 9),
          agent: 'opencode',
          model: 'm-a',
          inputTokens: 10,
          outputTokens: 5,
          costUsd: 0.1,
        ),
      ];
      final week = AiUsageService.summarize(
        records,
        since: DateTime(2026, 12, 13),
      );
      expect(week.calls, 2);
      expect(week.totalTokens, 450);
      expect(week.costUsd, closeTo(1.5, 0.0001));

      final opencodeWeek = AiUsageService.summarize(
        records,
        since: DateTime(2026, 12, 13),
        agent: 'opencode',
      );
      expect(opencodeWeek.calls, 1);

      final byModel = AiUsageService.byModel(records);
      expect(byModel['m-a']!.calls, 2);
      expect(byModel['m-a']!.costUsd, closeTo(0.6, 0.0001));
      expect(byModel['m-b']!.calls, 1);

      final byAgent = AiUsageService.byAgent(records);
      expect(byAgent['hermes']!.totalTokens, 300);

      final daily = AiUsageService.daily(records, days: 7, now: now);
      expect(daily, hasLength(7));
      expect(daily.last.day, DateTime(2026, 12, 19));
      expect(daily.last.summary.totalTokens, 150);
      expect(daily[5].summary.totalTokens, 300);
      expect(daily.first.summary.calls, 0);
    });

    test('record, simpan, dan muat dari AppStore', () async {
      SharedPreferences.setMockInitialValues({});
      final store = AppStore();
      await AiUsageService.record(
        store: store,
        agent: 'opencode',
        model: 'claude-sonnet',
        inputText: 'a' * 400,
        outputText: 'b' * 200,
        sessionId: 's1',
        time: DateTime(2026, 12, 19, 10),
      );
      await AiUsageService.record(
        store: store,
        agent: 'hermes',
        model: 'deepseek',
        inputText: 'x',
        outputText: 'y',
        time: DateTime(2026, 12, 19, 11),
      );
      final loaded = await store.loadAiUsage();
      expect(loaded, hasLength(2));
      expect(loaded.first.agent, 'hermes');
      expect(loaded.last.inputTokens, 100);
      expect(loaded.last.outputTokens, 50);
      expect(loaded.last.costUsd, greaterThan(0));
      expect(loaded.last.sessionId, 's1');
    });
  });

  group('AgentTasksService', () {
    test('validasi dan helper cron', () {
      expect(AgentTasksService.normalizeCron(' 0  3 * * * '), '0 3 * * *');
      expect(
        () => AgentTasksService.normalizeCron('0 3 * *'),
        throwsFormatException,
      );
      expect(
        () => AgentTasksService.normalizeCron('0 3 * * *; rm -rf /'),
        throwsFormatException,
      );
      expect(AgentTasksService.dailyCron(3, 5), '5 3 * * *');
      expect(AgentTasksService.hourlyCron(15), '15 * * * *');
      expect(AgentTasksService.weeklyCron(1, 4, 30), '30 4 * * 1');
    });

    test('baris cron memakai penanda, escape persen, dan perintah agen', () {
      final task = ScheduledAgentTask(
        id: 't-1',
        name: 'Laporan harian',
        prompt: 'Cek disk 100% dan buat laporan',
        agent: 'opencode',
        model: 'provider/model',
        cron: '0 3 * * *',
        createdAt: DateTime(2026, 12, 19),
      );
      final line = AgentTasksService.cronLineFor(task, home: '/root');
      expect(line.startsWith('0 3 * * * '), isTrue);
      expect(line, contains('# serversaku-agent:t-1'));
      expect(line, contains(r'100\%'));
      expect(line, isNot(contains('100%')));
      expect(line, contains('opencode'));
      expect(line, contains('--model'));
      expect(line, contains('/root/.serversaku/agent-tasks/t-1.log'));

      final script = AgentTasksService.scriptFor(task, home: '/root');
      expect(script, contains('run --model'));
      expect(script, contains('mkdir -p'));
      expect(script, isNot(contains(r'\%')));

      final hermes = ScheduledAgentTask(
        id: 'h-1',
        name: 'Hermes',
        prompt: 'Ringkas log',
        agent: 'hermes',
        cron: '0 4 * * *',
        createdAt: DateTime(2026, 12, 19),
      );
      final hermesScript = AgentTasksService.scriptFor(hermes, home: '/root');
      expect(hermesScript, contains('hermes'));
      expect(hermesScript, contains('chat --oneshot'));
      expect(hermesScript, contains("'Ringkas log'"));
      expect(hermesScript, isNot(contains('--model')));
    });

    test('safeId dan escapeCronPercent', () {
      expect(AgentTasksService.safeId('t/1 a'), 't1a');
      expect(AgentTasksService.escapeCronPercent('50%'), r'50\%');
    });
  });

  group('AgentSupervisionService', () {
    test('format umur proses', () {
      expect(AgentSupervisionService.formatElapsed(45), '45dtk');
      expect(AgentSupervisionService.formatElapsed(120), '2m');
      expect(AgentSupervisionService.formatElapsed(3600 * 2 + 60 * 5), '2j 5m');
      expect(AgentSupervisionService.formatElapsed(86400 * 2 + 3600 * 3), '2h 3j');
    });
  });

  group('Model & store', () {
    test('roundtrip ScheduledAgentTask dan record', () {
      final task = ScheduledAgentTask(
        id: 't1',
        name: 'Nama',
        prompt: 'Prompt',
        agent: 'hermes',
        model: '',
        cron: '0 3 * * *',
        enabled: false,
        createdAt: DateTime(2026, 12, 19, 8),
        lastRun: DateTime(2026, 12, 19, 9),
      );
      final parsed = ScheduledAgentTask.fromJson(task.toJson());
      expect(parsed.id, 't1');
      expect(parsed.agent, 'hermes');
      expect(parsed.enabled, isFalse);
      expect(parsed.createdAt, DateTime(2026, 12, 19, 8));
      expect(parsed.lastRun, DateTime(2026, 12, 19, 9));
      expect(task.copyWith(enabled: true).enabled, isTrue);
    });

    test('mode gelap default true dan preferensi lama dihormati', () async {
      SharedPreferences.setMockInitialValues({});
      expect(await AppStore().loadDarkMode(), isTrue);

      SharedPreferences.setMockInitialValues({'dark_mode': false});
      expect(await AppStore().loadDarkMode(), isFalse);

      SharedPreferences.setMockInitialValues({'dark_mode': true});
      expect(await AppStore().loadDarkMode(), isTrue);
    });

    test('simpan dan muat tugas agen', () async {
      SharedPreferences.setMockInitialValues({});
      final store = AppStore();
      expect(await store.loadAgentTasks(), isEmpty);
      final tasks = [
        ScheduledAgentTask(
          id: 'a',
          name: 'A',
          prompt: 'p',
          agent: 'opencode',
          cron: '0 3 * * *',
          createdAt: DateTime(2026, 12, 18),
        ),
        ScheduledAgentTask(
          id: 'b',
          name: 'B',
          prompt: 'q',
          agent: 'hermes',
          cron: '0 4 * * *',
          createdAt: DateTime(2026, 12, 19),
        ),
      ];
      await store.saveAgentTasks(tasks);
      final loaded = await store.loadAgentTasks();
      expect(loaded.map((t) => t.id), ['b', 'a']);
    });
  });
}
