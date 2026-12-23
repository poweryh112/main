import 'package:material_ui/material_ui.dart';

const Color kGreen = Color(0xFF1F6B52);
const Color kDark = Color(0xFF17513E);
const Color kMint = Color(0xFFE4F1E8);
const Color kRed = Color(0xFFB3362E);
const Color kRedSoft = Color(0xFFFFF0ED);
const Color kInk = Color(0xFF1D2F26);
const Color kMuted = Color(0xFF52645A);
const Color kPaper = Color(0xFFF6F4EE);
const Color kLine = Color(0xFFD5DCD1);

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: kGreen);
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: kPaper,
    appBarTheme: const AppBarTheme(
      backgroundColor: kPaper,
      foregroundColor: kInk,
      elevation: 0,
    ),
  );
}