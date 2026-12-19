import 'dart:convert';
import 'dart:ui';

import '../core/l10n.dart';
import '../data/topology_models.dart';

class TopologyHtmlOptions {
  final String title;

  /// Sertakan port, path, socket, target proxy, unit, proses.
  final bool includeTechnicalDetails;

  /// Sertakan alamat/IP server dan kredensial koneksi.
  final bool includeAddress;

  /// Ringkasan audit/blueprint yang sudah diterjemahkan pemanggil.
  final String auditSummary;
  final String blueprintSummary;

  const TopologyHtmlOptions({
    this.title = '',
    this.includeTechnicalDetails = false,
    this.includeAddress = false,
    this.auditSummary = '',
    this.blueprintSummary = '',
  });
}

/// Menghasilkan satu file HTML mandiri (SVG + CSS + JS vanilla) berisi peta
/// arsitektur yang bisa di-zoom, dicari, dan diklik. Tanpa CDN/aset eksternal
/// supaya tetap jalan offline dan aman dibagikan ke klien.
abstract final class TopologyHtmlExporter {
  static const _layerColors = {
    TopologyLayer.internet: '#4C8DF6',
    TopologyLayer.domain: '#F08A3C',
    TopologyLayer.proxy: '#2F6153',
    TopologyLayer.site: '#9A8CF2',
    TopologyLayer.upstream: '#3E8E7E',
    TopologyLayer.database: '#C75D5D',
  };

  static const _addressFactKeys = {
    'Host',
    'Port SSH',
    'Pengguna',
    'Alamat',
    'Bind',
  };

  static const _publicFactKeys = {'Domain', 'Akses', 'Jenis'};

  static String build(
    TopologyGraph graph, {
    TopologyHtmlOptions options = const TopologyHtmlOptions(),
  }) {
    final layout = TopologyLayout.compute(graph);
    final title = options.title.trim().isEmpty
        ? '${L10n.t('topo.title')}${graph.serverLabel.isEmpty ? '' : ' • ${graph.serverLabel}'}'
        : options.title.trim();
    final serverLabel = options.includeAddress
        ? (graph.serverKey.isEmpty ? graph.serverLabel : graph.serverKey)
        : graph.serverLabel;

    // ID node bisa memuat IP/port. Saat alamat disembunyikan, ganti dengan
    // ID netral supaya tidak bocor lewat atribut/JSON.
    final ids = <String, String>{};
    var counter = 0;
    for (final node in graph.nodes) {
      ids[node.id] = options.includeAddress ? node.id : 'n${counter++}';
    }

    final details = <String, Map<String, dynamic>>{
      for (final node in graph.nodes)
        ids[node.id]!: {
          'label': _clean(_displayLabel(node, options), options),
          'layer': L10n.t('topo.layer.${node.layer.name}'),
          'status': node.status == null ? '' : _statusLabel(node.status!),
          'facts': {
            for (final entry in _visibleFacts(node, options).entries)
              entry.key: _clean(entry.value, options),
          },
          'actions': [for (final action in node.actions) action.name],
        },
    };

    final out = StringBuffer()
      ..writeln('<!DOCTYPE html>')
      ..writeln('<html lang="${L10n.current == AppLanguage.id ? 'id' : 'en'}">')
      ..writeln('<head>')
      ..writeln('<meta charset="utf-8">')
      ..writeln(
        '<meta name="viewport" content="width=device-width, initial-scale=1">',
      )
      ..writeln('<title>${_esc(title)}</title>')
      ..writeln(_style)
      ..writeln('</head>')
      ..writeln('<body>')
      ..writeln('<header>')
      ..writeln('<div class="heading">')
      ..writeln('<h1>${_esc(title)}</h1>')
      ..writeln(
        '<p class="meta">${_esc(serverLabel)}'
        '${serverLabel.isEmpty ? '' : ' • '}'
        '${_esc(_date(graph.generatedAt))}'
        '${graph.viewMode == TopologyViewMode.all ? ' • ${L10n.t('topo.mode.all')}' : ''}</p>',
      )
      ..writeln('</div>')
      ..writeln('<div class="tools">')
      ..writeln(
        '<input id="search" type="search" placeholder="${_esc(L10n.t('topo.html.search'))}">',
      )
      ..writeln(
        '<button id="fit" type="button">${_esc(L10n.t('topo.html.fit'))}</button>',
      )
      ..writeln('</div>')
      ..writeln('</header>');

    // Legenda lapisan.
    out.writeln('<div class="legend">');
    for (final layer in TopologyLayer.values) {
      final color = _layerColors[layer]!;
      out.writeln(
        '<span class="chip"><i style="background:$color"></i>'
        '${_esc(L10n.t('topo.layer.${layer.name}'))}</span>',
      );
    }
    out.writeln('</div>');

    if (options.auditSummary.trim().isNotEmpty) {
      out.writeln(
        '<p class="summary">🔎 ${_esc(options.auditSummary.trim())}</p>',
      );
    }
    if (options.blueprintSummary.trim().isNotEmpty) {
      out.writeln(
        '<p class="summary">🧭 ${_esc(options.blueprintSummary.trim())}</p>',
      );
    }
    if (graph.warnings.isNotEmpty && options.includeTechnicalDetails) {
      out.writeln('<ul class="warnings">');
      for (final warning in graph.warnings) {
        out.writeln('<li>${_esc(warning)}</li>');
      }
      out.writeln('</ul>');
    }

    out
      ..writeln('<main>')
      ..writeln(
        '<svg id="map" viewBox="0 0 ${layout.canvasSize.width} ${layout.canvasSize.height}" '
        'preserveAspectRatio="xMidYMid meet">',
      )
      ..writeln(
        '<defs><marker id="arrow" viewBox="0 0 10 10" refX="9" refY="5" '
        'markerWidth="6" markerHeight="6" orient="auto-start-reverse">'
        '<path d="M 0 0 L 10 5 L 0 10 z" fill="var(--edge)"/></marker></defs>',
      )
      ..writeln('<g id="viewport">');

    // Edge.
    for (final edge in graph.edges) {
      final from = layout.rects[edge.from];
      final to = layout.rects[edge.to];
      if (from == null || to == null) continue;
      final path = _edgePath(from, to);
      out.writeln(
        '<path class="edge" d="$path" fill="none" marker-end="url(#arrow)"/>',
      );
      if (edge.label.isNotEmpty) {
        final mid = Offset(
          (from.center.dx + to.center.dx) / 2,
          (from.center.dy + to.center.dy) / 2,
        );
        out.writeln(
          '<text class="edge-label" x="${mid.dx}" y="${mid.dy}">'
          '${_esc(_cut(_clean(edge.label, options), 22))}</text>',
        );
      }
    }

    // Node.
    for (final node in graph.nodes) {
      final rect = layout.rects[node.id];
      if (rect == null) continue;
      final color = _layerColors[node.layer]!;
      final label = _clean(_displayLabel(node, options), options);
      final subtitle = _clean(
        options.includeTechnicalDetails ? node.subtitle : _kindLabel(node.kind),
        options,
      );
      out
        ..writeln(
          '<g class="node" data-id="${_esc(ids[node.id]!)}" '
          'transform="translate(${rect.left} ${rect.top})" tabindex="0" role="button">',
        )
        ..writeln(
          '<rect width="${rect.width}" height="${rect.height}" rx="18" '
          'fill="var(--card)" stroke="$color"/>',
        )
        ..writeln(
          '<circle cx="20" cy="25" r="7" fill="$color" opacity="0.9"/>',
        )
        ..writeln(
          '<text class="label" x="34" y="29">${_esc(_cut(label, 22))}</text>',
        )
        ..writeln(
          '<text class="sub" x="14" y="51">${_esc(_cut(subtitle, 32))}</text>',
        )
        ..writeln(
          '<text class="layer" x="14" y="67">'
          '${_esc(L10n.t('topo.layer.${node.layer.name}'))}'
          '${node.status == null ? '' : ' • ${_esc(_statusLabel(node.status!))}'}</text>',
        )
        ..writeln('</g>');
    }

    out
      ..writeln('</g>')
      ..writeln('</svg>')
      ..writeln('<aside id="panel"><p class="hint">'
          '${_esc(L10n.t('topo.html.hint'))}</p></aside>')
      ..writeln('</main>')
      ..writeln(
        '<footer>${_esc(L10n.t('topo.html.footer'))}</footer>',
      )
      ..writeln('<script>')
      ..writeln('const CANVAS = { width: ${layout.canvasSize.width}, '
          'height: ${layout.canvasSize.height} };')
      ..writeln('const NODES = ${_json(details)};')
      ..writeln(_script)
      ..writeln('</script>')
      ..writeln('</body>')
      ..writeln('</html>');
    return out.toString();
  }

  static Map<String, String> _visibleFacts(
    TopologyNode node,
    TopologyHtmlOptions options,
  ) {
    final facts = <String, String>{};
    for (final entry in node.facts.entries) {
      if (!options.includeAddress && _addressFactKeys.contains(entry.key)) {
        continue;
      }
      if (!options.includeTechnicalDetails &&
          !_publicFactKeys.contains(entry.key)) {
        continue;
      }
      if (entry.value.trim().isEmpty) continue;
      facts[entry.key] = entry.value;
    }
    return facts;
  }

  static String _displayLabel(
    TopologyNode node,
    TopologyHtmlOptions options,
  ) {
    if (!options.includeAddress &&
        (node.kind == TopologyNodeKind.host ||
            _looksLikeAddress(node.label))) {
      return 'Server';
    }
    return node.label;
  }

  /// Samarkan IP mentah saat alamat tidak boleh tampil.
  static String _clean(String value, TopologyHtmlOptions options) {
    if (options.includeAddress || value.isEmpty) return value;
    return value
        .replaceAllMapped(RegExp(r'\b\d{1,3}(\.\d{1,3}){3}\b'), (_) => '•••')
        .replaceAllMapped(RegExp(r'\[[0-9a-fA-F:]+\]'), (_) => '•••');
  }

  static bool _looksLikeAddress(String value) =>
      RegExp(r'^\d{1,3}(\.\d{1,3}){3}$').hasMatch(value) ||
      value.contains(':');

  static String _kindLabel(TopologyNodeKind kind) => switch (kind) {
    TopologyNodeKind.internet => L10n.t('topo.layer.internet'),
    TopologyNodeKind.domain || TopologyNodeKind.host =>
      L10n.t('topo.layer.domain'),
    TopologyNodeKind.nginx => L10n.t('topo.layer.proxy'),
    TopologyNodeKind.site => L10n.t('topo.layer.site'),
    TopologyNodeKind.upstream => L10n.t('topo.layer.upstream'),
    TopologyNodeKind.service => 'Service',
    TopologyNodeKind.container => 'Container',
    TopologyNodeKind.database => L10n.t('topo.layer.database'),
  };

  static String _statusLabel(String status) {
    const known = {'active', 'disabled', 'running', 'stopped', 'exposed'};
    if (!known.contains(status)) return status;
    return L10n.t('topo.status.$status');
  }

  static String _edgePath(Rect from, Rect to) {
    if (to.left > from.right - 2) {
      final start = Offset(from.right, from.center.dy);
      final end = Offset(to.left, to.center.dy);
      final dx = (end.dx - start.dx).clamp(28.0, 220.0) * 0.45;
      return 'M ${start.dx} ${start.dy} '
          'C ${start.dx + dx} ${start.dy}, '
          '${end.dx - dx} ${end.dy}, ${end.dx} ${end.dy}';
    }
    final start = Offset(from.center.dx, from.bottom);
    final end = Offset(to.center.dx, to.top);
    final dy = (end.dy - start.dy).abs().clamp(18.0, 120.0) * 0.5;
    return 'M ${start.dx} ${start.dy} '
        'C ${start.dx} ${start.dy + dy}, '
        '${end.dx} ${end.dy - dy}, ${end.dx} ${end.dy}';
  }

  static String _json(Object value) =>
      jsonEncode(value).replaceAll('<', r'\u003c').replaceAll('>', r'\u003e');

  static String _date(DateTime time) {
    String two(int value) => value.toString().padLeft(2, '0');
    return '${time.year}-${two(time.month)}-${two(time.day)} '
        '${two(time.hour)}:${two(time.minute)}';
  }

  static String _cut(String value, int max) {
    final clean = value.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (clean.length <= max) return clean;
    return '${clean.substring(0, max - 1)}…';
  }

  static String _esc(String value) => value
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;')
      .replaceAll("'", '&#39;');

  static const _style = r'''
<style>
:root {
  color-scheme: light dark;
  --bg: #f6f1e8;
  --card: #fffaf2;
  --ink: #221c16;
  --ink2: #6c6157;
  --line: #e4d7c2;
  --edge: #9b8f83;
  --accent: #c96a1e;
}
@media (prefers-color-scheme: dark) {
  :root {
    --bg: #101828;
    --card: #1a2440;
    --ink: #f3ede4;
    --ink2: #b4aa9e;
    --line: #2c3854;
    --edge: #8b93a8;
    --accent: #f0a35e;
  }
}
* { box-sizing: border-box; }
html, body { height: 100%; }
body {
  margin: 0;
  background: var(--bg);
  color: var(--ink);
  font-family: "DM Sans", "Segoe UI", system-ui, -apple-system, sans-serif;
  display: flex;
  flex-direction: column;
  min-height: 100vh;
}
header {
  display: flex;
  gap: 16px;
  align-items: flex-end;
  justify-content: space-between;
  flex-wrap: wrap;
  padding: 20px 24px 8px;
}
h1 { margin: 0; font-size: 20px; letter-spacing: -0.02em; }
.meta { margin: 4px 0 0; color: var(--ink2); font-size: 12.5px; }
.tools { display: flex; gap: 8px; align-items: center; }
input[type="search"] {
  border: 1px solid var(--line);
  background: var(--card);
  color: var(--ink);
  border-radius: 999px;
  padding: 9px 14px;
  font-size: 13px;
  min-width: 210px;
}
button {
  border: 1px solid var(--line);
  background: var(--card);
  color: var(--ink);
  border-radius: 999px;
  padding: 9px 16px;
  font-size: 13px;
  font-weight: 700;
  cursor: pointer;
}
button:hover { border-color: var(--accent); color: var(--accent); }
.legend { display: flex; flex-wrap: wrap; gap: 8px; padding: 4px 24px 10px; }
.chip {
  display: inline-flex;
  align-items: center;
  gap: 6px;
  font-size: 11px;
  color: var(--ink2);
  border: 1px solid var(--line);
  border-radius: 999px;
  padding: 4px 10px;
  background: var(--card);
}
.chip i { width: 9px; height: 9px; border-radius: 50%; display: inline-block; }
.summary { margin: 0 24px 8px; font-size: 12.5px; color: var(--ink2); }
.warnings { margin: 0 24px 8px; color: #c75d5d; font-size: 12px; }
main {
  flex: 1;
  display: flex;
  gap: 14px;
  padding: 0 18px 14px;
  min-height: 0;
}
#map {
  flex: 1;
  min-height: 420px;
  height: min(72vh, 820px);
  background: var(--card);
  border: 1px solid var(--line);
  border-radius: 22px;
  cursor: grab;
  touch-action: none;
}
#map:active { cursor: grabbing; }
.edge { stroke: var(--edge); stroke-width: 1.3; opacity: 0.55; }
.edge-label { font-size: 8.5px; fill: var(--ink2); text-anchor: middle; }
.node { cursor: pointer; }
.node rect { filter: drop-shadow(0 2px 4px rgba(0,0,0,.08)); }
.node:hover rect { stroke-width: 2.4; }
.node .label { font-size: 11px; font-weight: 800; fill: var(--ink); }
.node .sub { font-size: 9px; fill: var(--ink2); }
.node .layer { font-size: 8px; fill: var(--ink2); opacity: .85; }
.node.dim { opacity: .15; }
aside {
  width: 280px;
  background: var(--card);
  border: 1px solid var(--line);
  border-radius: 22px;
  padding: 18px;
  overflow: auto;
  height: min(72vh, 820px);
}
aside.empty { color: var(--ink2); font-size: 13px; }
aside h2 { font-size: 16px; margin: 0 0 2px; }
aside .sub { color: var(--ink2); font-size: 12px; margin: 0 0 12px; }
aside .badge {
  display: inline-block;
  font-size: 10px;
  font-weight: 800;
  border-radius: 999px;
  padding: 3px 9px;
  margin: 0 6px 10px 0;
  border: 1px solid var(--line);
  color: var(--ink2);
}
aside dl { margin: 0; display: grid; grid-template-columns: auto 1fr; gap: 6px 12px; font-size: 12px; }
aside dt { color: var(--ink2); }
aside dd { margin: 0; font-weight: 600; word-break: break-word; }
.hint { color: var(--ink2); font-size: 12.5px; }
footer { text-align: center; color: var(--ink2); font-size: 11px; padding: 0 0 14px; }
@media (max-width: 760px) {
  main { flex-direction: column; }
  aside { width: 100%; height: auto; max-height: 260px; }
  #map { height: 56vh; }
}
@media print {
  .tools, aside { display: none; }
  #map { height: auto; }
  body { background: white; }
}
</style>
''';

  static const _script = r'''
const svg = document.getElementById('map');
const viewport = document.getElementById('viewport');
const panel = document.getElementById('panel');
let scale = 1;
let tx = 0;
let ty = 0;
let dragging = false;
let lastX = 0;
let lastY = 0;

function apply() {
  viewport.setAttribute(
    'transform',
    'translate(' + tx + ' ' + ty + ') scale(' + scale + ')'
  );
}

function fit() {
  const rect = svg.getBoundingClientRect();
  if (!rect.width || !rect.height) return;
  scale = Math.min(rect.width / CANVAS.width, rect.height / CANVAS.height) * 0.94;
  scale = Math.max(0.2, Math.min(3, scale));
  tx = (rect.width - CANVAS.width * scale) / 2;
  ty = (rect.height - CANVAS.height * scale) / 2;
  apply();
}

svg.addEventListener('wheel', function (event) {
  event.preventDefault();
  const rect = svg.getBoundingClientRect();
  const px = event.clientX - rect.left;
  const py = event.clientY - rect.top;
  const factor = event.deltaY < 0 ? 1.12 : 1 / 1.12;
  const next = Math.max(0.2, Math.min(3, scale * factor));
  tx = px - (px - tx) * (next / scale);
  ty = py - (py - ty) * (next / scale);
  scale = next;
  apply();
}, { passive: false });

svg.addEventListener('pointerdown', function (event) {
  dragging = true;
  lastX = event.clientX;
  lastY = event.clientY;
  svg.setPointerCapture(event.pointerId);
});
svg.addEventListener('pointermove', function (event) {
  if (!dragging) return;
  tx += event.clientX - lastX;
  ty += event.clientY - lastY;
  lastX = event.clientX;
  lastY = event.clientY;
  apply();
});
svg.addEventListener('pointerup', function () { dragging = false; });
svg.addEventListener('pointercancel', function () { dragging = false; });

function clean(text) {
  return String(text == null ? '' : text);
}

function show(id) {
  const node = NODES[id];
  if (!node) return;
  panel.innerHTML = '';
  panel.classList.remove('empty');
  const title = document.createElement('h2');
  title.textContent = node.label;
  panel.appendChild(title);
  const layer = document.createElement('p');
  layer.className = 'sub';
  layer.textContent = node.layer;
  panel.appendChild(layer);
  if (node.status) {
    const badge = document.createElement('span');
    badge.className = 'badge';
    badge.textContent = node.status;
    panel.appendChild(badge);
  }
  const entries = Object.entries(node.facts || {});
  if (entries.length) {
    const dl = document.createElement('dl');
    entries.forEach(function (entry) {
      const dt = document.createElement('dt');
      dt.textContent = entry[0];
      const dd = document.createElement('dd');
      dd.textContent = clean(entry[1]);
      dl.appendChild(dt);
      dl.appendChild(dd);
    });
    panel.appendChild(dl);
  }
}

document.querySelectorAll('.node').forEach(function (group) {
  group.addEventListener('click', function () { show(group.dataset.id); });
  group.addEventListener('keydown', function (event) {
    if (event.key === 'Enter' || event.key === ' ') {
      event.preventDefault();
      show(group.dataset.id);
    }
  });
});

const search = document.getElementById('search');
search.addEventListener('input', function () {
  const query = search.value.trim().toLowerCase();
  document.querySelectorAll('.node').forEach(function (group) {
    const node = NODES[group.dataset.id];
    const haystack = (
      node.label + ' ' + node.layer + ' ' +
      Object.values(node.facts || {}).join(' ')
    ).toLowerCase();
    group.classList.toggle('dim', query.length > 0 && haystack.indexOf(query) === -1);
  });
});

document.getElementById('fit').addEventListener('click', fit);
window.addEventListener('resize', fit);
fit();
''';
}
