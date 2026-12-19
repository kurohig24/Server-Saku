import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:serversaku/core/l10n.dart';
import 'package:serversaku/core/theme.dart';
import 'package:serversaku/screens/about_screen.dart';

void main() {
  testWidgets('tombol Saweria membuka https://saweria.co/serversaku', (
    tester,
  ) async {
    L10n.current = AppLanguage.id;
    const channel = MethodChannel('plugins.flutter.io/url_launcher');
    String? launchedUrl;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      call,
    ) async {
      if (call.method == 'launch') {
        final args = call.arguments as Map<Object?, Object?>;
        launchedUrl = args['url'] as String?;
        return true;
      }
      return false;
    });
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        null,
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.light),
        home: const AboutScreen(),
      ),
    );
    await tester.pump();
    expect(find.text(L10n.t('about.saweriaTitle')), findsOneWidget);
    await tester.tap(find.text(L10n.t('about.saweriaTitle')));
    await tester.pump();
    expect(launchedUrl, 'https://saweria.co/serversaku');
  });
}
