import 'package:flutter/widgets.dart';

/// Menandai tab aktif di MainShell supaya timer di layar nonaktif
/// berhenti dijalankan sampai tab aktif.
///
/// Timer.periodic tidak dipengaruhi TickerMode, jadi tab memakai scope ini
/// untuk memeriksa apakah tabnya sedang aktif.
class TabScope extends InheritedWidget {
  const TabScope({
    required this.tabIndex,
    required this.active,
    required super.child,
  });

  final int tabIndex;
  final bool active;

  static bool isActiveOf(BuildContext context) {
    final element = context.getElementForInheritedWidgetOfExactType<TabScope>();
    if (element == null) return false;
    return (element.widget as TabScope).active;
  }

  @override
  bool updateShouldNotify(TabScope old) =>
      tabIndex != old.tabIndex || active != old.active;
}

/// Ambil nilai `isCurrentTab` untuk callback timer (tanpa mendaftarkan
/// ketergantungan pada scope).
bool isCurrentTab(BuildContext context) => TabScope.isActiveOf(context);
