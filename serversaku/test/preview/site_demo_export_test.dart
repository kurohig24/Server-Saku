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

/// Skrip kecil di dalam iframe: memaksa tema situs, merapikan tampilan untuk
/// embed, melaporkan klik node, dan mengirim daftar misi ke halaman induk.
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

  // Tampilan embed: buang chrome yang tidak perlu supaya peta lega.
  var compact = document.createElement('style');
  compact.textContent =
    'header{padding:8px 10px 4px;align-items:center;}' +
    'header .heading{display:none;}' +
    '.legend,.summary,.warnings,footer{display:none;}' +
    '.tools{width:100%;}' +
    '.tools input{flex:1;min-width:0;}' +
    'main{padding:0 10px 10px;position:relative;}' +
    '#map{flex:none;min-height:0;height:240px;border-radius:16px;' +
    'background-image:radial-gradient(color-mix(in srgb, var(--ink) 12%, transparent) 1px, transparent 1px);' +
    'background-size:18px 18px;}' +
    'aside{position:absolute;right:14px;bottom:14px;width:min(270px,74%);' +
    'height:auto;max-height:56%;border-radius:16px;' +
    'box-shadow:0 20px 50px rgba(17,21,34,.22);}' +
    '@media (max-width:560px){aside{width:min(210px,64%);}}' +
    '@media (min-width:761px){#map{height:300px;}}';
  document.head.appendChild(compact);

  // Skala mengikuti tinggi jendela (bukan diagram mungil di tengah); mulai
  // dari kiri agar alur Internet -> Database terbaca alami, lalu di-pan.
  document.getElementById('map').setAttribute(
    'preserveAspectRatio',
    'xMinYMid slice'
  );

  // Ketuk latar peta untuk menutup panel detail.
  document.getElementById('map').addEventListener('click', function (event) {
    if (event.target.closest('.node')) return;
    var panel = document.getElementById('panel');
    if (!panel || panel.classList.contains('empty')) return;
    panel.innerHTML = '';
    panel.classList.add('empty');
    panel.textContent = 'Ketuk node untuk melihat detail.';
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

  // Cubit dua jari = zoom, dengan meneruskan event wheel sintetis ke peta.
  var svg = document.getElementById('map');
  var pinch = null;
  function touchDistance(touches) {
    var dx = touches[0].clientX - touches[1].clientX;
    var dy = touches[0].clientY - touches[1].clientY;
    return Math.sqrt(dx * dx + dy * dy);
  }
  svg.addEventListener('touchstart', function (event) {
    if (event.touches.length === 2) pinch = touchDistance(event.touches);
  }, { passive: true });
  svg.addEventListener('touchmove', function (event) {
    if (event.touches.length !== 2 || pinch == null) return;
    var distance = touchDistance(event.touches);
    var ratio = distance / pinch;
    if (ratio < 1.18 && ratio > 0.85) return;
    svg.dispatchEvent(new WheelEvent('wheel', {
      deltaY: ratio > 1 ? -120 : 120,
      clientX: (event.touches[0].clientX + event.touches[1].clientX) / 2,
      clientY: (event.touches[0].clientY + event.touches[1].clientY) / 2,
      bubbles: true,
      cancelable: true
    }));
    pinch = distance;
  }, { passive: true });
  svg.addEventListener('touchend', function (event) {
    if (event.touches.length < 2) pinch = null;
  }, { passive: true });

  parent.postMessage({ type: 'ss-ready', mission: MISSION }, '*');
})();
</script>''';
