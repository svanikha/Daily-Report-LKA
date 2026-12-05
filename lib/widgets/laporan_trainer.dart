import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:share_plus/share_plus.dart';

import '../data/lka.dart';
import '../theme.dart';
import '../utils.dart';
import 'widgets.dart';

/// Data laporan Trainer (dari beranda cakupan Trainer).
class DataLaporanTrainer {
  final String nama;
  final DateTime tanggal;
  final HariKerja hk;
  final Map<String, dynamic> bulan;
  final Map<String, dynamic> target;
  final Map<String, dynamic> reno17;
  final List<Map<String, dynamic>> pcs;
  const DataLaporanTrainer({
    required this.nama,
    required this.tanggal,
    required this.hk,
    required this.bulan,
    required this.target,
    required this.reno17,
    required this.pcs,
  });
}

/// Kartu pembuka laporan Trainer (berbentuk gambar, bisa dibagikan ke Feishu/Lark).
class LaporanTrainerCard extends StatelessWidget {
  final DataLaporanTrainer data;
  const LaporanTrainerCard({super.key, required this.data});

  @override
  Widget build(BuildContext context) => Card(
        child: ListTile(
          leading: const Icon(Icons.assignment),
          title: const Text('Laporan Trainer', style: TextStyle(fontWeight: FontWeight.bold)),
          subtitle: const Text('Gambar: klasifikasi PC, pencapaian & estimasi, Reno 17, PC nosell / 0 unit / under 10'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => LaporanTrainerScreen(data: data))),
        ),
      );
}

class LaporanTrainerScreen extends StatefulWidget {
  final DataLaporanTrainer data;
  const LaporanTrainerScreen({super.key, required this.data});

  @override
  State<LaporanTrainerScreen> createState() => _LaporanTrainerScreenState();
}

class _LaporanTrainerScreenState extends State<LaporanTrainerScreen> {
  final _key = GlobalKey();
  bool _sharing = false;

  Future<void> _share() async {
    setState(() => _sharing = true);
    try {
      final boundary = _key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 3);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      if (png == null) throw 'Gagal membuat gambar';
      final d = widget.data;
      await SharePlus.instance.share(ShareParams(
        files: [
          XFile.fromData(png.buffer.asUint8List(),
              mimeType: 'image/png', name: 'LaporanTrainer_${d.nama.replaceAll(' ', '_')}_${ymd(d.tanggal)}.png')
        ],
        text: 'Laporan Trainer ${d.nama} · ${hariTglId(d.tanggal)}',
      ));
    } catch (e) {
      if (mounted) showErr(context, e);
    }
    if (mounted) setState(() => _sharing = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Laporan Trainer')),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: FilledButton.icon(
            onPressed: _sharing ? null : _share,
            icon: busyIcon(_sharing, Icons.share),
            label: const Text('Bagikan gambar ke Feishu/Lark'),
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(8),
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: RepaintBoundary(key: _key, child: _GambarLaporan(d: widget.data)),
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ isi gambar
const _ink = Color(0xFF1F2933);
const _muted = Color(0xFF6B7280);
const _garis = Color(0xFFDDE3EA);
const _head = Color(0xFFE8EEFB);
const _hijau = Color(0xFF1B8A4B);
const _merah = Color(0xFFC62828);

class _GambarLaporan extends StatelessWidget {
  final DataLaporanTrainer d;
  const _GambarLaporan({required this.d});

  String _pct(num a, num t) => t > 0 ? '${(a / t * 100).toStringAsFixed(0)}%' : '-';
  Color _warna(num a, num t) => t <= 0 ? _ink : (a / t * 100 >= d.hk.timegone ? _hijau : _merah);

  /// Judul tabel: pita biru bernomor, teks putih rata tengah.
  Widget _judul(String no, String t) => Container(
        width: double.infinity,
        margin: const EdgeInsets.fromLTRB(12, 14, 12, 0),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
        decoration: const BoxDecoration(color: renoBlue, borderRadius: BorderRadius.vertical(top: Radius.circular(6))),
        child: Text('$no. $t',
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 0.8)),
      );

  /// Tabel rapi: baris pertama = judul kolom; semua isi rata tengah.
  Widget _tabel(List<List<Object>> rows, {Map<int, TableColumnWidth>? lebar}) {
    TableRow row(List<Object> r, bool head, bool zebra) => TableRow(
          decoration: BoxDecoration(color: head ? _head : (zebra ? const Color(0xFFF7F9FD) : null)),
          children: [
            for (var i = 0; i < r.length; i++)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 6),
                child: Center(
                  child: r[i] is Widget
                      ? r[i] as Widget
                      : Text('${r[i]}',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              fontSize: head ? 11 : 11.5,
                              height: 1.35,
                              color: head ? renoBlue : _ink,
                              fontWeight: head || i == 0 ? FontWeight.bold : FontWeight.normal)),
                ),
              ),
          ],
        );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Table(
        border: TableBorder.all(color: _garis, width: 0.8),
        columnWidths: lebar,
        defaultVerticalAlignment: TableCellVerticalAlignment.middle,
        children: [for (var i = 0; i < rows.length; i++) row(rows[i], i == 0, i > 0 && i.isEven)],
      ),
    );
  }

  Widget _angka(String t, Color c, {bool tebal = true}) =>
      Text(t, textAlign: TextAlign.center, style: TextStyle(fontSize: 11.5, color: c, fontWeight: tebal ? FontWeight.bold : null));

  List<Object> _barisCapai(String label, num capai, num target, String Function(num) f) {
    final est = d.hk.estimasi(capai);
    return [
      label,
      f(capai),
      target > 0 ? f(target) : '-',
      _angka(_pct(capai, target), _warna(capai, target)),
      f(est.round()),
      _angka(_pct(est, target), target > 0 && est >= target ? _hijau : (target > 0 ? _merah : _ink)),
    ];
  }

  /// Kelompok PC per area Sales: baris "Area · Sales | jumlah | nama-nama".
  Widget _perArea(List<Map<String, dynamic>> pcs, {bool denganUnit = false}) {
    if (pcs.isEmpty) {
      return _tabel([
        ['Keterangan'],
        [_angka('Tidak ada', _hijau)],
      ]);
    }
    final grup = <String, List<Map<String, dynamic>>>{};
    for (final p in pcs) {
      grup.putIfAbsent('${p['area'] ?? '-'}\n${p['sales'] ?? '-'}', () => []).add(p);
    }
    final kunci = grup.keys.toList()..sort();
    return _tabel([
      ['Area · Sales', 'Jml', 'Nama PC (toko)'],
      for (final k in kunci)
        [
          k,
          _angka('${grup[k]!.length}', _merah),
          grup[k]!.map((p) => '${p['pc']} (${p['toko']})${denganUnit ? ': ${angka(toNum(p['unit']))}u' : ''}').join('\n'),
        ],
    ], lebar: const {0: FlexColumnWidth(1.3), 1: FixedColumnWidth(34), 2: FlexColumnWidth(2.2)});
  }

  @override
  Widget build(BuildContext context) {
    final b = d.bulan, t = d.target, r = d.reno17;
    String unit(num v) => angka(v);
    final pcs = d.pcs;
    final masuk = pcs.where((p) => p['libur'] == null).toList();
    final offday = pcs.where((p) => p['libur'] != null).toList();
    final closing = masuk.where((p) => toNum(p['unit_hari']) + toNum(p['iot_hari']) > 0).toList();
    final nosell = masuk.where((p) => p['nosell_hari'] == true).toList();
    final under10 = pcs.where((p) => toNum(p['unit']) > 0 && toNum(p['unit']) < 10).toList();
    final nol = pcs.where((p) => toNum(p['unit']) == 0).toList();
    final varian = asList(r['varian']);
    // Ranking area Sales: % Sell out tertinggi, lalu % PO
    num pc(Map<String, dynamic> s, String k, String kt) => toNum(s[kt]) > 0 ? toNum(s[k]) / toNum(s[kt]) : -1;
    final perSales = asList(r['per_sales'])
      ..sort((a, b) {
        final c = pc(b, 'so', 'target_so').compareTo(pc(a, 'so', 'target_so'));
        if (c != 0) return c;
        final p = pc(b, 'po', 'target_po').compareTo(pc(a, 'po', 'target_po'));
        return p != 0 ? p : toNum(b['so']).compareTo(toNum(a['so']));
      });

    return Container(
      width: 380,
      color: Colors.white,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(
          color: renoBlue,
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('LAPORAN TRAINER',
                style: TextStyle(color: Colors.white70, fontSize: 11, letterSpacing: 1.5, fontWeight: FontWeight.w600)),
            Text(d.nama.toUpperCase(), style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold)),
            Text('${hariTglId(d.tanggal)} · Timegone ${d.hk.timegoneText}',
                style: const TextStyle(color: Colors.white, fontSize: 12)),
          ]),
        ),
        _judul('1', 'KLASIFIKASI PC'),
        _tabel([
          ['Klasifikasi', 'Jumlah PC'],
          ['Total PC Masuk', _angka('${masuk.length}', _ink)],
          ['Total PC Offday', _angka('${offday.length}', _ink)],
          ['Total PC Closing', _angka('${closing.length}', _hijau)],
          ['Total PC Nosell', _angka('${nosell.length}', nosell.isEmpty ? _ink : _merah)],
          ['PC Under 10 Unit', _angka('${under10.length}', under10.isEmpty ? _ink : _merah)],
          ['PC 0 Unit', _angka('${nol.length}', nol.isEmpty ? _ink : _merah)],
        ], lebar: const {0: FlexColumnWidth(2), 1: FlexColumnWidth(1)}),
        _judul('2', 'PENCAPAIAN & ESTIMASI AREA'),
        _tabel([
          ['Kategori', 'Capai', 'Target', '%', 'Estimasi', '% Est'],
          _barisCapai('Unit', toNum(b['unit']), toNum(t['unit']), unit),
          _barisCapai('Value', toNum(b['value']), toNum(t['value']), rupiahSingkatLaporan),
          _barisCapai('IoT', toNum(b['iot']), toNum(t['iot']), unit),
          _barisCapai('Tipe Fokus', toNum(b['fokus']), toNum(t['fokus']), unit),
        ], lebar: const {0: FlexColumnWidth(1.3)}),
        _judul('3', 'RENO 17 SERIES (PRODUK FOKUS)'),
        _tabel([
          ['Kategori', 'Capai', 'Target', '%', 'Estimasi', '% Est'],
          _barisCapai('PO', toNum(r['po_bulan']), toNum(t['po']), unit),
          _barisCapai('Sell out', toNum(r['so_bulan']), toNum(t['reno17']), unit),
        ], lebar: const {0: FlexColumnWidth(1.3)}),
        if (varian.isNotEmpty) ...[
          const SizedBox(height: 6),
          _tabel([
            ['PO per varian', 'Hari ini', 'Bulan ini'],
            for (final v in varian) ['${v['varian']}\n${v['warna']}', angka(toNum(v['hari'])), angka(toNum(v['bulan']))],
          ], lebar: const {0: FlexColumnWidth(2.4)}),
        ],
        if (perSales.isNotEmpty) ...[
          const SizedBox(height: 6),
          _tabel([
            ['Area · Sales', 'PO', '% PO', 'Sell out', '% SO'],
            for (final s in perSales)
              [
                '${s['area']}\n${s['sales'] ?? '-'}',
                angka(toNum(s['po'])),
                _pct(toNum(s['po']), toNum(s['target_po'])),
                angka(toNum(s['so'])),
                _pct(toNum(s['so']), toNum(s['target_so'])),
              ],
          ], lebar: const {0: FlexColumnWidth(2)}),
        ],
        _judul('4', 'PC NOSELL HARI INI PER AREA SALES'),
        _perArea(nosell),
        _judul('5', 'PC 0 UNIT PER AREA SALES'),
        _perArea(nol),
        _judul('6', 'PC UNDER 10 UNIT PER AREA SALES'),
        _perArea(under10, denganUnit: true),
        Container(
          margin: const EdgeInsets.only(top: 12),
          color: const Color(0xFFF1F4F8),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Text('Daily Report LKA · dibuat ${tglJamId(wibNow())} WIB', style: const TextStyle(color: _muted, fontSize: 10)),
        ),
      ]),
    );
  }
}

/// Rupiah ringkas untuk tabel laporan: 45,2 jt / 1,25 M.
String rupiahSingkatLaporan(num v) {
  String f(double x, int d) => x.toStringAsFixed(d).replaceAll('.', ',').replaceAll(RegExp(r',0+$'), '');
  if (v.abs() >= 1e9) return '${f(v / 1e9, 2)} M';
  if (v.abs() >= 1e6) return '${f(v / 1e6, 1)} jt';
  return angka(v);
}
