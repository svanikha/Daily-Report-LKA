import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'services/session.dart';
import 'utils.dart';

/// Bahasa tampilan: 'id' (Indonesia, bawaan) atau 'zh' (Mandarin, khusus akun atasan).
/// Data (nama produk, orang, toko, pengumuman) tidak diterjemahkan.
final bahasaApp = ValueNotifier<String>('id');
const _kunci = 'bahasa_app';

/// Mandarin aktif hanya untuk akun atasan (RGM, Asisten RGM, MT, Manajer LKA, PIC IoT).
bool get pakaiZh => bahasaApp.value == 'zh' && (Session.current?.lihatSemua ?? false);

/// Teks dua bahasa: bi('Beranda', '首页').
String bi(String id, String zh) => pakaiZh ? zh : id;

Locale get localeApp => pakaiZh ? const Locale('zh', 'CN') : const Locale('id', 'ID');

void _terapkan() => lokalTanggal = pakaiZh ? 'zh_CN' : 'id_ID';

Future<void> muatBahasa() async {
  try {
    final sp = await SharedPreferences.getInstance();
    final b = sp.getString(_kunci);
    if (b == 'zh' || b == 'id') bahasaApp.value = b!;
  } catch (_) {}
  _terapkan();
}

Future<void> setBahasa(String b) async {
  bahasaApp.value = b;
  _terapkan();
  try {
    final sp = await SharedPreferences.getInstance();
    await sp.setString(_kunci, b);
  } catch (_) {}
}

/// Naik saat bahasa efektif berubah karena akun berganti (login / keluar), agar tampilan dibangun ulang.
final bahasaRev = ValueNotifier<int>(0);
bool? _zhTerakhir;

/// Panggil setelah login / keluar agar bahasa & format tanggal mengikuti akun yang aktif.
void segarkanBahasa() {
  _terapkan();
  if (_zhTerakhir != null && _zhTerakhir != pakaiZh) bahasaRev.value++;
  _zhTerakhir = pakaiZh;
}

Future<void> pilihBahasaDialog(BuildContext context) async {
  final b = await showDialog<String>(
    context: context,
    builder: (ctx) => SimpleDialog(
      title: const Text('Bahasa / 语言'),
      children: [
        for (final e in const {'id': 'Bahasa Indonesia', 'zh': '中文 (Mandarin)'}.entries)
          ListTile(
            leading: Icon(e.key == bahasaApp.value ? Icons.radio_button_checked : Icons.radio_button_off,
                color: Theme.of(ctx).colorScheme.primary),
            title: Text(e.value),
            onTap: () => Navigator.pop(ctx, e.key),
          ),
      ],
    ),
  );
  if (b != null) await setBahasa(b);
}
