import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:serversaku/core/glass.dart';
import 'package:serversaku/core/l10n.dart';
import 'package:serversaku/data/models.dart';
import 'package:serversaku/screens/connect_screen.dart';

/// Pratinjau login terang + gelap berdampingan.
/// Jalankan: flutter test test/preview/login_preview_test.dart
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // Uji pratinjau butuh bayangan kaca yang sebenarnya (test default-nya mati).
  debugDisableShadows = false;

  setUpAll(_loadFonts);

  testWidgets('render login pair', (tester) async {
    addTearDown(() => debugDisableShadows = true);
    L10n.current = AppLanguage.id;
    tester.view.physicalSize = const Size(1560, 1688);
    tester.view.devicePixelRatio = 2;
    tester.view.padding = const FakeViewPadding(top: 92);
    addTearDown(tester.view.reset);

    final saved = [
      const ServerProfile(
        name: 'kopiinlombok-vps',
        host: '103.150.62.11',
        port: 22,
        username: 'root',
        password: 'x',
        group: 'Produksi',
      ),
      const ServerProfile(
        name: 'staging-ngopi',
        host: '10.0.0.14',
        port: 2222,
        username: 'deploy',
        password: 'x',
        group: 'Staging',
      ),
    ];

    await tester.pumpWidget(
      RepaintBoundary(
        key: const ValueKey('preview'),
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeData(useMaterial3: true, brightness: Brightness.light),
          home: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final dark in [false, true])
                SizedBox(
                  width: 390,
                  child: Theme(
                    data: ThemeData(
                      useMaterial3: true,
                      brightness: dark ? Brightness.dark : Brightness.light,
                      scaffoldBackgroundColor:
                          dark ? Glass.navy : Glass.paper,
                    ),
                    child: _LoginFixture(saved: saved, dark: dark),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    await tester.runAsync(() async {
      await precacheImage(
        const AssetImage('assets/icon/cat_foreground.png'),
        tester.element(find.byType(LoginView).first),
      );
    });
    await tester.pump(const Duration(milliseconds: 60));

    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(const ValueKey('preview')),
    );
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      final dir = Directory('/tmp/opencode/preview')..createSync(recursive: true);
      File('${dir.path}/login_pair.png')
          .writeAsBytesSync(bytes!.buffer.asUint8List());
      debugPrint('preview: wrote login_pair.png (${image.width}x${image.height})');
      image.dispose();
    });
  }, timeout: const Timeout(Duration(minutes: 3)));
}

class _LoginFixture extends StatefulWidget {
  const _LoginFixture({required this.saved, required this.dark});

  final List<ServerProfile> saved;
  final bool dark;

  @override
  State<_LoginFixture> createState() => _LoginFixtureState();
}

class _LoginFixtureState extends State<_LoginFixture> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController(text: 'kopiinlombok-vps');
  final _group = TextEditingController(text: 'Produksi');
  final _host = TextEditingController(text: '103.150.62.11');
  final _port = TextEditingController(text: '22');
  final _user = TextEditingController(text: 'root');
  final _password = TextEditingController(text: 'supersecret123');
  bool _obscure = true;
  bool _useKey = false;
  bool _isId = true;

  @override
  void dispose() {
    _name.dispose();
    _group.dispose();
    _host.dispose();
    _port.dispose();
    _user.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LoginView(
      formKey: _formKey,
      name: _name,
      group: _group,
      host: _host,
      port: _port,
      user: _user,
      password: _password,
      saved: widget.saved,
      obscure: _obscure,
      useKey: _useKey,
      hasKey: false,
      connecting: false,
      version: '1.17.0',
      selectedHost: _host.text.trim(),
      isId: _isId,
      onToggleObscure: () => setState(() => _obscure = !_obscure),
      onToggleKey: (v) => setState(() => _useKey = v),
      onGenerateKey: () {},
      onConnect: () {},
      onNewServer: () {},
      onUseProfile: (p) => setState(() => _host.text = p.host),
      onDeleteProfile: (_) {},
      onManage: () {},
      onLanguage: (lang) => setState(() => _isId = lang == 'id'),
    );
  }
}

Future<void> _loadFonts() async {
  const families = {
    'Bricolage Grotesque': [
      'assets/fonts/BricolageGrotesque-600.ttf',
      'assets/fonts/BricolageGrotesque-700.ttf',
      'assets/fonts/BricolageGrotesque-800.ttf',
    ],
    'DM Sans': [
      'assets/fonts/DMSans-400.ttf',
      'assets/fonts/DMSans-500.ttf',
      'assets/fonts/DMSans-600.ttf',
      'assets/fonts/DMSans-700.ttf',
    ],
  };
  for (final entry in families.entries) {
    final loader = FontLoader(entry.key);
    for (final path in entry.value) {
      loader.addFont(rootBundle.load(path));
    }
    await loader.load();
  }
  const root = '/home/kuro/snap/flutter/common/flutter';
  final extras = {
    'MaterialIcons': [
      '$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    ],
    'Noto Color Emoji': ['/usr/share/fonts/truetype/noto/NotoColorEmoji.ttf'],
  };
  for (final entry in extras.entries) {
    final file = File(entry.value.first);
    if (!file.existsSync()) continue;
    final bytes = await file.readAsBytes();
    await (FontLoader(entry.key)
          ..addFont(Future.value(ByteData.view(bytes.buffer))))
        .load();
  }
}
