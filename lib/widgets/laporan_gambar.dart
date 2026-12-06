import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../bahasa.dart';import 'package:flutter/rendering.dart';
import 'package:share_plus/share_plus.dart';

import '../theme.dart';
import '../utils.dart';
import 'widgets.dart';

/// Kerangka laporan berbentuk gambar (PNG) yang bisa dibagikan ke Feishu/Lark.
/// Dipakai laporan MT dan laporan PIC IoT.
class LaporanGambarScreen extends StatefulWidget {
  final String judul;
  final String namaFile;
  final String teksBagikan;
  final Widget gambar;

  /// Tombol tambahan di AppBar (mis. pilihan bahasa gambar).
  final List<Widget> aksi;

  /// false = data gambar masih dimuat: tombol bagikan dinonaktifkan.
  final bool siap;
  const LaporanGambarScreen({
    super.key,
    required this.judul,
    required this.namaFile,
    required this.teksBagikan,
    required this.gambar,
    this.aksi = const [],
    this.siap = true,
  });

  @override
  State<LaporanGambarScreen> createState() => _LaporanGambarScreenState();
}

class _LaporanGambarScreenState extends State<LaporanGambarScreen> {
  final _key = GlobalKey();
  bool _sharing = false;

  Future<void> _share() async {
    setState(() => _sharing = true);
    try {
      final boundary = _key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 3);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      if (png == null) throw 'Gagal membuat gambar';
      await SharePlus.instance.share(ShareParams(
        files: [XFile.fromData(png.buffer.asUint8List(), mimeType: 'image/png', name: widget.namaFile)],
        text: widget.teksBagikan,
      ));
    } catch (e) {
      if (mounted) showErr(context, e);
    }
    if (mounted) setState(() => _sharing = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(widget.judul), actions: widget.aksi),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: FilledButton.icon(
              onPressed: _sharing || !widget.siap ? null : _share,
              icon: busyIcon(_sharing, Icons.share),
              label: Text(bi('Bagikan gambar ke Feishu/Lark', '分享图片到飞书 / Lark')),
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
            ),
          ),
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(8),
          child: Center(
            child: FittedBox(fit: BoxFit.scaleDown, child: RepaintBoundary(key: _key, child: widget.gambar)),
          ),
        ),
      );
}

/// Kartu pembuka laporan gambar.
class KartuLaporanGambar extends StatelessWidget {
  final String judul;
  final String sub;
  final IconData icon;
  final WidgetBuilder halaman;
  const KartuLaporanGambar({super.key, required this.judul, required this.sub, required this.icon, required this.halaman});

  @override
  Widget build(BuildContext context) => Card(
        child: ListTile(
          leading: Icon(icon),
          title: Text(judul, style: const TextStyle(fontWeight: FontWeight.bold)),
          subtitle: Text(sub),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: halaman)),
        ),
      );
}

// ------------------------------------------------------------------ elemen gambar
const lgInk = Color(0xFF1F2933);
const lgMuted = Color(0xFF6B7280);
const lgGaris = Color(0xFFDDE3EA);
const lgHead = Color(0xFFE8EEFB);
const lgHijau = Color(0xFF1B8A4B);
const lgMerah = Color(0xFFC62828);

/// Bingkai gambar laporan: header biru + isi + footer.
Widget bingkaiLaporan(
        {required String label, required String nama, required String sub, required List<Widget> isi, bool zh = false}) =>
    Container(
      width: 400,
      color: Colors.white,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(
          color: renoBlue,
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: const TextStyle(color: Colors.white70, fontSize: 11, letterSpacing: 1.5, fontWeight: FontWeight.w600)),
            Text(nama, style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold)),
            Text(sub, style: const TextStyle(color: Colors.white, fontSize: 12)),
          ]),
        ),
        ...isi,
        Container(
          margin: const EdgeInsets.only(top: 12),
          color: const Color(0xFFF1F4F8),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Text(
              zh ? 'Daily Report LKA · 生成于 ${tglJamId(wibNow())} WIB' : 'Daily Report LKA · dibuat ${tglJamId(wibNow())} WIB',
              style: const TextStyle(color: lgMuted, fontSize: 10)),
        ),
      ]),
    );

/// Judul tabel: pita biru bernomor, teks putih rata tengah.
Widget judulLaporan(String no, String t) => Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(12, 14, 12, 0),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
      decoration: const BoxDecoration(color: renoBlue, borderRadius: BorderRadius.vertical(top: Radius.circular(6))),
      child: Text('$no. $t',
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 0.8)),
    );

/// Angka berwarna rata tengah untuk sel tabel.
Widget angkaLaporan(String t, Color c, {bool tebal = true}) =>
    Text(t, textAlign: TextAlign.center, style: TextStyle(fontSize: 11.5, color: c, fontWeight: tebal ? FontWeight.bold : null));

/// Tabel rapi: baris pertama = judul kolom; semua isi rata tengah. [totalTerakhir] menebalkan baris terakhir.
Widget tabelLaporan(List<List<Object>> rows, {Map<int, TableColumnWidth>? lebar, bool totalTerakhir = false}) {
  TableRow row(List<Object> r, int idx) {
    final head = idx == 0;
    final total = totalTerakhir && idx == rows.length - 1 && idx > 0;
    return TableRow(
      decoration: BoxDecoration(color: head || total ? lgHead : (idx.isEven ? const Color(0xFFF7F9FD) : null)),
      children: [
        for (var i = 0; i < r.length; i++)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
            child: Center(
              child: r[i] is Widget
                  ? r[i] as Widget
                  : Text('${r[i]}',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          fontSize: head ? 10.5 : 11.5,
                          height: 1.3,
                          color: head ? renoBlue : lgInk,
                          fontWeight: head || total || i == 0 ? FontWeight.bold : FontWeight.normal)),
            ),
          ),
      ],
    );
  }

  return Padding(
    padding: const EdgeInsets.symmetric(horizontal: 12),
    child: Table(
      border: TableBorder.all(color: lgGaris, width: 0.8),
      columnWidths: lebar,
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      children: [for (var i = 0; i < rows.length; i++) row(rows[i], i)],
    ),
  );
}

/// Daftar nama PC per kelompok (mis. per Trainer / area Sales). Kosong = "Tidak ada".
Widget daftarNamaLaporan(Map<String, List<String>> grup, {String kolom = 'Trainer', bool zh = false}) {
  if (grup.isEmpty) {
    return tabelLaporan([
      [zh ? '说明' : 'Keterangan'],
      [angkaLaporan(zh ? '无' : 'Tidak ada', lgHijau)],
    ]);
  }
  final kunci = grup.keys.toList()..sort();
  return tabelLaporan([
    [kolom, zh ? '人数' : 'Jml', zh ? 'PC 姓名（门店）' : 'Nama PC (toko)'],
    for (final k in kunci) [k, angkaLaporan('${grup[k]!.length}', lgMerah), grup[k]!.join('\n')],
  ], lebar: const {0: FlexColumnWidth(1.3), 1: FixedColumnWidth(34), 2: FlexColumnWidth(2.3)});
}

String pctLaporan(num a, num t) => t > 0 ? '${(a / t * 100).toStringAsFixed(0)}%' : '-';
