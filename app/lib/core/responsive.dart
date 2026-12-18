import 'package:flutter/material.dart';

/// Kelas lebar layar yang dipakai ServerSaku.
///
/// - compact  : ponsel (< 600)
/// - medium   : tablet kecil / ponsel landscape (600–839)
/// - expanded : tablet besar, foldable terbuka, desktop (>= 840)
enum SakuWidthClass { compact, medium, expanded }

abstract final class SakuBreakpoints {
  static const double medium = 600;
  static const double expanded = 840;

  /// Lebar maksimum konten supaya baris teks tidak terlalu panjang di layar
  /// sangat lebar.
  static const double contentMaxWidth = 1180;

  static SakuWidthClass classFor(double width) {
    if (width >= expanded) return SakuWidthClass.expanded;
    if (width >= medium) return SakuWidthClass.medium;
    return SakuWidthClass.compact;
  }
}

SakuWidthClass sakuWidthClassOf(BuildContext context) =>
    SakuBreakpoints.classFor(MediaQuery.sizeOf(context).width);

bool isExpandedLayout(BuildContext context) =>
    sakuWidthClassOf(context) == SakuWidthClass.expanded;

/// Membatasi lebar konten dan menengahkan di layar lebar.
class ResponsiveCenter extends StatelessWidget {
  const ResponsiveCenter({
    super.key,
    required this.child,
    this.maxWidth = SakuBreakpoints.contentMaxWidth,
    this.padding = EdgeInsets.zero,
  });

  final Widget child;
  final double maxWidth;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}
