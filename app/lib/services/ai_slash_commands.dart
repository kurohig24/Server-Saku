/// Definisi slash command cepat di Chat AI. Parser murni tanpa dependensi
/// Flutter supaya mudah diuji dan dipakai ulang oleh komponen UI.
class AiSlashCommandDef {
  final String name;
  final String usage;
  final bool readOnly;
  final bool quick;

  const AiSlashCommandDef({
    required this.name,
    required this.usage,
    this.readOnly = true,
    this.quick = true,
  });

  /// Kunci terjemahan deskripsi: `ai.slash.desc.<name>`.
  String get descKey => 'ai.slash.desc.$name';
  String get titleKey => 'ai.slash.title.$name';
}

class AiSlashInvocation {
  final String name;
  final String arg;
  final String raw;

  const AiSlashInvocation({
    required this.name,
    required this.arg,
    required this.raw,
  });

  String get trimmedArg => arg.trim();
}

abstract final class AiSlashCommands {
  static const cekDisk = 'cek-disk';
  static const restartNginx = 'restart-nginx';
  static const lihatLog = 'lihat-log';
  static const laporan = 'laporan';
  static const bantuan = 'bantuan';

  static const all = <AiSlashCommandDef>[
    AiSlashCommandDef(name: cekDisk, usage: '/cek-disk'),
    AiSlashCommandDef(
      name: restartNginx,
      usage: '/restart-nginx',
      readOnly: false,
    ),
    AiSlashCommandDef(name: lihatLog, usage: '/lihat-log nginx'),
    AiSlashCommandDef(name: laporan, usage: '/laporan'),
    AiSlashCommandDef(name: bantuan, usage: '/bantuan', quick: false),
  ];

  static const _aliases = <String, String>{
    'help': bantuan,
    '?': bantuan,
    'log': lihatLog,
    'reload-nginx': restartNginx,
  };

  static List<AiSlashCommandDef> get quick =>
      all.where((command) => command.quick).toList(growable: false);

  static AiSlashCommandDef? find(String name) {
    final normalized = _aliases[name.toLowerCase()] ?? name.toLowerCase();
    for (final command in all) {
      if (command.name == normalized) return command;
    }
    return null;
  }

  static bool isKnown(String name) => find(name) != null;

  /// Deteksi input yang diawali slash perintah (bukan path file).
  static bool looksLikeSlash(String input) {
    final trimmed = input.trim();
    if (!trimmed.startsWith('/')) return false;
    return RegExp(r'^/[A-Za-z?][A-Za-z0-9_-]*(?:\s|$)').hasMatch(trimmed);
  }

  /// `/lihat-log nginx` → name: `lihat-log`, arg: `nginx`.
  static AiSlashInvocation? parse(String input) {
    final trimmed = input.trim();
    if (!trimmed.startsWith('/')) return null;
    final match = RegExp(
      r'^/([A-Za-z?][A-Za-z0-9_-]*)(?:\s+([\s\S]*))?$',
    ).firstMatch(trimmed);
    if (match == null) return null;
    final rawName = match.group(1)!.toLowerCase();
    final name = _aliases[rawName] ?? rawName;
    return AiSlashInvocation(
      name: name,
      arg: (match.group(2) ?? '').trim(),
      raw: trimmed,
    );
  }

  /// Saran autocomplete saat pengguna mengetik `/...`.
  static List<AiSlashCommandDef> suggest(String input) {
    final trimmed = input.trimLeft();
    if (!trimmed.startsWith('/') || trimmed.contains(RegExp(r'\s'))) {
      return const [];
    }
    final prefix = trimmed.substring(1).toLowerCase();
    return all
        .where(
          (command) =>
              command.name.startsWith(prefix) ||
              command.name.replaceAll('-', '').startsWith(prefix),
        )
        .toList(growable: false);
  }

  /// Nama unit layanan yang aman untuk dirangkai ke perintah shell.
  static String? safeUnit(String raw) {
    final value = raw.trim();
    if (value.isEmpty) return null;
    final match = RegExp(r'^[A-Za-z0-9_.@-]+$').firstMatch(value);
    return match?.group(0);
  }

  static const diskCommand =
      "df -h 2>/dev/null; echo; echo '--- Folder terbesar ---'; "
      'du -xh --max-depth=1 /var /home /srv /opt 2>/dev/null '
      '| sort -rh | head -n 12';

  static String logCommand(String unit) {
    final withoutSuffix = unit.endsWith('.service')
        ? unit.substring(0, unit.length - '.service'.length)
        : unit;
    final clean = withoutSuffix.replaceAll(RegExp(r'[^A-Za-z0-9_.@-]'), '');
    final quoted = RegExp(r'^[A-Za-z0-9_.@-]+$').hasMatch(unit)
        ? unit
        : "'${unit.replaceAll("'", "'\\''")}'";
    final parts = <String>[
      'journalctl -u $quoted -n 80 --no-pager -q 2>/dev/null',
      if (clean.isNotEmpty) 'tail -n 80 /var/log/$clean/error.log 2>/dev/null',
      'tail -n 80 /var/log/syslog 2>/dev/null || true',
    ];
    return parts.join(' || ');
  }
}
