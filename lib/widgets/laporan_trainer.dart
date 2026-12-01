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
          subtitle: const Text('Gambar: pencapaian, estimasi, klasifikasi PC, Reno 17 Series'),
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
        text: 'Laporan Trainer ${d.nama} · ${hariTgl(d.tanggal)}',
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

  Widget _judul(String t) => Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
        child: Text(t, style: const TextStyle(color: renoBlue, fontSize: 11.5, fontWeight: FontWeight.bold, letterSpacing: 1)),
      );

  /// Tabel rapi: baris pertama = judul kolom. [kanan] = indeks kolom rata kanan.
  Widget _tabel(List<List<Object>> rows, {Map<int, TableColumnWidth>? lebar, Set<int> kanan = const {}}) {
    TableRow row(List<Object> r, bool head) => TableRow(
          decoration: BoxDecoration(color: head ? _head : null),
          children: [
            for (var i = 0; i < r.length; i++)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
                child: r[i] is Widget
                    ? r[i] as Widget
                    : Text('${r[i]}',
                        textAlign: kanan.contains(i) ? TextAlign.right : TextAlign.left,
                        style: TextStyle(fontSize: 11, color: _ink, fontWeight: head ? FontWeight.bold : FontWeight.normal)),
              ),
          ],
        );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Table(
        border: TableBorder.all(color: _garis, width: 0.8),
        columnWidths: lebar,
        defaultVerticalAlignment: TableCellVerticalAlignment.middle,
        children: [for (var i = 0; i < rows.length; i++) row(rows[i], i == 0)],
      ),
    );
  }

  Widget _angka(String t, Color c, {bool tebal = true}) =>
      Text(t, textAlign: TextAlign.right, style: TextStyle(fontSize: 11, color: c, fontWeight: tebal ? FontWeight.bold : null));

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
      return const Padding(
        padding: EdgeInsets.symmetric(horizontal: 14, vertical: 2),
        child: Text('Tidak ada', style: TextStyle(fontSize: 11, color: _hijau, fontWeight: FontWeight.w600)),
      );
    }
    final grup = <String, List<Map<String, dynamic>>>{};
    for (final p in pcs) {
      grup.putIfAbsent('${p['area'] ?? '-'} · ${p['sales'] ?? '-'}', () => []).add(p);
    }
    final kunci = grup.keys.toList()..sort();
    return _tabel([
      ['Area · Sales', 'PC', 'Nama PC (toko)'],
      for (final k in kunci)
        [
          k,
          '${grup[k]!.length}',
          grup[k]!.map((p) => '${p['pc']} (${p['toko']})${denganUnit ? ': ${angka(toNum(p['unit']))}u' : ''}').join('\n'),
        ],
    ], lebar: const {0: FlexColumnWidth(1.3), 1: FixedColumnWidth(30), 2: FlexColumnWidth(2.2)}, kanan: const {1});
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
    final perSales = asList(r['per_sales']);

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
            Text('${hariTgl(d.tanggal)} · Timegone ${d.hk.timegoneText}',
                style: const TextStyle(color: Colors.white, fontSize: 12)),
          ]),
        ),
        _judul('PENCAPAIAN & ESTIMASI AREA'),
        _tabel([
          ['', 'Capai', 'Target', '%', 'Estimasi', '% Est'],
          _barisCapai('Unit', toNum(b['unit']), toNum(t['unit']), unit),
          _barisCapai('Value', toNum(b['value']), toNum(t['value']), rupiahSingkatLaporan),
          _barisCapai('IoT', toNum(b['iot']), toNum(t['iot']), unit),
          _barisCapai('Tipe Fokus', toNum(b['fokus']), toNum(t['fokus']), unit),
        ], lebar: const {0: FlexColumnWidth(1.25)}, kanan: const {1, 2, 3, 4, 5}),
        _judul('KLASIFIKASI PC'),
        _tabel([
          ['Klasifikasi', 'Jumlah'],
          ['Total PC Masuk', '${masuk.length}'],
          ['Total PC Offday', '${offday.length}'],
          ['Total PC Closing', '${closing.length}'],
          ['Total PC Nosell', _angka('${nosell.length}', nosell.isEmpty ? _ink : _merah)],
          ['PC Under 10 Unit', _angka('${under10.length}', under10.isEmpty ? _ink : _merah)],
          ['PC 0 Unit', _angka('${nol.length}', nol.isEmpty ? _ink : _merah)],
        ], lebar: const {0: FlexColumnWidth(2), 1: FlexColumnWidth(1)}, kanan: const {1}),
        _judul('PC NOSELL HARI INI PER AREA SALES'),
        _perArea(nosell),
        _judul('PC UNDER 10 UNIT PER AREA SALES'),
        _perArea(under10, denganUnit: true),
        _judul('PC 0 UNIT PER AREA SALES'),
        _perArea(nol),
        _judul('RENO 17 SERIES (PRODUK FOKUS)'),
        _tabel([
          ['', 'Capai', 'Target', '%', 'Estimasi', '% Est'],
          _barisCapai('PO', toNum(r['po_bulan']), toNum(t['po']), unit),
          _barisCapai('Sell out', toNum(r['so_bulan']), toNum(t['reno17']), unit),
        ], lebar: const {0: FlexColumnWidth(1.25)}, kanan: const {1, 2, 3, 4, 5}),
        if (varian.isNotEmpty) ...[
          const SizedBox(height: 6),
          _tabel([
            ['PO per varian', 'Hari ini', 'Bulan ini'],
            for (final v in varian) ['${v['varian']} · ${v['warna']}', angka(toNum(v['hari'])), angka(toNum(v['bulan']))],
          ], lebar: const {0: FlexColumnWidth(2.4)}, kanan: const {1, 2}),
        ],
        if (perSales.isNotEmpty) ...[
          const SizedBox(height: 6),
          _tabel([
            ['Area · Sales', 'PO', '% PO', 'Sell out', '% SO'],
            for (final s in perSales)
              [
                '${s['area']} · ${s['sales'] ?? '-'}',
                angka(toNum(s['po'])),
                _pct(toNum(s['po']), toNum(s['target_po'])),
                angka(toNum(s['so'])),
                _pct(toNum(s['so']), toNum(s['target_so'])),
              ],
          ], lebar: const {0: FlexColumnWidth(2)}, kanan: const {1, 2, 3, 4}),
        ],
        Container(
          margin: const EdgeInsets.only(top: 12),
          color: const Color(0xFFF1F4F8),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Text('Daily Report LKA · dibuat ${tglJam(wibNow())} WIB', style: const TextStyle(color: _muted, fontSize: 10)),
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
