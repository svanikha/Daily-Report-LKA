import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Hijau OPPO: tetap dipakai di laporan yang dibagikan ke Feishu/Lark dan tema Terang.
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

// ---------------------------------------------------------------- pilihan tema
/// Tema yang dipilih pengguna (tersimpan di HP): 'biru' (Reno 17), 'terang', 'gelap'.
final temaApp = ValueNotifier<String>('biru');
const _kunciTema = 'tema_app';
const daftarTema = {'biru': 'Biru (Reno 17)', 'terang': 'Terang', 'gelap': 'Gelap'};

Future<void> muatTema() async {
  try {
    final sp = await SharedPreferences.getInstance();
    final t = sp.getString(_kunciTema);
    if (t != null && daftarTema.containsKey(t)) temaApp.value = t;
  } catch (_) {}
}

Future<void> setTema(String t) async {
  temaApp.value = t;
  try {
    final sp = await SharedPreferences.getInstance();
    await sp.setString(_kunciTema, t);
  } catch (_) {}
}

Future<void> pilihTemaDialog(BuildContext context) async {
  final t = await showDialog<String>(
    context: context,
    builder: (ctx) => SimpleDialog(
      title: const Text('Pilih tema'),
      children: [
        for (final e in daftarTema.entries)
          ListTile(
            leading: Icon(e.key == temaApp.value ? Icons.radio_button_checked : Icons.radio_button_off,
                color: Theme.of(ctx).colorScheme.primary),
            title: Text(e.value),
            subtitle: Text(switch (e.key) {
              'biru' => 'Latar pita & kucing Reno 17, biru lembut',
              'gelap' => 'Latar gelap, nyaman di malam hari',
              _ => 'Latar putih polos, hijau OPPO',
            }),
            onTap: () => Navigator.pop(ctx, e.key),
          ),
      ],
    ),
  );
  if (t != null) await setTema(t);
}

/// Muat gambar latar lebih awal agar tidak berkedip saat aplikasi dibuka.
void muatLatarReno(BuildContext context) {
  if (temaApp.value == 'biru') precacheImage(_latarReno, context);
}

/// Transisi halaman bawaan, dengan latar Reno 17 ikut di setiap halaman (tanpa tumpang-tindih saat berpindah).
class _TransisiLatar extends PageTransitionsBuilder {
  const _TransisiLatar();
  static const _dasar = ZoomPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(PageRoute<T> route, BuildContext context, Animation<double> animation,
          Animation<double> secondaryAnimation, Widget child) =>
      _dasar.buildTransitions(route, context, animation, secondaryAnimation, DecoratedBox(decoration: latarReno, child: child));
}

ThemeData buildTheme([String tema = 'biru']) => switch (tema) {
      'gelap' => _gelap(),
      'terang' => _terang(),
      _ => _biru(),
    };

const _inputTerang = InputDecorationTheme(border: OutlineInputBorder(), filled: true, fillColor: Colors.white);

ThemeData _biru() {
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
    inputDecorationTheme: _inputTerang,
  );
}

ThemeData _terang() {
  final scheme = ColorScheme.fromSeed(seedColor: brandGreen, primary: brandGreen);
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: const Color(0xFFF5F7F6),
    appBarTheme: const AppBarTheme(backgroundColor: brandGreen, foregroundColor: Colors.white, centerTitle: false),
    inputDecorationTheme: _inputTerang,
  );
}

ThemeData _gelap() {
  final scheme = ColorScheme.fromSeed(seedColor: renoBlue, brightness: Brightness.dark);
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: const Color(0xFF12151C),
    appBarTheme: const AppBarTheme(backgroundColor: Color(0xFF1B2030), foregroundColor: Colors.white, centerTitle: false),
    cardTheme: const CardThemeData(color: Color(0xFF1E2433), surfaceTintColor: Colors.transparent),
    inputDecorationTheme: const InputDecorationTheme(border: OutlineInputBorder(), filled: true),
  );
}
