import 'package:flutter/material.dart';

import '../bahasa.dart';
import '../data/lka.dart';
import '../utils.dart';
import 'laporan_gambar.dart';

/// Laporan PIC IoT: pencapaian IoT semua area / semua Trainer, berbentuk gambar.
class DataLaporanIot {
  final String nama;
  final DateTime tanggal;
  final HariKerja hk;
  final Map<String, dynamic> bulan;
  final Map<String, dynamic> target;
  final List<Map<String, dynamic>> pcs;
  final List<Map<String, dynamic>> perSales;
  final List<Map<String, dynamic>> perTrainer;
  const DataLaporanIot({
    required this.nama,
    required this.tanggal,
    required this.hk,
    required this.bulan,
    required this.target,
    required this.pcs,
    required this.perSales,
    required this.perTrainer,
  });
}

class LaporanIotCard extends StatelessWidget {
  final DataLaporanIot data;
  const LaporanIotCard({super.key, required this.data});

  @override
  Widget build(BuildContext context) => KartuLaporanGambar(
        judul: bi('Laporan PIC IoT (semua area)', 'IoT 报告（全部区域）'),
        sub: bi('Gambar: pencapaian & estimasi IoT per Trainer dan area Sales, IoT hari ini, top PC, PC 0 IoT',
            '图片（印尼语，供团队分享）：各培训师及销售区域 IoT 业绩与预估、今日 IoT、PC 排行、IoT 为 0 的 PC'),
        icon: Icons.watch,
        halaman: (_) => LaporanGambarScreen(
          judul: bi('Laporan PIC IoT', 'IoT 报告'),
          namaFile: 'LaporanIoT_${ymd(data.tanggal)}.png',
          teksBagikan: 'Laporan IoT semua area · ${hariTglId(data.tanggal)}',
          gambar: _GambarIot(d: data),
        ),
      );
}

class _GambarIot extends StatelessWidget {
  final DataLaporanIot d;
  const _GambarIot({required this.d});

  List<Object> _baris(String label, num capai, num target) {
    final est = d.hk.estimasi(capai);
    Color w(num a) => target <= 0 ? lgInk : (a / target * 100 >= d.hk.timegone ? lgHijau : lgMerah);
    return [
      label,
      angka(capai),
      target > 0 ? angka(target) : '-',
      angkaLaporan(pctLaporan(capai, target), w(capai)),
      angka(est.round()),
      angkaLaporan(pctLaporan(est, target), target > 0 && est >= target ? lgHijau : (target > 0 ? lgMerah : lgInk)),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final pcs = d.pcs;
    num iot(Map<String, dynamic> p) => toNum(p['iot']);
    final sales = [...d.perSales]..sort((a, b) {
        num pc(Map<String, dynamic> x) => toNum(x['target_iot']) > 0 ? toNum(x['iot']) / toNum(x['target_iot']) : -1;
        return pc(b).compareTo(pc(a));
      });
    final trainer = [...d.perTrainer]..sort((a, b) => '${a['trainer']}'.compareTo('${b['trainer']}'));
    final top = [...pcs.where((p) => iot(p) > 0)]..sort((a, b) => iot(b).compareTo(iot(a)));

    // PC 0 IoT per area Sales
    final nol = <String, List<String>>{};
    for (final p in pcs.where((p) => iot(p) == 0)) {
      nol.putIfAbsent('${p['area'] ?? '-'}\n${p['sales'] ?? '-'}', () => []).add('${p['pc']} (${p['toko']})');
    }
    // IoT hari ini per area Sales
    final hari = <String, List<Map<String, dynamic>>>{};
    for (final p in pcs) {
      hari.putIfAbsent('${p['area'] ?? '-'}', () => []).add(p);
    }
    final areaHari = hari.keys.toList()..sort();

    return bingkaiLaporan(
      label: 'LAPORAN PIC IOT · SEMUA AREA',
      nama: d.nama.toUpperCase(),
      sub: '${hariTglId(d.tanggal)} · Timegone ${d.hk.timegoneText}',
      isi: [
        judulLaporan('1', 'PENCAPAIAN & ESTIMASI IOT PER TRAINER'),
        tabelLaporan([
          ['Trainer', 'Capai', 'Target', '%', 'Estimasi', '% Est'],
          for (final t in trainer) _baris('${t['trainer'] ?? '-'}', toNum(t['iot']), toNum(t['target_iot'])),
          _baris('TOTAL', toNum(d.bulan['iot']), toNum(d.target['iot'])),
        ], lebar: const {0: FlexColumnWidth(2)}, totalTerakhir: true),
        judulLaporan('2', 'PENCAPAIAN IOT PER AREA SALES'),
        tabelLaporan([
          ['Area · Sales', 'Capai', 'Target', '%', 'Estimasi', '% Est'],
          for (final s in sales) _baris('${s['area'] ?? '-'}\n${s['sales'] ?? '-'}', toNum(s['iot']), toNum(s['target_iot'])),
        ], lebar: const {0: FlexColumnWidth(2)}),
        judulLaporan('3', 'IOT HARI INI PER AREA'),
        tabelLaporan([
          ['Area', 'IoT hari ini', 'PC jual IoT', 'PC 0 IoT bulan ini'],
          for (final a in areaHari)
            [
              a,
              angka(hari[a]!.fold<num>(0, (s, p) => s + toNum(p['iot_hari']))),
              angkaLaporan('${hari[a]!.where((p) => toNum(p['iot_hari']) > 0).length}', lgHijau),
              angkaLaporan('${hari[a]!.where((p) => iot(p) == 0).length}', lgMerah),
            ],
          [
            'TOTAL',
            angka(pcs.fold<num>(0, (s, p) => s + toNum(p['iot_hari']))),
            '${pcs.where((p) => toNum(p['iot_hari']) > 0).length}',
            '${pcs.where((p) => iot(p) == 0).length}',
          ],
        ], lebar: const {0: FlexColumnWidth(1.8)}, totalTerakhir: true),
        judulLaporan('4', 'TOP 10 PC IOT BULAN INI'),
        tabelLaporan([
          ['#', 'PC (toko)', 'IoT', 'Target', '%'],
          for (var i = 0; i < top.length && i < 10; i++)
            [
              '${i + 1}',
              '${top[i]['pc']}\n${top[i]['toko']}',
              angkaLaporan(angka(iot(top[i])), lgHijau),
              toNum(top[i]['target_iot']) > 0 ? angka(toNum(top[i]['target_iot'])) : '-',
              pctLaporan(iot(top[i]), toNum(top[i]['target_iot'])),
            ],
        ], lebar: const {0: FixedColumnWidth(28), 1: FlexColumnWidth(2.6)}),
        judulLaporan('5', 'PC 0 IOT BULAN INI PER AREA SALES'),
        daftarNamaLaporan(nol, kolom: 'Area · Sales'),
      ],
    );
  }
}
