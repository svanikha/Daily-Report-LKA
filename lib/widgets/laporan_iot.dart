import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../bahasa.dart';
import '../data/lka.dart';
import '../utils.dart';
import 'laporan_gambar.dart';
import 'laporan_mt.dart' show statusLapor;

/// Laporan PIC IoT: susunan kategori sama dengan laporan MT, tetapi khusus penjualan IoT.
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

  static const tanpaTrainer = 'TANPA TRAINER';

  /// Nama Sales -> nama Trainer (dari peringkat Sales).
  String trainerDari(Map<String, dynamic> x) {
    for (final s in perSales) {
      if (s['sales'] != null && s['sales'] == x['sales']) return '${s['trainer'] ?? tanpaTrainer}';
    }
    return tanpaTrainer;
  }
}

class LaporanIotCard extends StatelessWidget {
  final DataLaporanIot data;
  const LaporanIotCard({super.key, required this.data});

  @override
  Widget build(BuildContext context) => KartuLaporanGambar(
        judul: bi('Laporan PIC IoT (semua area)', 'IoT 报告（全部区域）'),
        sub: bi('Gambar khusus IoT: rekap per Trainer, keaktifan laporan, PC belum jual IoT per area, klasifikasi, produktivitas, pencapaian, top PC',
            '仅 IoT 图片：各培训师汇总、报告活跃度、各区域未售 IoT 的 PC、分类、生产率、业绩、PC 排行'),
        icon: Icons.watch,
        halaman: (_) => _LaporanIotScreen(data: data),
      );
}

class _LaporanIotScreen extends StatefulWidget {
  final DataLaporanIot data;
  const _LaporanIotScreen({required this.data});

  @override
  State<_LaporanIotScreen> createState() => _LaporanIotScreenState();
}

class _LaporanIotScreenState extends State<_LaporanIotScreen> {
  late bool _zh = pakaiZh;

  @override
  Widget build(BuildContext context) {
    final d = widget.data;
    return LaporanGambarScreen(
      judul: bi('Laporan PIC IoT', 'IoT 报告'),
      namaFile: 'LaporanIoT_${ymd(d.tanggal)}${_zh ? '_ZH' : ''}.png',
      teksBagikan: _zh ? 'IoT 报告 · 全部区域 · ${ymd(d.tanggal)}' : 'Laporan IoT semua area · ${hariTglId(d.tanggal)}',
      aksi: [
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: SegmentedButton<bool>(
            showSelectedIcon: false,
            style: const ButtonStyle(visualDensity: VisualDensity.compact),
            segments: const [
              ButtonSegment(value: false, label: Text('ID')),
              ButtonSegment(value: true, label: Text('中文')),
            ],
            selected: {_zh},
            onSelectionChanged: (s) => setState(() => _zh = s.first),
          ),
        ),
      ],
      gambar: _GambarIot(d: d, zh: _zh),
    );
  }
}

class _GambarIot extends StatelessWidget {
  final DataLaporanIot d;
  final bool zh;
  const _GambarIot({required this.d, required this.zh});

  String t(String id, String cn) => zh ? cn : id;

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
    bool masuk(Map<String, dynamic> p) => p['libur'] == null;
    bool izin(Map<String, dynamic> p) => p['libur'] == 'izin' || p['libur'] == 'sakit';
    bool offday(Map<String, dynamic> p) => p['libur'] != null && !izin(p);
    num iot(Map<String, dynamic> p) => toNum(p['iot']);
    num iotHari(Map<String, dynamic> p) => toNum(p['iot_hari']);
    bool closingIot(Map<String, dynamic> p) => masuk(p) && iotHari(p) > 0;
    bool belumIot(Map<String, dynamic> p) => masuk(p) && iotHari(p) == 0;
    bool aktif(Map<String, dynamic> p) => masuk(p) && statusLapor(p) == 'aktif';
    bool kurang(Map<String, dynamic> p) => masuk(p) && statusLapor(p) == 'kurang';
    bool tidakAktif(Map<String, dynamic> p) => masuk(p) && statusLapor(p) == 'tidak';
    String namaTr(String tr) => tr == DataLaporanIot.tanpaTrainer ? t('TANPA TRAINER', '无培训师') : tr;
    String libur(String s) => zh ? (s == 'izin' ? '请假' : (s == 'sakit' ? '病假' : '休息')) : labelLibur(s);
    int n(List<Map<String, dynamic>> l, bool Function(Map<String, dynamic>) f) => l.where(f).length;
    num jml(List<Map<String, dynamic>> l, num Function(Map<String, dynamic>) f) => l.fold<num>(0, (s, p) => s + f(p));

    // Kelompok per Trainer
    final perTrainer = <String, List<Map<String, dynamic>>>{};
    for (final p in pcs) {
      perTrainer.putIfAbsent(d.trainerDari(p), () => []).add(p);
    }
    int urutTr(String a, String b) =>
        a == DataLaporanIot.tanpaTrainer ? 1 : (b == DataLaporanIot.tanpaTrainer ? -1 : a.compareTo(b));
    final trainers = perTrainer.keys.toList()..sort(urutTr);

    final izinPer = <String, List<String>>{};
    for (final tr in trainers) {
      for (final p in perTrainer[tr]!.where(izin)) {
        izinPer.putIfAbsent(namaTr(tr), () => []).add('${p['pc']} (${p['toko']}) · ${libur('${p['libur']}')}');
      }
    }

    // PC belum jual IoT hari ini per area Sales (jumlah saja)
    final perAreaSales = <String, List<Map<String, dynamic>>>{};
    for (final p in pcs) {
      perAreaSales.putIfAbsent('${p['area'] ?? '-'}\n${p['sales'] ?? '-'}', () => []).add(p);
    }
    final areaSales = perAreaSales.keys.toList()
      ..sort((a, b) {
        final c = n(perAreaSales[b]!, belumIot).compareTo(n(perAreaSales[a]!, belumIot));
        return c != 0 ? c : a.compareTo(b);
      });

    // Produktivitas IoT per area
    final perArea = <String, List<Map<String, dynamic>>>{};
    for (final p in pcs) {
      perArea.putIfAbsent('${p['area'] ?? '-'}', () => []).add(p);
    }
    num rataIot(List<Map<String, dynamic>> l) => l.isEmpty ? 0 : jml(l, iot) / l.length;
    final areas = perArea.keys.toList()..sort((a, b) => rataIot(perArea[b]!).compareTo(rataIot(perArea[a]!)));

    // Pencapaian
    final trainerCapai = [...d.perTrainer]..sort((a, b) => '${a['trainer']}'.compareTo('${b['trainer']}'));
    final sales = [...d.perSales]..sort((a, b) {
        num pc(Map<String, dynamic> x) => toNum(x['target_iot']) > 0 ? toNum(x['iot']) / toNum(x['target_iot']) : -1;
        return pc(b).compareTo(pc(a));
      });
    final top = [...pcs.where((p) => iot(p) > 0)]..sort((a, b) => iot(b).compareTo(iot(a)));

    final tot = pcs;
    final tanggal = zh ? DateFormat('yyyy年M月d日 EEEE', 'zh_CN').format(d.tanggal) : hariTglId(d.tanggal);
    Widget catatan(String s) => Padding(
          padding: const EdgeInsets.fromLTRB(14, 4, 14, 0),
          child: Text(s, style: const TextStyle(fontSize: 10, color: lgMuted)),
        );
    final hdrCapai = [t('Capai', '完成'), t('Target', '目标'), '%', t('Estimasi', '预估'), t('% Est', '预估 %')];

    return bingkaiLaporan(
      zh: zh,
      label: t('LAPORAN PIC IOT · SEMUA AREA', 'IoT 报告 · 全部区域'),
      nama: d.nama.toUpperCase(),
      sub: '$tanggal · ${t('Timegone', '时间进度')} ${d.hk.timegoneText} · ${pcs.length} PC',
      isi: [
        judulLaporan('1', t('REKAP PC IOT PER PIC TRAINER (HARI INI)', '各培训师 PC IoT 汇总（今日）')),
        tabelLaporan([
          [t('Trainer', '培训师'), 'PC', t('Masuk', '上班'), t('Offday', '休息'), t('Izin', '请假'), t('Jual IoT', '售出 IoT'), t('Belum IoT', '未售 IoT'), t('Unit IoT', 'IoT 台数')],
          for (final tr in trainers)
            [
              namaTr(tr),
              '${perTrainer[tr]!.length}',
              '${n(perTrainer[tr]!, masuk)}',
              '${n(perTrainer[tr]!, offday)}',
              '${n(perTrainer[tr]!, izin)}',
              angkaLaporan('${n(perTrainer[tr]!, closingIot)}', lgHijau),
              angkaLaporan('${n(perTrainer[tr]!, belumIot)}', n(perTrainer[tr]!, belumIot) > 0 ? lgMerah : lgInk),
              angka(jml(perTrainer[tr]!, iotHari)),
            ],
          [
            t('TOTAL', '合计'),
            '${tot.length}',
            '${n(tot, masuk)}',
            '${n(tot, offday)}',
            '${n(tot, izin)}',
            '${n(tot, closingIot)}',
            '${n(tot, belumIot)}',
            angka(jml(tot, iotHari)),
          ],
        ], lebar: const {0: FlexColumnWidth(2.2)}, totalTerakhir: true),
        catatan(t('Jual IoT = PC masuk yang menjual IoT hari ini. Belum IoT = PC masuk yang belum menjual IoT hari ini.',
            '售出 IoT = 今日上班并售出 IoT 的 PC。未售 IoT = 今日上班但尚未售出 IoT 的 PC。')),
        judulLaporan('2', t('KEAKTIFAN LAPORAN PC PER TRAINER (HARI INI)', '各培训师 PC 报告活跃度（今日）')),
        tabelLaporan([
          [t('Trainer', '培训师'), t('PC masuk', '上班 PC'), t('Aktif', '活跃'), t('Kurang aktif', '不够活跃'), t('Tidak aktif', '不活跃'), t('% Aktif', '活跃 %')],
          for (final tr in trainers)
            [
              namaTr(tr),
              '${n(perTrainer[tr]!, masuk)}',
              angkaLaporan('${n(perTrainer[tr]!, aktif)}', lgHijau),
              angkaLaporan('${n(perTrainer[tr]!, kurang)}', n(perTrainer[tr]!, kurang) > 0 ? const Color(0xFFE65100) : lgInk),
              angkaLaporan('${n(perTrainer[tr]!, tidakAktif)}', n(perTrainer[tr]!, tidakAktif) > 0 ? lgMerah : lgInk),
              pctLaporan(n(perTrainer[tr]!, aktif), n(perTrainer[tr]!, masuk)),
            ],
          [t('TOTAL', '合计'), '${n(tot, masuk)}', '${n(tot, aktif)}', '${n(tot, kurang)}', '${n(tot, tidakAktif)}', pctLaporan(n(tot, aktif), n(tot, masuk))],
        ], lebar: const {0: FlexColumnWidth(2.2)}, totalTerakhir: true),
        catatan(t(
            'Aktif = kirim laporan / input penjualan / update stok. Kurang aktif = hanya isi NOSELL. '
                'Tidak aktif = tidak membuka aplikasi sama sekali. PC offday / izin / sakit tidak dihitung.',
            '活跃 = 提交报告 / 录入销售 / 更新库存。不够活跃 = 仅填写未销售。不活跃 = 完全未打开应用。休息 / 请假 / 病假的 PC 不计入。')),
        judulLaporan('3', t('PC IZIN / SAKIT HARI INI', '今日请假 / 病假 PC')),
        daftarNamaLaporan(izinPer, kolom: t('Trainer', '培训师'), zh: zh),
        judulLaporan('4', t('PC BELUM JUAL IOT HARI INI PER AREA SALES', '各销售区域今日未售 IoT 的 PC')),
        tabelLaporan([
          [t('Area · Sales', '区域 · 销售'), t('PC masuk', '上班 PC'), t('Jual IoT', '售出 IoT'), t('Belum IoT', '未售 IoT')],
          for (final a in areaSales)
            [
              a,
              '${n(perAreaSales[a]!, masuk)}',
              angkaLaporan('${n(perAreaSales[a]!, closingIot)}', lgHijau),
              angkaLaporan('${n(perAreaSales[a]!, belumIot)}', n(perAreaSales[a]!, belumIot) > 0 ? lgMerah : lgHijau),
            ],
          [t('TOTAL', '合计'), '${n(tot, masuk)}', '${n(tot, closingIot)}', '${n(tot, belumIot)}'],
        ], lebar: const {0: FlexColumnWidth(2.2)}, totalTerakhir: true),
        judulLaporan('5', t('KLASIFIKASI IOT PC BULAN INI', '本月 PC IoT 台数分类')),
        tabelLaporan([
          [t('Trainer', '培训师'), t('PC 0 IoT', '0 台 PC'), t('PC < 3 IoT', '< 3 台 PC'), t('PC < 5 IoT', '< 5 台 PC'), t('PC ≥ 5 IoT', '≥ 5 台 PC')],
          for (final tr in trainers)
            [
              namaTr(tr),
              angkaLaporan('${n(perTrainer[tr]!, (p) => iot(p) == 0)}', lgMerah),
              angkaLaporan('${n(perTrainer[tr]!, (p) => iot(p) > 0 && iot(p) < 3)}', lgMerah),
              angkaLaporan('${n(perTrainer[tr]!, (p) => iot(p) >= 3 && iot(p) < 5)}', lgInk),
              angkaLaporan('${n(perTrainer[tr]!, (p) => iot(p) >= 5)}', lgHijau),
            ],
          [
            t('TOTAL', '合计'),
            '${n(tot, (p) => iot(p) == 0)}',
            '${n(tot, (p) => iot(p) > 0 && iot(p) < 3)}',
            '${n(tot, (p) => iot(p) >= 3 && iot(p) < 5)}',
            '${n(tot, (p) => iot(p) >= 5)}',
          ],
        ], lebar: const {0: FlexColumnWidth(2.2)}, totalTerakhir: true),
        catatan(t('< 3 IoT = 1–2 unit; < 5 IoT = 3–4 unit (unit IoT bulan ini).', '< 3 台 = 1–2 台；< 5 台 = 3–4 台（本月 IoT 台数）。')),
        judulLaporan('6', t('PRODUKTIVITAS IOT AREA', '区域 IoT 生产率')),
        tabelLaporan([
          [t('Area', '区域'), 'PC', t('IoT', 'IoT'), t('IoT/PC', 'IoT/PC'), t('Jual IoT hari ini', '今日售出 IoT')],
          for (final a in areas)
            [
              a,
              '${perArea[a]!.length}',
              angka(jml(perArea[a]!, iot)),
              rataIot(perArea[a]!).toStringAsFixed(1),
              '${n(perArea[a]!, closingIot)}/${n(perArea[a]!, masuk)}',
            ],
          [
            t('TOTAL', '合计'),
            '${tot.length}',
            angka(jml(tot, iot)),
            tot.isEmpty ? '-' : rataIot(tot).toStringAsFixed(1),
            '${n(tot, closingIot)}/${n(tot, masuk)}',
          ],
        ], lebar: const {0: FlexColumnWidth(1.8)}, totalTerakhir: true),
        judulLaporan('7', t('PENCAPAIAN & ESTIMASI IOT PER TRAINER (BULAN INI)', '各培训师 IoT 业绩与预估（本月）')),
        tabelLaporan([
          [t('Trainer', '培训师'), ...hdrCapai],
          for (final x in trainerCapai) _baris('${x['trainer'] ?? '-'}', toNum(x['iot']), toNum(x['target_iot'])),
          _baris(t('TOTAL', '合计'), toNum(d.bulan['iot']), toNum(d.target['iot'])),
        ], lebar: const {0: FlexColumnWidth(2)}, totalTerakhir: true),
        judulLaporan('7.1', t('PENCAPAIAN IOT PER AREA SALES', '各销售区域 IoT 业绩')),
        tabelLaporan([
          [t('Area · Sales', '区域 · 销售'), ...hdrCapai],
          for (final s in sales) _baris('${s['area'] ?? '-'}\n${s['sales'] ?? '-'}', toNum(s['iot']), toNum(s['target_iot'])),
        ], lebar: const {0: FlexColumnWidth(2)}),
        judulLaporan('8', t('TOP 10 PC IOT BULAN INI', '本月 IoT 前 10 名 PC')),
        tabelLaporan([
          ['#', t('PC (toko)', 'PC（门店）'), 'IoT', t('Target', '目标'), '%'],
          for (var i = 0; i < top.length && i < 10; i++)
            [
              '${i + 1}',
              '${top[i]['pc']}\n${top[i]['toko']}',
              angkaLaporan(angka(iot(top[i])), lgHijau),
              toNum(top[i]['target_iot']) > 0 ? angka(toNum(top[i]['target_iot'])) : '-',
              pctLaporan(iot(top[i]), toNum(top[i]['target_iot'])),
            ],
        ], lebar: const {0: FixedColumnWidth(28), 1: FlexColumnWidth(2.6)}),
      ],
    );
  }
}
