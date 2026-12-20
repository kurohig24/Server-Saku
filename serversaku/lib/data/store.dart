import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ai_ops_models.dart';
import 'ai_prompt_models.dart';
import 'models.dart';
import 'ops_models.dart';
import 'playbook_models.dart';
import 'renewal_models.dart';

/// Password dan profile disimpan di Android Keystore, bukan SharedPreferences.
class AppStore {
  static const _profileKey = 'ssh_profile';
  static const _profilesKey = 'vps_profiles';
  static const _servicesKey = 'service_defs';
  static const _webAppsKey = 'webapp_defs';
  static const _themeKey = 'dark_mode';
  static const _themePresetKey = 'theme_preset';
  static const _customAccentKey = 'custom_accent';
  static const _dynamicColorKey = 'dynamic_color';
  static const _languageKey = 'app_language';
  static const _widgetHostKey = 'widget_host';
  static const _widgetIntervalKey = 'widget_interval';
  static const _alertServiceKey = 'alert_service';
  static const _alertCpuKey = 'alert_cpu';
  static const _alertDiskKey = 'alert_disk';
  static const _alertMemKey = 'alert_mem';
  static const _quietStartKey = 'quiet_start';
  static const _quietEndKey = 'quiet_end';
  static const _backupHourKey = 'backup_hour';
  static const _backupMinuteKey = 'backup_minute';
  static const _alertsKey = 'alert_history';
  static const _healthPrefix = 'health_';
  static const _chatPrefix = 'chat_sessions_';
  static const _serverNotePrefix = 'server_note_';
  static const _discoveryPrefix = 'discovery_';
  static const _topologyCachePrefix = 'topology_cache_';
  static const _blueprintPrefix = 'topology_blueprint_';
  static const _monitorEnabledKey = 'monitor_enabled';
  static const _monitorIntervalKey = 'monitor_interval';
  static const _monitorCpuKey = 'monitor_cpu_threshold';
  static const _monitorDiskKey = 'monitor_disk_threshold';
  static const _monitorMemKey = 'monitor_mem_threshold';
  static const _alertSslKey = 'alert_ssl';
  static const _auditKey = 'audit_log';
  static const _domainsPrefix = 'monitor_domains_';
  static const _playbooksKey = 'playbooks_custom';
  static const _alertSnoozesKey = 'alert_snoozes';
  static const _mutedServicesKey = 'alert_muted_services';
  static const _aiPromptsKey = 'ai_prompt_templates';
  static const _aiGuardrailsKey = 'ai_guardrail_patterns';
  static const _aiContextKey = 'ai_context_enabled';
  static const _renewalsKey = 'renewal_reminders';
  static const _aiUsageKey = 'ai_usage_records';
  static const _agentTasksKey = 'agent_scheduled_tasks';
  static const _agentTaskRunsKey = 'agent_scheduled_task_runs';
  static const _onboardingKey = 'onboarding_v1_done';

  final FlutterSecureStorage _secure = const FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  Future<ServerProfile?> loadProfile() async {
    final raw = await _secure.read(key: _profileKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      return ServerProfile.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  Future<void> saveProfile(ServerProfile profile) =>
      _secure.write(key: _profileKey, value: jsonEncode(profile.toJson()));

  Future<void> clearProfile() => _secure.delete(key: _profileKey);

  /// Rahasia tambahan (token push, password restic) tetap di Keystore.
  Future<void> saveSecret(String key, String value) =>
      _secure.write(key: 'saku_secret_$key', value: value);

  Future<String?> readSecret(String key) =>
      _secure.read(key: 'saku_secret_$key');

  Future<void> deleteSecret(String key) =>
      _secure.delete(key: 'saku_secret_$key');

  Future<List<ServerProfile>> loadProfiles() async {
    final raw = await _secure.read(key: _profilesKey);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((e) => ServerProfile.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> saveProfiles(List<ServerProfile> profiles) => _secure.write(
    key: _profilesKey,
    value: jsonEncode(profiles.map((p) => p.toJson()).toList()),
  );

  Future<void> upsertProfile(ServerProfile profile) async {
    final profiles = await loadProfiles();
    final key = '${profile.host}:${profile.port}';
    final updated = profiles.where((p) => '${p.host}:${p.port}' != key).toList()
      ..add(profile);
    await saveProfiles(updated);
  }

  Future<void> removeProfile(String host, int port) async {
    final profiles = await loadProfiles();
    final updated = profiles
        .where((p) => '${p.host}:${p.port}' != '$host:$port')
        .toList();
    await saveProfiles(updated);
  }

  Future<List<ServiceDef>> loadServices() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_servicesKey);
    // null = belum pernah disimpan (pakai bawaan); [] = pengguna sengaja
    // menghapus semua layanan, jangan dihidupkan ulang.
    if (raw == null) return List.unmodifiable(defaultServices);
    if (raw.isEmpty) return const [];
    try {
      return raw
          .map(
            (e) => ServiceDef.fromJson(jsonDecode(e) as Map<String, dynamic>),
          )
          .toList();
    } catch (_) {
      return List.unmodifiable(defaultServices);
    }
  }

  Future<void> saveServices(List<ServiceDef> services) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      _servicesKey,
      services.map((s) => jsonEncode(s.toJson())).toList(),
    );
  }

  Future<List<WebAppDef>> loadWebApps() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_webAppsKey);
    if (raw == null) return List.unmodifiable(defaultWebApps);
    if (raw.isEmpty) return const [];
    try {
      return raw
          .map((e) => WebAppDef.fromJson(jsonDecode(e) as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return List.unmodifiable(defaultWebApps);
    }
  }

  Future<void> saveWebApps(List<WebAppDef> apps) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      _webAppsKey,
      apps.map((a) => jsonEncode(a.toJson())).toList(),
    );
  }

  /// Cache peta arsitektur terakhir per server supaya bisa dibuka offline
  /// dan dipakai sebagai pembanding saat SSH gagal.
  Future<String?> loadTopologyCache(String serverKey) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('$_topologyCachePrefix$serverKey');
  }

  Future<void> saveTopologyCache(String serverKey, String json) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('$_topologyCachePrefix$serverKey', json);
  }

  Future<void> clearTopologyCache(String serverKey) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('$_topologyCachePrefix$serverKey');
  }

  /// Blueprint arsitektur yang diinginkan, disimpan per server.
  Future<String?> loadBlueprint(String serverKey) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('$_blueprintPrefix$serverKey');
  }

  Future<void> saveBlueprint(String serverKey, String json) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('$_blueprintPrefix$serverKey', json);
  }

  Future<void> removeBlueprint(String serverKey) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('$_blueprintPrefix$serverKey');
  }

  Future<bool> loadDarkMode() async {
    final prefs = await SharedPreferences.getInstance();
    // Mode gelap jadi default untuk instalasi baru. Preferensi yang sudah
    // tersimpan tetap menang supaya pilihan pengguna lama tidak berubah.
    return prefs.getBool(_themeKey) ?? true;
  }

  /// Orientasi pertama kali sudah dilihat? Key diberi versi supaya nanti
  /// bisa ada `onboarding_v2_done` untuk tur "yang baru" tanpa bentrok.
  Future<bool> loadOnboardingDone() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_onboardingKey) ?? false;
  }

  Future<void> saveOnboardingDone(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_onboardingKey, value);
  }

  Future<void> saveDarkMode(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_themeKey, value);
  }

  Future<String> loadThemePreset() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_themePresetKey) ?? 'saku';
  }

  Future<void> saveThemePreset(String value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_themePresetKey, value);
  }

  Future<int?> loadCustomAccent() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_customAccentKey);
  }

  Future<void> saveCustomAccent(int? value) async {
    final prefs = await SharedPreferences.getInstance();
    if (value == null) {
      await prefs.remove(_customAccentKey);
    } else {
      await prefs.setInt(_customAccentKey, value);
    }
  }

  Future<bool> loadDynamicColor() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_dynamicColorKey) ?? true;
  }

  Future<void> saveDynamicColor(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_dynamicColorKey, value);
  }

  Future<String> loadLanguage() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_languageKey) ?? 'id';
  }

  Future<String?> loadWidgetHost() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_widgetHostKey);
  }

  Future<void> saveWidgetHost(String? host) async {
    final prefs = await SharedPreferences.getInstance();
    if (host == null || host.isEmpty) {
      await prefs.remove(_widgetHostKey);
    } else {
      await prefs.setString(_widgetHostKey, host);
    }
  }

  Future<void> saveLanguage(String value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_languageKey, value);
  }

  Future<int> loadWidgetInterval() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_widgetIntervalKey) ?? 2;
  }

  Future<void> saveWidgetInterval(int minutes) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_widgetIntervalKey, minutes);
  }

  Future<Map<String, dynamic>> loadAlertPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    return {
      'service': prefs.getBool(_alertServiceKey) ?? true,
      'cpu': prefs.getBool(_alertCpuKey) ?? true,
      'disk': prefs.getBool(_alertDiskKey) ?? true,
      'memory': prefs.getBool(_alertMemKey) ?? true,
      'quietStart': prefs.getInt(_quietStartKey) ?? 22,
      'quietEnd': prefs.getInt(_quietEndKey) ?? 7,
    };
  }

  Future<void> saveAlertPrefs({
    required bool service,
    required bool cpu,
    required bool disk,
    required bool memory,
    required int quietStart,
    required int quietEnd,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_alertServiceKey, service);
    await prefs.setBool(_alertCpuKey, cpu);
    await prefs.setBool(_alertDiskKey, disk);
    await prefs.setBool(_alertMemKey, memory);
    await prefs.setInt(_quietStartKey, quietStart);
    await prefs.setInt(_quietEndKey, quietEnd);
  }

  Future<({int hour, int minute})> loadBackupTime() async {
    final prefs = await SharedPreferences.getInstance();
    return (
      hour: prefs.getInt(_backupHourKey) ?? 2,
      minute: prefs.getInt(_backupMinuteKey) ?? 30,
    );
  }

  Future<void> saveBackupTime(int hour, int minute) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_backupHourKey, hour);
    await prefs.setInt(_backupMinuteKey, minute);
  }

  /// Catatan konteks per server, disisipkan ke prompt AI.
  Future<String> loadServerNote(String serverKey) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('$_serverNotePrefix$serverKey') ?? '';
  }

  Future<void> saveServerNote(String serverKey, String note) async {
    final prefs = await SharedPreferences.getInstance();
    final key = '$_serverNotePrefix$serverKey';
    if (note.trim().isEmpty) {
      await prefs.remove(key);
    } else {
      await prefs.setString(key, note.trim());
    }
  }

  Future<List<AlertItem>> loadAlerts() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_alertsKey);
    if (raw == null || raw.isEmpty) return const [];
    try {
      return (jsonDecode(raw) as List<dynamic>)
          .map((e) => AlertItem.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> addAlert(AlertItem item) async {
    final prefs = await SharedPreferences.getInstance();
    final existing = await loadAlerts();
    final updated = [item, ...existing].take(120).toList();
    await prefs.setString(
      _alertsKey,
      jsonEncode(updated.map((e) => e.toJson()).toList()),
    );
  }

  Future<void> clearAlerts() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_alertsKey);
  }

  // ── Actionable alerts ────────────────────────────────────────────────────

  /// Waktu berakhir snooze per jenis alert (`cpu`, `disk`, `service:nginx`).
  Future<Map<String, DateTime>> loadAlertSnoozes() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_alertSnoozesKey);
    if (raw == null || raw.isEmpty) return const {};
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final now = DateTime.now();
      final result = <String, DateTime>{};
      for (final entry in map.entries) {
        final time = DateTime.tryParse('${entry.value}');
        if (time != null && time.isAfter(now)) result[entry.key] = time;
      }
      return result;
    } catch (_) {
      return const {};
    }
  }

  Future<void> saveAlertSnoozes(Map<String, DateTime> snoozes) async {
    final prefs = await SharedPreferences.getInstance();
    if (snoozes.isEmpty) {
      await prefs.remove(_alertSnoozesKey);
      return;
    }
    await prefs.setString(
      _alertSnoozesKey,
      jsonEncode({
        for (final entry in snoozes.entries)
          entry.key: entry.value.toIso8601String(),
      }),
    );
  }

  Future<Set<String>> loadMutedServices() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_mutedServicesKey);
    return raw == null ? <String>{} : raw.toSet();
  }

  Future<void> saveMutedServices(Set<String> units) async {
    final prefs = await SharedPreferences.getInstance();
    if (units.isEmpty) {
      await prefs.remove(_mutedServicesKey);
      return;
    }
    await prefs.setStringList(_mutedServicesKey, units.toList()..sort());
  }

  // ── Playbooks ─────────────────────────────────────────────────────────────

  Future<List<Playbook>> loadPlaybooks() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_playbooksKey);
    if (raw == null || raw.isEmpty) return const [];
    try {
      return (jsonDecode(raw) as List<dynamic>)
          .map((e) => Playbook.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> savePlaybooks(List<Playbook> playbooks) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _playbooksKey,
      jsonEncode(playbooks.map((e) => e.toJson()).toList()),
    );
  }

  Future<List<HealthPoint>> loadHealth(String serverKey) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('$_healthPrefix$serverKey');
    if (raw == null || raw.isEmpty) return const [];
    try {
      return (jsonDecode(raw) as List<dynamic>)
          .map((e) => HealthPoint.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> addHealth(String serverKey, HealthPoint point) async {
    final prefs = await SharedPreferences.getInstance();
    final points = await loadHealth(serverKey);
    final updated = [...points, point].take(48).toList();
    await prefs.setString(
      '$_healthPrefix$serverKey',
      jsonEncode(updated.map((e) => e.toJson()).toList()),
    );
  }

  Future<List<ChatSession>> loadChatSessions(String serverKey) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('$_chatPrefix$serverKey');
    if (raw == null || raw.isEmpty) return const [];
    try {
      return (jsonDecode(raw) as List<dynamic>)
          .map((e) => ChatSession.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> saveChatSessions(
    String serverKey,
    List<ChatSession> sessions,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final sorted = [...sessions]
      ..sort((a, b) => b.updated.compareTo(a.updated));
    await prefs.setString(
      '$_chatPrefix$serverKey',
      jsonEncode(sorted.take(40).map((e) => e.toJson()).toList()),
    );
  }

  /// Template prompt milik pengguna untuk pustaka prompt AI.
  Future<List<AiPromptTemplate>> loadPromptTemplates() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_aiPromptsKey);
    if (raw == null || raw.isEmpty) return const [];
    try {
      return (jsonDecode(raw) as List<dynamic>)
          .map((e) => AiPromptTemplate.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> savePromptTemplates(List<AiPromptTemplate> templates) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _aiPromptsKey,
      jsonEncode(templates.map((e) => e.toJson()).toList()),
    );
  }

  /// Pola tambahan (substring, case-insensitive) yang selalu diblokir
  /// guardrail lokal.
  Future<List<String>> loadGuardrailPatterns() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getStringList(_aiGuardrailsKey) ?? const [];
  }

  Future<void> saveGuardrailPatterns(List<String> patterns) async {
    final prefs = await SharedPreferences.getInstance();
    final cleaned = patterns
        .map((e) => e.trim().toLowerCase())
        .where((e) => e.isNotEmpty)
        .toSet()
        .toList();
    await prefs.setStringList(_aiGuardrailsKey, cleaned);
  }

  Future<bool> loadAiContextEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_aiContextKey) ?? true;
  }

  Future<void> saveAiContextEnabled(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_aiContextKey, value);
  }

  /// Data mentah untuk ekspor terenkripsi.
  Future<Map<String, dynamic>> exportConfig() async {
    final profiles = await loadProfiles();
    final current = await loadProfile();
    if (current != null &&
        !profiles.any(
          (p) => p.host == current.host && p.port == current.port,
        )) {
      profiles.add(current);
    }
    final servers = <Map<String, dynamic>>[];
    for (final profile in profiles) {
      final key = '${profile.host}:${profile.port}';
      final services = await loadServicesFor(key);
      final webApps = await loadWebAppsFor(key);
      servers.add({
        'profile': profile.toJson(),
        'services': services?.map((e) => e.toJson()).toList(),
        'webApps': webApps?.map((e) => e.toJson()).toList(),
        'blueprint': await loadBlueprint(key),
      });
    }
    return {
      'app': 'ServerSaku',
      'version': 1,
      'exportedAt': DateTime.now().toIso8601String(),
      'servers': servers,
      'services': (await loadServices()).map((e) => e.toJson()).toList(),
      'webApps': (await loadWebApps()).map((e) => e.toJson()).toList(),
      'settings': {
        'dark': await loadDarkMode(),
        'themePreset': await loadThemePreset(),
        'customAccent': await loadCustomAccent(),
        'dynamicColor': await loadDynamicColor(),
        'language': await loadLanguage(),
      },
    };
  }

  /// Menggabungkan konfigurasi hasil impor dengan data yang ada.
  Future<void> importConfig(Map<String, dynamic> data) async {
    final servers = (data['servers'] as List<dynamic>? ?? []);
    final profiles = await loadProfiles();
    for (final raw in servers) {
      if (raw is! Map<String, dynamic>) continue;
      final profileRaw = raw['profile'];
      if (profileRaw is! Map<String, dynamic>) continue;
      final profile = ServerProfile.fromJson(profileRaw);
      if (profile.host.isEmpty) continue;
      final key = '${profile.host}:${profile.port}';
      final updated =
          profiles.where((p) => '${p.host}:${p.port}' != key).toList()
            ..add(profile);
      profiles
        ..clear()
        ..addAll(updated);
      final services = (raw['services'] as List<dynamic>?)
          ?.map((e) => ServiceDef.fromJson(e as Map<String, dynamic>))
          .toList();
      final webApps = (raw['webApps'] as List<dynamic>?)
          ?.map((e) => WebAppDef.fromJson(e as Map<String, dynamic>))
          .toList();
      if (services != null && services.isNotEmpty) {
        await saveDiscovery(key, services, webApps ?? const []);
      }
      final blueprint = raw['blueprint'];
      if (blueprint is String && blueprint.isNotEmpty) {
        await saveBlueprint(key, blueprint);
      }
    }
    await saveProfiles(profiles);
    final globalServices = (data['services'] as List<dynamic>?)
        ?.map((e) => ServiceDef.fromJson(e as Map<String, dynamic>))
        .toList();
    if (globalServices != null && globalServices.isNotEmpty) {
      await saveServices(globalServices);
    }
    final globalWebApps = (data['webApps'] as List<dynamic>?)
        ?.map((e) => WebAppDef.fromJson(e as Map<String, dynamic>))
        .toList();
    if (globalWebApps != null && globalWebApps.isNotEmpty) {
      await saveWebApps(globalWebApps);
    }
    final settings = data['settings'];
    if (settings is Map<String, dynamic>) {
      if (settings['dark'] is bool)
        await saveDarkMode(settings['dark'] as bool);
      if (settings['themePreset'] is String) {
        await saveThemePreset(settings['themePreset'] as String);
      }
      if (settings['customAccent'] is int) {
        await saveCustomAccent(settings['customAccent'] as int);
      }
      if (settings['dynamicColor'] is bool) {
        await saveDynamicColor(settings['dynamicColor'] as bool);
      }
      if (settings['language'] is String) {
        await saveLanguage(settings['language'] as String);
      }
    }
  }

  /// Konfigurasi layanan/web app disimpan per server supaya VPS berbeda
  /// tidak memakai daftar dari VPS lain.
  Future<List<ServiceDef>?> loadServicesFor(String serverKey) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList('${_discoveryPrefix}${serverKey}_services');
    if (raw == null) return null;
    if (raw.isEmpty) return const [];
    try {
      return raw
          .map(
            (e) => ServiceDef.fromJson(jsonDecode(e) as Map<String, dynamic>),
          )
          .toList();
    } catch (_) {
      return null;
    }
  }

  Future<List<WebAppDef>?> loadWebAppsFor(String serverKey) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList('${_discoveryPrefix}${serverKey}_webapps');
    if (raw == null) return null;
    if (raw.isEmpty) return const [];
    try {
      return raw
          .map((e) => WebAppDef.fromJson(jsonDecode(e) as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return null;
    }
  }

  Future<void> saveDiscovery(
    String serverKey,
    List<ServiceDef> services,
    List<WebAppDef> webApps,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      '${_discoveryPrefix}${serverKey}_services',
      services.map((s) => jsonEncode(s.toJson())).toList(),
    );
    await prefs.setStringList(
      '${_discoveryPrefix}${serverKey}_webapps',
      webApps.map((a) => jsonEncode(a.toJson())).toList(),
    );
  }

  // ── Background monitoring ────────────────────────────────────────────────

  Future<Map<String, dynamic>> loadMonitorPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    return {
      'enabled': prefs.getBool(_monitorEnabledKey) ?? true,
      'interval': prefs.getInt(_monitorIntervalKey) ?? 2,
      'cpu': prefs.getInt(_monitorCpuKey) ?? 85,
      'disk': prefs.getInt(_monitorDiskKey) ?? 85,
      'memory': prefs.getInt(_monitorMemKey) ?? 90,
      'alertSsl': prefs.getBool(_alertSslKey) ?? true,
    };
  }

  Future<void> saveMonitorPrefs({
    required bool enabled,
    required int interval,
    required int cpu,
    required int disk,
    required int memory,
    required bool alertSsl,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_monitorEnabledKey, enabled);
    await prefs.setInt(_monitorIntervalKey, interval);
    await prefs.setInt(_monitorCpuKey, cpu);
    await prefs.setInt(_monitorDiskKey, disk);
    await prefs.setInt(_monitorMemKey, memory);
    await prefs.setBool(_alertSslKey, alertSsl);
  }

  // ── Local audit log ──────────────────────────────────────────────────────

  Future<List<AuditEvent>> loadAudit() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_auditKey);
    if (raw == null || raw.isEmpty) return const [];
    try {
      return (jsonDecode(raw) as List<dynamic>)
          .map((e) => AuditEvent.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> saveAudit(List<AuditEvent> events) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _auditKey,
      jsonEncode(events.take(500).map((e) => e.toJson()).toList()),
    );
  }

  Future<void> clearAudit() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_auditKey);
  }

  // ── Domain monitor ───────────────────────────────────────────────────────

  Future<List<MonitoredDomain>> loadDomains(String serverKey) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList('$_domainsPrefix$serverKey');
    if (raw == null || raw.isEmpty) return const [];
    try {
      return raw
          .map(
            (e) =>
                MonitoredDomain.fromJson(jsonDecode(e) as Map<String, dynamic>),
          )
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> saveDomains(
    String serverKey,
    List<MonitoredDomain> domains,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      '$_domainsPrefix$serverKey',
      domains.map((e) => jsonEncode(e.toJson())).toList(),
    );
  }

  // ── Pengingat perpanjangan (global, lintas server) ───────────────────────

  Future<List<RenewalItem>> loadRenewals() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_renewalsKey);
    if (raw == null || raw.isEmpty) return const [];
    final items = <RenewalItem>[];
    for (final line in raw) {
      try {
        final parsed = RenewalItem.fromJson(
          jsonDecode(line) as Map<String, dynamic>,
        );
        if (parsed != null) items.add(parsed);
      } catch (_) {}
    }
    items.sort((a, b) => a.dueDate.compareTo(b.dueDate));
    return items;
  }

  Future<void> saveRenewals(List<RenewalItem> items) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      _renewalsKey,
      items.map((e) => jsonEncode(e.toJson())).toList(),
    );
  }

  // ── AI Ops: pemakaian model ──────────────────────────────────────────────

  Future<List<AiUsageRecord>> loadAiUsage() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_aiUsageKey);
    if (raw == null || raw.isEmpty) return const [];
    final records = <AiUsageRecord>[];
    for (final line in raw) {
      try {
        records.add(
          AiUsageRecord.fromJson(jsonDecode(line) as Map<String, dynamic>),
        );
      } catch (_) {}
    }
    records.sort((a, b) => b.time.compareTo(a.time));
    return records;
  }

  Future<void> saveAiUsage(List<AiUsageRecord> records) async {
    final prefs = await SharedPreferences.getInstance();
    final sorted = [...records]..sort((a, b) => b.time.compareTo(a.time));
    await prefs.setStringList(
      _aiUsageKey,
      sorted.take(3000).map((e) => jsonEncode(e.toJson())).toList(),
    );
  }

  // ── AI Ops: tugas agen terjadwal ─────────────────────────────────────────

  Future<List<ScheduledAgentTask>> loadAgentTasks() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_agentTasksKey);
    if (raw == null || raw.isEmpty) return const [];
    final tasks = <ScheduledAgentTask>[];
    for (final line in raw) {
      try {
        tasks.add(
          ScheduledAgentTask.fromJson(jsonDecode(line) as Map<String, dynamic>),
        );
      } catch (_) {}
    }
    tasks.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return tasks;
  }

  Future<void> saveAgentTasks(List<ScheduledAgentTask> tasks) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      _agentTasksKey,
      tasks.map((e) => jsonEncode(e.toJson())).toList(),
    );
  }

  Future<Map<String, DateTime>> loadAgentTaskRuns() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_agentTaskRunsKey);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final result = <String, DateTime>{};
      decoded.forEach((key, value) {
        final time = DateTime.tryParse('$value');
        if (time != null) result[key] = time;
      });
      return result;
    } catch (_) {
      return {};
    }
  }

  Future<void> saveAgentTaskRuns(Map<String, DateTime> runs) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _agentTaskRunsKey,
      jsonEncode(runs.map((k, v) => MapEntry(k, v.toIso8601String()))),
    );
  }
}
