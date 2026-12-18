import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:serversaku/core/theme.dart';
import 'package:serversaku/data/models.dart';
import 'package:serversaku/data/store.dart';
import 'package:serversaku/screens/dashboard_screen.dart';
import 'package:serversaku/state/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  test('tambah dan hapus layanan tersimpan serta memberi notifikasi', () async {
    final state = AppState();
    addTearDown(state.dispose);
    final store = AppStore();
    final initial = state.services.length;
    var notified = 0;
    state.addListener(() => notified++);

    const custom = ServiceDef(
      name: 'Worker Antrean',
      unit: 'worker-queue.service',
      description: 'Pemroses antrean',
      iconKey: 'server',
    );
    await state.addService(custom);
    expect(state.services.length, initial + 1);
    expect(state.services.last.unit, 'worker-queue.service');
    expect(notified, 1);
    expect(
      (await store.loadServices()).any((s) => s.unit == custom.unit),
      isTrue,
    );

    await state.removeService(state.services.length - 1);
    expect(state.services.length, initial);
    expect(state.services.any((s) => s.unit == custom.unit), isFalse);
    expect(notified, 2);
    expect(
      (await store.loadServices()).any((s) => s.unit == custom.unit),
      isFalse,
    );
  });

  test('layanan yang dihapus ikut tersimpan per server aktif', () async {
    final state = AppState();
    addTearDown(state.dispose);
    state
      ..serverKey = '103.150.62.11:22'
      ..webApps = List.unmodifiable(defaultWebApps);
    final store = AppStore();
    final index = state.services.indexWhere((s) => s.unit == 'nginx');
    expect(index, isNonNegative);

    await state.removeService(index);
    final saved = await store.loadServicesFor('103.150.62.11:22');
    expect(saved, isNotNull);
    expect(saved!.any((s) => s.unit == 'nginx'), isFalse);
    expect(state.services.any((s) => s.unit == 'nginx'), isFalse);
  });

  test('menghapus semua layanan tidak memunculkan bawaan lagi', () async {
    final state = AppState();
    addTearDown(state.dispose);
    state
      ..serverKey = '103.150.62.11:22'
      ..webApps = List.unmodifiable(defaultWebApps);
    final store = AppStore();
    while (state.services.isNotEmpty) {
      await state.removeService(0);
    }
    expect(await store.loadServices(), isEmpty);
    // Daftar kosong yang tersimpan juga dihormati saat reconnect.
    final saved = await store.loadServicesFor('103.150.62.11:22');
    expect(saved, isEmpty);
    // Indeks tidak valid tidak melempar.
    await state.removeService(0);
  });

  testWidgets('dashboard ikut memperbarui saat layanan dihapus', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final state = AppState();
    addTearDown(state.dispose);
    await tester.pumpWidget(
      ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(
          theme: buildTheme(Brightness.light),
          home: const DashboardScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.runAsync(() async {
      await state.addService(
        const ServiceDef(
          name: 'Worker Antrean',
          unit: 'worker-queue.service',
          description: 'Queue',
          iconKey: 'server',
        ),
      );
      for (var i = 0; i < 4; i++) {
        await state.removeService(0);
      }
    });
    await tester.pump();
    expect(find.text('Worker Antrean'), findsOneWidget);

    await tester.runAsync(() => state.removeService(2));
    await tester.pump();
    expect(find.text('Worker Antrean'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
}
