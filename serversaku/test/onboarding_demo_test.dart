import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:serversaku/core/l10n.dart';
import 'package:serversaku/data/store.dart';
import 'package:serversaku/data/topology_models.dart';
import 'package:serversaku/main.dart';
import 'package:serversaku/screens/onboarding_screen.dart';
import 'package:serversaku/services/topology_audit.dart';
import 'package:serversaku/services/topology_demo.dart';
import 'package:serversaku/state/app_state.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    L10n.current = AppLanguage.id;
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  group('rute splash', () {
    test(
      'orientasi muncul hanya saat belum selesai dan belum punya profil',
      () {
        String target({
          bool done = false,
          bool profile = false,
          bool connected = false,
        }) => splashTarget(
          locked: false,
          ready: true,
          onboardingDone: done,
          hasProfile: profile,
          connected: connected,
        );

        expect(target(), '/onboarding');
        expect(target(connected: true), '/onboarding');
        expect(target(profile: true), '/connect');
        expect(target(profile: true, connected: true), '/home');
        expect(target(done: true), '/connect');
        expect(target(done: true, connected: true), '/home');
      },
    );

    test('PIN tetap menang dan data yang belum siap langsung ke connect', () {
      expect(
        splashTarget(
          locked: true,
          ready: true,
          onboardingDone: false,
          hasProfile: false,
          connected: false,
        ),
        '/pin',
      );
      expect(
        splashTarget(
          locked: false,
          ready: false,
          onboardingDone: false,
          hasProfile: false,
          connected: false,
        ),
        '/connect',
      );
    });

    test('rute tertunda dari widget dihormati', () {
      expect(
        splashTarget(
          locked: false,
          ready: true,
          onboardingDone: true,
          hasProfile: true,
          connected: true,
          pendingRoute: '/ai',
        ),
        '/ai',
      );
    });
  });

  group('flag orientasi', () {
    test('default belum selesai lalu tersimpan', () async {
      final store = AppStore();
      expect(await store.loadOnboardingDone(), isFalse);
      await store.saveOnboardingDone(true);
      expect(await store.loadOnboardingDone(), isTrue);
    });

    test('AppState memuat flag yang tersimpan', () async {
      SharedPreferences.setMockInitialValues({'onboarding_v1_done': true});
      final state = AppState();
      await state.bootstrap();
      expect(state.onboardingDone, isTrue);
    });

    test('AppState menandai selesai dan menyimpannya', () async {
      final state = AppState();
      await state.bootstrap();
      expect(state.onboardingDone, isFalse);
      await state.completeOnboarding();
      expect(state.onboardingDone, isTrue);
      expect(await AppStore().loadOnboardingDone(), isTrue);
    });
  });

  group('graf contoh', () {
    test('valid, bisa diserialisasi, dan mode web tanpa port node', () {
      final all = TopologyDemo.graph();
      expect(all.nodes, isNotEmpty);
      expect(all.viewMode, TopologyViewMode.all);
      expect(all.nodeById('port:3306'), isNotNull);

      final restored = TopologyGraph.fromJson(all.toJson());
      expect(restored.nodes.map((n) => n.id), all.nodes.map((n) => n.id));
      expect(restored.edges, all.edges);

      final web = TopologyDemo.graph(TopologyViewMode.web);
      expect(web.nodeById('port:3306'), isNull);
      expect(web.viewMode, TopologyViewMode.web);
    });

    test('audit menemukan SPOF proxy, database bersama, dan port publik', () {
      final report = TopologyAudit.analyze(
        TopologyDemo.graph(),
        listeners: TopologyDemo.listeners,
      );
      final codes = report.issues.map((issue) => issue.code).toList();
      expect(codes, contains('singleProxy'));
      expect(codes, contains('dbShared'));
      expect(codes, contains('publicPort'));
      expect(report.criticalCount, greaterThanOrEqualTo(2));
      // Port sensitif yang terekspos menunjuk node port agar bisa disorot.
      final publicPort = report.issues.firstWhere(
        (issue) => issue.code == 'publicPort',
      );
      expect(publicPort.nodeIds, contains('port:3306'));
    });
  });

  group('layar orientasi', () {
    Future<AppState> pumpOnboarding(
      WidgetTester tester, {
      bool replay = false,
      int initialPage = 0,
    }) async {
      final state = AppState();
      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: state,
          child: MaterialApp(
            routes: {
              '/connect': (_) => const Scaffold(body: Text('connect-page')),
            },
            home: OnboardingScreen(replay: replay, initialPage: initialPage),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return state;
    }

    testWidgets('Lewati menandai selesai dan membuka form koneksi', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final state = await pumpOnboarding(tester);
      expect(find.text('Kelola VPS dari HP'), findsOneWidget);

      await tester.tap(find.text('Lewati'));
      await tester.pumpAndSettle();

      expect(find.text('connect-page'), findsOneWidget);
      expect(state.onboardingDone, isTrue);
      expect(await AppStore().loadOnboardingDone(), isTrue);
    });

    testWidgets(
      'slide terakhir memakai CTA hubungkan, mode ulang memakai Selesai',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        await pumpOnboarding(tester, initialPage: 2);
        expect(find.text('Hubungkan server'), findsOneWidget);
        expect(find.text('Lewati'), findsOneWidget);

        await pumpOnboarding(tester, initialPage: 2, replay: true);
        expect(find.text('Selesai'), findsOneWidget);
        expect(find.text('Lewati'), findsNothing);
      },
    );
  });
}
