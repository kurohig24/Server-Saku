import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/confirm.dart';
import '../core/glass.dart';
import '../core/l10n.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import '../state/app_state.dart';

/// Daftar semua tema bawaan; ketuk untuk membuka pratinjau lalu terapkan.
class ThemePickerScreen extends StatelessWidget {
  const ThemePickerScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    return GlassScaffold(
      appBar: AppBar(title: Text(L10n.t('theme.pickTitle'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 40),
        children: [
          Text(
            L10n.t('theme.pickHint'),
            style: context.theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          for (final preset in AppThemes.all) ...[
            _ThemeOptionCard(
              preset: preset,
              selected: state.themeId == preset.id,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => ThemePreviewScreen(themeId: preset.id),
                ),
              ),
            ),
            const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }
}

class _ThemeOptionCard extends StatelessWidget {
  const _ThemeOptionCard({
    required this.preset,
    required this.selected,
    required this.onTap,
  });

  final AppThemePreset preset;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = GlassColors.of(context);
    return SoftCard(
      padding: const EdgeInsets.all(12),
      borderColor: selected ? c.accent : null,
      borderWidth: selected ? 1.8 : 1,
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              gradient: preset.brandGradient,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Glass.ink, width: 1.2),
            ),
            child: Icon(
              switch (preset.style) {
                GlassStyle.ios => Icons.phone_iphone_rounded,
                GlassStyle.oneui => Icons.smartphone_rounded,
                GlassStyle.hyperos => Icons.auto_awesome_rounded,
                GlassStyle.glass => Icons.local_cafe_rounded,
              },
              color: Colors.white,
              size: 24,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  L10n.t('theme.${preset.id}'),
                  style: context.theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  L10n.t('theme.style.${preset.style.name}'),
                  style: context.theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
          if (selected)
            Icon(Icons.check_circle_rounded, color: c.accent, size: 22)
          else
            Icon(
              Icons.chevron_right_rounded,
              color: context.textSoft,
              size: 22,
            ),
        ],
      ),
    );
  }
}

class ThemePreviewScreen extends StatelessWidget {
  const ThemePreviewScreen({super.key, required this.themeId});

  final String themeId;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final preset = AppThemes.byId(themeId);
    final accent = state.customAccent != null
        ? Color(state.customAccent!)
        : state.dynamicColor && state.accentColor != null
        ? Color(state.accentColor!)
        : null;
    final preview = buildTheme(
      state.dark ? Brightness.dark : Brightness.light,
      preset: preset,
      fontId: state.fontPair,
      seedColor: accent,
    );
    final current = state.themeId == preset.id;

    return Theme(
      data: preview,
      child: Builder(
        builder: (ctx) {
          return GlassScaffold(
            appBar: AppBar(
              title: Text(L10n.t('theme.preview')),
              actions: [
                if (current)
                  Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: Center(
                      child: Text(
                        L10n.t('theme.current'),
                        style: ctx.theme.textTheme.bodySmall?.copyWith(
                          color: Palette.pine,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            body: ListView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
              children: [
                Text(
                  L10n.t('theme.${preset.id}'),
                  style: ctx.theme.textTheme.headlineMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  L10n.t('theme.style.${preset.style.name}'),
                  style: ctx.theme.textTheme.bodySmall?.copyWith(
                    color: ctx.accent,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  L10n.t('theme.previewHint'),
                  style: ctx.theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    gradient: preset.brandGradient,
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Server Saku',
                        style: ctx.theme.textTheme.displaySmall?.copyWith(
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'web · database · cron',
                        style: ctx.theme.textTheme.bodyMedium?.copyWith(
                          color: Colors.white.withValues(alpha: 0.9),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          FilledButton.tonal(
                            onPressed: () {},
                            child: const Text('Tombol'),
                          ),
                          const SizedBox(width: 10),
                          OutlinedButton(
                            onPressed: () {},
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.white,
                              side: BorderSide(
                                color: Colors.white.withValues(alpha: 0.6),
                              ),
                            ),
                            child: const Text('Sekunder'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: _StatCard(
                        label: 'CPU',
                        value: '24%',
                        color: preview.colorScheme.primary,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _StatCard(
                        label: 'RAM',
                        value: '61%',
                        color: Palette.pine,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _StatCard(
                        label: 'Disk',
                        value: '38%',
                        color: Palette.lavender,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                SoftPreviewCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Judul kartu',
                        style: ctx.theme.textTheme.titleLarge,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Contoh teks isi dengan pasangan font dan warna aksen '
                        'yang sedang dipratinjau.',
                        style: ctx.theme.textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: const [
                          Chip(label: Text('nginx')),
                          Chip(label: Text('mysql')),
                          Chip(label: Text('cron')),
                        ],
                      ),
                      const SizedBox(height: 12),
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        value: true,
                        onChanged: (_) {},
                        title: const Text('Mode maintenance'),
                        subtitle: Text('Contoh kontrol'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                FilledButton.icon(
                  onPressed: current
                      ? null
                      : () async {
                          await state.setTheme(preset.id);
                          if (!ctx.mounted) return;
                          snack(
                            ctx,
                            L10n.t('theme.applied', {
                              'name': L10n.t('theme.${preset.id}'),
                            }),
                          );
                          Navigator.of(ctx).pop();
                        },
                  icon: const Icon(Icons.check_rounded),
                  label: Text(
                    current ? L10n.t('theme.current') : L10n.t('theme.apply'),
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

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 4),
          Text(
            value,
            style: Theme.of(
              context,
            ).textTheme.titleLarge?.copyWith(color: color),
          ),
        ],
      ),
    );
  }
}

class SoftPreviewCard extends StatelessWidget {
  const SoftPreviewCard({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: context.border),
      ),
      child: child,
    );
  }
}
