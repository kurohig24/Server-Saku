import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../core/confirm.dart';
import '../core/glass.dart';
import '../core/format.dart';
import '../core/l10n.dart';
import '../core/widgets.dart';
import '../data/models.dart';
import '../services/app_version.dart';
import '../services/audit_service.dart';
import '../services/key_service.dart';
import '../state/app_state.dart';
import 'architecture_map_screen.dart';

class ConnectScreen extends StatefulWidget {
  const ConnectScreen({super.key});

  @override
  State<ConnectScreen> createState() => _ConnectScreenState();
}

class _ConnectScreenState extends State<ConnectScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _host;
  late final TextEditingController _port;
  late final TextEditingController _user;
  late final TextEditingController _password;
  late final TextEditingController _group;
  bool _obscure = true;
  final List<ServerProfile> _saved = [];
  final _keys = KeyService();
  bool _useKey = false;
  bool _hasKey = false;
  String _version = '';

  @override
  void initState() {
    super.initState();
    final saved = context.read<AppState>().profile;
    _name = TextEditingController(text: saved?.name ?? 'VPS Saya');
    _host = TextEditingController(text: saved?.host ?? '');
    _port = TextEditingController(text: '${saved?.port ?? 22}');
    _user = TextEditingController(text: saved?.username ?? 'root');
    _password = TextEditingController(text: saved?.password ?? '');
    _group = TextEditingController(text: saved?.group ?? 'Umum');
    _useKey = saved?.useKey ?? false;
    _loadSaved();
    _loadKeyState();
    _loadVersion();
  }

  Future<void> _loadVersion() async {
    await AppVersion.load();
    if (mounted) setState(() => _version = AppVersion.version);
  }

  Future<void> _loadKeyState() async {
    final has = await _keys.hasKey();
    if (mounted) setState(() => _hasKey = has);
  }

  Future<void> _generateKey() async {
    try {
      final publicLine = await _keys.generate();
      if (!mounted) return;
      setState(() => _hasKey = true);
      snack(
        context,
        'SSH key dibuat. Pasang ke VPS lewat menu Setelan.',
        action: SnackBarAction(
          label: 'Salin',
          onPressed: () => Clipboard.setData(ClipboardData(text: publicLine)),
        ),
      );
    } catch (e) {
      if (mounted) snack(context, 'Gagal: ${errText(e)}');
    }
  }

  Future<void> _loadSaved() async {
    final profiles = await context.read<AppState>().store.loadProfiles();
    if (!mounted) return;
    setState(() {
      _saved
        ..clear()
        ..addAll(profiles);
    });
  }

  void _useProfile(ServerProfile profile) {
    setState(() {
      _name.text = profile.name;
      _host.text = profile.host;
      _port.text = '${profile.port}';
      _user.text = profile.username;
      _password.text = profile.password;
      _group.text = profile.group;
      _useKey = profile.useKey;
    });
  }

  void _newServer() {
    setState(() {
      _name.text = 'VPS Saya';
      _host.clear();
      _port.text = '22';
      _user.text = 'root';
      _password.clear();
      _group.text = 'Umum';
      _useKey = false;
    });
  }

  Future<void> _removeProfile(ServerProfile profile) async {
    await context.read<AppState>().store.removeProfile(
      profile.host,
      profile.port,
    );
    await _loadSaved();
  }

  @override
  void dispose() {
    _name.dispose();
    _host.dispose();
    _port.dispose();
    _user.dispose();
    _password.dispose();
    _group.dispose();
    super.dispose();
  }

  Future<bool> _verifyHost(String type, String fingerprint) async {
    if (!mounted) return false;
    final approved = await confirmRisk(
      context,
      title: L10n.t('login.newDevice'),
      barrierDismissible: false,
      cancelLabel: L10n.t('common.cancel'),
      confirmLabel: L10n.t('login.trust'),
      destructive: false,
      bodyWidget: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            L10n.t('login.newDeviceBody'),
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 16),
          GlassPanel(
            radius: 14,
            shadow: false,
            padding: const EdgeInsets.all(14),
            child: SelectableText(
              '$type\n$fingerprint',
              style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
            ),
          ),
        ],
      ),
    );
    return approved;
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    final state = context.read<AppState>();
    final profile = ServerProfile(
      name: _name.text.trim().isEmpty ? 'VPS Saya' : _name.text.trim(),
      host: _host.text.trim(),
      port: int.tryParse(_port.text.trim()) ?? 22,
      username: _user.text.trim().isEmpty ? 'root' : _user.text.trim(),
      password: _password.text,
      useKey: _useKey,
      group: _group.text.trim().isEmpty ? 'Umum' : _group.text.trim(),
    );

    // SSH Key auth: pastikan key ada di perangkat dulu.
    if (_useKey && !_hasKey) {
      if (!mounted) return;
      snack(context, 'Buat/isi SSH key dulu lalu pasang public key ke VPS.');
      return;
    }

    try {
      await state.connect(profile, verifyHost: _verifyHost);
      await state.store.upsertProfile(profile);
      await AuditService.instance.log(
        'auth.login',
        profile.useKey ? 'SSH key login' : 'Password login',
        server: '${profile.username}@${profile.host}:${profile.port}',
        risk: 'safe',
      );
      await _loadSaved();
      if (!mounted) return;
      Navigator.of(context).pushReplacementNamed('/home');
    } catch (_) {
      if (!mounted) return;
      snack(context, state.lastError ?? 'Gagal terhubung.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final connecting = context.select<AppState, bool>((s) => s.connecting);
    return LoginView(
      formKey: _formKey,
      name: _name,
      group: _group,
      host: _host,
      port: _port,
      user: _user,
      password: _password,
      saved: _saved,
      obscure: _obscure,
      useKey: _useKey,
      hasKey: _hasKey,
      connecting: connecting,
      version: _version,
      selectedHost: _host.text.trim(),
      isId: L10n.current == AppLanguage.id,
      onToggleObscure: () => setState(() => _obscure = !_obscure),
      onToggleKey: (v) => setState(() => _useKey = v),
      onGenerateKey: _generateKey,
      onConnect: _submit,
      onNewServer: _newServer,
      onUseProfile: _useProfile,
      onDeleteProfile: _removeProfile,
      onManage: () => Navigator.of(context).pushNamed('/servers'),
      onLanguage: (lang) => context.read<AppState>().setLanguage(lang),
      onDemoMap: () => Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => const ArchitectureMapScreen(demo: true),
        ),
      ),
    );
  }
}

/// Tampilan login yang bisa dirender tanpa state aplikasi (pratinjau/golden).
class LoginView extends StatelessWidget {
  const LoginView({
    super.key,
    required this.formKey,
    required this.name,
    required this.group,
    required this.host,
    required this.port,
    required this.user,
    required this.password,
    required this.saved,
    required this.obscure,
    required this.useKey,
    required this.hasKey,
    required this.connecting,
    required this.version,
    required this.selectedHost,
    required this.isId,
    required this.onToggleObscure,
    required this.onToggleKey,
    required this.onGenerateKey,
    required this.onConnect,
    required this.onNewServer,
    required this.onUseProfile,
    required this.onDeleteProfile,
    required this.onManage,
    required this.onLanguage,
    this.onDemoMap,
  });

  final GlobalKey<FormState> formKey;
  final TextEditingController name;
  final TextEditingController group;
  final TextEditingController host;
  final TextEditingController port;
  final TextEditingController user;
  final TextEditingController password;
  final List<ServerProfile> saved;
  final bool obscure;
  final bool useKey;
  final bool hasKey;
  final bool connecting;
  final String version;
  final String selectedHost;
  final bool isId;
  final VoidCallback onToggleObscure;
  final ValueChanged<bool> onToggleKey;
  final VoidCallback onGenerateKey;
  final VoidCallback onConnect;
  final VoidCallback onNewServer;
  final ValueChanged<ServerProfile> onUseProfile;
  final ValueChanged<ServerProfile> onDeleteProfile;
  final VoidCallback onManage;
  final ValueChanged<String> onLanguage;

  /// Buka contoh peta tanpa server. Opsional supaya pratinjau/golden tetap
  /// bisa merender LoginView tanpa navigasi.
  final VoidCallback? onDemoMap;

  @override
  Widget build(BuildContext context) {
    final c = GlassColors.of(context);

    return GlassScaffold(
      blooms: GlassBloom.auth,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: constraints.maxHeight,
                    ),
                    child: Form(
                      key: formKey,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _Header(
                                colors: c,
                                isId: isId,
                                onLanguage: onLanguage,
                              ),
                              const SizedBox(height: 20),
                              _HeroTitle(colors: c),
                              const SizedBox(height: 9),
                              ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 300,
                                ),
                                child: Text(
                                  L10n.t('login.subtitle'),
                                  style: GlassText.body(
                                    11.5,
                                    color: c.fg2,
                                    height: 1.55,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 16),
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      L10n.t(
                                        'login.savedServers',
                                      ).toUpperCase(),
                                      style: GlassText.eyebrow(
                                        c.fg2,
                                        size: 9.5,
                                        spacing: 1.4,
                                      ),
                                    ),
                                  ),
                                  GestureDetector(
                                    onTap: () => onManage(),
                                    behavior: HitTestBehavior.opaque,
                                    child: Text(
                                      L10n.t('login.manage'),
                                      style: GlassText.body(
                                        9.5,
                                        weight: FontWeight.w700,
                                        color: c.fg,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 7),
                              SizedBox(
                                height: 42,
                                child: ListView(
                                  scrollDirection: Axis.horizontal,
                                  children: [
                                    for (final profile in saved) ...[
                                      _SavedChip(
                                        profile: profile,
                                        colors: c,
                                        selected: selectedHost == profile.host,
                                        onTap: () => onUseProfile(profile),
                                        onDelete: () =>
                                            onDeleteProfile(profile),
                                      ),
                                      const SizedBox(width: 8),
                                    ],
                                    _NewChip(colors: c, onTap: onNewServer),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 12),
                              if (saved.isEmpty && onDemoMap != null) ...[
                                Align(
                                  alignment: Alignment.centerLeft,
                                  child: TextButton.icon(
                                    style: TextButton.styleFrom(
                                      padding: EdgeInsets.zero,
                                      visualDensity: VisualDensity.compact,
                                    ),
                                    onPressed: onDemoMap,
                                    icon: const Icon(
                                      Icons.map_rounded,
                                      size: 16,
                                    ),
                                    label: Text(
                                      L10n.t('onboarding.demoMap'),
                                      style: GlassText.body(
                                        11,
                                        weight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 4),
                              ],
                              GlassPanel(
                                blur: 22,
                                radius: 20,
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  children: [
                                    _LoginField(
                                      controller: name,
                                      label: L10n.t('login.name'),
                                      colors: c,
                                    ),
                                    const SizedBox(height: 8),
                                    _LoginField(
                                      controller: group,
                                      label: L10n.t('login.group'),
                                      hint: L10n.t('login.optional'),
                                      colors: c,
                                    ),
                                    const SizedBox(height: 8),
                                    _LoginField(
                                      controller: host,
                                      label: L10n.t('login.hostShort'),
                                      colors: c,
                                      keyboard: TextInputType.url,
                                      validator: (v) =>
                                          (v == null || v.trim().isEmpty)
                                          ? L10n.t('login.hostRequired')
                                          : null,
                                    ),
                                    const SizedBox(height: 8),
                                    const SizedBox(height: 8),
                                    Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Expanded(
                                          child: _LoginField(
                                            controller: port,
                                            label: L10n.t('login.port'),
                                            colors: c,
                                            keyboard: TextInputType.number,
                                            validator: (v) {
                                              final n = int.tryParse(v ?? '');
                                              if (n == null ||
                                                  n < 1 ||
                                                  n > 65535) {
                                                return '1–65535';
                                              }
                                              return null;
                                            },
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          flex: 2,
                                          child: _LoginField(
                                            controller: user,
                                            label: L10n.t('login.userShort'),
                                            colors: c,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    _LoginField(
                                      controller: password,
                                      label: L10n.t('login.password'),
                                      colors: c,
                                      obscure: obscure,
                                      validator: (v) =>
                                          (!useKey && (v == null || v.isEmpty))
                                          ? L10n.t('login.passwordRequired')
                                          : null,
                                      suffix: GestureDetector(
                                        onTap: onToggleObscure,
                                        behavior: HitTestBehavior.opaque,
                                        child: SizedBox(
                                          width: 24,
                                          height: 16,
                                          child: Icon(
                                            obscure
                                                ? Icons.visibility_rounded
                                                : Icons.visibility_off_rounded,
                                            size: 14,
                                            color: c.fg3,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            L10n.t('login.useKey'),
                                            style: GlassText.body(
                                              10.5,
                                              weight: FontWeight.w600,
                                              color: c.fg2,
                                            ),
                                          ),
                                        ),
                                        SizedBox(
                                          width: 38,
                                          height: 22,
                                          child: FittedBox(
                                            fit: BoxFit.fill,
                                            child: Switch(
                                              value: useKey,
                                              onChanged: onToggleKey,
                                              activeThumbColor: Glass.ink,
                                              activeTrackColor: Glass.lime,
                                              inactiveThumbColor: c.isDark
                                                  ? c.fg3
                                                  : Colors.white,
                                              inactiveTrackColor: c.isDark
                                                  ? Colors.white.withValues(
                                                      alpha: 0.10,
                                                    )
                                                  : Glass.ink.withValues(
                                                      alpha: 0.16,
                                                    ),
                                              trackOutlineColor:
                                                  WidgetStatePropertyAll(
                                                    c.isDark
                                                        ? Colors.white
                                                              .withValues(
                                                                alpha: 0.10,
                                                              )
                                                        : Glass.ink.withValues(
                                                            alpha: 0.20,
                                                          ),
                                                  ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    if (useKey)
                                      Align(
                                        alignment: Alignment.centerLeft,
                                        child: TextButton.icon(
                                          onPressed: onGenerateKey,
                                          style: TextButton.styleFrom(
                                            padding: EdgeInsets.zero,
                                            minimumSize: const Size(0, 28),
                                            tapTargetSize: MaterialTapTargetSize
                                                .shrinkWrap,
                                          ),
                                          icon: const Icon(
                                            Icons.vpn_key_rounded,
                                            size: 14,
                                          ),
                                          label: Text(
                                            hasKey
                                                ? L10n.t('login.newKey')
                                                : L10n.t('login.createKey'),
                                            style: GlassText.body(
                                              10.5,
                                              weight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                      ),
                                    const SizedBox(height: 12),
                                    _ConnectButton(
                                      colors: c,
                                      connecting: connecting,
                                      onTap: connecting ? null : onConnect,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const SizedBox(height: 8),
                              _PrivacyCard(colors: c),
                              const SizedBox(height: 10),
                              Text(
                                version.isEmpty
                                    ? 'SERVERSaku · LOCAL-FIRST SSH'
                                    : 'SERVERSaku v$version · LOCAL-FIRST SSH',
                                textAlign: TextAlign.center,
                                style: GlassText.body(
                                  8.5,
                                  weight: FontWeight.w700,
                                  color: c.fg3,
                                  letterSpacing: 1.3,
                                ),
                              ),
                              const SizedBox(height: 12),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.colors,
    required this.isId,
    required this.onLanguage,
  });

  final GlassColors colors;
  final bool isId;
  final ValueChanged<String> onLanguage;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        GlassPanel(
          blur: 14,
          radius: 12,
          shadow: false,
          padding: const EdgeInsets.all(3),
          child: SizedBox(
            width: 30,
            height: 30,
            child: Image.asset(
              'assets/icon/cat_foreground.png',
              fit: BoxFit.contain,
            ),
          ),
        ),
        const SizedBox(width: 9),
        Text(
          'ServerSaku',
          style: GlassText.display(15.5, color: colors.fg, letterSpacing: -0.4),
        ),
        const Spacer(),
        GlassPanel(
          blur: 14,
          radius: 10,
          shadow: false,
          padding: const EdgeInsets.all(2),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _LangSegment(
                label: 'ID',
                active: isId,
                colors: colors,
                onTap: () => onLanguage('id'),
              ),
              _LangSegment(
                label: 'EN',
                active: !isId,
                colors: colors,
                onTap: () => onLanguage('en'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _LangSegment extends StatelessWidget {
  const _LangSegment({
    required this.label,
    required this.active,
    required this.colors,
    required this.onTap,
  });

  final String label;
  final bool active;
  final GlassColors colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        height: 20,
        width: 30,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: !active
              ? Colors.transparent
              : (colors.isDark ? Glass.lime : Glass.ink),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          label,
          style: GlassText.body(
            9,
            weight: FontWeight.w700,
            color: active
                ? (colors.isDark ? Glass.ink : Colors.white)
                : colors.fg2,
            letterSpacing: 0.4,
          ),
        ),
      ),
    );
  }
}

class _HeroTitle extends StatelessWidget {
  const _HeroTitle({required this.colors});

  final GlassColors colors;

  @override
  Widget build(BuildContext context) {
    final style = GlassText.display(
      31,
      color: colors.fg,
      height: 1.06,
      letterSpacing: -1.2,
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(L10n.t('login.titlePre'), style: style),
        Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: -2,
              right: -2,
              bottom: 3,
              height: 11,
              child: Transform.rotate(
                angle: -1 * math.pi / 180,
                child: const ColoredBox(color: Glass.lime),
              ),
            ),
            Text(L10n.t('login.titleHl'), style: style),
          ],
        ),
        Text(L10n.t('login.titlePost'), style: style),
      ],
    );
  }
}

class _SavedChip extends StatelessWidget {
  const _SavedChip({
    required this.profile,
    required this.colors,
    required this.selected,
    required this.onTap,
    required this.onDelete,
  });

  final ServerProfile profile;
  final GlassColors colors;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      onLongPress: onDelete,
      behavior: HitTestBehavior.opaque,
      child: GlassPanel(
        blur: 14,
        radius: 13,
        shadow: false,
        borderWidth: selected ? 1.2 : 1,
        borderColor: selected ? colors.fg.withValues(alpha: 0.20) : null,
        padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Glass.mint,
                border: Border.all(color: Glass.ink, width: 1.5),
              ),
            ),
            const SizedBox(width: 8),
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  profile.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GlassText.body(
                    10.5,
                    weight: FontWeight.w700,
                    color: colors.fg,
                    height: 1.2,
                    letterSpacing: -0.1,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  profile.host,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GlassText.body(
                    8.5,
                    weight: FontWeight.w500,
                    color: colors.fg3,
                    height: 1.2,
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

class _NewChip extends StatelessWidget {
  const _NewChip({required this.colors, required this.onTap});

  final GlassColors colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: CustomPaint(
        painter: _DashedBoxPainter(
          color: colors.isDark
              ? Colors.white.withValues(alpha: 0.22)
              : Glass.ink.withValues(alpha: 0.30),
        ),
        child: SizedBox(
          height: 44,
          width: 108,
          child: Center(
            child: Text(
              L10n.t('login.newServer'),
              style: GlassText.body(
                10,
                weight: FontWeight.w700,
                color: colors.fg2,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DashedBoxPainter extends CustomPainter {
  const _DashedBoxPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = color;
    final rrect = RRect.fromRectAndRadius(
      (Offset.zero & size).deflate(0.6),
      const Radius.circular(13),
    );
    final path = Path()..addRRect(rrect);
    const dash = 5.0;
    const gap = 4.0;
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        canvas.drawPath(
          metric.extractPath(
            distance,
            math.min(distance + dash, metric.length),
          ),
          paint,
        );
        distance += dash + gap;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedBoxPainter old) => old.color != color;
}

class _LoginField extends StatelessWidget {
  const _LoginField({
    required this.controller,
    required this.label,
    required this.colors,
    this.hint,
    this.keyboard,
    this.validator,
    this.obscure = false,
    this.suffix,
  });

  final TextEditingController controller;
  final String label;
  final GlassColors colors;
  final String? hint;
  final TextInputType? keyboard;
  final String? Function(String?)? validator;
  final bool obscure;
  final Widget? suffix;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(11, 7, 11, 8),
      decoration: BoxDecoration(
        color: colors.isDark
            ? Colors.white.withValues(alpha: 0.05)
            : Colors.white.withValues(alpha: 0.50),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: colors.isDark
              ? Colors.white.withValues(alpha: 0.12)
              : Glass.ink.withValues(alpha: 0.13),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GlassText.body(
                    8,
                    weight: FontWeight.w700,
                    color: colors.fg3,
                    letterSpacing: 1,
                  ),
                ),
              ),
              if (hint != null)
                Text(
                  hint!.toUpperCase(),
                  style: GlassText.body(
                    9,
                    weight: FontWeight.w700,
                    color: colors.fg3,
                    letterSpacing: 0.6,
                  ),
                ),
            ],
          ),
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  controller: controller,
                  keyboardType: keyboard,
                  obscureText: obscure,
                  validator: validator,
                  cursorColor: colors.fg,
                  style: GlassText.body(
                    12.5,
                    weight: FontWeight.w600,
                    color: colors.fg,
                    letterSpacing: -0.1,
                    height: 1.25,
                  ),
                  decoration: const InputDecoration(
                    isCollapsed: true,
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.zero,
                    errorStyle: TextStyle(fontSize: 8, color: Glass.pink),
                    errorMaxLines: 2,
                    errorBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    disabledBorder: InputBorder.none,
                  ),
                ),
              ),
              if (suffix != null) suffix!,
            ],
          ),
        ],
      ),
    );
  }
}

class _ConnectButton extends StatelessWidget {
  const _ConnectButton({
    required this.colors,
    required this.connecting,
    required this.onTap,
  });

  final GlassColors colors;
  final bool connecting;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        height: 42,
        decoration: BoxDecoration(
          color: connecting ? Glass.lime.withValues(alpha: 0.6) : Glass.lime,
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: Glass.ink, width: 1.5),
          boxShadow: const [BoxShadow(color: Glass.ink, offset: Offset(3, 3))],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (connecting)
              const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Glass.ink,
                ),
              )
            else
              Text(
                connecting
                    ? L10n.t('login.connecting')
                    : L10n.t('login.connect'),
                style: GlassText.display(
                  14,
                  color: Glass.ink,
                  letterSpacing: -0.2,
                ),
              ),
            if (!connecting) ...[
              const SizedBox(width: 8),
              const Icon(
                Icons.arrow_forward_rounded,
                size: 17,
                color: Glass.ink,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _PrivacyCard extends StatelessWidget {
  const _PrivacyCard({required this.colors});

  final GlassColors colors;

  @override
  Widget build(BuildContext context) {
    return GlassPanel(
      blur: 20,
      radius: 18,
      padding: const EdgeInsets.fromLTRB(13, 12, 13, 11),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            L10n.t('login.privacyHeading').toUpperCase(),
            style: GlassText.body(
              8.5,
              weight: FontWeight.w800,
              color: colors.fg2,
              letterSpacing: 1.5,
            ),
          ),
          const SizedBox(height: 8),
          _PrivacyRow(
            colors: colors,
            icon: Icons.key_rounded,
            tint: Glass.lime,
            title: L10n.t('login.privacy1Title'),
            body: L10n.t('login.privacy1Body'),
          ),
          const SizedBox(height: 8),
          _PrivacyRow(
            colors: colors,
            icon: Icons.no_accounts_rounded,
            tint: Glass.mint,
            title: L10n.t('login.privacy2Title'),
            body: L10n.t('login.privacy2Body'),
          ),
          const SizedBox(height: 8),
          _PrivacyRow(
            colors: colors,
            icon: Icons.bolt_rounded,
            tint: Glass.yellow,
            title: L10n.t('login.privacy3Title'),
            body: L10n.t('login.privacy3Body'),
          ),
        ],
      ),
    );
  }
}

class _PrivacyRow extends StatelessWidget {
  const _PrivacyRow({
    required this.colors,
    required this.icon,
    required this.tint,
    required this.title,
    required this.body,
  });

  final GlassColors colors;
  final IconData icon;
  final Color tint;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 23,
          height: 23,
          decoration: BoxDecoration(
            color: tint,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Glass.ink, width: 1.5),
          ),
          child: Icon(icon, size: 12, color: Glass.ink),
        ),
        const SizedBox(width: 9),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: GlassText.body(
                  10.5,
                  weight: FontWeight.w700,
                  color: colors.fg,
                  height: 1.25,
                  letterSpacing: -0.1,
                ),
              ),
              const SizedBox(height: 1),
              Text(
                body,
                style: GlassText.body(9, color: colors.fg3, height: 1.4),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
