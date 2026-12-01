import 'package:flutter/material.dart';

/// Hijau OPPO: tetap dipakai di laporan yang dibagikan ke Feishu/Lark.
const brandGreen = Color(0xFF008A4E);

/// Tema "Reno 17": biru lembut dengan latar pita & kucing berkilau.
const renoBlue = Color(0xFF4F78D0);
const renoBlueTerang = Color(0xFFD6E4FB);
const _latarReno = AssetImage('assets/reno17_bg.png');

/// Latar gambar Reno 17 di belakang setiap halaman.
const latarReno = BoxDecoration(
  color: renoBlueTerang,
  image: DecorationImage(image: _latarReno, fit: BoxFit.cover, alignment: Alignment(0.75, 0)),
);

/// Muat gambar latar lebih awal agar tidak berkedip saat aplikasi dibuka.
void muatLatarReno(BuildContext context) => precacheImage(_latarReno, context);

/// Transisi halaman bawaan, dengan latar Reno 17 ikut di setiap halaman (tanpa tumpang-tindih saat berpindah).
class _TransisiLatar extends PageTransitionsBuilder {
  const _TransisiLatar();
  static const _dasar = ZoomPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(PageRoute<T> route, BuildContext context, Animation<double> animation,
          Animation<double> secondaryAnimation, Widget child) =>
      _dasar.buildTransitions(route, context, animation, secondaryAnimation, DecoratedBox(decoration: latarReno, child: child));
}

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: renoBlue, primary: renoBlue);
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: Colors.transparent,
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: _TransisiLatar(),
      TargetPlatform.iOS: _TransisiLatar(),
    }),
    appBarTheme: AppBarTheme(
      backgroundColor: renoBlue.withValues(alpha: 0.88),
      foregroundColor: Colors.white,
      centerTitle: false,
      elevation: 0,
    ),
    cardTheme: CardThemeData(
      color: Colors.white.withValues(alpha: 0.90),
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.white.withValues(alpha: 0.9)),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.white.withValues(alpha: 0.85),
      indicatorColor: renoBlueTerang,
    ),
    bottomSheetTheme: const BottomSheetThemeData(backgroundColor: Color(0xFFF4F8FF)),
    dialogTheme: const DialogThemeData(backgroundColor: Color(0xFFF4F8FF)),
    inputDecorationTheme: const InputDecorationTheme(
      border: OutlineInputBorder(),
      filled: true,
      fillColor: Colors.white,
    ),
  );
}
