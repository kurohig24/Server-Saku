import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:serversaku/core/glass.dart';
import 'package:serversaku/core/l10n.dart';
import 'package:serversaku/screens/splash_screen.dart';

/// Pratinjau splash terang + gelap berdampingan.
/// Jalankan: flutter test test/preview/splash_preview_test.dart
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // Uji pratinjau butuh bayangan kaca yang sebenarnya (test default-nya mati).
  debugDisableShadows = false;

  setUpAll(_loadFonts);

  testWidgets('render splash pair', (tester) async {
    addTearDown(() => debugDisableShadows = true);
    L10n.current = AppLanguage.id;
    tester.view.physicalSize = const Size(1560, 1688);
    tester.view.devicePixelRatio = 2;
    tester.view.padding = const FakeViewPadding(top: 92);
    addTearDown(tester.view.reset);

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
                      brightness:
                          dark ? Brightness.dark : Brightness.light,
                      scaffoldBackgroundColor:
                          dark ? Glass.navy : Glass.paper,
                    ),
                    child: SplashView(
                      progress: const AlwaysStoppedAnimation(0.58),
                      version: '1.18.0',
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    await tester.runAsync(() async {
      await precacheImage(
        const AssetImage('assets/icon/cat.png'),
        tester.element(find.byType(SplashView).first),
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
      File('${dir.path}/splash_pair.png')
          .writeAsBytesSync(bytes!.buffer.asUint8List());
      debugPrint('preview: wrote splash_pair.png (${image.width}x${image.height})');
      image.dispose();
    });
  }, timeout: const Timeout(Duration(minutes: 3)));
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
    'MaterialIcons': ['$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'],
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
