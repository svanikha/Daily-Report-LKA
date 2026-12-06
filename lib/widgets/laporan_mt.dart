import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../bahasa.dart';
import '../data/lka.dart';
import '../services/cache_data.dart';
import '../utils.dart';
import 'laporan_gambar.dart';
import 'widgets.dart';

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

  static const tanpaTrainer = 'TANPA TRAINER';

  /// Nama Sales -> nama Trainer (dari peringkat Sales). Dipakai untuk PC maupun toko (keduanya punya 'sales').
  String trainerDari(Map<String, dynamic> x) {
    for (final s in perSales) {
      if (s['sales'] != null && s['sales'] == x['sales']) return '${s['trainer'] ?? tanpaTrainer}';
    }
    return tanpaTrainer;
  }
}

/// Keaktifan laporan PC yang masuk kerja pada hari laporan:
///   'aktif'  = kirim laporan harian, input penjualan, atau update stok;
///   'kurang' = hanya menandai NOSELL;
///   'tidak'  = tidak membuka aplikasi sama sekali (tanpa laporan, penjualan, stok, maupun NOSELL).
String statusLapor(Map<String, dynamic> p) {
  final kirim = p['laporan_pada'] != null ||
      p['stok_hari'] == true ||
      toNum(p['unit_hari']) + toNum(p['iot_hari']) > 0;
  if (kirim) return 'aktif';
  if (p['nosell_hari'] == true) return 'kurang';
  return 'tidak';
}

class LaporanMtCard extends StatelessWidget {
  final DataLaporanMt data;
  const LaporanMtCard({super.key, required this.data});

  @override
  Widget build(BuildContext context) => KartuLaporanGambar(
        judul: bi('Laporan MT (semua area)', 'MT 报告（全部区域）'),
        sub: bi('Gambar: rekap per Trainer, laporan PC, NOSELL per area, PC 0/<5/<10 unit, produktivitas, MS Allbrand, Reno 17',
            '图片：各培训师汇总、PC 报告、各区域未销售、PC 0/<5/<10 台、生产率、全品牌 MS、Reno 17'),
        icon: Icons.summarize,
        halaman: (_) => _LaporanMtScreen(data: data),
      );
}

/// Layar laporan MT: memuat rekap MS Allbrand, lalu menampilkan gambar dalam bahasa Indonesia atau Mandarin.
class _LaporanMtScreen extends StatefulWidget {
  final DataLaporanMt data;
  const _LaporanMtScreen({required this.data});

  @override
  State<_LaporanMtScreen> createState() => _LaporanMtScreenState();
}

class _LaporanMtScreenState extends State<_LaporanMtScreen> {
  late bool _zh = pakaiZh;
  List<Map<String, dynamic>>? _ms;
  String? _msError;

  @override
  void initState() {
    super.initState();
    _muatMs();
  }

  Future<void> _muatMs() async {
    try {
      final r = asMap(await CacheData.rpc('ms_area', {'p_tanggal': ymd(widget.data.tanggal)}));
      if (mounted) setState(() => _ms = asList(r['toko']));
    } catch (e) {
      if (mounted) setState(() => _msError = errMsg(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.data;
    final siap = _ms != null || _msError != null;
    return LaporanGambarScreen(
      judul: bi('Laporan MT', 'MT 报告'),
      namaFile: 'LaporanMT_${ymd(d.tanggal)}${_zh ? '_ZH' : ''}.png',
      teksBagikan: _zh ? 'MT 报告 · 全部区域 · ${ymd(d.tanggal)}' : 'Laporan MT semua area · ${hariTglId(d.tanggal)}',
      siap: siap,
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
      gambar: siap
          ? _GambarMt(d: d, zh: _zh, ms: _ms ?? const [], msError: _msError)
          : const SizedBox(width: 400, height: 300, child: Center(child: CircularProgressIndicator())),
    );
  }
}

class _GambarMt extends StatelessWidget {
  final DataLaporanMt d;
  final bool zh;
  final List<Map<String, dynamic>> ms;
  final String? msError;
  const _GambarMt({required this.d, required this.zh, required this.ms, this.msError});

  String t(String id, String cn) => zh ? cn : id;

  @override
  Widget build(BuildContext context) {
    final pcs = d.pcs;
    bool masuk(Map<String, dynamic> p) => p['libur'] == null;
    bool izin(Map<String, dynamic> p) => p['libur'] == 'izin' || p['libur'] == 'sakit';
    bool offday(Map<String, dynamic> p) => p['libur'] != null && !izin(p);
    bool closing(Map<String, dynamic> p) => masuk(p) && toNum(p['unit_hari']) + toNum(p['iot_hari']) > 0;
    bool nosell(Map<String, dynamic> p) => masuk(p) && p['nosell_hari'] == true;
    bool aktif(Map<String, dynamic> p) => masuk(p) && statusLapor(p) == 'aktif';
    bool kurang(Map<String, dynamic> p) => masuk(p) && statusLapor(p) == 'kurang';
    bool tidakAktif(Map<String, dynamic> p) => masuk(p) && statusLapor(p) == 'tidak';
    num unit(Map<String, dynamic> p) => toNum(p['unit']);
    String namaTr(String tr) => tr == DataLaporanMt.tanpaTrainer ? t('TANPA TRAINER', '无培训师') : tr;
    String libur(String s) => zh ? (s == 'izin' ? '请假' : (s == 'sakit' ? '病假' : '休息')) : labelLibur(s);

    // Kelompok per Trainer
    final perTrainer = <String, List<Map<String, dynamic>>>{};
    for (final p in pcs) {
      perTrainer.putIfAbsent(d.trainerDari(p), () => []).add(p);
    }
    int urutTr(String a, String b) =>
        a == DataLaporanMt.tanpaTrainer ? 1 : (b == DataLaporanMt.tanpaTrainer ? -1 : a.compareTo(b));
    final trainers = perTrainer.keys.toList()..sort(urutTr);
    int n(List<Map<String, dynamic>> l, bool Function(Map<String, dynamic>) f) => l.where(f).length;

    final izinPer = <String, List<String>>{};
    for (final tr in trainers) {
      for (final p in perTrainer[tr]!.where(izin)) {
        izinPer.putIfAbsent(namaTr(tr), () => []).add('${p['pc']} (${p['toko']}) · ${libur('${p['libur']}')}');
      }
    }

    // NOSELL per area Sales (jumlah saja)
    final perAreaSales = <String, List<Map<String, dynamic>>>{};
    for (final p in pcs) {
      perAreaSales.putIfAbsent('${p['area'] ?? '-'}\n${p['sales'] ?? '-'}', () => []).add(p);
    }
    final areaSales = perAreaSales.keys.toList()
      ..sort((a, b) {
        final c = n(perAreaSales[b]!, nosell).compareTo(n(perAreaSales[a]!, nosell));
        return c != 0 ? c : a.compareTo(b);
      });

    // Produktivitas per area
    final perArea = <String, List<Map<String, dynamic>>>{};
    for (final p in pcs) {
      perArea.putIfAbsent('${p['area'] ?? '-'}', () => []).add(p);
    }
    num rataUnit(List<Map<String, dynamic>> l) => l.isEmpty ? 0 : l.fold<num>(0, (s, p) => s + unit(p)) / l.length;
    final areas = perArea.keys.toList()..sort((a, b) => rataUnit(perArea[b]!).compareTo(rataUnit(perArea[a]!)));

    // MS Allbrand per Trainer (hari ini & todate)
    final msTr = <String, List<Map<String, dynamic>>>{};
    for (final x in ms) {
      msTr.putIfAbsent(d.trainerDari(x), () => []).add(x);
    }
    final msTrainers = msTr.keys.toList()..sort(urutTr);
    // Tabel MS per brand (OPPO + setiap kompetitor): unit & % hari ini dan todate. Brand tanpa unit disembunyikan.
    Widget tabelMs(List<Map<String, dynamic>> l) {
      final hari = <String, num>{'OPPO': l.fold<num>(0, (s, x) => s + toNum(x['oppo_hari']))};
      final bulan = <String, num>{'OPPO': l.fold<num>(0, (s, x) => s + toNum(x['oppo_bulan']))};
      for (final x in l) {
        asMap(x['brand_hari']).forEach((b, v) => hari[b] = (hari[b] ?? 0) + toNum(v));
        asMap(x['brand_bulan']).forEach((b, v) => bulan[b] = (bulan[b] ?? 0) + toNum(v));
      }
      final totH = hari.values.fold<num>(0, (s, v) => s + v);
      final totB = bulan.values.fold<num>(0, (s, v) => s + v);
      final brand = {...hari.keys, ...bulan.keys}.where((b) => (hari[b] ?? 0) + (bulan[b] ?? 0) > 0).toList()
        ..sort((a, b) => (bulan[b] ?? 0).compareTo(bulan[a] ?? 0));
      String p(num v, num tot) => tot > 0 ? '${(v / tot * 100).toStringAsFixed(1)}%' : '-';
      Object sel(String b, String s) => b == 'OPPO' ? angkaLaporan(s, lgHijau) : s;
      return tabelLaporan([
        [t('Brand', '品牌'), t('Hari ini', '今日'), t('MS hari ini', '今日 MS'), t('Todate', '累计'), t('MS todate', '累计 MS')],
        for (final b in brand)
          [
            sel(b, b),
            sel(b, angka(hari[b] ?? 0)),
            sel(b, p(hari[b] ?? 0, totH)),
            sel(b, angka(bulan[b] ?? 0)),
            sel(b, p(bulan[b] ?? 0, totB)),
          ],
        [t('TOTAL', '合计'), angka(totH), totH > 0 ? '100%' : '-', angka(totB), totB > 0 ? '100%' : '-'],
      ], lebar: const {0: FlexColumnWidth(1.6)}, totalTerakhir: true);
    }

    String tokoIsi(List<Map<String, dynamic>> l) =>
        t('toko isi hari ini ${l.where((x) => x['terisi'] == true).length}/${l.length}',
            '今日已填门店 ${l.where((x) => x['terisi'] == true).length}/${l.length}');

    final tot = pcs;
    final r = d.reno17;
    final tanggal = zh ? DateFormat('yyyy年M月d日 EEEE', 'zh_CN').format(d.tanggal) : hariTglId(d.tanggal);
    Widget catatan(String s) => Padding(
          padding: const EdgeInsets.fromLTRB(14, 4, 14, 0),
          child: Text(s, style: const TextStyle(fontSize: 10, color: lgMuted)),
        );

    return bingkaiLaporan(
      zh: zh,
      label: t('LAPORAN MT · SEMUA AREA', 'MT 报告 · 全部区域'),
      nama: d.nama.toUpperCase(),
      sub: '$tanggal · ${t('Timegone', '时间进度')} ${d.hk.timegoneText} · ${pcs.length} PC',
      isi: [
        judulLaporan('1', t('REKAP PC PER PIC TRAINER (HARI INI)', '各培训师 PC 汇总（今日）')),
        tabelLaporan([
          [t('Trainer', '培训师'), 'PC', t('Masuk', '上班'), t('Offday', '休息'), t('Izin', '请假'), t('Closing', '成交'), t('Nosell', '未销售')],
          for (final tr in trainers)
            [
              namaTr(tr),
              '${perTrainer[tr]!.length}',
              '${n(perTrainer[tr]!, masuk)}',
              '${n(perTrainer[tr]!, offday)}',
              '${n(perTrainer[tr]!, izin)}',
              angkaLaporan('${n(perTrainer[tr]!, closing)}', lgHijau),
              angkaLaporan('${n(perTrainer[tr]!, nosell)}', n(perTrainer[tr]!, nosell) > 0 ? lgMerah : lgInk),
            ],
          [t('TOTAL', '合计'), '${tot.length}', '${n(tot, masuk)}', '${n(tot, offday)}', '${n(tot, izin)}', '${n(tot, closing)}', '${n(tot, nosell)}'],
        ], lebar: const {0: FlexColumnWidth(2.2)}, totalTerakhir: true),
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
          [
            t('TOTAL', '合计'),
            '${n(tot, masuk)}',
            '${n(tot, aktif)}',
            '${n(tot, kurang)}',
            '${n(tot, tidakAktif)}',
            pctLaporan(n(tot, aktif), n(tot, masuk)),
          ],
        ], lebar: const {0: FlexColumnWidth(2.2)}, totalTerakhir: true),
        catatan(t(
            'Aktif = kirim laporan / input penjualan / update stok. Kurang aktif = hanya isi NOSELL. '
                'Tidak aktif = tidak membuka aplikasi sama sekali. PC offday / izin / sakit tidak dihitung.',
            '活跃 = 提交报告 / 录入销售 / 更新库存。不够活跃 = 仅填写未销售。不活跃 = 完全未打开应用。休息 / 请假 / 病假的 PC 不计入。')),
        judulLaporan('3', t('PC IZIN / SAKIT HARI INI', '今日请假 / 病假 PC')),
        daftarNamaLaporan(izinPer, kolom: t('Trainer', '培训师'), zh: zh),
        judulLaporan('4', t('PC NOSELL HARI INI PER AREA SALES', '各销售区域今日未销售 PC')),
        tabelLaporan([
          [t('Area · Sales', '区域 · 销售'), t('PC masuk', '上班 PC'), t('PC nosell', '未销售 PC')],
          for (final a in areaSales)
            [
              a,
              '${n(perAreaSales[a]!, masuk)}',
              angkaLaporan('${n(perAreaSales[a]!, nosell)}', n(perAreaSales[a]!, nosell) > 0 ? lgMerah : lgHijau),
            ],
          [t('TOTAL', '合计'), '${n(tot, masuk)}', '${n(tot, nosell)}'],
        ], lebar: const {0: FlexColumnWidth(2.2)}, totalTerakhir: true),
        judulLaporan('5', t('KLASIFIKASI UNIT PC BULAN INI', '本月 PC 台数分类')),
        tabelLaporan([
          [t('Trainer', '培训师'), t('PC 0 Unit', '0 台 PC'), t('PC < 5 Unit', '< 5 台 PC'), t('PC < 10 Unit', '< 10 台 PC')],
          for (final tr in trainers)
            [
              namaTr(tr),
              angkaLaporan('${n(perTrainer[tr]!, (p) => unit(p) == 0)}', lgMerah),
              angkaLaporan('${n(perTrainer[tr]!, (p) => unit(p) > 0 && unit(p) < 5)}', lgMerah),
              angkaLaporan('${n(perTrainer[tr]!, (p) => unit(p) >= 5 && unit(p) < 10)}', lgInk),
            ],
          [
            t('TOTAL', '合计'),
            '${n(tot, (p) => unit(p) == 0)}',
            '${n(tot, (p) => unit(p) > 0 && unit(p) < 5)}',
            '${n(tot, (p) => unit(p) >= 5 && unit(p) < 10)}',
          ],
        ], lebar: const {0: FlexColumnWidth(2.2)}, totalTerakhir: true),
        catatan(t('< 5 unit = 1–4 unit; < 10 unit = 5–9 unit (unit All Type bulan ini).', '< 5 台 = 1–4 台；< 10 台 = 5–9 台（本月全机型台数）。')),
        judulLaporan('6', t('PRODUKTIVITAS AREA', '区域生产率')),
        tabelLaporan([
          [t('Area', '区域'), 'PC', t('Unit', '台数'), t('Unit/PC', '台/PC'), t('Closing hari ini', '今日成交')],
          for (final a in areas)
            [
              a,
              '${perArea[a]!.length}',
              angka(perArea[a]!.fold<num>(0, (s, p) => s + unit(p))),
              rataUnit(perArea[a]!).toStringAsFixed(1),
              '${n(perArea[a]!, closing)}/${n(perArea[a]!, masuk)}',
            ],
          [
            t('TOTAL', '合计'),
            '${tot.length}',
            angka(tot.fold<num>(0, (s, p) => s + unit(p))),
            tot.isEmpty ? '-' : rataUnit(tot).toStringAsFixed(1),
            '${n(tot, closing)}/${n(tot, masuk)}',
          ],
        ], lebar: const {0: FlexColumnWidth(1.8)}, totalTerakhir: true),
        judulLaporan('7', t('MS ALLBRAND SEMUA AREA', '全部区域全品牌市场份额 (MS)')),
        if (msError != null)
          catatan(t('MS Allbrand gagal dimuat: $msError', '全品牌 MS 加载失败：$msError'))
        else ...[
          tabelMs(ms),
          catatan('${tokoIsi(ms)}. ${t('MS = unit brand ÷ total unit semua brand (termasuk OPPO). Urut dari unit todate terbanyak.', 'MS = 品牌台数 ÷ 所有品牌总台数（含 OPPO）。按累计台数从多到少排序。')}'),
          for (var i = 0; i < msTrainers.length; i++) ...[
            judulLaporan('7.${i + 1}', '${t('MS ALLBRAND', '全品牌 MS')} · ${namaTr(msTrainers[i])}'),
            tabelMs(msTr[msTrainers[i]]!),
            catatan(tokoIsi(msTr[msTrainers[i]]!)),
          ],
        ],
        judulLaporan('8', t('PENCAPAIAN RENO 17 SERIES (BULAN INI)', 'RENO 17 系列业绩（本月）')),
        tabelLaporan([
          [t('Trainer', '培训师'), 'Total PO', t('Pickup', '提货'), t('PC ada PO', '有 PO 的 PC'), t('PC 0 PO', 'PO 为 0 的 PC'), t('PC Closing', '已成交 PC'), t('PC Nosell', '未销售 PC')],
          for (final tr in trainers)
            [
              namaTr(tr),
              angka(perTrainer[tr]!.fold<num>(0, (s, p) => s + toNum(p['po']))),
              angka(perTrainer[tr]!.fold<num>(0, (s, p) => s + toNum(p['reno17']))),
              angkaLaporan('${n(perTrainer[tr]!, (p) => toNum(p['po']) > 0)}', lgHijau),
              angkaLaporan('${n(perTrainer[tr]!, (p) => toNum(p['po']) == 0)}', lgMerah),
              angkaLaporan('${n(perTrainer[tr]!, (p) => toNum(p['reno17']) > 0)}', lgHijau),
              angkaLaporan('${n(perTrainer[tr]!, (p) => toNum(p['reno17']) == 0)}', lgMerah),
            ],
          [
            t('TOTAL', '合计'),
            angka(toNum(r['po_bulan'])),
            angka(toNum(r['so_bulan'])),
            '${n(tot, (p) => toNum(p['po']) > 0)}',
            '${n(tot, (p) => toNum(p['po']) == 0)}',
            '${n(tot, (p) => toNum(p['reno17']) > 0)}',
            '${n(tot, (p) => toNum(p['reno17']) == 0)}',
          ],
        ], lebar: const {0: FlexColumnWidth(2.2)}, totalTerakhir: true),
        catatan(t('Pickup = sell out Reno 17 Series. Closing/Nosell Reno 17 = PC yang sudah/belum menjual Reno 17 bulan ini.',
            '提货 = Reno 17 系列零售。成交/未销售 = 本月已/未销售 Reno 17 的 PC。')),
      ],
    );
  }
}
