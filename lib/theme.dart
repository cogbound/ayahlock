import 'package:flutter/material.dart';

/// Colours of the app. Everything outside the paintings uses one green.
class C {
  static const green = Color(0xFF0F6B55);
  static const deep = Color(0xFF0B3B30);
  static const tint = Color(0xFFE8F2EE); // soft green behind icons
  static const page = Color(0xFFF4F8F6);
  static const ink = Color(0xFF12241F);
  static const muted = Color(0xFF52655E);
  static const line = Color(0xFFE5ECE9);
  static const gold = Color(0xFFE6C581);
  static const rose = Color(0xFFB8385B); // a filled heart
  static const roseTint = Color(0xFFFCE6EC);
}

/// Bundled Bangla and Latin font (see pubspec.yaml). Urdu falls back to the
/// phone's own font.
const appFont = 'AnekBangla';

const cardShadow = [BoxShadow(color: Color(0x1A0C4A3C), blurRadius: 24, offset: Offset(0, 8))];

ThemeData appTheme() {
  final base = ThemeData(
    useMaterial3: true,
    fontFamily: appFont,
    colorScheme: ColorScheme.fromSeed(seedColor: C.green, primary: C.green, surface: Colors.white),
    scaffoldBackgroundColor: C.page,
  );
  return base.copyWith(
    // Anek Bangla sets words close together; a little more room reads better.
    textTheme: base.textTheme.apply(bodyColor: C.ink, displayColor: C.ink, wordSpacingDelta: 1.5),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: const StadiumBorder(),
        textStyle: const TextStyle(fontFamily: appFont, fontSize: 17, fontWeight: FontWeight.w500, wordSpacing: 1.5),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      indicatorColor: C.tint,
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(size: 23, color: s.contains(WidgetState.selected) ? C.green : C.muted),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => TextStyle(
          fontFamily: appFont,
          fontSize: 13,
          fontWeight: s.contains(WidgetState.selected) ? FontWeight.w600 : FontWeight.w400,
          color: s.contains(WidgetState.selected) ? C.green : C.muted,
        ),
      ),
    ),
  );
}
