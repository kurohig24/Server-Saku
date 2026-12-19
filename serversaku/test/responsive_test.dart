import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:serversaku/core/app_dock.dart';
import 'package:serversaku/core/l10n.dart';
import 'package:serversaku/core/responsive.dart';
import 'package:serversaku/core/theme.dart';
import 'package:serversaku/core/widgets.dart';
import 'package:serversaku/data/models.dart';
import 'package:serversaku/screens/services_screen.dart';
import 'package:serversaku/state/app_state.dart';

void main() {
  test('breakpoint 600/840 memisahkan compact, medium, expanded', () {
    expect(SakuBreakpoints.classFor(360), SakuWidthClass.compact);
    expect(SakuBreakpoints.classFor(599.9), SakuWidthClass.compact);
    expect(SakuBreakpoints.classFor(600), SakuWidthClass.medium);
    expect(SakuBreakpoints.classFor(839.9), SakuWidthClass.medium);
    expect(SakuBreakpoints.classFor(840), SakuWidthClass.expanded);
    expect(SakuBreakpoints.classFor(1280), SakuWidthClass.expanded);
  });

  testWidgets('ResponsiveCenter membatasi lebar konten di layar lebar', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      const MaterialApp(
        home: ResponsiveCenter(
          maxWidth: 700,
          child: SizedBox(key: Key('isi'), width: 900, height: 40),
        ),
      ),
    );
    final box = tester.getRect(find.byKey(const Key('isi')));
    expect(box.width, 700);
    expect(box.left, 290);
    expect(box.left + box.width, 990);
  });

  testWidgets('AppSideRail menampilkan 5 tujuan dan memilih tab', (
    tester,
  ) async {
    L10n.current = AppLanguage.id;
    var selected = -1;
    var settings = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.light),
        home: Scaffold(
          body: Row(
            children: [
              AppSideRail(
                index: 1,
                onDestination: (i) => selected = i,
                onSettings: () => settings++,
              ),
              const Expanded(child: SizedBox()),
            ],
          ),
        ),
      ),
    );
    expect(find.byType(AppSideRail), findsOneWidget);
    expect(find.text(L10n.t('nav.dashboard')), findsOneWidget);
    await tester.tap(find.text(L10n.t('nav.web')));
    expect(selected, 2);
    await tester.tap(find.byTooltip(L10n.t('settings.title')));
    expect(settings, 1);
  });

  testWidgets('SoftCard selected punya semantics selected dan onTap', (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.light),
        home: Scaffold(
          body: SoftCard(
            onTap: () => taps++,
            selected: true,
            child: const Text('Kartu'),
          ),
        ),
      ),
    );
    final semantics = tester.getSemantics(find.byType(SoftCard));
    expect(
      semantics.flagsCollection.isSelected.toString(),
      'Tristate.isTrue',
      reason: 'kartu terpilih harus diumumkan ke pembaca layar',
    );
    await tester.tap(find.byType(SoftCard));
    expect(taps, 1);
  });

  testWidgets('ServicesScreen beralih ke master-detail pada layar lebar', (
    tester,
  ) async {
    L10n.current = AppLanguage.id;
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    final state = AppState()
      ..services = List.unmodifiable(defaultServices.take(3).toList());
    await tester.pumpWidget(
      ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(
          theme: buildTheme(Brightness.light),
          home: const ServicesScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text(L10n.t('svc.selectHint')), findsNothing);
    expect(find.byType(ServiceLogView), findsNothing);

    await tester.binding.setSurfaceSize(const Size(1280, 800));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byType(ServiceLogView), findsOneWidget);
    expect(find.text(L10n.t('svc.logs')), findsOneWidget);
  });
}
