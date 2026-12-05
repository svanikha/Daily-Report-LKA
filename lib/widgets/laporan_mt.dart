import 'package:flutter/material.dart';

import '../bahasa.dart';
import '../data/lka.dart';
import '../utils.dart';
import 'laporan_gambar.dart';

/// Data laporan MT (rekap semua area per PIC Trainer) dari beranda cakupan semua area.
class DataLaporanMt {
  final String nama;
  final DateTime tanggal;
  final HariKerja hk;
  final Map<String, dynamic> reno17;
  final List<Map<String, dynamic>> pcs;
  final List<Map<String, dynamic>> perSales;
  const DataLaporanMt({
    required this.nama,
    required this.tanggal,
    required this.hk,
    required this.reno17,
    required this.pcs,
    required this.perSales,
  });

  /// Nama Sales -> nama Trainer (dari peringkat Sales).
  String trainerDari(Map<String, dynamic> pc) {
    for (final s in perSales) {
      if (s['sales'] != null && s['sales'] == pc['sales']) return '${s['trainer'] ?? 'TANPA TRAINER'}';
    }
    return 'TANPA TRAINER';
  }
}

class LaporanMtCard extends StatelessWidget {
  final DataLaporanMt data;
  const LaporanMtCard({super.key, required this.data});

  @override
  Widget build(BuildContext context) => KartuLaporanGambar(
        judul: bi('Laporan MT (semua area)', 'MT 报告（全部区域）'),
        sub: bi('Gambar: rekap per Trainer, izin & nosell, PC 0/<5/<10 unit, produktivitas area, Reno 17',
            '图片（印尼语，供团队分享）：各培训师汇总、请假与未销售、PC 0/<5/<10 台、区域生产率、Reno 17'),
        icon: Icons.summarize,
        halaman: (_) => LaporanGambarScreen(
          judul: bi('Laporan MT', 'MT 报告'),
          namaFile: 'LaporanMT_${ymd(data.tanggal)}.png',
          teksBagikan: 'Laporan MT semua area · ${hariTglId(data.tanggal)}',
          gambar: _GambarMt(d: data),
        ),
      );
}

class _GambarMt extends StatelessWidget {
  final DataLaporanMt d;
  const _GambarMt({required this.d});

  @override
  Widget build(BuildContext context) {
    final pcs = d.pcs;
    bool masuk(Map<String, dynamic> p) => p['libur'] == null;
    bool izin(Map<String, dynamic> p) => p['libur'] == 'izin' || p['libur'] == 'sakit';
    bool offday(Map<String, dynamic> p) => p['libur'] != null && !izin(p);
    bool closing(Map<String, dynamic> p) => masuk(p) && toNum(p['unit_hari']) + toNum(p['iot_hari']) > 0;
    bool nosell(Map<String, dynamic> p) => masuk(p) && p['nosell_hari'] == true;
    num unit(Map<String, dynamic> p) => toNum(p['unit']);

    // Kelompok per Trainer
    final perTrainer = <String, List<Map<String, dynamic>>>{};
    for (final p in pcs) {
      perTrainer.putIfAbsent(d.trainerDari(p), () => []).add(p);
    }
    final trainers = perTrainer.keys.toList()..sort((a, b) => a == 'TANPA TRAINER' ? 1 : (b == 'TANPA TRAINER' ? -1 : a.compareTo(b)));
    int n(List<Map<String, dynamic>> l, bool Function(Map<String, dynamic>) f) => l.where(f).length;

    Map<String, List<String>> namaPer(bool Function(Map<String, dynamic>) f, {bool status = false}) {
      final g = <String, List<String>>{};
      for (final t in trainers) {
        for (final p in perTrainer[t]!.where(f)) {
          g.putIfAbsent(t, () => []).add('${p['pc']} (${p['toko']})${status ? ' · ${labelLibur('${p['libur']}')}' : ''}');
        }
      }
      return g;
    }

    // Produktivitas per area
    final perArea = <String, List<Map<String, dynamic>>>{};
    for (final p in pcs) {
      perArea.putIfAbsent('${p['area'] ?? '-'}', () => []).add(p);
    }
    final areas = perArea.keys.toList()
      ..sort((a, b) {
        final ua = perArea[a]!.fold<num>(0, (s, p) => s + unit(p)) / perArea[a]!.length;
        final ub = perArea[b]!.fold<num>(0, (s, p) => s + unit(p)) / perArea[b]!.length;
        return ub.compareTo(ua);
      });

    final tot = pcs;
    final r = d.reno17;
    return bingkaiLaporan(
      label: 'LAPORAN MT · SEMUA AREA',
      nama: d.nama.toUpperCase(),
      sub: '${hariTglId(d.tanggal)} · Timegone ${d.hk.timegoneText} · ${pcs.length} PC',
      isi: [
        judulLaporan('1', 'REKAP PC PER PIC TRAINER (HARI INI)'),
        tabelLaporan([
          ['Trainer', 'PC', 'Masuk', 'Offday', 'Izin', 'Closing', 'Nosell'],
          for (final t in trainers)
            [
              t,
              '${perTrainer[t]!.length}',
              '${n(perTrainer[t]!, masuk)}',
              '${n(perTrainer[t]!, offday)}',
              '${n(perTrainer[t]!, izin)}',
              angkaLaporan('${n(perTrainer[t]!, closing)}', lgHijau),
              angkaLaporan('${n(perTrainer[t]!, nosell)}', n(perTrainer[t]!, nosell) > 0 ? lgMerah : lgInk),
            ],
          ['TOTAL', '${tot.length}', '${n(tot, masuk)}', '${n(tot, offday)}', '${n(tot, izin)}', '${n(tot, closing)}', '${n(tot, nosell)}'],
        ], lebar: const {0: FlexColumnWidth(2.2)}, totalTerakhir: true),
        judulLaporan('2', 'PC IZIN / SAKIT HARI INI'),
        daftarNamaLaporan(namaPer(izin, status: true)),
        judulLaporan('3', 'PC NOSELL HARI INI'),
        daftarNamaLaporan(namaPer(nosell)),
        judulLaporan('4', 'KLASIFIKASI UNIT PC BULAN INI'),
        tabelLaporan([
          ['Trainer', 'PC 0 Unit', 'PC < 5 Unit', 'PC < 10 Unit'],
          for (final t in trainers)
            [
              t,
              angkaLaporan('${n(perTrainer[t]!, (p) => unit(p) == 0)}', lgMerah),
              angkaLaporan('${n(perTrainer[t]!, (p) => unit(p) > 0 && unit(p) < 5)}', lgMerah),
              angkaLaporan('${n(perTrainer[t]!, (p) => unit(p) >= 5 && unit(p) < 10)}', lgInk),
            ],
          [
            'TOTAL',
            '${n(tot, (p) => unit(p) == 0)}',
            '${n(tot, (p) => unit(p) > 0 && unit(p) < 5)}',
            '${n(tot, (p) => unit(p) >= 5 && unit(p) < 10)}',
          ],
        ], lebar: const {0: FlexColumnWidth(2.2)}, totalTerakhir: true),
        const Padding(
          padding: EdgeInsets.fromLTRB(14, 4, 14, 0),
          child: Text('< 5 unit = 1–4 unit; < 10 unit = 5–9 unit (unit All Type bulan ini).',
              style: TextStyle(fontSize: 10, color: lgMuted)),
        ),
        judulLaporan('5', 'PRODUKTIVITAS AREA'),
        tabelLaporan([
          ['Area', 'PC', 'Unit', 'Unit/PC', 'Closing hari ini'],
          for (final a in areas)
            [
              a,
              '${perArea[a]!.length}',
              angka(perArea[a]!.fold<num>(0, (s, p) => s + unit(p))),
              (perArea[a]!.fold<num>(0, (s, p) => s + unit(p)) / perArea[a]!.length).toStringAsFixed(1),
              '${n(perArea[a]!, closing)}/${n(perArea[a]!, masuk)}',
            ],
          [
            'TOTAL',
            '${tot.length}',
            angka(tot.fold<num>(0, (s, p) => s + unit(p))),
            tot.isEmpty ? '-' : (tot.fold<num>(0, (s, p) => s + unit(p)) / tot.length).toStringAsFixed(1),
            '${n(tot, closing)}/${n(tot, masuk)}',
          ],
        ], lebar: const {0: FlexColumnWidth(1.8)}, totalTerakhir: true),
        judulLaporan('6', 'PENCAPAIAN RENO 17 SERIES (BULAN INI)'),
        tabelLaporan([
          ['Trainer', 'Total PO', 'Pickup', 'PC ada PO', 'PC 0 PO', 'PC Closing', 'PC Nosell'],
          for (final t in trainers)
            [
              t,
              angka(perTrainer[t]!.fold<num>(0, (s, p) => s + toNum(p['po']))),
              angka(perTrainer[t]!.fold<num>(0, (s, p) => s + toNum(p['reno17']))),
              angkaLaporan('${n(perTrainer[t]!, (p) => toNum(p['po']) > 0)}', lgHijau),
              angkaLaporan('${n(perTrainer[t]!, (p) => toNum(p['po']) == 0)}', lgMerah),
              angkaLaporan('${n(perTrainer[t]!, (p) => toNum(p['reno17']) > 0)}', lgHijau),
              angkaLaporan('${n(perTrainer[t]!, (p) => toNum(p['reno17']) == 0)}', lgMerah),
            ],
          [
            'TOTAL',
            angka(toNum(r['po_bulan'])),
            angka(toNum(r['so_bulan'])),
            '${n(tot, (p) => toNum(p['po']) > 0)}',
            '${n(tot, (p) => toNum(p['po']) == 0)}',
            '${n(tot, (p) => toNum(p['reno17']) > 0)}',
            '${n(tot, (p) => toNum(p['reno17']) == 0)}',
          ],
        ], lebar: const {0: FlexColumnWidth(2.2)}, totalTerakhir: true),
        const Padding(
          padding: EdgeInsets.fromLTRB(14, 4, 14, 0),
          child: Text('Pickup = sell out Reno 17 Series. Closing/Nosell Reno 17 = PC yang sudah/belum menjual Reno 17 bulan ini.',
              style: TextStyle(fontSize: 10, color: lgMuted)),
        ),
      ],
    );
  }
}
