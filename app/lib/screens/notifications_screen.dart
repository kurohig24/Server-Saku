import 'package:flutter/material.dart';

import '../core/l10n.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import '../data/models.dart';
import '../services/notification_service.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  List<AlertItem> _items = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final items = await NotificationService.history();
    if (!mounted) return;
    setState(() {
      _items = items;
      _loading = false;
    });
  }

  Future<void> _clear() async {
    await NotificationService.clearHistory();
    await _load();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(L10n.t('notif.cleared'))),
    );
  }

  String _time(DateTime time) {
    final now = DateTime.now();
    final sameDay = now.year == time.year &&
        now.month == time.month &&
        now.day == time.day;
    final clock = '${time.hour.toString().padLeft(2, '0')}:'
        '${time.minute.toString().padLeft(2, '0')}';
    if (sameDay) return clock;
    return '${time.day}/${time.month} $clock';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(L10n.t('notif.title')),
        actions: [
          IconButton(
            tooltip: L10n.t('notif.clear'),
            onPressed: _items.isEmpty ? null : _clear,
            icon: const Icon(Icons.delete_sweep_outlined),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _items.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.notifications_none_rounded,
                          size: 52, color: Palette.inkSoft),
                      const SizedBox(height: 10),
                      Text(L10n.t('notif.empty')),
                    ],
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                  itemCount: _items.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final item = _items[index];
                    final isError = item.title.toLowerCase().contains('tinggi') ||
                        item.title.toLowerCase().contains('penuh') ||
                        item.title.toLowerCase().contains('berhenti') ||
                        item.title.toLowerCase().contains('high') ||
                        item.title.toLowerCase().contains('full') ||
                        item.title.toLowerCase().contains('stopped');
                    return SoftCard(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          CircleAvatar(
                            backgroundColor: (isError
                                    ? Palette.rose
                                    : Palette.pine)
                                .withValues(alpha: 0.14),
                            child: Icon(
                              isError
                                  ? Icons.warning_amber_rounded
                                  : Icons.check_circle_outline_rounded,
                              color: isError ? Palette.rose : Palette.pine,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(item.title,
                                    style:
                                        context.theme.textTheme.titleMedium),
                                const SizedBox(height: 2),
                                Text(item.body,
                                    style:
                                        context.theme.textTheme.bodyMedium),
                                const SizedBox(height: 6),
                                Text(
                                  [
                                    _time(item.time),
                                    if (item.server != null) item.server!,
                                  ].join('  •  '),
                                  style: context.theme.textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
    );
  }
}
