import 'package:flutter/material.dart';

/// Breakpoints simples para layout responsivo.
///
/// Convenção comum no Material Design:
///  - mobile: < 600dp
///  - tablet: 600 a 900dp
///  - desktop: >= 900dp
class Breakpoints {
  static const double tablet = 600;
  static const double desktop = 900;

  static double widthOf(BuildContext c) => MediaQuery.sizeOf(c).width;

  static bool isMobile(BuildContext c) => widthOf(c) < tablet;
  static bool isTablet(BuildContext c) =>
      widthOf(c) >= tablet && widthOf(c) < desktop;
  static bool isDesktop(BuildContext c) => widthOf(c) >= desktop;

  /// Largura máxima usada como contêiner central em telas grandes.
  /// Evita que o conteúdo estique demais em tablet/desktop.
  static double maxContentWidth(BuildContext c) {
    if (isDesktop(c)) return 900;
    if (isTablet(c)) return 700;
    return double.infinity;
  }
}
