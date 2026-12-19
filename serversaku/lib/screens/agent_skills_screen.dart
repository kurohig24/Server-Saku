import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/confirm.dart';
import '../core/format.dart';
import '../core/l10n.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import '../data/ai_ops_models.dart';
import '../services/agent_skills_service.dart';
import '../state/app_state.dart';

class AgentSkillsScreen extends StatefulWidget {
  const AgentSkillsScreen({super.key});

  @override
  State<AgentSkillsScreen> createState() => _AgentSkillsScreenState();
}

class _AgentSkillsScreenState extends State<AgentSkillsScreen> {
  late final AgentSkillsService _service;
  List<AgentSkillInfo> _skills = const [];
  List<AgentDocFile> _docs = const [];
  bool _loading = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _service = AgentSkillsService(context.read<AppState>().ssh);
    _load();
  }

  Future<void> _load() async {
    String? error;
    var skills = const <AgentSkillInfo>[];
    var docs = const <AgentDocFile>[];
    try {
      skills = await _service.listSkills();
    } catch (e) {
      error = errText(e);
    }
    try {
      docs = await _service.listDocs();
    } catch (e) {
      error ??= errText(e);
    }
    if (!mounted) return;
    setState(() {
      _skills = skills;
      _docs = docs;
      _loading = false;
    });
    if (error != null) {
      snack(context, L10n.t('common.failed', {'error': error}));
    }
  }

  Future<void> _refresh() async {
    if (_busy) return;
    setState(() => _busy = true);
    await _load();
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _addSkill() async {
    if (_busy) return;
    final draft = await showModalBottomSheet<_SkillDraft>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _SkillCreateSheet(),
    );
    if (draft == null || !mounted) return;
    setState(() => _busy = true);
    try {
      final created = await _service.createSkill(
        agent: draft.agent,
        name: draft.name,
        description: draft.description,
        body: draft.body,
      );
      await _load();
      if (!mounted) return;
      snack(
        context,
        L10n.t('aiops.skills.created', {
          'path': AgentSkillsService.prettyPath(created.path),
        }),
      );
    } catch (e) {
      if (!mounted) return;
      snack(context, L10n.t('common.failed', {'error': errText(e)}));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openSkill(AgentSkillInfo skill) async {
    if (_busy) return;
    String content;
    try {
      content = await _service.readSkillContent(skill);
    } catch (e) {
      if (!mounted) return;
      snack(context, L10n.t('common.failed', {'error': errText(e)}));
      return;
    }
    if (!mounted) return;
    final edited = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _TextEditorSheet(
        title: L10n.t('aiops.skills.editTitle'),
        subtitle: '${skill.name} · ${AgentSkillsService.prettyPath(skill.path)}',
        initial: content,
        hint: '',
        saveLabel: L10n.t('common.save'),
      ),
    );
    if (edited == null || !mounted) return;
    setState(() => _busy = true);
    try {
      await _service.saveSkillContent(skill, edited);
      await _load();
      if (!mounted) return;
      snack(context, L10n.t('common.saved'));
    } catch (e) {
      if (!mounted) return;
      snack(context, L10n.t('common.failed', {'error': errText(e)}));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _deleteSkill(AgentSkillInfo skill) async {
    if (_busy) return;
    final ok = await confirmRisk(
      context,
      title: L10n.t('aiops.skills.deleteTitle', {'name': skill.name}),
      body: L10n.t('aiops.skills.deleteBody'),
      confirmLabel: L10n.t('common.delete'),
    );
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    try {
      await _service.deleteSkill(skill);
      await _load();
      if (!mounted) return;
      snack(context, L10n.t('aiops.skills.deleted'));
    } catch (e) {
      if (!mounted) return;
      snack(context, L10n.t('common.failed', {'error': errText(e)}));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openDoc(AgentDocFile doc) async {
    if (_busy) return;
    final edited = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _TextEditorSheet(
        title: doc.label,
        subtitle: AgentSkillsService.prettyPath(doc.path),
        initial: doc.content,
        hint: L10n.t('aiops.skills.docHint'),
        saveLabel: L10n.t('aiops.skills.saveDoc'),
      ),
    );
    if (edited == null || !mounted) return;
    setState(() => _busy = true);
    try {
      await _service.saveDoc(doc, edited);
      await _load();
      if (!mounted) return;
      snack(context, L10n.t('aiops.skills.savedDoc'));
    } catch (e) {
      if (!mounted) return;
      snack(context, L10n.t('common.failed', {'error': errText(e)}));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: GlassScaffold(
        appBar: AppBar(
          title: Text(L10n.t('aiops.skills.title')),
          actions: [
            IconButton(
              tooltip: L10n.t('common.refresh'),
              onPressed: _refresh,
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
          bottom: TabBar(
            tabs: [
              Tab(text: L10n.t('aiops.skills.tabSkills')),
              Tab(text: L10n.t('aiops.skills.tabDocs')),
            ],
          ),
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: _busy ? null : _addSkill,
          icon: const Icon(Icons.add_rounded),
          label: Text(L10n.t('aiops.skills.add')),
        ),
        body: _loading
            ? LoadingState(label: L10n.t('aiops.skills.loading'))
            : TabBarView(
                children: [
                  RefreshIndicator(
                    onRefresh: _refresh,
                    child: _skills.isEmpty
                        ? ListView(
                            padding: const EdgeInsets.fromLTRB(20, 24, 20, 100),
                            children: [
                              PageHeader(
                                title: L10n.t('aiops.skills.tabSkills'),
                                subtitle: L10n.t('aiops.skills.sub'),
                                icon: Icons.auto_stories_rounded,
                                accent: Palette.mint,
                              ),
                              EmptyState(
                                icon: Icons.auto_stories_rounded,
                                title: L10n.t('aiops.skills.empty'),
                                body: L10n.t('aiops.skills.emptyBody'),
                                color: Palette.mint,
                              ),
                            ],
                          )
                        : ListView(
                            padding: const EdgeInsets.fromLTRB(20, 12, 20, 100),
                            children: [
                              for (final skill in _skills) ...[
                                _SkillCard(
                                  skill: skill,
                                  busy: _busy,
                                  onEdit: () => _openSkill(skill),
                                  onDelete: () => _deleteSkill(skill),
                                ),
                                const SizedBox(height: 10),
                              ],
                            ],
                          ),
                  ),
                  RefreshIndicator(
                    onRefresh: _refresh,
                    child: _docs.isEmpty
                        ? ListView(
                            padding: const EdgeInsets.all(20),
                            children: [
                              EmptyState(
                                icon: Icons.description_outlined,
                                title: L10n.t('aiops.skills.docsEmpty'),
                              ),
                            ],
                          )
                        : ListView(
                            padding: const EdgeInsets.fromLTRB(20, 12, 20, 100),
                            children: [
                              for (final doc in _docs) ...[
                                SoftCard(
                                  padding: const EdgeInsets.all(14),
                                  onTap: _busy ? null : () => _openDoc(doc),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          IconBadge(
                                            icon: doc.exists
                                                ? Icons.description_rounded
                                                : Icons.note_add_outlined,
                                            color: doc.exists
                                                ? Palette.pine
                                                : Palette.tangerine,
                                            size: 38,
                                            radius: 12,
                                          ),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  doc.label,
                                                  style: context
                                                      .theme
                                                      .textTheme
                                                      .titleSmall,
                                                ),
                                                const SizedBox(height: 2),
                                                Text(
                                                  AgentSkillsService.prettyPath(
                                                    doc.path,
                                                  ),
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: context
                                                      .theme
                                                      .textTheme
                                                      .bodySmall,
                                                ),
                                              ],
                                            ),
                                          ),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 3,
                                            ),
                                            decoration: BoxDecoration(
                                              color:
                                                  (doc.exists
                                                          ? Palette.pine
                                                          : Palette.tangerine)
                                                      .withValues(alpha: 0.12),
                                              borderRadius:
                                                  BorderRadius.circular(999),
                                            ),
                                            child: Text(
                                              L10n.t(
                                                doc.exists
                                                    ? 'aiops.skills.exists'
                                                    : 'aiops.skills.missing',
                                              ),
                                              style: TextStyle(
                                                fontSize: 9.5,
                                                fontWeight: FontWeight.w800,
                                                color: doc.exists
                                                    ? Palette.pine
                                                    : Palette.tangerine,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      if (doc.content.trim().isNotEmpty) ...[
                                        const SizedBox(height: 10),
                                        Text(
                                          doc.content.trim(),
                                          maxLines: 3,
                                          overflow: TextOverflow.ellipsis,
                                          style: context
                                              .theme
                                              .textTheme
                                              .bodySmall
                                              ?.copyWith(fontFamily: 'monospace'),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 10),
                              ],
                            ],
                          ),
                  ),
                ],
              ),
      ),
    );
  }
}

class _SkillCard extends StatelessWidget {
  final AgentSkillInfo skill;
  final bool busy;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _SkillCard({
    required this.skill,
    required this.busy,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final isHermes = skill.agent == 'hermes';
    final color = isHermes ? Palette.lavender : Palette.tangerineDeep;
    return SoftCard(
      padding: const EdgeInsets.all(14),
      onTap: busy ? null : onEdit,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconBadge(
                icon: Icons.extension_rounded,
                color: color,
                size: 40,
                radius: 13,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      skill.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.theme.textTheme.titleSmall,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isHermes ? 'Hermes' : 'OpenCode',
                      style: context.theme.textTheme.bodySmall?.copyWith(
                        color: color,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: L10n.t('common.delete'),
                onPressed: busy ? null : onDelete,
                icon: const Icon(Icons.delete_outline_rounded, size: 20),
              ),
            ],
          ),
          if (skill.description.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              skill.description,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: context.theme.textTheme.bodySmall,
            ),
          ],
          const SizedBox(height: 6),
          Text(
            AgentSkillsService.prettyPath(skill.path),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.theme.textTheme.bodySmall?.copyWith(fontSize: 11),
          ),
        ],
      ),
    );
  }
}

class _SkillDraft {
  final String agent;
  final String name;
  final String description;
  final String body;

  const _SkillDraft({
    required this.agent,
    required this.name,
    required this.description,
    required this.body,
  });
}

class _SkillCreateSheet extends StatefulWidget {
  const _SkillCreateSheet();

  @override
  State<_SkillCreateSheet> createState() => _SkillCreateSheetState();
}

class _SkillCreateSheetState extends State<_SkillCreateSheet> {
  final _name = TextEditingController();
  final _desc = TextEditingController();
  final _body = TextEditingController();
  String _agent = 'opencode';
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _desc.dispose();
    _body.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = L10n.t('aiops.skills.requiredName'));
      return;
    }
    Navigator.of(context).pop(
      _SkillDraft(
        agent: _agent,
        name: name,
        description: _desc.text.trim(),
        body: _body.text.trim().isEmpty
            ? L10n.t('aiops.skills.defaultBody')
            : _body.text,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                L10n.t('aiops.skills.add'),
                style: context.theme.textTheme.titleLarge,
              ),
              const SizedBox(height: 14),
              Text(
                L10n.t('aiops.skills.agent'),
                style: context.theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 6),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'opencode', label: Text('OpenCode')),
                  ButtonSegment(value: 'hermes', label: Text('Hermes')),
                ],
                selected: {_agent},
                onSelectionChanged: (value) =>
                    setState(() => _agent = value.first),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _name,
                decoration: InputDecoration(
                  labelText: L10n.t('aiops.skills.skillName'),
                  errorText: _error,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _desc,
                decoration: InputDecoration(
                  labelText: L10n.t('aiops.skills.skillDesc'),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _body,
                minLines: 5,
                maxLines: 12,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12.5),
                decoration: InputDecoration(
                  labelText: L10n.t('aiops.skills.skillBody'),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: Text(L10n.t('common.cancel')),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      onPressed: _submit,
                      child: Text(L10n.t('common.save')),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TextEditorSheet extends StatefulWidget {
  final String title;
  final String subtitle;
  final String initial;
  final String hint;
  final String saveLabel;

  const _TextEditorSheet({
    required this.title,
    required this.subtitle,
    required this.initial,
    required this.hint,
    required this.saveLabel,
  });

  @override
  State<_TextEditorSheet> createState() => _TextEditorSheetState();
}

class _TextEditorSheetState extends State<_TextEditorSheet> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initial);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
      child: SafeArea(
        child: SizedBox(
          height: media.size.height * 0.82,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(widget.title, style: context.theme.textTheme.titleLarge),
                const SizedBox(height: 2),
                Text(
                  widget.subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: TextField(
                    controller: _controller,
                    expands: true,
                    maxLines: null,
                    minLines: null,
                    textAlignVertical: TextAlignVertical.top,
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 12.5,
                      height: 1.45,
                    ),
                    decoration: InputDecoration(
                      hintText: widget.hint,
                      alignLabelWithHint: true,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: Text(L10n.t('common.cancel')),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton(
                        onPressed: () =>
                            Navigator.of(context).pop(_controller.text),
                        child: Text(widget.saveLabel),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
