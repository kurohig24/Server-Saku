import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/confirm.dart';
import '../core/l10n.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import '../data/renewal_models.dart';
import '../state/app_state.dart';

const _remindOptions = [3, 7, 14, 30];

String _dateLabel(DateTime date) {
  const monthsId = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];
  const monthsEn = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  final months = L10n.current == AppLanguage.en ? monthsEn : monthsId;
  return '${date.day} ${months[date.month - 1]} ${date.year}';
}

String _whenLabel(RenewalItem item, DateTime now) {
  final days = item.daysLeft(now);
  if (days < 0) {
    return L10n.t('renewals.expired', {'days': '${-days}'});
  }
  if (days == 0) return L10n.t('renewals.dueToday');
  return L10n.t('renewals.left', {'days': '$days'});
}

class RenewalRemindersScreen extends StatefulWidget {
  const RenewalRemindersScreen({super.key});

  @override
  State<RenewalRemindersScreen> createState() => _RenewalRemindersScreenState();
}

class _RenewalRemindersScreenState extends State<RenewalRemindersScreen> {
  List<RenewalItem> _items = const [];
  bool _loading = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final state = context.read<AppState>();
    try {
      final items = await state.store.loadRenewals();
      if (!mounted) return;
      setState(() {
        _items = items;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  Future<void> _persist(List<RenewalItem> items) async {
    final state = context.read<AppState>();
    await state.store.saveRenewals(items);
    if (!mounted) return;
    setState(
      () => _items = [...items]..sort((a, b) => a.dueDate.compareTo(b.dueDate)),
    );
    unawaitedReminders(state);
  }

  void unawaitedReminders(AppState state) {
    // Pengingat dicek ulang setelah perubahan supaya notifikasi langsung
    // muncul jika item baru masuk masa jatuh tempo.
    Future<void>.microtask(state.checkRenewalReminders);
  }

  Future<void> _add() async {
    final item = await showModalBottomSheet<RenewalItem>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const _RenewalSheet(),
    );
    if (item == null || !mounted) return;
    setState(() => _busy = true);
    try {
      await _persist([..._items, item]);
      final state = context.read<AppState>();
      await state.audit.log(
        'Tambah pengingat perpanjangan',
        '${item.name} • ${_dateLabel(item.dueDate)}',
        server: state.serverKey,
        risk: 'safe',
      );
      if (!mounted) return;
      snack(context, L10n.t('renewals.save'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _edit(RenewalItem item) async {
    final updated = await showModalBottomSheet<RenewalItem>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _RenewalSheet(initial: item),
    );
    if (updated == null || !mounted) return;
    setState(() => _busy = true);
    try {
      await _persist([
        for (final existing in _items)
          if (existing.id == item.id) updated else existing,
      ]);
      if (!mounted) return;
      snack(context, L10n.t('renewals.save'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete(RenewalItem item) async {
    final ok = await confirmRisk(
      context,
      title: L10n.t('renewals.deleteTitle'),
      body: L10n.t('renewals.deleteBody', {'name': item.name}),
      confirmLabel: L10n.t('common.delete'),
    );
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    try {
      await _persist([
        for (final existing in _items)
          if (existing.id != item.id) existing,
      ]);
      final state = context.read<AppState>();
      await state.audit.log(
        'Hapus pengingat perpanjangan',
        item.name,
        server: state.serverKey,
        risk: 'safe',
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final dueCount = _items.where((e) => e.shouldNotify(now)).length;
    return GlassScaffold(
      appBar: AppBar(
        title: Text(L10n.t('renewals.title')),
        actions: [
          IconButton(
            tooltip: L10n.t('common.refresh'),
            onPressed: _load,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _busy ? null : _add,
        icon: const Icon(Icons.add_alarm_rounded),
        label: Text(L10n.t('renewals.add')),
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 100),
          children: [
            PageHeader(
              title: L10n.t('renewals.title'),
              subtitle: L10n.t('renewals.subtitle'),
              icon: Icons.event_repeat_rounded,
              accent: Palette.tangerine,
            ),
            const SizedBox(height: 16),
            SoftCard(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  IconBadge(
                    icon: dueCount > 0
                        ? Icons.notifications_active_rounded
                        : Icons.notifications_none_rounded,
                    color: dueCount > 0 ? Palette.tangerineDeep : Palette.pine,
                    size: 42,
                    radius: 13,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      L10n.t('renewals.notifHint'),
                      style: context.theme.textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            if (_loading)
              const LoadingState(label: 'Memuat pengingat…')
            else if (_items.isEmpty)
              EmptyState(
                icon: Icons.event_repeat_rounded,
                title: L10n.t('renewals.empty'),
                body: L10n.t('renewals.subtitle'),
                action: FilledButton.icon(
                  onPressed: _add,
                  icon: const Icon(Icons.add_rounded),
                  label: Text(L10n.t('renewals.add')),
                ),
              )
            else
              for (final item in _items) ...[
                _RenewalCard(
                  item: item,
                  now: now,
                  onTap: () => _edit(item),
                  onDelete: () => _delete(item),
                ),
                const SizedBox(height: 10),
              ],
          ],
        ),
      ),
    );
  }
}

class _RenewalCard extends StatelessWidget {
  const _RenewalCard({
    required this.item,
    required this.now,
    required this.onTap,
    required this.onDelete,
  });

  final RenewalItem item;
  final DateTime now;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final days = item.daysLeft(now);
    final expired = days < 0;
    final dueSoon = item.isDueSoon(now);
    final color = expired
        ? Palette.rose
        : dueSoon
        ? Palette.tangerineDeep
        : Palette.pine;
    final statusKey = expired
        ? 'renewals.statusExpired'
        : dueSoon
        ? 'renewals.statusDue'
        : 'renewals.statusOk';
    final icon = switch (item.kind) {
      RenewalKind.vps => Icons.dns_rounded,
      RenewalKind.domain => Icons.language_rounded,
      RenewalKind.ssl => Icons.verified_user_rounded,
    };
    return SoftCard(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(14, 14, 6, 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconBadge(icon: icon, color: color, size: 44, radius: 14),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        item.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.theme.textTheme.titleMedium,
                      ),
                    ),
                    _RenewalPill(
                      label: L10n.t(item.kindKey),
                      color: Palette.lavender,
                    ),
                    const SizedBox(width: 6),
                    _RenewalPill(label: L10n.t(statusKey), color: color),
                  ],
                ),
                if (item.target.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    item.target,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.theme.textTheme.bodySmall,
                  ),
                ],
                const SizedBox(height: 6),
                Text(
                  '${_dateLabel(item.dueDate)} • ${_whenLabel(item, now)}',
                  style: context.theme.textTheme.bodySmall?.copyWith(
                    color: color,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (item.note.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(item.note, style: context.theme.textTheme.bodySmall),
                ],
                const SizedBox(height: 4),
                Text(
                  '${L10n.t('renewals.remind')} '
                  '${L10n.t('renewals.days', {'days': '${item.remindBeforeDays}'})}',
                  style: context.theme.textTheme.bodySmall?.copyWith(
                    fontSize: 10.5,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: L10n.t('common.delete'),
            onPressed: onDelete,
            icon: const Icon(
              Icons.delete_outline_rounded,
              color: Palette.rose,
              size: 20,
            ),
          ),
        ],
      ),
    );
  }
}

class _RenewalPill extends StatelessWidget {
  const _RenewalPill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _RenewalSheet extends StatefulWidget {
  const _RenewalSheet({this.initial});

  final RenewalItem? initial;

  @override
  State<_RenewalSheet> createState() => _RenewalSheetState();
}

class _RenewalSheetState extends State<_RenewalSheet> {
  late final _name = TextEditingController(text: widget.initial?.name ?? '');
  late final _target = TextEditingController(
    text: widget.initial?.target ?? '',
  );
  late final _note = TextEditingController(text: widget.initial?.note ?? '');
  late RenewalKind _kind = widget.initial?.kind ?? RenewalKind.vps;
  late DateTime _dueDate =
      widget.initial?.dueDate ??
      RenewalItem.dateOnly(DateTime.now().add(const Duration(days: 30)));
  late int _remindBefore =
      _remindOptions.contains(widget.initial?.remindBeforeDays)
      ? widget.initial!.remindBeforeDays
      : 7;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _target.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _dueDate,
      firstDate: DateTime(now.year - 5),
      lastDate: DateTime(now.year + 20),
      helpText: L10n.t('renewals.pickDate'),
    );
    if (picked != null && mounted) {
      setState(() => _dueDate = RenewalItem.dateOnly(picked));
    }
  }

  void _submit() {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = L10n.t('renewals.name'));
      return;
    }
    final existing = widget.initial;
    final item = RenewalItem(
      id: existing?.id ?? DateTime.now().microsecondsSinceEpoch.toString(),
      kind: _kind,
      name: name,
      target: _target.text.trim(),
      dueDate: RenewalItem.dateOnly(_dueDate),
      remindBeforeDays: _remindBefore,
      note: _note.text.trim(),
      createdAt: existing?.createdAt ?? DateTime.now(),
    );
    Navigator.of(context).pop(item);
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 4, 20, 20 + bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              L10n.t(widget.initial == null ? 'renewals.add' : 'renewals.edit'),
              style: context.theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 14),
            Text(
              L10n.t('renewals.kind'),
              style: context.theme.textTheme.labelMedium,
            ),
            const SizedBox(height: 6),
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<RenewalKind>(
                showSelectedIcon: false,
                style: const ButtonStyle(visualDensity: VisualDensity.compact),
                segments: [
                  ButtonSegment(
                    value: RenewalKind.vps,
                    label: Text(L10n.t('renewals.kind.vps')),
                    icon: const Icon(Icons.dns_rounded, size: 16),
                  ),
                  ButtonSegment(
                    value: RenewalKind.domain,
                    label: Text(L10n.t('renewals.kind.domain')),
                    icon: const Icon(Icons.language_rounded, size: 16),
                  ),
                  ButtonSegment(
                    value: RenewalKind.ssl,
                    label: Text(L10n.t('renewals.kind.ssl')),
                    icon: const Icon(Icons.verified_user_rounded, size: 16),
                  ),
                ],
                selected: {_kind},
                onSelectionChanged: (values) =>
                    setState(() => _kind = values.first),
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _name,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: L10n.t('renewals.name'),
                hintText: L10n.t('renewals.nameHint'),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _target,
              decoration: InputDecoration(
                labelText: L10n.t('renewals.target'),
                hintText: L10n.t('renewals.targetHint'),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              L10n.t('renewals.date'),
              style: context.theme.textTheme.labelMedium,
            ),
            const SizedBox(height: 6),
            SoftCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              onTap: _pickDate,
              child: Row(
                children: [
                  const Icon(
                    Icons.calendar_month_rounded,
                    color: Palette.tangerineDeep,
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _dateLabel(_dueDate),
                      style: context.theme.textTheme.titleMedium,
                    ),
                  ),
                  Text(
                    L10n.t('renewals.pickDate'),
                    style: context.theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Text(
              L10n.t('renewals.remind'),
              style: context.theme.textTheme.labelMedium,
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final days in _remindOptions)
                  FilterPill(
                    label: L10n.t('renewals.days', {'days': '$days'}),
                    active: _remindBefore == days,
                    onTap: () => setState(() => _remindBefore = days),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _note,
              maxLines: 2,
              decoration: InputDecoration(labelText: L10n.t('renewals.note')),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: const TextStyle(color: Palette.rose, fontSize: 12),
              ),
            ],
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(L10n.t('common.cancel')),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    onPressed: _submit,
                    child: Text(L10n.t('renewals.save')),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
