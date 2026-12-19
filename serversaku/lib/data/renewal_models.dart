/// Jenis layanan yang perlu diperpanjang.
enum RenewalKind { vps, domain, ssl }

/// Satu pengingat perpanjangan yang disimpan lokal di perangkat.
class RenewalItem {
  final String id;
  final RenewalKind kind;
  final String name;
  final String target;
  final DateTime dueDate;
  final int remindBeforeDays;
  final String note;
  final DateTime createdAt;

  const RenewalItem({
    required this.id,
    required this.kind,
    required this.name,
    this.target = '',
    required this.dueDate,
    this.remindBeforeDays = 7,
    this.note = '',
    required this.createdAt,
  });

  RenewalItem copyWith({
    RenewalKind? kind,
    String? name,
    String? target,
    DateTime? dueDate,
    int? remindBeforeDays,
    String? note,
  }) {
    return RenewalItem(
      id: id,
      kind: kind ?? this.kind,
      name: name ?? this.name,
      target: target ?? this.target,
      dueDate: dueDate ?? this.dueDate,
      remindBeforeDays: remindBeforeDays ?? this.remindBeforeDays,
      note: note ?? this.note,
      createdAt: createdAt,
    );
  }

  static DateTime dateOnly(DateTime value) =>
      DateTime(value.year, value.month, value.day);

  int daysLeft([DateTime? now]) {
    final today = dateOnly(now ?? DateTime.now());
    return dateOnly(dueDate).difference(today).inDays;
  }

  bool isExpired([DateTime? now]) => daysLeft(now) < 0;

  bool isDueSoon([DateTime? now]) {
    final days = daysLeft(now);
    return days >= 0 && days <= remindBeforeDays;
  }

  /// Kapan pengingat mulai ditampilkan (hari ini atau saat sudah lewat).
  bool shouldNotify([DateTime? now]) =>
      daysLeft(now) <= remindBeforeDays.clamp(1, 365);

  String get kindKey => switch (kind) {
    RenewalKind.vps => 'renewals.kind.vps',
    RenewalKind.domain => 'renewals.kind.domain',
    RenewalKind.ssl => 'renewals.kind.ssl',
  };

  static RenewalKind parseKind(String? raw) {
    return switch (raw) {
      'domain' => RenewalKind.domain,
      'ssl' => RenewalKind.ssl,
      _ => RenewalKind.vps,
    };
  }

  static String kindName(RenewalKind kind) => switch (kind) {
    RenewalKind.vps => 'vps',
    RenewalKind.domain => 'domain',
    RenewalKind.ssl => 'ssl',
  };

  Map<String, dynamic> toJson() => {
    'id': id,
    'kind': kindName(kind),
    'name': name,
    'target': target,
    'dueDate': dateOnly(dueDate).toIso8601String(),
    'remindBeforeDays': remindBeforeDays,
    'note': note,
    'createdAt': createdAt.toIso8601String(),
  };

  static RenewalItem? fromJson(Map<String, dynamic> json) {
    try {
      final id = (json['id'] as String?)?.trim() ?? '';
      final name = (json['name'] as String?)?.trim() ?? '';
      final due = DateTime.tryParse(json['dueDate'] as String? ?? '');
      if (id.isEmpty || name.isEmpty || due == null) return null;
      final created = DateTime.tryParse(json['createdAt'] as String? ?? '');
      final remind = (json['remindBeforeDays'] as num?)?.toInt() ?? 7;
      return RenewalItem(
        id: id,
        kind: parseKind(json['kind'] as String?),
        name: name,
        target: (json['target'] as String?)?.trim() ?? '',
        dueDate: dateOnly(due),
        remindBeforeDays: remind.clamp(1, 365),
        note: (json['note'] as String?)?.trim() ?? '',
        createdAt: created ?? due,
      );
    } catch (_) {
      return null;
    }
  }
}
