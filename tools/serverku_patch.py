#!/usr/bin/env python3
"""Patch Serverku: perbaikan tata letak, default bersih, metrik lebih akurat,
ganti nama tampilan menjadi Serverku. Idempotent: aman dijalankan ulang."""
import pathlib, sys

ROOT = pathlib.Path(__file__).resolve().parent.parent / "app"
changed = {}

def edit(rel, old, new, count=1, optional=False):
    p = ROOT / rel
    text = changed.get(rel) or p.read_text(encoding="utf-8")
    n = text.count(old)
    if n == 0 and new in text:
        return  # sudah diterapkan
    if n != count:
        if optional and n == 0:
            return
        sys.exit(f"GAGAL {rel}: ditemukan {n}x, diharapkan {count}x:\n{old[:120]}")
    changed[rel] = text.replace(old, new)

def write_new(rel, content):
    p = ROOT / rel
    p.parent.mkdir(parents=True, exist_ok=True)
    p.write_text(content, encoding="utf-8")

# ---------- 1. Halaman login ----------
c = "lib/screens/connect_screen.dart"
edit(c, "Text('ServerSaku', style: context.theme.textTheme.titleLarge)",
        "Text('Serverku', style: context.theme.textTheme.titleLarge)")
edit(c, "Expanded(\n                                flex: 2,\n                                child: _field(_user,",
        "Expanded(\n                                flex: 3,\n                                child: _field(_user,")
edit(c, "Expanded(\n                                child: _field(_port,",
        "Expanded(\n                                flex: 2,\n                                child: _field(_port,")
edit(c, "keyboard: TextInputType.number,\n                                    validator: (v) {",
        "keyboard: TextInputType.number,\n                                    showIcon: false,\n                                    validator: (v) {")
edit(c, "    TextInputType? keyboard,\n  }) {", "    TextInputType? keyboard,\n    bool showIcon = true,\n  }) {")
edit(c, "prefixIcon: Icon(icon),", "prefixIcon: showIcon ? Icon(icon) : null,")
edit(c, """                          Row(
                            children: [
                              Checkbox(
                                value: _useKey,
                                onChanged: (v) =>
                                    setState(() => _useKey = v ?? false),
                              ),
                              Text(L10n.t('login.useKey')),
                              const Spacer(),
                              TextButton.icon(""",
"""                          Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Checkbox(
                                    value: _useKey,
                                    onChanged: (v) =>
                                        setState(() => _useKey = v ?? false),
                                  ),
                                  Text(L10n.t('login.useKey')),
                                ],
                              ),
                              TextButton.icon(""")

# ---------- 2. Dashboard: kartu tidak terpotong ----------
d = "lib/screens/dashboard_screen.dart"
edit(d, """            GridView.count(
              crossAxisCount: 2,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 1.12,
              shrinkWrap: true,""",
"""            GridView(
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                mainAxisExtent: 176 *
                    MediaQuery.textScalerOf(context)
                        .scale(1)
                        .clamp(1.0, 1.6)
                        .toDouble(),
              ),
              shrinkWrap: true,""")

# ---------- 3. Banner AI: tombol tidak meluap ----------
a = "lib/screens/ai_chat_screen.dart"
edit(a, """            Row(
              children: [
                OutlinedButton(
                  onPressed: _healthBusy ? null : _retryInit,
                  child: Text(L10n.t('common.retry')),
                ),
                const SizedBox(width: 8),
                FilledButton(""",
"""            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                OutlinedButton(
                  onPressed: _healthBusy ? null : _retryInit,
                  child: Text(L10n.t('common.retry')),
                ),
                FilledButton(""")
edit(a, "'# ServerSaku Chat'", "'# Serverku Chat'")

# ---------- 4. Default bersih dari data milik pembuat asli ----------
m = "lib/data/models.dart"
edit(m, """  ServiceDef(
    name: 'KopiInLombok API',
    unit: 'kopiinlombok-api.service',
    description: 'Express API + webhook • 127.0.0.1:8787',
    iconKey: 'code',
  ),
""", "")
edit(m, """  ServiceDef(
    name: 'PostgreSQL',
    unit: 'postgresql@18-main.service',
    description: 'Database • 127.0.0.1:5432',
    iconKey: 'database',
  ),
  ServiceDef(
    name: 'PHP-FPM',
    unit: 'php8.5-fpm.service',
    description: 'PHP 8.5 FastCGI',
    iconKey: 'server',
  ),
""", "")
edit(m, """  WebAppDef(
    name: 'KopiInLombok',
    description: 'Direktori coffee shop Mataram',
    iconKey: 'globe',
    url: 'https://kopiinlombok.my.id',
  ),
  WebAppDef(
    name: 'ArlDumpsDev',
    description: 'Site arldumpsdev.com',
    iconKey: 'code',
    url: 'https://arldumpsdev.com',
  ),
  WebAppDef(
    name: 'Bimbel Ruang Tumbuh',
    description: 'bimbelruangtumbuh.my.id (PHP)',
    iconKey: 'sparkles',
    url: 'https://bimbelruangtumbuh.my.id',
  ),
""", "")

# ---------- 5. Metrik lebih akurat (Android/Termux & server biasa) ----------
s = "lib/services/server_probe.dart"
edit(s, "    '__STAT2__',\n    '__END__',", "    '__STAT2__',\n    '__CORES__',\n    '__END__',")
edit(s, "echo __DISK__; df -h / 2>/dev/null | tail -1;",
        "echo __DISK__; if [ -d /data/data/com.termux ]; then df -hP \"$HOME\" 2>/dev/null; else df -h / 2>/dev/null; fi | tail -1;")
edit(s, "echo __STAT2__; grep '^cpu ' /proc/stat 2>/dev/null;\necho __END__'''",
        "echo __STAT2__; grep '^cpu ' /proc/stat 2>/dev/null;\necho __CORES__; nproc 2>/dev/null;\necho __END__'''")
edit(s, "    if (idle == null) return 0;\n",
"""    if (idle == null) {
      // Android/Termux membatasi /proc/stat: perkirakan dari load average.
      final load1 = double.tryParse(
          RegExp(r'[\\d.]+').firstMatch(sections['__LOAD__'] ?? '')?.group(0) ??
              '');
      final cores = int.tryParse(_firstLine(sections['__CORES__'] ?? '')) ?? 0;
      if (load1 != null && cores > 0) {
        return (100 * load1 / cores).clamp(0, 100).toDouble();
      }
      return 0;
    }
""")

# ---------- 6. Keamanan jaringan: cleartext hanya untuk localhost ----------
mf = "android/app/src/main/AndroidManifest.xml"
edit(mf, 'android:usesCleartextTraffic="true"',
         'android:usesCleartextTraffic="false"\n        android:networkSecurityConfig="@xml/network_security_config"')
edit(mf, 'android:label="Server Saku"', 'android:label="Serverku"', count=2)
write_new("android/app/src/main/res/xml/network_security_config.xml",
'''<?xml version="1.0" encoding="utf-8"?>
<network-security-config>
    <base-config cleartextTrafficPermitted="false" />
    <domain-config cleartextTrafficPermitted="true">
        <domain includeSubdomains="false">127.0.0.1</domain>
        <domain includeSubdomains="false">localhost</domain>
    </domain-config>
</network-security-config>
''')

# ---------- 7. Nama tampilan: Serverku ----------
st = "android/app/src/main/res/values/strings.xml"
edit(st, "Server Saku", "Serverku", count=4)
edit("lib/main.dart", "title: 'Server Saku'", "title: 'Serverku'")
edit("lib/state/app_state.dart", "'Server Saku aktif'", "'Serverku aktif'")
edit("lib/screens/settings/widget_settings_screen.dart", "?? 'ServerSaku';", "?? 'Serverku';")
edit("lib/screens/settings/diagnostics_screen.dart", "'# ServerSaku diagnostics'", "'# Serverku diagnostics'")
ab = "lib/screens/about_screen.dart"
edit(ab, "                        'ServerSaku',\n", "                        'Serverku',\n")
edit(ab, "'ServerSaku v${_version.isEmpty", "'Serverku v${_version.isEmpty")
edit(ab, "' • Made with ☕ di Indonesia'",
         "' • Berbasis ServerSaku oleh Sahrul Adami (Ngopi Dev), lisensi MIT'")
l = "lib/core/l10n.dart"
text = changed.get(l) or (ROOT / l).read_text(encoding="utf-8")
changed[l] = text.replace("ServerSaku", "Serverku")
# Update checker: pakai rilis fork sendiri, bukan repo pembuat asli
edit("lib/services/update_service.dart", "'kurohig24/Server-Saku'", "'isriatulbahroni-hub/Server-Saku'")
edit("lib/services/update_service.dart", "'ServerSaku/$currentVersion (Android)'", "'Serverku/$currentVersion (Android)'")

for rel, text in changed.items():
    (ROOT / rel).write_text(text, encoding="utf-8")
print(f"OK: {len(changed)} file diubah")
