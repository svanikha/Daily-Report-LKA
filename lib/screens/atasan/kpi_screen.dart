import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../services/session.dart';
import '../../utils.dart';
import '../../widgets/widgets.dart';

/// Jenis kolom di form edit.
enum _Tipe { teks, angka, desimal, pilihan, centang }

class _F {
  final String key;
  final String label;
  final _Tipe tipe;
  final bool wajib;
  final List<(String, String)> pilihan; // (nilai, label)
  final String? bantuan;
  const _F(this.key, this.label, this.tipe, {this.wajib = false, this.pilihan = const [], this.bantuan});
}

const _metrikList = [
  ('unit_hp', 'Unit HP'),
  ('value_hp', 'Value HP (Rp)'),
  ('unit_fokus', 'Unit semua tipe fokus'),
  ('unit_a7_reno', 'Unit A7 Pro + semua Reno Series'),
  ('unit_iot', 'Unit IoT'),
  ('unit_produk', 'Unit produk tertentu (isi filter nama)'),
  ('cek_limit', 'Jumlah cek limit (filter = nama leasing)'),
  ('unit_reno17', 'Unit sell out Reno 17 Series (filter = periode)'),
  ('unit_po', 'Unit PO Reno 17 Series (filter = periode)'),
  ('pc_bintang', 'PC Bintang: unit Reno 17 jika All Type ≥ filter'),
  ('unit_mingguan', 'Unit All Type per minggu (bonus weekly)'),
];

const _lainLabel = {
  'hp_lt2': 'HP lain < 2 jt',
  'hp_2to3': 'HP lain 2-3 jt',
  'hp_gt3': 'HP lain > 3 jt',
  'hp_reno': 'HP lain Reno Series',
  'hp_find': 'HP lain Find Series',
  'iot_lain': 'IoT lain (tidak ada di daftar)',
  'avanto_lt2': 'Avanto: harga < 2 jt',
  'avanto_2to5': 'Avanto: harga 2-5 jt',
  'avanto_gt5': 'Avanto: harga 5 jt ke atas',
  'po_reno17': 'Bonus PO Reno 17 Series (per unit PO)',
};

/// KPI & insentif per WILAYAH TRAINER per bulan: UMR, tier, potongan gaji, bonus & denda, insentif per produk.
/// Berlaku untuk semua area Sales yang dipegang Trainer itu. Diubah oleh Trainer pemilik wilayah dan MT;
/// Sales hanya melihat. Tab Tipe fokus: pilih produk fokus dari list produk + bonus per unit tiap tipe.
class KpiScreen extends StatefulWidget {
  const KpiScreen({super.key});

  @override
  State<KpiScreen> createState() => _KpiScreenState();
}

class _KpiScreenState extends State<KpiScreen> {
  Profile get me => Session.current!;
  List<Map<String, dynamic>> _trainers = []; // {id, nama, areas: [id]}
  String? _trainer;
  bool get _bisaUbah => _trainer != null && (me.isMt || (me.isTrainer && _trainer == me.id));
  bool get _kunci => _busy || !_bisaUbah;
  DateTime _bulan = monthStart();
  bool _loading = true;
  bool _busy = false;
  String? _error;

  // Data bulan terpilih
  bool _ada = false; // bulan ini punya aturan sendiri
  DateTime? _bulanAturan; // bulan aturan yang berlaku (bisa bulan sebelumnya)
  final _umr = TextEditingController();
  List<Map<String, dynamic>> _tier = [];
  List<Map<String, dynamic>> _potongan = [];
  List<Map<String, dynamic>> _aturan = [];
  List<Map<String, dynamic>> _produk = [];
  final Map<String, TextEditingController> _ins = {}; // kode produk -> nilai
  final Map<String, TextEditingController> _lain = {};
  List<Map<String, dynamic>> _areaUmr = []; // MT: UMR khusus area (mis. Sampit)
  final Map<String, String> _fokusKode = {}; // kode produk -> label tipe fokus
  final Map<String, TextEditingController> _bonusFokus = {}; // label tipe fokus -> bonus per unit

  String get _b => ymd(_bulan);

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void dispose() {
    _umr.dispose();
    for (final c in [..._ins.values, ..._lain.values, ..._bonusFokus.values]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _init() async {
    try {
      final areas = asList(await Session.db.rpc('area_saya'));
      final m = <String, Map<String, dynamic>>{};
      for (final a in areas) {
        if (a['trainer_id'] == null) continue;
        final t = m.putIfAbsent('${a['trainer_id']}', () => {'id': '${a['trainer_id']}', 'nama': a['trainer'], 'areas': <int>[]});
        (t['areas'] as List<int>).add(toNum(a['id']).toInt());
      }
      if (me.isTrainer) m.putIfAbsent(me.id, () => {'id': me.id, 'nama': me.nama, 'areas': <int>[]});
      _trainers = m.values.toList();
      _trainer = me.isTrainer ? me.id : (_trainers.isEmpty ? null : '${_trainers.first['id']}');
    } catch (e) {
      _error = errMsg(e);
    }
    await _load();
  }

  Future<void> _load() async {
    if (_trainer == null) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final db = Session.db;
      final a = _trainer!;
      final areaIds = (_trainers.firstWhere((t) => t['id'] == a)['areas'] as List<int>);
      final res = await Future.wait<dynamic>([
        db.from('kpi_gaji').select('bulan,umr').eq('trainer_id', a).lte('bulan', _b).order('bulan', ascending: false).limit(1),
        db.from('kpi_tier').select().eq('trainer_id', a).eq('bulan', _b).order('urutan').order('id'),
        db.from('kpi_potongan').select().eq('trainer_id', a).eq('bulan', _b).order('unit_min', ascending: false),
        db.from('kpi_aturan').select().eq('trainer_id', a).eq('bulan', _b).order('jenis').order('urutan').order('id'),
        db
            .from('products')
            .select('kode,tipe,nama,grup,fokus')
            .eq('aktif', true)
            .inFilter('area_id', areaIds.isEmpty ? [0] : areaIds)
            .order('tipe')
            .order('urutan')
            .order('nama'),
        db.from('insentif_produk').select('kode,nilai').eq('trainer_id', a).eq('bulan', _b),
        db.from('insentif_lain').select('kode,nilai').eq('trainer_id', a).eq('bulan', _b),
        db.from('kpi_fokus').select('fokus,nilai').eq('trainer_id', a).eq('bulan', _b),
        me.isMt ? db.from('areas').select('id,nama,umr').eq('aktif', true).order('nama') : Future.value(const []),
      ]);
      _areaUmr = asList(res[8]);
      final g = asList(res[0]);
      _bulanAturan = g.isEmpty ? null : parseDate('${g.first['bulan']}');
      _ada = _bulanAturan != null && isSameDay(_bulanAturan!, _bulan);
      _umr.text = g.isEmpty ? '' : '${toNum(g.first['umr']).toInt()}';
      _tier = asList(res[1]);
      _potongan = asList(res[2]);
      _aturan = asList(res[3]);
      _fokusKode.clear();
      for (final p in asList(res[4])) {
        if (p['fokus'] != null) _fokusKode.putIfAbsent('${p['kode']}', () => '${p['fokus']}');
      }
      final bonus = {for (final r in asList(res[7])) '${r['fokus']}': toNum(r['nilai']).toInt()};
      for (final c in _bonusFokus.values) {
        c.dispose();
      }
      _bonusFokus
        ..clear()
        ..addAll({for (final l in _fokusKode.values.toSet()) l: TextEditingController(text: '${bonus[l] ?? 0}')});
      final kodeAda = <String>{};
      _produk = [for (final p in asList(res[4])) if (kodeAda.add('${p['kode']}')) p];
      final ins = {for (final r in asList(res[5])) '${r['kode']}': toNum(r['nilai']).toInt()};
      final lain = {for (final r in asList(res[6])) '${r['kode']}': toNum(r['nilai']).toInt()};
      for (final c in [..._ins.values, ..._lain.values]) {
        c.dispose();
      }
      _ins
        ..clear()
        ..addAll({for (final p in _produk) '${p['kode']}': TextEditingController(text: '${ins['${p['kode']}'] ?? 0}')});
      _lain
        ..clear()
        ..addAll({for (final k in _lainLabel.keys) k: TextEditingController(text: '${lain[k] ?? 0}')});
    } catch (e) {
      _error = errMsg(e);
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _jalankan(Future<void> Function() aksi, String pesan) async {
    setState(() => _busy = true);
    try {
      await aksi();
      await _load();
      if (mounted) showMsg(context, pesan);
    } catch (e) {
      if (mounted) showErr(context, e);
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _salin() async {
    final dari = _bulanAturan;
    if (dari == null) return;
    final ok = await confirmDialog(context, 'Salin aturan ${namaBulan(dari)}?',
        'Semua aturan (UMR, tier, potongan, bonus, denda, insentif) ${namaBulan(dari)} disalin ke ${namaBulan(_bulan)} '
        'lalu bisa diubah. Aturan ${namaBulan(_bulan)} yang sudah ada akan diganti.',
        yes: 'Salin');
    if (!ok) return;
    await _jalankan(
      () => Session.db.rpc('salin_kpi', params: {'p_dari': ymd(dari), 'p_ke': _b, 'p_trainer': _trainer}),
      'Aturan ${namaBulan(_bulan)} siap diubah',
    );
  }

  void _gantiBulan(int n) {
    _bulan = DateTime(_bulan.year, _bulan.month + n, 1);
    _load();
  }

  // ------------------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 5,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('KPI & insentif'),
          bottom: const TabBar(isScrollable: true, tabs: [
            Tab(text: 'Gaji & tier'),
            Tab(text: 'Bonus & denda'),
            Tab(text: 'Insentif HP'),
            Tab(text: 'Insentif IoT'),
            Tab(text: 'Tipe fokus'),
          ]),
        ),
        body: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
            child: Row(children: [
              if (_trainers.length > 1)
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _trainer,
                    isDense: true,
                    decoration: const InputDecoration(labelText: 'Wilayah Trainer', isDense: true),
                    items: [
                      for (final t in _trainers) DropdownMenuItem(value: '${t['id']}', child: Text('${t['nama']}')),
                    ],
                    onChanged: (v) {
                      _trainer = v;
                      _load();
                    },
                  ),
                )
              else
                Expanded(
                    child: Text('Trainer ${_trainers.isEmpty ? '-' : _trainers.first['nama']}',
                        style: const TextStyle(fontWeight: FontWeight.bold))),
              IconButton(onPressed: () => _gantiBulan(-1), icon: const Icon(Icons.chevron_left)),
              Text(namaBulan(_bulan), style: const TextStyle(fontWeight: FontWeight.bold)),
              IconButton(onPressed: () => _gantiBulan(1), icon: const Icon(Icons.chevron_right)),
            ]),
          ),
          if (_busy) const LinearProgressIndicator(),
          if (!_loading && !_bisaUbah)
            const Padding(
              padding: EdgeInsets.fromLTRB(12, 8, 12, 0),
              child: InfoBanner('Hanya bisa dilihat. KPI & insentif diubah oleh Trainer pemilik wilayah atau MT.', icon: Icons.lock_outline),
            ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                    ? ErrorRetry(error: _error!, onRetry: _load)
                    : !_ada
                        ? _belumAda()
                        : TabBarView(children: [_tabGaji(), _tabAturan(), _tabInsentif('HP'), _tabInsentif('IOT'), _tabFokus()]),
          ),
        ]),
      ),
    );
  }

  Widget _belumAda() => ListView(padding: const EdgeInsets.all(16), children: [
        InfoBanner(
          _bulanAturan == null
              ? (_trainer == null
                  ? 'Belum ada Trainer di cakupan akun ini.'
                  : 'Trainer ini belum punya aturan KPI. Aturan awal dibuat otomatis saat Trainer ditambahkan.')
              : '${namaBulan(_bulan)} belum punya aturan sendiri. Estimasi gaji bulan ini memakai aturan ${namaBulan(_bulanAturan!)}.',
          icon: Icons.info_outline,
        ),
        if (_bulanAturan != null)
          FilledButton.icon(
            onPressed: _kunci ? null : _salin,
            icon: const Icon(Icons.copy_all),
            label: Text('Salin aturan ${namaBulan(_bulanAturan!)} ke ${namaBulan(_bulan)} untuk diubah'),
          ),
      ]);

  // ---------------------------- GAJI & TIER ---------------------------
  Widget _tabGaji() {
    return ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 32), children: [
      const SectionHeader('Basic salary (UMR)'),
      Row(children: [
        Expanded(
          child: TextField(
            controller: _umr,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: const InputDecoration(labelText: 'UMR', prefixText: 'Rp ', isDense: true),
          ),
        ),
        const SizedBox(width: 8),
        FilledButton(
          onPressed: _busy
              ? null
              : () => _jalankan(
                    () => Session.db.from('kpi_gaji').update({'umr': digitsOnly(_umr.text)}).eq('trainer_id', _trainer!).eq('bulan', _b),
                    'UMR tersimpan',
                  ),
          child: const Text('Simpan'),
        ),
      ]),
      if (me.isMt) ...[
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: _kunci ? null : _terapkanSemua,
          icon: const Icon(Icons.copy_all),
          label: Text('Terapkan aturan ${namaBulan(_bulan)} ini ke SEMUA Trainer'),
        ),
        const SectionHeader('UMR khusus area (kosong = pakai UMR di atas)'),
        const Text('Gaji 50% UMR (under 70 jt) ikut UMR area. Contoh Sampit 3.756.700 → 1.878.350.', style: TextStyle(fontSize: 12)),
        for (final ar in _areaUmr)
          Card(
            margin: const EdgeInsets.only(top: 4),
            child: ListTile(
              dense: true,
              title: Text('${ar['nama']}'),
              subtitle: Text(ar['umr'] == null ? 'Pakai UMR Trainer' : 'UMR ${rupiah(toNum(ar['umr']))}'),
              trailing: const Icon(Icons.edit, size: 18),
              onTap: _kunci ? null : () => _ubahUmrArea(ar),
            ),
          ),
      ],
      SectionHeader('Tier (dicek dari atas)', trailing: IconButton(onPressed: _kunci ? null : () => _editTier(), icon: const Icon(Icons.add))),
      const Text('Tier pertama yang syaratnya terpenuhi dipakai. Value = value HP bulan berjalan.', style: TextStyle(fontSize: 12)),
      for (final t in _tier)
        Card(
          margin: const EdgeInsets.only(top: 4),
          child: ListTile(
            title: Text('${t['urutan']}. ${t['nama']}', style: const TextStyle(fontWeight: FontWeight.w600)),
            subtitle: Text(_syaratTier(t)),
            onTap: _kunci ? null : () => _editTier(t),
            trailing: IconButton(icon: const Icon(Icons.delete_outline), onPressed: _kunci ? null : () => _hapus('kpi_tier', t, '${t['nama']}')),
          ),
        ),
      SectionHeader('Potongan gaji pokok (unit HP)',
          trailing: IconButton(onPressed: _kunci ? null : () => _editPotongan(), icon: const Icon(Icons.add))),
      const Text('Gaji pokok = UMR - potongan sesuai unit HP (kecuali tier dengan "gaji % UMR").', style: TextStyle(fontSize: 12)),
      for (final p in _potongan)
        Card(
          margin: const EdgeInsets.only(top: 4),
          child: ListTile(
            title: Text(p['unit_max'] == null ? '${p['unit_min']} unit ke atas' : '${p['unit_min']} - ${p['unit_max']} unit'),
            subtitle: Text(toNum(p['potongan']) == 0 ? 'UMR penuh' : 'Potongan ${rupiah(toNum(p['potongan']))}'),
            onTap: _kunci ? null : () => _editPotongan(p),
            trailing: IconButton(icon: const Icon(Icons.delete_outline), onPressed: _kunci ? null : () => _hapus('kpi_potongan', p, 'potongan ini')),
          ),
        ),
    ]);
  }

  Future<void> _terapkanSemua() async {
    final ok = await confirmDialog(context, 'Terapkan ke semua Trainer?',
        'Semua aturan ${namaBulan(_bulan)} wilayah ini (UMR, tier, potongan, bonus, denda, insentif, tipe fokus) '
        'disalin ke SEMUA Trainer lain untuk ${namaBulan(_bulan)}. Aturan mereka bulan ini akan diganti.',
        yes: 'Terapkan');
    if (!ok) return;
    await _jalankan(() => Session.db.rpc('terapkan_kpi_semua', params: {'p_trainer': _trainer, 'p_bulan': _b}),
        'Aturan diterapkan ke semua Trainer');
  }

  Future<void> _ubahUmrArea(Map<String, dynamic> ar) async {
    final c = TextEditingController(text: ar['umr'] == null ? '' : '${toNum(ar['umr']).toInt()}');
    final v = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('UMR ${ar['nama']}'),
        content: TextField(
          controller: c,
          autofocus: true,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: const InputDecoration(labelText: 'UMR (kosongkan = pakai UMR Trainer)', prefixText: 'Rp '),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(ctx, c.text), child: const Text('Simpan')),
        ],
      ),
    );
    c.dispose();
    if (v == null) return;
    await _jalankan(
        () => Session.db.from('areas').update({'umr': v.trim().isEmpty ? null : digitsOnly(v)}).eq('id', toNum(ar['id']).toInt()),
        'UMR area tersimpan');
  }

  String _syaratTier(Map<String, dynamic> t) {
    final s = <String>[];
    if (t['value_min'] != null) s.add('value ≥ ${rupiah(toNum(t['value_min']))}');
    if (t['value_max'] != null) s.add('value < ${rupiah(toNum(t['value_max']))}');
    if (t['unit_min'] != null) s.add('unit ≥ ${t['unit_min']}');
    s.add('insentif HP ${toNum(t['persen_insentif']).toStringAsFixed(0)}%');
    if (t['gaji_persen_umr'] != null) s.add('gaji = UMR x ${toNum(t['gaji_persen_umr']).toStringAsFixed(0)}%');
    return s.join(' · ');
  }

  Future<void> _editTier([Map<String, dynamic>? t]) async {
    final v = await _form(t == null ? 'Tier baru' : 'Ubah ${t['nama']}', const [
      _F('urutan', 'Urutan dicek', _Tipe.angka, wajib: true),
      _F('nama', 'Nama tier', _Tipe.teks, wajib: true),
      _F('value_min', 'Value HP minimal (Rp)', _Tipe.angka, bantuan: 'Kosongkan jika tanpa batas bawah'),
      _F('value_max', 'Value HP di bawah (Rp)', _Tipe.angka, bantuan: 'Kosongkan jika tanpa batas atas'),
      _F('unit_min', 'Unit HP minimal', _Tipe.angka, bantuan: 'Kosongkan jika tidak dicek'),
      _F('persen_insentif', 'Persen insentif HP (%)', _Tipe.desimal, wajib: true),
      _F('gaji_persen_umr', 'Gaji pokok = UMR x ... % (opsional)', _Tipe.desimal, bantuan: 'Isi hanya untuk tier seperti Tier 7 (UMR x 50%)'),
    ], t ?? {'urutan': _tier.length + 1, 'persen_insentif': 100});
    if (v == null) return;
    await _simpan('kpi_tier', t, v, 'Tier tersimpan');
  }

  Future<void> _editPotongan([Map<String, dynamic>? p]) async {
    final v = await _form(p == null ? 'Potongan baru' : 'Ubah potongan', const [
      _F('unit_min', 'Unit HP dari', _Tipe.angka, wajib: true),
      _F('unit_max', 'Unit HP sampai', _Tipe.angka, bantuan: 'Kosongkan jika ke atas'),
      _F('potongan', 'Potongan dari UMR (Rp)', _Tipe.angka, wajib: true, bantuan: '0 = UMR penuh'),
    ], p ?? {'potongan': 0});
    if (v == null) return;
    await _simpan('kpi_potongan', p, v, 'Potongan tersimpan');
  }

  // ---------------------------- BONUS & DENDA -------------------------
  Widget _tabAturan() {
    final bonus = _aturan.where((a) => a['jenis'] == 'bonus').toList();
    final denda = _aturan.where((a) => a['jenis'] == 'denda').toList();
    return ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 32), children: [
      SectionHeader('Bonus', trailing: IconButton(onPressed: _kunci ? null : () => _editAturan(null, 'bonus'), icon: const Icon(Icons.add))),
      const Text('Berlaku jika pencapaian di antara batas minimal dan maksimal. Bonus dengan grup sama: ambil yang terbesar.',
          style: TextStyle(fontSize: 12)),
      for (final a in bonus) _aturanTile(a),
      SectionHeader('Denda', trailing: IconButton(onPressed: _kunci ? null : () => _editAturan(null, 'denda'), icon: const Icon(Icons.add))),
      const Text('Berlaku jika pencapaian di bawah batas minimal. "Per unit" = nilai x kekurangan.', style: TextStyle(fontSize: 12)),
      for (final a in denda) _aturanTile(a),
    ]);
  }

  Widget _aturanTile(Map<String, dynamic> a) {
    final metrik = _metrikList.firstWhere((m) => m.$1 == a['metrik'], orElse: () => ('', '${a['metrik']}')).$2;
    final batas = a['batas_max'] == null ? '≥ ${_angka(a['batas_min'])}' : '${_angka(a['batas_min'])} - ${_angka(a['batas_max'])}';
    return Card(
      margin: const EdgeInsets.only(top: 4),
      child: ListTile(
        title: Text('${a['nama']}', style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text([
          metrik + (a['filter'] != null ? ' "${a['filter']}"' : ''),
          a['jenis'] == 'bonus' ? batas : 'target ${_angka(a['batas_min'])}',
          '${rupiah(toNum(a['nilai']))}${a['per_unit'] == true ? (a['jenis'] == 'bonus' ? '/unit' : '/kekurangan') : ''}',
          if (a['grup'] != null) 'grup ${a['grup']}',
        ].join(' · ')),
        onTap: _kunci ? null : () => _editAturan(a, '${a['jenis']}'),
        trailing: IconButton(icon: const Icon(Icons.delete_outline), onPressed: _kunci ? null : () => _hapus('kpi_aturan', a, '${a['nama']}')),
      ),
    );
  }

  static String _angka(dynamic v) => v == null ? '-' : angka(toNum(v));

  Future<void> _editAturan(Map<String, dynamic>? a, String jenis) async {
    final v = await _form(a == null ? (jenis == 'bonus' ? 'Bonus baru' : 'Denda baru') : 'Ubah ${a['nama']}', [
      const _F('nama', 'Nama', _Tipe.teks, wajib: true),
      const _F('metrik', 'Dihitung dari', _Tipe.pilihan, wajib: true, pilihan: _metrikList),
      const _F('filter', 'Filter (nama produk / leasing / periode / minimal AT)', _Tipe.teks,
          bantuan: 'Contoh: Air5, Avanto, 2026-12-23..2026-12-31 (periode Reno 17/PO), atau 40 (PC Bintang)'),
      _F('batas_min', jenis == 'bonus' ? 'Batas minimal' : 'Target minimal', _Tipe.desimal, wajib: true),
      if (jenis == 'bonus') const _F('batas_max', 'Batas maksimal', _Tipe.desimal, bantuan: 'Kosongkan jika ke atas'),
      const _F('nilai', 'Nilai (Rp)', _Tipe.angka, wajib: true),
      _F('per_unit', jenis == 'bonus' ? 'Dikali jumlah unit' : 'Dikali kekurangan', _Tipe.centang),
      if (jenis == 'bonus') const _F('grup', 'Grup (opsional)', _Tipe.teks, bantuan: 'Bonus dengan grup sama: hanya yang terbesar'),
      const _F('urutan', 'Urutan tampil', _Tipe.angka),
    ], a ?? {'metrik': 'unit_hp', 'batas_min': jenis == 'denda' ? 1 : 0, 'per_unit': false, 'urutan': _aturan.length + 1});
    if (v == null) return;
    v['jenis'] = jenis;
    await _simpan('kpi_aturan', a, v, jenis == 'bonus' ? 'Bonus tersimpan' : 'Denda tersimpan');
  }

  // ---------------------------- INSENTIF ------------------------------
  Widget _tabInsentif(String tipe) {
    final list = _produk.where((p) => p['tipe'] == tipe).toList();
    final kodeLain = tipe == 'HP' ? ['hp_lt2', 'hp_2to3', 'hp_gt3', 'hp_reno', 'hp_find'] : ['iot_lain'];
    const kodeAvanto = ['avanto_lt2', 'avanto_2to5', 'avanto_gt5', 'po_reno17'];
    String? grup;
    final rows = <Widget>[];
    for (final p in list) {
      if (p['grup'] != grup) {
        grup = '${p['grup']}';
        rows.add(SectionHeader(grup));
      }
      rows.add(_nilaiRow('${p['nama']}', _ins['${p['kode']}']!));
    }
    return Column(children: [
      Expanded(
        child: ListView(padding: const EdgeInsets.fromLTRB(12, 8, 12, 16), children: [
          Text('Insentif per unit ${tipe == 'HP' ? 'HP (dikali persen tier)' : 'IoT (dikali persen tier)'}. Ubah angka lalu tekan Simpan.',
              style: const TextStyle(fontSize: 12)),
          ...rows,
          const SectionHeader('Produk lain (tidak ada di daftar)'),
          for (final k in kodeLain) _nilaiRow(_lainLabel[k]!, _lain[k]!),
          if (tipe == 'HP') ...[
            const SectionHeader('Insentif tambahan Avanto & bonus PO Reno 17 (per unit, dibayar 100%)'),
            for (final k in kodeAvanto) _nilaiRow(_lainLabel[k]!, _lain[k]!),
          ],
        ]),
      ),
      SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: FilledButton.icon(
            onPressed: _kunci ? null : () => _simpanInsentif(list, [...kodeLain, if (tipe == 'HP') ...kodeAvanto]),
            icon: const Icon(Icons.save),
            label: Text('Simpan insentif ${tipe == 'HP' ? 'HP' : 'IoT'}'),
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
          ),
        ),
      ),
    ]);
  }

  Widget _nilaiRow(String label, TextEditingController c) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          Expanded(child: Text(label, style: const TextStyle(fontSize: 13))),
          SizedBox(
            width: 120,
            child: TextField(
              controller: c,
              textAlign: TextAlign.right,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(isDense: true, prefixText: 'Rp '),
            ),
          ),
        ]),
      );

  Future<void> _simpanInsentif(List<Map<String, dynamic>> list, List<String> kodeLain) => _jalankan(() async {
        final db = Session.db;
        await db.from('insentif_produk').upsert([
          for (final p in list)
            {'trainer_id': _trainer, 'bulan': _b, 'kode': p['kode'], 'nilai': digitsOnly(_ins['${p['kode']}']!.text)},
        ], onConflict: 'trainer_id,bulan,kode');
        await db.from('insentif_lain').upsert([
          for (final k in kodeLain) {'trainer_id': _trainer, 'bulan': _b, 'kode': k, 'nilai': digitsOnly(_lain[k]!.text)},
        ], onConflict: 'trainer_id,bulan,kode');
      }, 'Insentif tersimpan');

  // ---------------------------- TIPE FOKUS ----------------------------
  /// Produk fokus dikelompokkan per tipe (label), masing-masing dengan bonus per unit.
  Widget _tabFokus() {
    final perLabel = <String, List<Map<String, dynamic>>>{};
    for (final p in _produk) {
      final l = _fokusKode['${p['kode']}'];
      if (l != null) perLabel.putIfAbsent(l, () => []).add(p);
    }
    final labels = perLabel.keys.toList()..sort();
    return Column(children: [
      Expanded(
        child: ListView(padding: const EdgeInsets.fromLTRB(12, 8, 12, 16), children: [
          const Text(
              'Pilih produk dari list produk untuk dijadikan tipe fokus wilayah ini. Tipe fokus dihitung di target & '
              'sell out "Tipe fokus", dan setiap tipe bisa diberi bonus per unit (dibayar sesuai unit terjual bulan itu). '
              'Bonus "Unit semua tipe fokus" di tab Bonus & denda tetap berlaku.',
              style: TextStyle(fontSize: 12)),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _kunci ? null : _tambahFokus,
            icon: const Icon(Icons.add),
            label: const Text('Tambah produk ke tipe fokus'),
          ),
          if (labels.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Text('Belum ada tipe fokus.', textAlign: TextAlign.center),
            ),
          for (final l in labels)
            Card(
              margin: const EdgeInsets.only(top: 8),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(child: Text(l, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15))),
                    SizedBox(
                      width: 140,
                      child: TextField(
                        controller: _bonusFokus[l],
                        enabled: !_kunci,
                        textAlign: TextAlign.right,
                        keyboardType: TextInputType.number,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                        decoration: const InputDecoration(
                            isDense: true, prefixText: 'Rp ', suffixText: '/unit', labelText: 'Bonus'),
                      ),
                    ),
                  ]),
                  const SizedBox(height: 6),
                  Wrap(spacing: 6, runSpacing: 4, children: [
                    for (final p in perLabel[l]!)
                      InputChip(
                        label: Text('${p['nama']}', style: const TextStyle(fontSize: 12)),
                        onDeleted: _kunci ? null : () => _lepasFokus(p),
                      ),
                  ]),
                ]),
              ),
            ),
        ]),
      ),
      SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: FilledButton.icon(
            onPressed: _kunci || labels.isEmpty ? null : _simpanBonusFokus,
            icon: const Icon(Icons.save),
            label: const Text('Simpan bonus tipe fokus'),
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
          ),
        ),
      ),
    ]);
  }

  /// Pilih beberapa produk (yang belum fokus) dari list produk wilayah ini.
  Future<void> _tambahFokus() async {
    final calon = _produk.where((p) => !_fokusKode.containsKey('${p['kode']}')).toList();
    final pilih = <String>{};
    var q = '';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) {
          final list = calon.where((p) => q.isEmpty || '${p['nama']} ${p['grup']}'.toLowerCase().contains(q)).toList();
          return AlertDialog(
            title: const Text('Tambah tipe fokus'),
            contentPadding: const EdgeInsets.fromLTRB(8, 12, 8, 0),
            content: SizedBox(
              width: double.maxFinite,
              height: 420,
              child: Column(children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: TextField(
                    decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Cari produk...', isDense: true),
                    onChanged: (v) => setD(() => q = v.trim().toLowerCase()),
                  ),
                ),
                Expanded(
                  child: ListView(children: [
                    for (final p in list)
                      CheckboxListTile(
                        dense: true,
                        value: pilih.contains('${p['kode']}'),
                        title: Text('${p['nama']}'),
                        subtitle: Text('${p['grup']}'),
                        onChanged: (v) => setD(() => v == true ? pilih.add('${p['kode']}') : pilih.remove('${p['kode']}')),
                      ),
                  ]),
                ),
              ]),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
              FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text('Tambah (${pilih.length})')),
            ],
          );
        },
      ),
    );
    if (ok != true || pilih.isEmpty) return;
    await _jalankan(() async {
      for (final k in pilih) {
        await Session.db.rpc('atur_fokus', params: {'p_trainer': _trainer, 'p_kode': k, 'p_fokus': true});
      }
    }, '${pilih.length} produk ditambahkan ke tipe fokus');
  }

  Future<void> _lepasFokus(Map<String, dynamic> p) async {
    final ok = await confirmDialog(context, 'Lepas ${p['nama']} dari tipe fokus?',
        'Penjualan berikutnya tidak dihitung tipe fokus. Penjualan yang sudah tercatat tidak berubah.',
        yes: 'Lepas');
    if (!ok) return;
    await _jalankan(
      () => Session.db.rpc('atur_fokus', params: {'p_trainer': _trainer, 'p_kode': p['kode'], 'p_fokus': false}),
      '${p['nama']} dilepas dari tipe fokus',
    );
  }

  Future<void> _simpanBonusFokus() => _jalankan(() async {
        await Session.db.from('kpi_fokus').upsert([
          for (final e in _bonusFokus.entries)
            {'trainer_id': _trainer, 'bulan': _b, 'fokus': e.key, 'nilai': digitsOnly(e.value.text)},
        ], onConflict: 'trainer_id,bulan,fokus');
      }, 'Bonus tipe fokus tersimpan');

  // ---------------------------- UMUM ----------------------------------
  Future<void> _simpan(String tabel, Map<String, dynamic>? lama, Map<String, dynamic> v, String pesan) => _jalankan(() async {
        if (lama == null) {
          await Session.db.from(tabel).insert({...v, 'trainer_id': _trainer, 'bulan': _b});
        } else {
          await Session.db.from(tabel).update(v).eq('id', toNum(lama['id']).toInt());
        }
      }, pesan);

  Future<void> _hapus(String tabel, Map<String, dynamic> r, String nama) async {
    final ok = await confirmDialog(context, 'Hapus $nama?', 'Aturan ini dihapus dari ${namaBulan(_bulan)}.', yes: 'Hapus');
    if (!ok) return;
    await _jalankan(() => Session.db.from(tabel).delete().eq('id', toNum(r['id']).toInt()), '$nama dihapus');
  }

  /// Form edit generik. Mengembalikan nilai baru (angka kosong = null) atau null jika batal.
  Future<Map<String, dynamic>?> _form(String judul, List<_F> fields, Map<String, dynamic> awal) async {
    final c = <String, TextEditingController>{};
    final pilih = <String, String?>{};
    final centang = <String, bool>{};
    for (final f in fields) {
      final x = awal[f.key];
      switch (f.tipe) {
        case _Tipe.pilihan:
          pilih[f.key] = x?.toString();
        case _Tipe.centang:
          centang[f.key] = x == true;
        case _Tipe.angka:
          c[f.key] = TextEditingController(text: x == null ? '' : '${toNum(x).toInt()}');
        case _Tipe.desimal:
          c[f.key] = TextEditingController(text: x == null ? '' : '${toNum(x) % 1 == 0 ? toNum(x).toInt() : toNum(x)}');
        case _Tipe.teks:
          c[f.key] = TextEditingController(text: x == null ? '' : '$x');
      }
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text(judul),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              for (final f in fields)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: switch (f.tipe) {
                    _Tipe.pilihan => DropdownButtonFormField<String>(
                        initialValue: pilih[f.key],
                        isExpanded: true,
                        decoration: InputDecoration(labelText: f.label, isDense: true),
                        items: [for (final o in f.pilihan) DropdownMenuItem(value: o.$1, child: Text(o.$2, overflow: TextOverflow.ellipsis))],
                        onChanged: (v) => setD(() => pilih[f.key] = v),
                      ),
                    _Tipe.centang => CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        value: centang[f.key] ?? false,
                        title: Text(f.label),
                        onChanged: (v) => setD(() => centang[f.key] = v ?? false),
                      ),
                    _ => TextField(
                        controller: c[f.key],
                        keyboardType: f.tipe == _Tipe.teks ? TextInputType.text : const TextInputType.numberWithOptions(decimal: true),
                        decoration: InputDecoration(labelText: f.label + (f.wajib ? ' *' : ''), helperText: f.bantuan, isDense: true),
                      ),
                  },
                ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Simpan')),
          ],
        ),
      ),
    );
    final out = <String, dynamic>{};
    String? kurang;
    for (final f in fields) {
      switch (f.tipe) {
        case _Tipe.pilihan:
          out[f.key] = pilih[f.key];
        case _Tipe.centang:
          out[f.key] = centang[f.key] ?? false;
        case _Tipe.teks:
          final s = c[f.key]!.text.trim();
          out[f.key] = s.isEmpty ? null : s;
        case _Tipe.angka:
          final s = c[f.key]!.text.trim();
          out[f.key] = s.isEmpty ? null : digitsOnly(s);
        case _Tipe.desimal:
          final s = c[f.key]!.text.trim().replaceAll(',', '.');
          out[f.key] = s.isEmpty ? null : num.tryParse(s);
      }
      if (f.wajib && out[f.key] == null) kurang ??= f.label;
    }
    for (final x in c.values) {
      x.dispose();
    }
    if (ok != true) return null;
    if (kurang != null) {
      if (mounted) showMsg(context, '$kurang wajib diisi');
      return null;
    }
    return out;
  }
}
