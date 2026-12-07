import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../bahasa.dart';
import '../data/lka.dart';
import '../services/cache_data.dart';
import '../utils.dart';
import 'laporan_gambar.dart';
import 'widgets.dart';

/// Laporan PIC IoT: khusus penjualan IoT. PC closing IoT hari ini & todate, PC nosell IoT,
/// kategori IoT terjual, dan Watch 5 Series, per area Trainer lalu per area Sales.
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
        sub: bi('Gambar khusus IoT: PC closing & nosell IoT, kategori IoT terjual, Watch 5 Series · per area Trainer & Sales',
            '仅 IoT 图片：IoT 成交与未销售 PC、IoT 售出类别、Watch 5 系列 · 按培训师及销售区域'),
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
  Map<String, dynamic>? _x;
  String? _error;

  @override
  void initState() {
    super.initState();
    _muat();
  }

  Future<void> _muat() async {
    try {
      final r = asMap(await CacheData.rpc('laporan_iot', {'p_tanggal': ymd(widget.data.tanggal)}));
      if (mounted) setState(() => _x = r);
    } catch (e) {
      if (mounted) setState(() => _error = errMsg(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.data;
    final siap = _x != null || _error != null;
    return LaporanGambarScreen(
      judul: bi('Laporan PIC IoT', 'IoT 报告'),
      namaFile: 'LaporanIoT_${ymd(d.tanggal)}${_zh ? '_ZH' : ''}.png',
      teksBagikan: _zh ? 'IoT 报告 · 全部区域 · ${ymd(d.tanggal)}' : 'Laporan IoT semua area · ${hariTglId(d.tanggal)}',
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
          ? _GambarIot(d: d, zh: _zh, x: _x ?? const {}, error: _error)
          : const SizedBox(width: 400, height: 300, child: Center(child: CircularProgressIndicator())),
    );
  }
}

class _GambarIot extends StatelessWidget {
  final DataLaporanIot d;
  final bool zh;
  final Map<String, dynamic> x;
  final String? error;
  const _GambarIot({required this.d, required this.zh, required this.x, this.error});

  String t(String id, String cn) => zh ? cn : id;

  @override
  Widget build(BuildContext context) {
    // Gabungkan data kategori IoT & Watch 5 per PC (dari laporan_iot) ke baris PC beranda.
    final ext = <String, Map<String, dynamic>>{for (final e in asList(x['per_pc'])) '${e['pc_id']}': e};
    Map<String, dynamic> e(Map<String, dynamic> p) => ext['${p['pc_id']}'] ?? const {};
    final pcs = d.pcs;

    num iotHari(Map<String, dynamic> p) => toNum(p['iot_hari']);
    num iotBulan(Map<String, dynamic> p) => toNum(p['iot']);
    num w5Hari(Map<String, dynamic> p) => toNum(e(p)['watch5_hari']);
    num w5Bulan(Map<String, dynamic> p) => toNum(e(p)['watch5_bulan']);
    int n(List<Map<String, dynamic>> l, bool Function(Map<String, dynamic>) f) => l.where(f).length;
    num jml(List<Map<String, dynamic>> l, num Function(Map<String, dynamic>) f) => l.fold<num>(0, (s, p) => s + f(p));
    String namaTr(String tr) => tr == DataLaporanIot.tanpaTrainer ? t('TANPA TRAINER', '无培训师') : tr;

    // Kelompok per area Trainer & per area Sales
    final perTr = <String, List<Map<String, dynamic>>>{};
    final perSa = <String, List<Map<String, dynamic>>>{};
    for (final p in pcs) {
      perTr.putIfAbsent(d.trainerDari(p), () => []).add(p);
      perSa.putIfAbsent('${p['area'] ?? '-'}\n${p['sales'] ?? '-'}', () => []).add(p);
    }
    final trainers = perTr.keys.toList()
      ..sort((a, b) => a == DataLaporanIot.tanpaTrainer ? 1 : (b == DataLaporanIot.tanpaTrainer ? -1 : a.compareTo(b)));
    final sales = perSa.keys.toList()..sort();
    final grupTr = [for (final k in trainers) (namaTr(k), perTr[k]!)];
    final grupSa = [for (final k in sales) (k, perSa[k]!)];

    // Kategori IoT (grup produk), urut dari todate terbanyak
    num kat(Map<String, dynamic> p, String g, String kunci) => toNum(asMap(e(p)[kunci])[g]);
    final totKat = <String, num>{};
    for (final p in pcs) {
      asMap(e(p)['grup_bulan']).forEach((g, v) => totKat[g] = (totKat[g] ?? 0) + toNum(v));
    }
    final kategori = totKat.keys.where((g) => totKat[g]! > 0).toList()..sort((a, b) => totKat[b]!.compareTo(totKat[a]!));

    // 1 & 2: closing / nosell IoT hari ini & todate
    Widget tabelClosing(String kolom, List<(String, List<Map<String, dynamic>>)> grup) {
      List<Object> baris(String label, List<Map<String, dynamic>> l, {bool total = false}) {
        Object c(String s, Color w) => total ? s : angkaLaporan(s, w);
        final ch = n(l, (p) => iotHari(p) > 0), cb = n(l, (p) => iotBulan(p) > 0);
        return [
          label,
          '${l.length}',
          c('$ch', lgHijau),
          c('${l.length - ch}', l.length - ch > 0 ? lgMerah : lgInk),
          c('$cb', lgHijau),
          c('${l.length - cb}', l.length - cb > 0 ? lgMerah : lgInk),
          angka(jml(l, iotHari)),
          angka(jml(l, iotBulan)),
        ];
      }

      return tabelLaporan([
        [kolom, 'PC', t('Closing\nhari ini', '今日\n成交'), t('Nosell\nhari ini', '今日\n未销售'), t('Closing\ntodate', '累计\n成交'),
          t('Nosell\ntodate', '累计\n未销售'), t('Unit\nhari ini', '今日\n台数'), t('Unit\ntodate', '累计\n台数')],
        for (final g in grup) baris(g.$1, g.$2),
        baris(t('TOTAL', '合计'), pcs, total: true),
      ], lebar: const {0: FlexColumnWidth(2.2)}, totalTerakhir: true);
    }

    // 3 & 4: kategori IoT terjual — sel = todate (hari ini)
    Widget tabelKategori(String kolom, List<(String, List<Map<String, dynamic>>)> grup) {
      String sel(List<Map<String, dynamic>> l, String g) {
        final b = jml(l, (p) => kat(p, g, 'grup_bulan')), h = jml(l, (p) => kat(p, g, 'grup_hari'));
        if (b == 0) return '-';
        return h > 0 ? '${angka(b)} (+${angka(h)})' : angka(b);
      }

      return tabelLaporan([
        [kolom, for (final g in kategori) g, t('Total', '合计')],
        for (final gr in grup) [gr.$1, for (final g in kategori) sel(gr.$2, g), angkaLaporan(angka(jml(gr.$2, iotBulan)), lgHijau)],
        [t('TOTAL', '合计'), for (final g in kategori) sel(pcs, g), angka(jml(pcs, iotBulan))],
      ], lebar: const {0: FlexColumnWidth(2.2)}, totalTerakhir: true);
    }

    // 5 & 6: Watch 5 Series
    Widget tabelWatch(String kolom, List<(String, List<Map<String, dynamic>>)> grup) {
      List<Object> baris(String label, List<Map<String, dynamic>> l, {bool total = false}) {
        final cb = n(l, (p) => w5Bulan(p) > 0);
        Object c(String s, Color w) => total ? s : angkaLaporan(s, w);
        return [
          label,
          angka(jml(l, w5Hari)),
          c(angka(jml(l, w5Bulan)), lgHijau),
          c('${n(l, (p) => w5Hari(p) > 0)}', lgHijau),
          c('$cb', lgHijau),
          c('${l.length - cb}', l.length - cb > 0 ? lgMerah : lgInk),
        ];
      }

      return tabelLaporan([
        [kolom, t('Unit\nhari ini', '今日\n台数'), t('Unit\ntodate', '累计\n台数'), t('PC closing\nhari ini', '今日成交\nPC'),
          t('PC closing\ntodate', '累计成交\nPC'), t('PC 0\nWatch 5', 'Watch 5\n为 0 的 PC')],
        for (final g in grup) baris(g.$1, g.$2),
        baris(t('TOTAL', '合计'), pcs, total: true),
      ], lebar: const {0: FlexColumnWidth(2.2)}, totalTerakhir: true);
    }

    final w5Produk = asList(x['watch5_produk']);
    final tanggal = zh ? DateFormat('yyyy年M月d日 EEEE', 'zh_CN').format(d.tanggal) : hariTglId(d.tanggal);
    Widget catatan(String s) => Padding(
          padding: const EdgeInsets.fromLTRB(14, 4, 14, 0),
          child: Text(s, style: const TextStyle(fontSize: 10, color: lgMuted)),
        );
    final ketClosing = catatan(t(
        'Closing = PC yang sudah menjual IoT (hari ini / sejak tanggal 1). Nosell = PC yang belum menjual IoT.',
        '成交 = 已售出 IoT 的 PC（今日 / 自 1 日起）。未销售 = 尚未售出 IoT 的 PC。'));
    final ketKategori = catatan(t('Angka = unit todate, (+n) = terjual hari ini. Kategori = grup produk IoT.',
        '数字 = 累计台数，(+n) = 今日售出。类别 = IoT 产品组。'));

    return bingkaiLaporan(
      zh: zh,
      label: t('LAPORAN PIC IOT · SEMUA AREA', 'IoT 报告 · 全部区域'),
      nama: d.nama.toUpperCase(),
      sub: '$tanggal · ${t('Timegone', '时间进度')} ${d.hk.timegoneText} · ${pcs.length} PC',
      isi: [
        judulLaporan('1', t('PC CLOSING & NOSELL IOT PER AREA TRAINER', '各培训师区域 IoT 成交与未销售 PC')),
        tabelClosing(t('Trainer', '培训师'), grupTr),
        judulLaporan('2', t('PC CLOSING & NOSELL IOT PER AREA SALES', '各销售区域 IoT 成交与未销售 PC')),
        tabelClosing(t('Area · Sales', '区域 · 销售'), grupSa),
        ketClosing,
        if (error != null)
          catatan(t('Data kategori IoT & Watch 5 gagal dimuat: $error', 'IoT 类别与 Watch 5 数据加载失败：$error'))
        else ...[
          judulLaporan('3', t('KATEGORI IOT TERJUAL PER AREA TRAINER', '各培训师区域 IoT 售出类别')),
          if (kategori.isEmpty) catatan(t('Belum ada IoT terjual bulan ini.', '本月尚无 IoT 售出。')) else tabelKategori(t('Trainer', '培训师'), grupTr),
          judulLaporan('4', t('KATEGORI IOT TERJUAL PER AREA SALES', '各销售区域 IoT 售出类别')),
          if (kategori.isNotEmpty) ...[tabelKategori(t('Area · Sales', '区域 · 销售'), grupSa), ketKategori],
          judulLaporan('5', t('PENCAPAIAN WATCH 5 SERIES PER AREA TRAINER', '各培训师区域 Watch 5 系列业绩')),
          tabelWatch(t('Trainer', '培训师'), grupTr),
          judulLaporan('6', t('PENCAPAIAN WATCH 5 SERIES PER AREA SALES', '各销售区域 Watch 5 系列业绩')),
          tabelWatch(t('Area · Sales', '区域 · 销售'), grupSa),
          if (w5Produk.isEmpty)
            catatan(t('Produk Watch 5 Series belum ada penjualan / belum ditambahkan. Produk dengan nama "Watch 5" otomatis terhitung.',
                'Watch 5 系列产品尚无销售 / 尚未添加。名称含 "Watch 5" 的产品会自动计入。'))
          else ...[
            judulLaporan('6.1', t('WATCH 5 SERIES PER PRODUK', 'Watch 5 系列各产品')),
            tabelLaporan([
              [t('Produk', '产品'), t('Hari ini', '今日'), t('Todate', '累计')],
              for (final w in w5Produk) ['${w['produk']}', angka(toNum(w['hari'])), angkaLaporan(angka(toNum(w['bulan'])), lgHijau)],
              [
                t('TOTAL', '合计'),
                angka(w5Produk.fold<num>(0, (s, w) => s + toNum(w['hari']))),
                angka(w5Produk.fold<num>(0, (s, w) => s + toNum(w['bulan']))),
              ],
            ], lebar: const {0: FlexColumnWidth(2.6)}, totalTerakhir: true),
          ],
        ],
      ],
    );
  }
}
