import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:serversaku/core/app_dock.dart';

void main() {
  testWidgets('appDockInset memakai tinggi dock dari Scaffold, bukan ganda', (
    tester,
  ) async {
    double? visibleInset;
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(390, 844),
            padding: EdgeInsets.only(bottom: 24),
          ),
          child: Scaffold(
            extendBody: true,
            body: AppDockScope(
              visible: true,
              child: Builder(
                builder: (context) {
                  visibleInset = appDockInset(context);
                  return const SizedBox();
                },
              ),
            ),
            bottomNavigationBar: const SizedBox(height: 100),
          ),
        ),
      ),
    );
    expect(visibleInset, 100);

    double? hiddenInset;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AppDockScope(
            visible: false,
            child: Builder(
              builder: (context) {
                hiddenInset = appDockInset(context);
                return const SizedBox();
              },
            ),
          ),
        ),
      ),
    );
    expect(hiddenInset, 0);
  });
}
