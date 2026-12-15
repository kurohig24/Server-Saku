import 'package:flutter/material.dart';

import '../core/confirm.dart';
import '../core/l10n.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import '../data/ai_prompt_models.dart';
import '../data/store.dart';
import '../services/ai_toolkit.dart';

/// Menampilkan pustaka prompt pribadi dan mengembalikan prompt yang sudah
/// dirender dengan variabel terisi.
Future<String?> showAiPromptLibrary(
  BuildContext context,
  AppStore store, {
  String serverKey = '',
}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _PromptLibrarySheet(
      store: store,
      serverKey: serverKey,
    ),
  );
}

class _PromptLibrarySheet extends StatefulWidget {
  final AppStore store;
  final String serverKey;

  const _PromptLibrarySheet({
    required this.store,
    required this.serverKey,
  });

  @override
  State<_PromptLibrarySheet> createState() => _PromptLibrarySheetState();
}

class _PromptLibrarySheetState extends State<_PromptLibrarySheet> {
  List<AiPromptTemplate> _templates = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final templates = await widget.store.loadPromptTemplates();
    if (!mounted) return;
    setState(() {
      _templates = templates;
      _loading = false;
    });
  }

  Future<void> _save(List<AiPromptTemplate> templates) async {
    await widget.store.savePromptTemplates(templates);
    if (!mounted) return;
    setState(() => _templates = templates);
  }

  Future<void> _edit([AiPromptTemplate? source]) async {
    final name = TextEditingController(text: source?.name ?? '');
    final body = TextEditingController(text: source?.body ?? '');
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(source == null
            ? L10n.t('ai.promptNew')
            : L10n.t('ai.promptEdit')),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: name,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: L10n.t('ai.promptName'),
                  hintText: 'Cek Nginx sebelum reload',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: body,
                minLines: 4,
                maxLines: 9,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                decoration: InputDecoration(
                  labelText: L10n.t('ai.promptBody'),
                  hintText:
                      'Cek konfigurasi nginx di {{server}}, lalu jelaskan '
                      'temuan dan langkah aman berikutnya. Jangan mengubah '
                      'apa pun tanpa konfirmasi.',
                  helperText: L10n.t('ai.promptVars'),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(L10n.t('common.cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(L10n.t('common.save')),
          ),
        ],
      ),
    );
    if (saved != true || !mounted) return;
    final title = name.text.trim();
    final content = body.text.trim();
    if (title.isEmpty || content.isEmpty) {
      snack(context, L10n.t('ai.promptRequired'));
      return;
    }
    final updated = [..._templates];
    if (source == null) {
      updated.insert(
        0,
        AiPromptTemplate(
          id: 'prompt-${DateTime.now().millisecondsSinceEpoch}',
          name: title,
          body: content,
        ),
      );
    } else {
      final index = updated.indexWhere((item) => item.id == source.id);
      if (index >= 0) {
        updated[index] = source.copyWith(name: title, body: content);
      }
    }
    await _save(updated);
  }

  Future<void> _delete(AiPromptTemplate template) async {
    final confirmed = await confirmRisk(
      context,
      title: L10n.t('ai.promptDelete'),
      body: template.name,
      confirmLabel: L10n.t('common.delete'),
    );
    if (!confirmed) return;
    await _save(_templates.where((item) => item.id != template.id).toList());
  }

  Future<void> _use(AiPromptTemplate template) async {
    final values = <String, String>{'server': widget.serverKey};
    final variables = AiTemplatePrompt.variables(template.body)
        .where((name) => name != 'server')
        .toList();
    if (variables.isNotEmpty) {
      final controllers = {
        for (final name in variables) name: TextEditingController(),
      };
      final filled = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(L10n.t('ai.promptVarTitle')),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final name in variables) ...[
                  TextField(
                    controller: controllers[name],
                    decoration: InputDecoration(labelText: '{{$name}}'),
                  ),
                  const SizedBox(height: 8),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(L10n.t('common.cancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(L10n.t('ai.promptUse')),
            ),
          ],
        ),
      );
      if (filled != true || !mounted) {
        for (final controller in controllers.values) {
          controller.dispose();
        }
        return;
      }
      for (final entry in controllers.entries) {
        values[entry.key] = entry.value.text.trim();
      }
      for (final controller in controllers.values) {
        controller.dispose();
      }
    }
    final rendered = AiTemplatePrompt.render(template.body, values);
    if (!mounted) return;
    Navigator.pop(context, rendered);
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.82,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      L10n.t('ai.promptTitle'),
                      style: context.theme.textTheme.titleLarge,
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () => _edit(),
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: Text(L10n.t('common.add')),
                  ),
                ],
              ),
              Text(
                L10n.t('ai.promptHint'),
                style: context.theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 10),
              if (_loading)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_templates.isEmpty)
                SoftCard(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    children: [
                      const IconBadge(
                        icon: Icons.library_books_rounded,
                        color: Palette.lavender,
                        size: 46,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        L10n.t('ai.promptEmpty'),
                        textAlign: TextAlign.center,
                        style: context.theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                )
              else
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: _templates.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final template = _templates[index];
                      final vars = AiTemplatePrompt.variables(template.body);
                      return SoftCard(
                        padding: const EdgeInsets.all(12),
                        onTap: () => _use(template),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const IconBadge(
                              icon: Icons.bookmark_rounded,
                              color: Palette.tangerine,
                              size: 38,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    template.name,
                                    style:
                                        context.theme.textTheme.titleSmall,
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    template.body,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: context.theme.textTheme.bodySmall,
                                  ),
                                  if (vars.isNotEmpty)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 4),
                                      child: Text(
                                        vars.map((e) => '{{$e}}').join(' '),
                                        style: const TextStyle(
                                          fontFamily: 'monospace',
                                          fontSize: 9.5,
                                          color: Palette.lavender,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            PopupMenuButton<String>(
                              onSelected: (value) {
                                if (value == 'edit') _edit(template);
                                if (value == 'delete') _delete(template);
                              },
                              itemBuilder: (_) => [
                                PopupMenuItem(
                                  value: 'edit',
                                  child: Text(L10n.t('ai.promptEdit')),
                                ),
                                PopupMenuItem(
                                  value: 'delete',
                                  child: Text(L10n.t('common.delete')),
                                ),
                              ],
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
