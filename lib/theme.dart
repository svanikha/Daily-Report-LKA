import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

// ---------------------------------------------------------------- warna Tema Burgundy 2027
/// Warna utama: tombol, angka penting, batang grafik, kartu sorotan.
const burgundy = Color(0xFF7D2630);

/// Judul di atas krem dan panel besar.
const burgundyTua = Color(0xFF551117);

/// Pita bawah dan tepi latar header.
const burgundyPekat = Color(0xFF260210);
const burgundyTerang = Color(0xFF9E3E46);

/// Kepala tabel dan lencana (teks di atasnya [teksTema]).
const emas = Color(0xFFF5B93A);

/// Hanya di atas burgundy; di atas krem tidak terbaca.
const emasTerang = Color(0xFFFFD45C);
const krem = Color(0xFFFDF1DA);
const kremTua = Color(0xFFFBEBD3);
const kartuTema = Color(0xFFFFFDF6);
const teksTema = Color(0xFF3B0C12);
const teksLembut = Color(0xFF74403A);
const teksTerang = Color(0xFFFFF6DF);
const garisTema = Color(0xFFEBB94B);
const garisHalus = Color(0xFFF0D9A4);
const garisIsian = Color(0xFFB8646A);
const dendaLatar = Color(0xFFF8DDD3);
const hijauNaik = Color(0xFF1B7A43);
const merahTua = Color(0xFFB71C1C);

/// Gradasi header burgundy.
const gradasiHeader = RadialGradient(
  center: Alignment(0.56, 1),
  radius: 1.5,
  colors: [burgundyTerang, burgundy, burgundyPekat],
  stops: [0, 0.42, 1],
);

/// Hijau OPPO: hanya untuk tema Terang.
const brandGreen = Color(0xFF008A4E);

bool get _modeGelap => temaApp.value == 'gelap';

/// Warna tanda yang ikut tema (tema Gelap memakai warna yang lebih terang agar terbaca).
Color get warnaNaik => _modeGelap ? Colors.green.shade700 : hijauNaik;
Color get warnaKurang => _modeGelap ? Colors.red.shade700 : merahTua;
Color get warnaEstimasi => _modeGelap ? Colors.orange.shade200 : burgundyTerang;
Color get alasBatang => _modeGelap ? Colors.grey.shade200 : kremTua;

// ---------------------------------------------------------------- pilihan tema
/// Tema yang dipilih pengguna (tersimpan di HP): 'burgundy' (2027), 'terang', 'gelap'.
final temaApp = ValueNotifier<String>('burgundy');

/// Kunci baru untuk 2027: pilihan tema lama diabaikan, jadi semua orang mulai dari Burgundy.
const _kunciTema = 'tema_app_2027';
const daftarTema = {'burgundy': 'Burgundy 2027', 'terang': 'Terang', 'gelap': 'Gelap'};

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
              'burgundy' => 'Burgundy, emas, dan krem Tahun Kambing 2027',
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

ThemeData buildTheme([String tema = 'burgundy']) => switch (tema) {
      'gelap' => _gelap(),
      'terang' => _terang(),
      _ => _burgundy(),
    };

const _huruf = 'Figtree';

ThemeData _burgundy() {
  final scheme = ColorScheme.fromSeed(seedColor: burgundy).copyWith(
    primary: burgundy,
    onPrimary: teksTerang,
    primaryContainer: dendaLatar,
    onPrimaryContainer: burgundyTua,
    secondary: burgundyTua,
    onSecondary: teksTerang,
    secondaryContainer: emasTerang,
    onSecondaryContainer: teksTema,
    tertiary: emas,
    onTertiary: teksTema,
    surface: kartuTema,
    onSurface: teksTema,
    onSurfaceVariant: teksLembut,
    surfaceContainerLowest: kartuTema,
    surfaceContainerLow: kartuTema,
    surfaceContainer: kartuTema,
    surfaceContainerHigh: kremTua,
    surfaceContainerHighest: kremTua,
    outline: garisIsian,
    outlineVariant: garisHalus,
    surfaceTint: Colors.transparent,
  );
  final dasar = ThemeData(useMaterial3: true, colorScheme: scheme, fontFamily: _huruf);
  final t = dasar.textTheme;
  TextStyle? w(TextStyle? s, FontWeight b) => s?.copyWith(fontWeight: b);
  final sudutKecil = RoundedRectangleBorder(borderRadius: BorderRadius.circular(10));
  const tebal = TextStyle(fontFamily: _huruf, fontWeight: FontWeight.w800, fontSize: 15);
  OutlineInputBorder tepi(Color c, double lebar) =>
      OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: c, width: lebar));

  return dasar.copyWith(
    scaffoldBackgroundColor: krem,
    textTheme: t.copyWith(
      headlineSmall: w(t.headlineSmall, FontWeight.w800),
      titleLarge: w(t.titleLarge, FontWeight.w800),
      titleMedium: w(t.titleMedium, FontWeight.w700),
      bodyLarge: w(t.bodyLarge, FontWeight.w500),
      bodyMedium: w(t.bodyMedium, FontWeight.w500),
      bodySmall: w(t.bodySmall, FontWeight.w500)?.copyWith(color: teksLembut),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: burgundy,
      foregroundColor: teksTerang,
      centerTitle: false,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleTextStyle: TextStyle(fontFamily: _huruf, fontSize: 20, fontWeight: FontWeight.w800, color: teksTerang),
    ),
    tabBarTheme: const TabBarThemeData(
        labelColor: emasTerang, unselectedLabelColor: teksTerang, indicatorColor: emasTerang, dividerColor: Colors.transparent),
    cardTheme: CardThemeData(
      color: kartuTema,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16), side: const BorderSide(color: garisTema, width: 1.2)),
    ),
    navigationBarTheme: const NavigationBarThemeData(backgroundColor: kartuTema, indicatorColor: emasTerang),
    bottomSheetTheme: const BottomSheetThemeData(backgroundColor: krem),
    dialogTheme: const DialogThemeData(backgroundColor: kartuTema),
    popupMenuTheme: const PopupMenuThemeData(color: kartuTema),
    snackBarTheme: const SnackBarThemeData(
        backgroundColor: burgundyPekat, contentTextStyle: TextStyle(fontFamily: _huruf, color: teksTerang, fontWeight: FontWeight.w500)),
    dividerTheme: const DividerThemeData(color: garisHalus),
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: burgundy, linearTrackColor: kremTua),
    filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(shape: sudutKecil, textStyle: tebal)),
    outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
            backgroundColor: kartuTema, shape: sudutKecil, side: const BorderSide(color: burgundy, width: 1.5), textStyle: tebal)),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: kartuTema,
      border: tepi(garisIsian, 1.5),
      enabledBorder: tepi(garisIsian, 1.5),
      focusedBorder: tepi(burgundy, 2.5),
    ),
  );
}

ThemeData _terang() {
  final scheme = ColorScheme.fromSeed(seedColor: brandGreen, primary: brandGreen);
  return ThemeData(
    useMaterial3: true,
    fontFamily: _huruf,
    colorScheme: scheme,
    scaffoldBackgroundColor: const Color(0xFFF5F7F6),
    appBarTheme: const AppBarTheme(backgroundColor: brandGreen, foregroundColor: Colors.white, centerTitle: false),
    inputDecorationTheme: const InputDecorationTheme(border: OutlineInputBorder(), filled: true, fillColor: Colors.white),
  );
}

ThemeData _gelap() {
  final scheme = ColorScheme.fromSeed(seedColor: burgundy, brightness: Brightness.dark);
  return ThemeData(
    useMaterial3: true,
    fontFamily: _huruf,
    colorScheme: scheme,
    scaffoldBackgroundColor: const Color(0xFF171012),
    appBarTheme: const AppBarTheme(backgroundColor: burgundyPekat, foregroundColor: teksTerang, centerTitle: false),
    cardTheme: const CardThemeData(color: Color(0xFF281C1F), surfaceTintColor: Colors.transparent),
    inputDecorationTheme: const InputDecorationTheme(border: OutlineInputBorder(), filled: true),
  );
}
