import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:serversaku/core/l10n.dart';
import 'package:serversaku/services/topology_audit.dart';
import 'package:serversaku/services/topology_demo.dart';
import 'package:serversaku/services/topology_html_exporter.dart';

/// Menghasilkan `site/demo/peta.html` (dijalankan manual, bukan bagian suite
/// biasa): ekspor HTML interaktif dari graf contoh + jembatan `postMessage`
/// untuk misi "temukan 3 masalah" di landing page.
///
/// Jalankan: flutter test test/preview/site_demo_export_test.dart
/// Lalu salin /tmp/opencode/site-demo/peta.html ke site/demo/peta.html.
void main() {
  setUp(() => L10n.current = AppLanguage.id);

  test('ekspor demo peta + jembatan misi', () {
    final graph = TopologyDemo.graph();
    final report = TopologyAudit.analyze(
      graph,
      listeners: TopologyDemo.listeners,
    );
    final mission = [
      for (final issue in report.issues)
        if (issue.nodeIds.isNotEmpty)
          {
            'code': issue.code,
            'severity': issue.severity.name,
            'params': issue.params,
            'nodeIds': issue.nodeIds,
          },
    ];
    // Tiga temuan unik dengan node: proxy tunggal, database bersama, port
    // publik. Kalau demo berubah, misi ikut diperbarui otomatis.
    expect(mission, hasLength(3));

    final html = TopologyHtmlExporter.build(
      graph,
      options: TopologyHtmlOptions(
        title: L10n.t('topo.title'),
        includeTechnicalDetails: true,
        includeAddress: true,
        auditSummary: L10n.t('topo.auditSummary', {
          'critical': '${report.criticalCount}',
          'warning': '${report.warningCount}',
        }),
      ),
    );

    final missionJson = jsonEncode(mission)
        .replaceAll('<', r'\u003c')
        .replaceAll('>', r'\u003e');
    final bridged = html.replaceFirst('</body>', '${_bridge(missionJson)}</body>');
    expect(bridged, isNot(html));
    expect(bridged, contains('data-id="port:3306"'));
    expect(bridged, contains('ss-ready'));

    final dir = Directory('/tmp/opencode/site-demo')..createSync(recursive: true);
    File('${dir.path}/peta.html').writeAsStringSync(bridged);
    // ignore: avoid_print
    print('site demo: wrote ${dir.path}/peta.html (${bridged.length} bytes)');
  });
}

/// Skrip kecil di dalam iframe: memaksa tema situs, melaporkan klik node, dan
/// mengirim daftar misi ke halaman induk.
String _bridge(String missionJson) => '''
<script>
(function () {
  var MISSION = $missionJson;
  var THEMES = {
    light: {
      '--bg': '#F3EEE3', '--card': '#FFFDF6', '--ink': '#111522',
      '--ink2': '#4E5468', '--line': '#E4D7C2', '--edge': '#C9C0B2',
      '--accent': '#C96A1E'
    },
    dark: {
      '--bg': '#101828', '--card': '#1A2440', '--ink': '#F3EDE4',
      '--ink2': '#B4AA9E', '--line': '#2C3854', '--edge': '#8B93A8',
      '--accent': '#F0A35E'
    }
  };
  var mode = 'light';
  function applyTheme() {
    var el = document.getElementById('ss-theme');
    if (!el) {
      el = document.createElement('style');
      el.id = 'ss-theme';
      document.head.appendChild(el);
    }
    var vars = THEMES[mode] || THEMES.light;
    var css = ':root{color-scheme:' + mode + ';';
    for (var key in vars) {
      if (Object.prototype.hasOwnProperty.call(vars, key)) {
        css += key + ':' + vars[key] + ';';
      }
    }
    el.textContent = css + '}';
    document.documentElement.style.colorScheme = mode;
  }
  applyTheme();
  window.addEventListener('message', function (event) {
    var data = event.data;
    if (!data || data.type !== 'ss-theme') return;
    mode = data.dark ? 'dark' : 'light';
    applyTheme();
  });
  function notifyNode(el) {
    parent.postMessage({
      type: 'ss-node',
      id: el.getAttribute('data-id'),
      label: (el.querySelector('.label') || {}).textContent || ''
    }, '*');
  }
  document.querySelectorAll('.node').forEach(function (el) {
    el.addEventListener('click', function () { notifyNode(el); });
    el.addEventListener('keydown', function (event) {
      if (event.key === 'Enter' || event.key === ' ') notifyNode(el);
    });
  });
  parent.postMessage({ type: 'ss-ready', mission: MISSION }, '*');
})();
</script>''';
