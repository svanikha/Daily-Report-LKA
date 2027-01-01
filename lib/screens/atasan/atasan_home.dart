import 'package:flutter/material.dart';

import '../../bahasa.dart';
import '../../services/cache_data.dart';
import '../../data/lka.dart';
import '../../services/akun.dart';
import '../../services/session.dart';
import '../../services/update_service.dart';
import '../../utils.dart';
import '../../widgets/header_burgundy.dart';
import '../../widgets/beranda_cards.dart';
import '../../widgets/kalender_penjualan.dart';
import '../../widgets/kontribusi_bayar.dart';
import '../../widgets/kontribusi_kategori.dart';
import '../../widgets/kontribusi_tipe.dart';
import '../../widgets/pickers.dart';
import '../../widgets/sell_out_card.dart';
import '../../widgets/muat_saat_diketuk.dart';
import '../../widgets/widgets.dart';
import '../toko/hari_pc_view.dart';
import '../toko/penjualan_screen.dart';
import '../toko/stok_screen.dart';
import 'akun_pc_screen.dart';
import 'audit_screen.dart';
import 'brand_screen.dart';
import 'export_screen.dart';
import 'kpi_screen.dart';
import 'ms_area_screen.dart';
import 'offday_screen.dart';
import 'organisasi_screen.dart';
import 'produk_screen.dart';
import 'rekap_stok_screen.dart';
import 'riwayat_login_screen.dart';
import '../../widgets/lapor_nosell.dart';
import '../../widgets/laporan_iot.dart';
import '../../widgets/laporan_mt.dart';
import '../../widgets/laporan_trainer.dart';
import '../../widgets/pengumuman_card.dart';
import '../../widgets/reno17_heroes.dart';
import '../../widgets/produk_fokus_card.dart';
import 'storage_screen.dart';
import 'target_sales_screen.dart';
import 'target_screen.dart';
import 'toko_screen.dart';

/// Beranda MT, Trainer, dan Sales: pencapaian cakupan akun + menu kelola.
class AtasanHome extends StatefulWidget {
  const AtasanHome({super.key});

  @override
  State<AtasanHome> createState() => _AtasanHomeState();
}

/// Hemat kuota: data dimuat saat beranda dibuka, saat aplikasi dibuka lagi dari latar belakang,
/// dan saat tombol muat ulang / tarik-ke-bawah. Tidak ada muat ulang otomatis berkala.
class _AtasanHomeState extends State<AtasanHome> with WidgetsBindingObserver {
  int _tab = 0;
  DateTime _tanggal = wibToday();
  bool _loading = true;
  String? _error;
  Map<String, dynamic> _b = {};
  int _rev = 0;
  int _kalRev = 0; // naik hanya saat muat ulang manual, agar kalender tidak berkedip saat tanggal diketuk
  DateTime? _dimuat;

  /// MT bisa membuka beranda versi satu Trainer; MT / Trainer bisa membuka versi satu Sales.
  Map<String, dynamic>? _trainer;
  Map<String, dynamic>? _sales;

  Profile get me => Session.current!;
  Cakupan get _filter => Cakupan(
        trainerId: _trainer?['trainer_id'] as String?,
        salesId: _sales?['sales_id'] as String?,
      );

  /// Tampilan yang dipakai: 'mt', 'trainer', atau 'sales'
  String get _level => _sales != null ? 'sales' : (_trainer != null ? 'trainer' : (me.lihatSemua ? 'mt' : me.role));
  bool get _bisaKembali => _sales != null || _trainer != null;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    bahasaApp.addListener(_ubahBahasa);
    _load();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) UpdateService.check(context);
    });
  }

  void _ubahBahasa() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    bahasaApp.removeListener(_ubahBahasa);
    super.dispose();
  }

  /// Aplikasi dibuka lagi dari latar belakang: muat ulang (paling cepat sekali per 1 menit).
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || !mounted || _tab == 2) return;
    final d = _dimuat;
    if (d == null || DateTime.now().difference(d) > const Duration(minutes: 1)) _load();
  }

  /// Muat ulang manual / setelah data diubah: buang cache lalu ambil data baru dari server.
  Future<void> _segarkan() async {
    _kalRev++;
    await CacheData.bersihkan();
    await _load();
  }

  Future<void> _load() async {
    _dimuat = DateTime.now();
    setState(() {
      _loading = _b.isEmpty;
      _error = null;
    });
    try {
      _b = asMap(await CacheData.rpc('beranda', {'p_tanggal': ymd(_tanggal), ..._filter.params}));
    } catch (e) {
      _error = errMsg(e);
    }
    if (mounted) {
      setState(() {
        _loading = false;
        _rev++;
      });
    }
  }

  Future<void> _pickDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _tanggal,
      firstDate: DateTime(2026, 1, 1),
      lastDate: wibToday(),
      helpText: 'Tanggal',
    );
    if (d != null) {
      setState(() => _tanggal = dateOnly(d));
      _load();
    }
  }

  void _bukaSales(Map<String, dynamic>? s) {
    setState(() {
      _sales = s;
      _b = {};
    });
    _load();
  }

  void _bukaTrainer(Map<String, dynamic>? t) {
    setState(() {
      _trainer = t;
      _sales = null;
      _b = {};
    });
    _load();
  }

  /// Kembali satu tingkat: Sales -> Trainer (jika dibuka dari Trainer) -> beranda awal.
  void _kembali() {
    if (_sales != null) {
      _bukaSales(null);
    } else {
      _bukaTrainer(null);
    }
  }

  Future<void> _bukaPc(Map<String, dynamic> r) async {
    final pc = await PcDetailScreen.muat(context, '${r['pc_id']}', _tanggal);
    if (pc == null || !mounted) return;
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => PcDetailScreen(pc: pc)));
    _load();
  }

  Future<void> _bukaStok(Map<String, dynamic> t) async {
    final pc = PcHari(
      pcId: '',
      pcNama: '',
      storeId: toNum(t['store_id']).toInt(),
      toko: '${t['toko']}',
      areaId: toNum(t['area_id']).toInt(),
      area: '${t['area'] ?? ''}',
      tanggal: _tanggal,
    );
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => StokScreen(toko: pc)));
    _segarkan();
  }

  @override
  Widget build(BuildContext context) {
    final judulTab = [bi('Beranda', '首页'), bi('Laporan', '报告'), bi('Kelola', '管理')];
    return PopScope(
      canPop: !_bisaKembali || _tab == 2,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _kembali();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: _bisaKembali && _tab < 2 ? IconButton(icon: const Icon(Icons.arrow_back), onPressed: _kembali) : null,
          title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_tab == 2
                ? bi('Kelola', '管理')
                : '${judulTab[_tab]}${_sales != null ? ' · Sales ${_sales!['sales']}' : (_trainer != null ? ' · Trainer ${_trainer!['trainer']}' : '')}'),
            Text('${me.nama} · ${me.roleLabel} · ${me.cakupan}',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.normal)),
          ]),
          actions: [
            if (_tab < 2) ...[
              IconButton(onPressed: _pickDate, icon: const Icon(Icons.calendar_month), tooltip: bi('Pilih tanggal', '选择日期')),
              IconButton(onPressed: _segarkan, icon: const Icon(Icons.refresh), tooltip: bi('Muat ulang', '刷新')),
            ],
            const AkunMenuButton(),
          ],
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: (i) => setState(() => _tab = i),
          destinations: [
            NavigationDestination(icon: const Icon(Icons.dashboard), label: bi('Beranda', '首页')),
            NavigationDestination(icon: const Icon(Icons.assignment), label: bi('Laporan', '报告')),
            NavigationDestination(icon: const Icon(Icons.settings), label: bi('Kelola', '管理')),
          ],
        ),
        body: _tab == 2 ? _kelola() : _isi(laporan: _tab == 1),
      ),
    );
  }

  String get _judul => _sales != null
      ? 'area ${_sales!['area']}'
      : (_trainer != null ? 'Trainer ${_trainer!['trainer']}' : me.cakupan);

  /// Tambah penjualan untuk satu PC (koreksi oleh atasan): pilih PC, lalu buka penjualan hari ini.
  Future<void> _tambahPenjualan() async {
    final pcs = asList(_b['per_pc']);
    final p = await showSearchPicker(
      context,
      title: 'Tambah penjualan untuk PC',
      loader: () async => pcs,
      titleOf: (m) => '${m['pc']}',
      subtitleOf: (m) => '${m['toko']}',
    );
    if (p == null || !mounted) return;
    final pc = await PcDetailScreen.muat(context, '${p['pc_id']}', _tanggal);
    if (pc == null || !mounted) return;
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => PenjualanScreen(toko: pc)));
    _segarkan();
  }

  /// Riwayat penjualan cakupan beranda ini (per hari, per kategori tipe).
  Future<void> _riwayat(String tipe) async {
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => RiwayatPenjualanScreen(filter: _filter, tanggal: _tanggal, tipe: tipe, judul: _judul),
    ));
  }

  // ------------------------------------------------------------------
  Widget _isi({required bool laporan}) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) return ErrorRetry(error: _error!, onRetry: _load);
    final hk = HariKerja.dari(_tanggal);
    final hariIni = isSameDay(_tanggal, wibToday());
    final pcs = asList(_b['per_pc']);
    final perSales = asList(_b['per_sales']);
    final key = '${_filter.key}-${ymd(_tanggal)}-$_rev';
    final judul = _judul;

    final out = <Widget>[
      if (!laporan) HeaderBurgundy(judul: bi('Daily Report', '每日报告'), sub: namaBulan(_tanggal)),
      Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Text(hariTgl(_tanggal), style: const TextStyle(fontWeight: FontWeight.bold)),
      ),
    ];

    if (!laporan) {
      // ---------------- BERANDA: ringkasan pencapaian ----------------
      out.addAll([
        PengumumanCard(key: ValueKey('peng-${bahasaApp.value}')),
        ProdukFokusCard(
          fokus: asList(_b['fokus_list']),
          reno17: asMap(_b['reno17']),
          target: asMap(_b['target']),
          hk: hk,
          tanggal: _tanggal,
          onTapRiwayat: () => _riwayat('FOKUS'),
        ),
        UpdateDailyPcCard(pcs: pcs),
        Reno17HeroesCard(tanggal: _tanggal),
        TimegoneBar(hk: hk, tampilSisa: false),
        KalenderPenjualan(
          key: ValueKey('kal-${_filter.key}-$_kalRev'),
          rev: _rev,
          selected: _tanggal,
          filter: _filter,
          onSelect: (d) {
            setState(() => _tanggal = d);
            _load();
          },
        ),
        if (me.bolehUbah)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: OutlinedButton.icon(
            onPressed: pcs.isEmpty ? null : _tambahPenjualan,
            icon: const Icon(Icons.add_shopping_cart),
            label: Text(bi('Tambah / koreksi penjualan PC', '添加 / 修改 PC 销售')),
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(44)),
          ),
        ),
        SellOutCard(
          hari: asMap(_b['hari']),
          bulan: asMap(_b['bulan']),
          target: asMap(_b['target']),
          hk: hk,
          judul: judul,
          onTapHp: () => _riwayat('HP'),
          onTapIot: () => _riwayat('IOT'),
          onTapFokus: () => _riwayat('FOKUS'),
        ),
        MuatSaatDiketuk(
            id: 'atasan-kt',
            judul: bi('Kontribusi tipe', '机型贡献'),
            icon: Icons.donut_large,
            builder: (_) => KontribusiTipe(key: ValueKey('kt-$key'), filter: _filter, tanggal: _tanggal)),
        MuatSaatDiketuk(
            id: 'atasan-hpiot',
            judul: bi('Kontribusi HP & IoT', '手机与 IoT 贡献'),
            icon: Icons.pie_chart_outline,
            builder: (_) => KontribusiHpIot(key: ValueKey('hpiot-$key'), bulan: asMap(_b['bulan']))),
        MuatSaatDiketuk(
            id: 'atasan-kb',
            judul: bi('Kontribusi cara bayar', '付款方式贡献'),
            icon: Icons.payments,
            builder: (_) => KontribusiBayar(key: ValueKey('kb-$key'), filter: _filter, tanggal: _tanggal)),
        MuatSaatDiketuk(
            id: 'atasan-kk',
            judul: bi('Kontribusi kategori user', '用户类别贡献'),
            icon: Icons.groups,
            builder: (_) => KontribusiKategori(key: ValueKey('kk-$key'), filter: _filter, tanggal: _tanggal)),
      ]);
    } else {
      // ---------------- LAPORAN: pencapaian per Trainer / Sales / PC & status hari itu ----------------
      final peringkatSales = PeringkatCard(
        judul: bi('Peringkat Sales', '销售排名'),
        rows: perSales,
        hk: hk,
        namaKey: 'sales',
        idKey: 'sales_id',
        keterangan: (r) => '${r['area'] ?? ''} · ${r['toko']} ${bi('toko', '门店')} · ${r['pc']} PC'
            '${r['trainer'] != null && _level == 'mt' ? ' · Trainer ${r['trainer']}' : ''} · NOSELL ${r['nosell'] ?? 0} ${bi('hari', '天')}',
        onTap: _bukaSales,
      );
      final peringkatTrainer = PeringkatCard(
        judul: bi('Peringkat Trainer', '培训师排名'),
        rows: asList(_b['per_trainer']),
        hk: hk,
        namaKey: 'trainer',
        idKey: 'trainer_id',
        keterangan: (r) => 'Sales: ${r['sales'] ?? '-'} · ${r['toko']} ${bi('toko', '门店')} · ${r['pc']} PC · NOSELL ${r['nosell'] ?? 0} ${bi('hari', '天')}',
        onTap: _bukaTrainer,
      );
      out.addAll([
        // 1. Laporan gambar: hanya pemilik laporan (Trainer / PIC IoT / MT) dan MT.
        //    RGM, Asisten RGM, dan Manajer LKA tidak melihat laporan gambar.
        if (_level == 'mt' && (me.isPicIot || me.isMtUtama))
          LaporanIotCard(
            data: DataLaporanIot(
              nama: me.nama,
              tanggal: _tanggal,
              hk: hk,
              bulan: asMap(_b['bulan']),
              target: asMap(_b['target']),
              pcs: pcs,
              perSales: perSales,
              perTrainer: asList(_b['per_trainer']),
            ),
          ),
        if (_level == 'mt' && me.isMtUtama)
          LaporanMtCard(
            data: DataLaporanMt(
              nama: me.nama,
              tanggal: _tanggal,
              hk: hk,
              reno17: asMap(_b['reno17']),
              pcs: pcs,
              perSales: perSales,
            ),
          ),
        if (_level == 'trainer' && (me.isTrainer || me.isMtUtama))
          LaporanTrainerCard(
            data: DataLaporanTrainer(
              nama: _trainer != null ? '${_trainer!['trainer']}' : me.nama,
              tanggal: _tanggal,
              hk: hk,
              bulan: asMap(_b['bulan']),
              target: asMap(_b['target']),
              reno17: asMap(_b['reno17']),
              pcs: pcs,
            ),
          ),
        // 2. Rekap stok & DOS, lalu lapor PC NOSELL (Sales & Trainer), update stok, MS Allbrand
        if (!me.lihatSemua || _level == 'mt') _kartuRekapStok(),
        if (me.isTrainer || me.isSales) LaporNosellCard(pcs: pcs, tanggal: _tanggal, onSelesai: _segarkan),
        UpdateStokCard(data: asMap(_b['stok']), onTapToko: _bukaStok),
        Card(
          child: ListTile(
            leading: const Icon(Icons.pie_chart),
            title: Text(bi('MS Allbrand area', '区域全品牌市场份额 (MS)'), style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text(bi('Satu tabel: OPPO vs semua brand per toko · hari ini & todate', '一张表：各门店 OPPO 对比所有品牌 · 今日及累计')),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => MsAreaScreen(filter: _filter, tanggal: _tanggal, judul: judul),
            )),
          ),
        ),
        // 3. Pencapaian Trainer, Sales, PC
        if (_level == 'mt') peringkatTrainer,
        if (_level == 'mt' || _level == 'trainer') ...[
          peringkatSales,
          SebaranPcCard(pcs: pcs, onTapPc: _bukaPc),
        ],
        // 4. Produktivitas, total NOSELL, pencapaian & status PC
        ProduktivitasPcCard(pcs: pcs),
        if (_level == 'mt')
          NosellRekapCard(
            trainer: asList(_b['per_trainer']),
            sales: perSales,
            total: toNum(_b['nosell_total']),
            onTapTrainer: _bukaTrainer,
            onTapSales: _bukaSales,
          ),
        NosellPcCard(pcs: pcs, onTapPc: _bukaPc),
        PencapaianStatusPcCard(pcs: pcs, hk: hk, hariIni: hariIni, onTap: _bukaPc),
      ]);
    }
    return RefreshIndicator(onRefresh: _segarkan, child: ListView(padding: const EdgeInsets.all(12), children: out));
  }

  // ------------------------------------------------------------------
  Widget _kartuRekapStok() => Card(
        child: ListTile(
          leading: const Icon(Icons.inventory),
          title: Text(bi('Rekap stok & DOS', '库存与可售天数 (DOS)'), style: const TextStyle(fontWeight: FontWeight.bold)),
          subtitle: Text(bi('Stok semua area & per area Sales, berapa hari stok bertahan', '全部区域及各销售区域库存，可维持天数')),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => RekapStokScreen(tanggal: _tanggal))),
        ),
      );

  /// Manajer LKA: hanya melihat, tanpa menu pengaturan.
  Widget _kelolaManajer() {
    void go(Widget w) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => w));
    Widget item(IconData icon, String title, String sub, Widget page) => Card(
          child: ListTile(leading: Icon(icon), title: Text(title), subtitle: Text(sub), trailing: const Icon(Icons.chevron_right), onTap: () => go(page)),
        );
    return ListView(padding: const EdgeInsets.all(12), children: [
      InfoBanner(
          me.isPicIot
              ? bi('Akun PIC IoT untuk memantau semua area (tanpa mengubah data).', 'IoT 负责人账户可查看全部区域（不能修改数据）。')
              : bi('Akun Manajer LKA hanya untuk memantau. Semua data bisa dilihat; yang bisa diatur hanya Trainer, Sales & area.',
                  'LKA 经理账户仅用于监控。可查看全部数据；只能管理培训师、销售和区域。'),
          icon: Icons.visibility),
      SectionHeader(bi('Data', '数据')),
      item(Icons.inventory, bi('Rekap stok & DOS', '库存与可售天数 (DOS)'), bi('Stok semua area & per area Sales', '全部区域及各销售区域库存'),
          RekapStokScreen(tanggal: _tanggal)),
      item(Icons.account_tree, bi('Sales, Trainer & area', '销售、培训师与区域'),
          bi('Tambah/ubah Trainer & Sales, area Sales, penugasan Trainer → Sales', '添加/修改培训师与销售、销售区域、培训师 → 销售分配'),
          const OrganisasiScreen()),
      item(Icons.table_chart, bi('Export data Excel', '导出 Excel 数据'),
          bi('Ringkasan harian, penjualan, stok, MS, cek limit (semua area)', '每日汇总、销售、库存、MS、额度查询（全部区域）'), const ExportScreen()),
      item(Icons.manage_history, bi('Riwayat login Sales & Trainer', '销售与培训师登录记录'),
          bi('Status online, login terakhir, riwayat buka aplikasi', '在线状态、最近登录、打开应用记录'), const RiwayatLoginScreen()),
      item(Icons.history, bi('Riwayat perubahan', '修改记录'), bi('Produk, harga, KPI, dan target', '产品、价格、KPI 和目标'), const AuditScreen()),
      SectionHeader(bi('Akun', '账户')),
      if (me.lihatSemua)
        Card(
            child: ListTile(
                leading: const Icon(Icons.translate),
                title: Text(bi('Bahasa · 中文', '语言 · Bahasa')),
                subtitle: Text(bi('Bahasa Indonesia', '中文 (Mandarin)')),
                onTap: () => pilihBahasaDialog(context))),
      Card(child: ListTile(leading: const Icon(Icons.key), title: Text(bi('Ganti password', '修改密码')), onTap: () => changePasswordDialog(context))),
      Card(child: ListTile(leading: const Icon(Icons.logout), title: Text(bi('Keluar', '退出登录')), onTap: () => logout(context))),
      const SizedBox(height: 12),
      Center(child: Text('Daily Report LKA · ${bi('versi', '版本')} ${UpdateService.versionName}', style: Theme.of(context).textTheme.bodySmall)),
    ]);
  }

  Widget _kelola() {
    if (me.isManajer || me.isPicIot) return _kelolaManajer();
    void go(Widget w) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => w));
    Widget item(IconData icon, String title, String sub, Widget page) => Card(
          child: ListTile(
            leading: Icon(icon),
            title: Text(title),
            subtitle: Text(sub),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => go(page),
          ),
        );
    final cak = me.isMt ? bi('semua area', '全部区域') : (me.isTrainer ? 'area Sales yang kamu pegang' : 'area kamu');
    return ListView(padding: const EdgeInsets.all(12), children: [
      SectionHeader(bi('Data PC', 'PC 数据')),
      item(Icons.table_chart, bi('Export data Excel', '导出 Excel 数据'),
          bi('Ringkasan harian per toko & per PC, penjualan, stok, MS, cek limit ($cak)', '各门店及各 PC 每日汇总、销售、库存、MS、额度查询（$cak）'),
          const ExportScreen()),
      if (me.isMt)
        item(Icons.manage_history, bi('Riwayat login Sales & Trainer', '销售与培训师登录记录'),
            bi('Status online, login terakhir, riwayat buka aplikasi', '在线状态、最近登录、打开应用记录'), const RiwayatLoginScreen()),
      item(Icons.inventory, bi('Rekap stok & DOS', '库存与可售天数 (DOS)'),
          me.isMt ? bi('Stok semua area & per area Sales', '全部区域及各销售区域库存') : 'Stok & DOS $cak', RekapStokScreen(tanggal: _tanggal)),
      SectionHeader(bi('Pengaturan', '设置')),
      item(Icons.sell, bi('Produk HP & IoT', '手机与 IoT 产品'),
          me.isMt ? bi('List produk per area, tambah ke semua area', '各区域产品列表，可添加到全部区域') : 'List produk $cak', const ProdukScreen()),
      item(Icons.payments, bi('KPI & insentif', 'KPI 与奖金'),
          me.isMt
              ? bi('Atur KPI & insentif semua wilayah Trainer', '设置所有培训师区域的 KPI 与奖金')
              : (me.isTrainer ? 'Atur UMR, tier, potongan, bonus/denda, insentif wilayahmu' : 'Lihat aturan KPI per Trainer'),
          const KpiScreen()),
      item(Icons.flag, bi('Target bulanan', '月度目标'), bi('Target per toko dan per PC ($cak)', '各门店及各 PC 目标（$cak）'), const TargetScreen()),
      if (me.isMt || me.isTrainer)
        item(Icons.leaderboard, bi('Target Sales & Trainer', '销售与培训师目标'),
            bi('Target per Sales; target Trainer = gabungan Sales', '各销售目标；培训师目标 = 所辖销售合计'), const TargetSalesScreen()),
      item(Icons.event_busy, bi('Kehadiran PC', 'PC 出勤'), bi('Offday, izin, sakit PC ($cak)', 'PC 休息、请假、病假（$cak）'), const OffdayScreen()),
      item(Icons.store, bi('Toko', '门店'), bi('Tambah, ubah, nonaktifkan toko ($cak)', '添加、修改、停用门店（$cak）'), const TokoScreen()),
      item(Icons.manage_accounts, 'PC', bi('Tambah PC, tempatkan di toko, pindah, nonaktifkan, reset password', '添加 PC、分配门店、调动、停用、重置密码'),
          const AkunPcScreen()),
      if (me.isMt) ...[
        item(Icons.account_tree, bi('Sales, Trainer & area', '销售、培训师与区域'),
            bi('Akun Sales & Trainer, area Sales, penugasan Trainer → Sales', '销售与培训师账户、销售区域、培训师 → 销售分配'), const OrganisasiScreen()),
        item(Icons.pie_chart, bi('Brand MS Allbrand', '全品牌 MS 品牌'), bi('Daftar & urutan brand', '品牌列表与排序'), const BrandScreen()),
        item(Icons.storage, bi('Penyimpanan server', '服务器存储'), bi('Pemakaian storage & APK', '存储与 APK 使用情况'), const StorageScreen()),
      ],
      item(Icons.history, bi('Riwayat perubahan', '修改记录'),
          bi('Produk, harga, KPI, dan target: siapa, kapan, dari berapa ke berapa', '产品、价格、KPI 和目标：谁、何时、从多少改为多少'),
          const AuditScreen()),
      SectionHeader(bi('Akun', '账户')),
      if (me.lihatSemua)
        Card(
            child: ListTile(
                leading: const Icon(Icons.translate),
                title: Text(bi('Bahasa · 中文', '语言 · Bahasa')),
                subtitle: Text(bi('Bahasa Indonesia', '中文 (Mandarin)')),
                onTap: () => pilihBahasaDialog(context))),
      Card(child: ListTile(leading: const Icon(Icons.key), title: Text(bi('Ganti password', '修改密码')), onTap: () => changePasswordDialog(context))),
      Card(child: ListTile(leading: const Icon(Icons.logout), title: Text(bi('Keluar', '退出登录')), onTap: () => logout(context))),
      const SizedBox(height: 12),
      Center(child: Text('Daily Report LKA · ${bi('versi', '版本')} ${UpdateService.versionName}', style: Theme.of(context).textTheme.bodySmall)),
    ]);
  }
}

/// Detail satu PC untuk atasan (isi sama dengan beranda PC).
class PcDetailScreen extends StatelessWidget {
  final PcHari pc;
  const PcDetailScreen({super.key, required this.pc});

  /// Muat data PC (toko & area) lalu buat konteks PcHari.
  static Future<PcHari?> muat(BuildContext context, String pcId, DateTime tanggal) async {
    try {
      final p = asMap(await Session.db
          .from('profiles')
          .select('id,nama,store_id,stores(nama,area_id,areas(nama))')
          .eq('id', pcId)
          .single());
      final s = asMap(p['stores']);
      return PcHari(
        pcId: pcId,
        pcNama: '${p['nama']}',
        storeId: toNum(p['store_id']).toInt(),
        toko: '${s['nama'] ?? ''}',
        areaId: toNum(s['area_id']).toInt(),
        area: '${asMap(s['areas'])['nama'] ?? ''}',
        tanggal: tanggal,
      );
    } catch (e) {
      if (context.mounted) showErr(context, e);
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(pc.pcNama),
          Text('${pc.toko} · ${hariTgl(pc.tanggal)}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.normal)),
        ]),
      ),
      body: HariPcView(pc: pc, bagian: BagianPc.semua),
    );
  }
}
