import 'package:flutter/material.dart';

import '../bahasa.dart';
import '../data/lka.dart';
import '../services/presence_service.dart';
import '../utils.dart';
import 'sell_out_card.dart';
import 'status_online.dart';
import 'widgets.dart';

/// Judul kartu dengan ikon.
Widget judulKartu(BuildContext context, IconData icon, String title, {String? sub, Widget? trailing}) {
  final c = Theme.of(context).colorScheme.primary;
  return Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Row(children: [
      Icon(icon, size: 18, color: c),
      const SizedBox(width: 6),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.bold, letterSpacing: 0.3)),
          if (sub != null) Text(sub, style: TextStyle(fontSize: 12, color: Colors.grey.shade700)),
        ]),
      ),
      if (trailing != null) trailing,
    ]),
  );
}

Color _warnaPct(num capai, num target, HariKerja hk) {
  if (target <= 0) return Colors.blueGrey;
  return capai / target * 100 >= hk.timegone ? Colors.green.shade700 : Colors.red.shade700;
}

String _pct(num capai, num target) => target <= 0 ? '-' : '${(capai / target * 100).toStringAsFixed(0)}%';

/// Porsi unit & value HP vs IoT (bulan berjalan).
class KontribusiHpIot extends StatelessWidget {
  final Map<String, dynamic> bulan;
  const KontribusiHpIot({super.key, required this.bulan});

  @override
  Widget build(BuildContext context) {
    final uHp = toNum(bulan['unit']);
    final uIot = toNum(bulan['iot']);
    final vHp = toNum(bulan['value']);
    final vIot = toNum(bulan['iot_value']);
    Widget baris(String label, num hp, num iot, String Function(num) f) {
      final tot = hp + iot;
      final p = tot > 0 ? hp / tot : 0.0;
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(label, style: const TextStyle(fontWeight: FontWeight.w600))),
            Text('HP ${(p * 100).toStringAsFixed(0)}% · IoT ${tot > 0 ? ((1 - p) * 100).toStringAsFixed(0) : 0}%',
                style: const TextStyle(fontSize: 12)),
          ]),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
                value: p.toDouble(), minHeight: 8, color: Colors.green.shade700, backgroundColor: Colors.blueGrey.shade200),
          ),
          const SizedBox(height: 2),
          Text('HP ${f(hp)} · IoT ${f(iot)}', style: TextStyle(fontSize: 11, color: Colors.grey.shade700)),
        ]),
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          judulKartu(context, Icons.donut_large, bi('Kontribusi HP & IoT', '手机与 IoT 贡献'), sub: bi('Bulan berjalan', '本月')),
          baris('Unit', uHp, uIot, (v) => '${angka(v)} unit'),
          baris('Value', vHp, vIot, rupiahSingkat),
        ]),
      ),
    );
  }
}

/// PC yang menjual hari ini ÷ PC bertugas, dan rata-rata unit HP per PC bulan ini.
class ProduktivitasCard extends StatelessWidget {
  final Map<String, dynamic> data;
  const ProduktivitasCard({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    final tugas = toNum(data['pc_bertugas']);
    final jual = toNum(data['pc_menjual']);
    final total = toNum(data['pc_total']);
    final rata = total > 0 ? toNum(data['unit_bulan']) / total : 0;
    final p = tugas > 0 ? jual / tugas * 100 : 0.0;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          judulKartu(context, Icons.trending_up, bi('Produktivitas', '生产率'), sub: bi('PC yang menjual ÷ PC bertugas hari itu', '当天有销售的 PC ÷ 上班 PC')),
          Row(children: [
            Expanded(
              child: Text('${angka(jual)}/${angka(tugas)} = ${p.toStringAsFixed(0)}%',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: pctColor(p))),
            ),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(rata.toStringAsFixed(1), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              Text(bi('unit HP / PC bulan ini', '本月手机台数 / PC'), style: const TextStyle(fontSize: 11)),
            ]),
          ]),
        ]),
      ),
    );
  }
}

/// PC yang sudah kirim laporan ÷ PC wajib lapor (tanpa offday/izin), dengan daftar yang belum.
class LaporanPcCard extends StatelessWidget {
  final Map<String, dynamic> data;
  final bool hariIni;
  final void Function(Map<String, dynamic> pc)? onTapPc;
  const LaporanPcCard({super.key, required this.data, required this.hariIni, this.onTapPc});

  @override
  Widget build(BuildContext context) {
    final wajib = toNum(data['wajib']);
    final sudah = toNum(data['sudah']);
    final belum = asList(data['belum']);
    final lewat = !hariIni || lewatBatasLaporan();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          judulKartu(context, Icons.verified, 'Laporan PC', sub: 'Tidak termasuk PC offday / izin',
              trailing: Text('${angka(sudah)}/${angka(wajib)}',
                  style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: sudah >= wajib ? Colors.green.shade700 : (lewat ? Colors.red.shade700 : Colors.orange.shade800)))),
          if (belum.isEmpty && wajib > 0)
            Text('Semua PC sudah kirim laporan ✓', style: TextStyle(color: Colors.green.shade700))
          else if (belum.isNotEmpty) ...[
            Text(lewat ? 'Tidak lapor:' : 'Belum lapor:',
                style: TextStyle(fontWeight: FontWeight.w600, color: lewat ? Colors.red.shade700 : null)),
            const SizedBox(height: 4),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final b in belum)
                ActionChip(
                  visualDensity: VisualDensity.compact,
                  label: Text('${b['pc']} · ${b['toko']}', style: const TextStyle(fontSize: 12)),
                  onPressed: onTapPc == null ? null : () => onTapPc!(b),
                ),
            ]),
          ],
        ]),
      ),
    );
  }
}

/// Toko yang sudah update stok hari ini ÷ total toko, jam update terakhir. Ketuk untuk pilih toko.
class UpdateStokCard extends StatelessWidget {
  final Map<String, dynamic> data;
  final void Function(Map<String, dynamic> toko) onTapToko;
  const UpdateStokCard({super.key, required this.data, required this.onTapToko});

  @override
  Widget build(BuildContext context) {
    final toko = asList(data['toko']);
    final terakhir = toko
        .where((t) => t['update'] != null)
        .map((t) => parseWib('${t['update']}'))
        .fold<DateTime?>(null, (a, b) => a == null || b.isAfter(a) ? b : a);
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _pilih(context, toko),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: judulKartu(
            context,
            Icons.inventory_2,
            bi('Update stok', '库存更新'),
            sub: '${terakhir == null ? bi('Belum ada update hari ini', '今天尚无更新') : '${bi('Terakhir', '最近')} ${jamMenit(terakhir)} WIB'}'
                ' · ${bi('ketuk untuk lihat stok toko', '点击查看门店库存')}',
            trailing: Text('${angka(toNum(data['sudah']))}/${angka(toNum(data['total']))}',
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          ),
        ),
      ),
    );
  }

  Future<void> _pilih(BuildContext context, List<Map<String, dynamic>> toko) async {
    final t = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (ctx) => FractionallySizedBox(
        heightFactor: 0.8,
        child: ListView(children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(bi('Pilih toko', '选择门店'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          ),
          for (final x in toko)
            ListTile(
              leading: Icon(x['update'] == null ? Icons.schedule : Icons.check_circle,
                  color: x['update'] == null ? Colors.orange.shade800 : Colors.green.shade700),
              title: Text('${x['toko']}'),
              subtitle: Text('${x['area']} · PC: ${(x['pc'] as List?)?.join(', ') ?? '-'}'),
              trailing: Text(x['update'] == null ? 'Belum' : jamMenit(parseWib('${x['update']}'))),
              onTap: () => Navigator.pop(ctx, x),
            ),
        ]),
      ),
    );
    if (t != null) onTapToko(t);
  }
}

/// Peringkat Sales atau Trainer: unit HP, value HP, tipe fokus, unit IoT vs target.
/// Ketuk baris untuk membuka beranda versi Sales / Trainer itu.
class PeringkatCard extends StatelessWidget {
  final String judul;
  final List<Map<String, dynamic>> rows;
  final HariKerja hk;

  /// Kunci nama di data: 'sales' atau 'trainer'
  final String namaKey;
  final String idKey;
  final String Function(Map<String, dynamic>) keterangan;
  final void Function(Map<String, dynamic> row) onTap;
  const PeringkatCard({
    super.key,
    required this.judul,
    required this.rows,
    required this.hk,
    required this.namaKey,
    required this.idKey,
    required this.keterangan,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final urut = [...rows]..sort(urutCapai);
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          judulKartu(context, Icons.leaderboard, judul,
              sub: bi('Ranking rata-rata % target Unit, Value & Tipe fokus · ketuk untuk detail', '按台数、金额与重点机型目标完成率平均值排名 · 点击查看详情')),
          if (urut.isEmpty) Padding(padding: const EdgeInsets.all(8), child: Text(bi('Belum ada data', '暂无数据'))),
          for (var i = 0; i < urut.length; i++) _row(context, i + 1, urut[i]),
        ]),
      ),
    );
  }

  Widget _metrik(String label, num capai, num target, String Function(num) f) {
    final c = _warnaPct(capai, target, hk);
    return Expanded(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: TextStyle(fontSize: 10.5, color: Colors.grey.shade700)),
        Text(f(capai), style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5, color: c)),
        Text(target > 0 ? '${_pct(capai, target)} ${bi('dari', '/')} ${f(target)}' : bi('tanpa target', '无目标'),
            style: TextStyle(fontSize: 10.5, color: c)),
      ]),
    );
  }

  Widget _row(BuildContext context, int no, Map<String, dynamic> r) {
    String unit(num v) => '${angka(v)} u';
    return InkWell(
      onTap: r[idKey] == null ? null : () => onTap(r),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            CircleAvatar(radius: 12, child: Text('$no', style: const TextStyle(fontSize: 11))),
            const SizedBox(width: 8),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${r[namaKey] ?? 'Tanpa nama'}', style: const TextStyle(fontWeight: FontWeight.bold)),
                Text(keterangan(r), style: TextStyle(fontSize: 11, color: Colors.grey.shade700)),
              ]),
            ),
            const Icon(Icons.chevron_right, color: Colors.grey),
          ]),
          const SizedBox(height: 6),
          Row(children: [
            _metrik(bi('Unit HP', '手机台数'), toNum(r['unit']), toNum(r['target_unit']), unit),
            _metrik(bi('Value HP', '手机金额'), toNum(r['value']), toNum(r['target_value']), rupiahSingkat),
            _metrik(bi('Tipe fokus', '重点机型'), toNum(r['fokus']), toNum(r['target_fokus']), unit),
            _metrik(bi('Unit IoT', 'IoT 台数'), toNum(r['iot']), toNum(r['target_iot']), unit),
          ]),
        ]),
      ),
    );
  }
}

/// Sebaran PC menurut unit HP bulan ini (< 1, < 5, < 10, 10 ke atas) dan persentase dari total PC,
/// plus produktivitas PC = total unit HP semua PC ÷ jumlah PC.
class SebaranPcCard extends StatelessWidget {
  final List<Map<String, dynamic>> pcs;
  final void Function(Map<String, dynamic> pc) onTapPc;
  const SebaranPcCard({super.key, required this.pcs, required this.onTapPc});

  @override
  Widget build(BuildContext context) {
    final total = pcs.length;
    final totalUnit = pcs.fold<num>(0, (a, p) => a + toNum(p['unit']));
    final produktivitas = total > 0 ? totalUnit / total : 0;
    final kelompok = <(String, Color, List<Map<String, dynamic>>)>[
      (bi('< 1 unit', '< 1 台'), Colors.red.shade700, pcs.where((p) => toNum(p['unit']) < 1).toList()),
      (bi('< 5 unit (1-4)', '< 5 台 (1-4)'), Colors.deepOrange, pcs.where((p) => toNum(p['unit']) >= 1 && toNum(p['unit']) < 5).toList()),
      (bi('< 10 unit (5-9)', '< 10 台 (5-9)'), Colors.orange.shade800, pcs.where((p) => toNum(p['unit']) >= 5 && toNum(p['unit']) < 10).toList()),
      (bi('10 unit ke atas', '10 台及以上'), Colors.green.shade700, pcs.where((p) => toNum(p['unit']) >= 10).toList()),
    ];
    String persen(int n) => total > 0 ? '${(n / total * 100).toStringAsFixed(0)}%' : '-';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          judulKartu(context, Icons.speed, bi('Produktivitas PC', 'PC 生产率'), sub: bi('Total unit HP bulan ini ÷ total PC yang dipegang', '本月手机总台数 ÷ PC 总数')),
          Row(children: [
            Expanded(
              child: Text('${produktivitas.toStringAsFixed(1)} ${bi('unit', '台')} / PC',
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
            ),
            Text('${angka(totalUnit)} ${bi('unit', '台')} ÷ $total PC', style: TextStyle(color: Colors.grey.shade700)),
          ]),
          const Divider(height: 20),
          Text(bi('Sebaran PC (unit HP bulan ini)', 'PC 分布（本月手机台数）'), style: const TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          for (final k in kelompok)
            Theme(
              data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                tilePadding: EdgeInsets.zero,
                dense: true,
                title: Row(children: [
                  Container(width: 10, height: 10, decoration: BoxDecoration(color: k.$2, shape: BoxShape.circle)),
                  const SizedBox(width: 8),
                  Expanded(child: Text(k.$1, style: const TextStyle(fontWeight: FontWeight.w600))),
                  Text('${k.$3.length} PC · ${persen(k.$3.length)}',
                      style: TextStyle(fontWeight: FontWeight.bold, color: k.$2)),
                ]),
                children: [
                  if (k.$3.isEmpty) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(bi('Tidak ada', '无'))),
                  for (final p in k.$3)
                    ListTile(
                      dense: true,
                      contentPadding: const EdgeInsets.only(left: 18),
                      title: Text('${p['pc']}'),
                      subtitle: Text('${p['toko']}'),
                      trailing: Text('${angka(toNum(p['unit']))} ${bi('unit', '台')}'),
                      onTap: () => onTapPc(p),
                    ),
                ],
              ),
            ),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: Row(children: [
              for (final k in kelompok)
                if (k.$3.isNotEmpty) Expanded(flex: k.$3.length, child: Container(height: 8, color: k.$2)),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// Pencapaian & status PC hari itu dalam satu kartu: unit, value, % target, IoT, serta status
/// lapor / stok / jual dan lampu online. Urut keaktifan PC memakai aplikasi bulan ini (hari kirim
/// laporan / input penjualan / tandai NOSELL), lalu terakhir online. Tampil 10, sisanya lewat "Lihat semua".
class PencapaianStatusPcCard extends StatefulWidget {
  final List<Map<String, dynamic>> pcs;
  final HariKerja hk;
  final bool hariIni;
  final void Function(Map<String, dynamic> pc) onTap;
  const PencapaianStatusPcCard({super.key, required this.pcs, required this.hk, required this.hariIni, required this.onTap});

  @override
  State<PencapaianStatusPcCard> createState() => _PencapaianStatusPcCardState();
}

class _PencapaianStatusPcCardState extends State<PencapaianStatusPcCard> {
  bool _semua = false;

  static bool _lapor(Map<String, dynamic> p) => p['laporan_pada'] != null;
  static bool _stok(Map<String, dynamic> p) => p['stok_hari'] == true;
  static bool _jual(Map<String, dynamic> p) =>
      toNum(p['unit_hari']) + toNum(p['iot_hari']) > 0 || p['nosell_hari'] == true;
  static bool _lengkap(Map<String, dynamic> p) => p['libur'] != null || (_lapor(p) && _stok(p) && _jual(p));


  @override
  Widget build(BuildContext context) {
    // Urut persentase achievement tertinggi, lalu value
    final list = [...widget.pcs]..sort((a, b) {
        final k = urutCapai(a, b);
        return k != 0 ? k : '${a['pc']}'.compareTo('${b['pc']}');
      });
    final kurang = list.where((p) => !_lengkap(p)).length;
    final tampil = _semua ? list : list.take(10).toList();
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          judulKartu(context, Icons.groups, bi('Pencapaian & status PC', 'PC 业绩与状态'),
              sub: bi('Ranking rata-rata % target Unit, Value & Tipe fokus · ketuk untuk detail', '按台数、金额与重点机型目标完成率平均值排名 · 点击查看详情'),
              trailing: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text('$kurang/${list.length}',
                    style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: kurang > 0 ? Colors.red.shade700 : Colors.green.shade700)),
                Text(bi('belum lengkap', '未完成'), style: TextStyle(fontSize: 10, color: Colors.grey.shade700)),
              ])),
          if (list.isEmpty) Padding(padding: const EdgeInsets.all(8), child: Text(bi('Belum ada PC', '暂无 PC'))),
          for (var i = 0; i < tampil.length; i++) _row(context, i + 1, tampil[i]),
          if (list.length > 10)
            Center(
              child: TextButton(
                onPressed: () => setState(() => _semua = !_semua),
                child: Text(_semua ? bi('Tampilkan 10 teratas', '显示前 10 名') : bi('Lihat semua (${list.length} PC)', '查看全部（${list.length} 名 PC）')),
              ),
            ),
        ]),
      ),
    );
  }

  Widget _row(BuildContext context, int no, Map<String, dynamic> r) {
    final hk = widget.hk;
    final u = toNum(r['unit']), tu = toNum(r['target_unit']);
    final v = toNum(r['value']), tv = toNum(r['target_value']);
    final status = StatusOnline.dari(
        {'last_seen': r['last_seen'], 'logged_in': r['logged_in'], 'auth_uid': r['sudah_daftar'] == true ? 'ada' : null},
        parseWib);
    final lap = r['laporan_pada'] == null ? null : parseWib('${r['laporan_pada']}');
    final libur = r['libur'] as String?;
    final lewat = !widget.hariIni || lewatBatasLaporan();
    Widget chip(String label, bool ok) =>
        Pill('$label ${ok ? '✓' : '✗'}', color: ok ? Colors.green.shade700 : Colors.red.shade700);
    final List<Widget> chips = libur != null
        ? [Pill(labelLibur(libur), color: Colors.teal)]
        : [
            lap != null
                ? Pill('${bi('Lapor', '已报告')} ${jamMenit(lap)}', color: Colors.green.shade700)
                : Pill(lewat ? bi('Tidak lapor', '未报告') : bi('Belum lapor', '尚未报告'), color: lewat ? Colors.red.shade700 : Colors.grey.shade700),
            chip(bi('Stok', '库存'), _stok(r)),
            r['nosell_hari'] == true ? Pill('NOSELL', color: Colors.orange.shade800) : chip(bi('Jual', '销售'), _jual(r)),
          ];
    return InkWell(
      onTap: () => widget.onTap(r),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 24, child: Text('$no', style: TextStyle(color: Colors.grey.shade600))),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                LampuOnline(online: status.online, size: 9),
                const SizedBox(width: 5),
                Flexible(child: Text('${r['pc']}', style: const TextStyle(fontWeight: FontWeight.bold))),
              ]),
              Text(
                  '${r['toko']} · ${bi('aktif', '活跃')} ${toNum(r['hari_aktif'])} ${bi('hari', '天')}'
                  '${toNum(r['unit_hari']) > 0 ? ' · +${r['unit_hari']} ${bi('hari ini', '今天')}' : ''}',
                  style: TextStyle(fontSize: 11, color: Colors.grey.shade700)),
              const SizedBox(height: 3),
              Wrap(spacing: 4, runSpacing: 4, children: chips),
            ]),
          ),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text('${angka(u)} ${bi('unit', '台')} · ${_pct(u, tu)}',
                style: TextStyle(fontWeight: FontWeight.w600, color: _warnaPct(u, tu, hk), fontSize: 12.5)),
            Text('${rupiahSingkat(v)} · ${_pct(v, tv)}',
                style: TextStyle(fontWeight: FontWeight.w600, color: _warnaPct(v, tv, hk), fontSize: 12.5)),
            Text('IoT ${angka(toNum(r['iot']))} · ${bi('Fokus', '重点')} ${angka(toNum(r['fokus']))}', style: const TextStyle(fontSize: 11)),
            Text(
                '${bi('Est.', '预估')} ${angka(hk.estimasi(u).round())} ${bi('unit', '台')} · ${rupiahSingkat(hk.estimasi(v))}',
                style: TextStyle(fontSize: 11, color: Colors.indigo.shade700, fontWeight: FontWeight.w600)),
            Text(
                '${bi('Est.', '预估')} IoT ${angka(hk.estimasi(toNum(r['iot'])).round())} · ${bi('Fokus', '重点')} ${angka(hk.estimasi(toNum(r['fokus'])).round())}',
                style: TextStyle(fontSize: 11, color: Colors.indigo.shade700)),
          ]),
        ]),
      ),
    );
  }
}

/// NOSELL terbanyak per PC (bulan ini): hari kerja tanpa penjualan HP & IoT.
class NosellPcCard extends StatefulWidget {
  final List<Map<String, dynamic>> pcs;
  final void Function(Map<String, dynamic> pc) onTapPc;
  const NosellPcCard({super.key, required this.pcs, required this.onTapPc});

  @override
  State<NosellPcCard> createState() => _NosellPcCardState();
}

class _NosellPcCardState extends State<NosellPcCard> {
  bool _semua = false;

  @override
  Widget build(BuildContext context) {
    final list = widget.pcs.where((p) => toNum(p['nosell']) > 0).toList()
      ..sort((a, b) => toNum(b['nosell']).compareTo(toNum(a['nosell'])));
    final total = list.fold<num>(0, (a, p) => a + toNum(p['nosell']));
    final tampil = _semua ? list : list.take(10).toList();
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          judulKartu(context, Icons.money_off, bi('NOSELL terbanyak', 'NOSELL 最多'),
              sub: bi('Hari kerja bulan ini tanpa penjualan HP & IoT', '本月无手机及 IoT 销售的工作日'),
              trailing: Text('${angka(total)} ${bi('hari', '天')}',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.red.shade700))),
          if (list.isEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(bi('Tidak ada NOSELL bulan ini ✓', '本月无 NOSELL ✓'), style: TextStyle(color: Colors.green.shade700)),
            ),
          for (var i = 0; i < tampil.length; i++)
            InkWell(
              onTap: () => widget.onTapPc(tampil[i]),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(children: [
                  SizedBox(width: 24, child: Text('${i + 1}', style: TextStyle(color: Colors.grey.shade600))),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${tampil[i]['pc']}', style: const TextStyle(fontWeight: FontWeight.w600)),
                      Text('${tampil[i]['toko']}', style: TextStyle(fontSize: 11, color: Colors.grey.shade700)),
                    ]),
                  ),
                  Pill('${tampil[i]['nosell']} hari', color: Colors.red.shade700),
                ]),
              ),
            ),
          if (list.length > 10)
            TextButton(
              onPressed: () => setState(() => _semua = !_semua),
              child: Text(_semua ? bi('Tampilkan 10 teratas', '显示前 10 名') : bi('Lihat semua (${list.length} PC)', '查看全部（${list.length} 名 PC）')),
            ),
        ]),
      ),
    );
  }
}

/// Rekap NOSELL untuk MT: total hari NOSELL per wilayah Trainer dan per area Sales.
class NosellRekapCard extends StatelessWidget {
  final List<Map<String, dynamic>> trainer;
  final List<Map<String, dynamic>> sales;
  final num total;
  final void Function(Map<String, dynamic>) onTapTrainer;
  final void Function(Map<String, dynamic>) onTapSales;
  const NosellRekapCard({
    super.key,
    required this.trainer,
    required this.sales,
    required this.total,
    required this.onTapTrainer,
    required this.onTapSales,
  });

  Widget _bagian(String judul, List<Map<String, dynamic>> rows, String namaKey, void Function(Map<String, dynamic>) onTap) {
    final urut = [...rows]..sort((a, b) => toNum(b['nosell']).compareTo(toNum(a['nosell'])));
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: const EdgeInsets.only(top: 8, bottom: 2),
        child: Text(judul, style: const TextStyle(fontWeight: FontWeight.bold)),
      ),
      for (final r in urut)
        InkWell(
          onTap: () => onTap(r),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(children: [
              Expanded(child: Text('${r[namaKey] ?? '-'}')),
              Text('${r['pc']} PC · ${bi('rata-rata', '平均')} ${toNum(r['pc']) > 0 ? (toNum(r['nosell']) / toNum(r['pc'])).toStringAsFixed(1) : '0'}',
                  style: TextStyle(fontSize: 11, color: Colors.grey.shade700)),
              const SizedBox(width: 8),
              SizedBox(
                width: 64,
                child: Text('${angka(toNum(r['nosell']))} ${bi('hari', '天')}',
                    textAlign: TextAlign.right,
                    style: TextStyle(fontWeight: FontWeight.bold, color: toNum(r['nosell']) > 0 ? Colors.red.shade700 : Colors.green.shade700)),
              ),
            ]),
          ),
        ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          judulKartu(context, Icons.money_off, bi('NOSELL bulan ini', '本月 NOSELL'),
              sub: bi('Total hari kerja PC tanpa penjualan · ketuk untuk detail', 'PC 无销售工作日合计 · 点击查看详情'),
              trailing: Text('${angka(total)} ${bi('hari', '天')}',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.red.shade700))),
          _bagian(bi('Per wilayah Trainer', '按培训师区域'), trainer, 'trainer', onTapTrainer),
          const Divider(),
          _bagian(bi('Per area Sales', '按销售区域'), sales, 'sales', onTapSales),
        ]),
      ),
    );
  }
}

/// Produktivitas PC hari itu: sudah jualan, masih NOSELL / belum jual, offday-izin-sakit.
class ProduktivitasPcCard extends StatelessWidget {
  final List<Map<String, dynamic>> pcs;
  const ProduktivitasPcCard({super.key, required this.pcs});

  @override
  Widget build(BuildContext context) {
    final off = pcs.where((p) => p['libur'] != null).length;
    final jual = pcs.where((p) => p['libur'] == null && toNum(p['unit_hari']) + toNum(p['iot_hari']) > 0).length;
    final nosell = pcs.length - off - jual;
    final tugas = pcs.length - off;
    Widget kotak(String label, int n, Color c, String sub) => Expanded(
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 3),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: c.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: c.withValues(alpha: 0.3)),
            ),
            child: Column(children: [
              Text('$n', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: c)),
              Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600)),
              Text(sub, textAlign: TextAlign.center, style: TextStyle(fontSize: 10.5, color: Colors.grey.shade700)),
            ]),
          ),
        );
    String persen(int n) => tugas > 0 ? '${(n / tugas * 100).toStringAsFixed(0)}% ${bi('PC bertugas', '上班 PC')}' : '-';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          judulKartu(context, Icons.trending_up, bi('Produktivitas PC', 'PC 生产率'), sub: bi('Hari itu · total ${pcs.length} PC', '当天 · 共 ${pcs.length} 名 PC')),
          Row(children: [
            kotak(bi('Sudah jualan', '已销售'), jual, Colors.green.shade700, persen(jual)),
            kotak(bi('NOSELL / belum jual', 'NOSELL / 未销售'), nosell, Colors.red.shade700, persen(nosell)),
            kotak(bi('Offday / izin / sakit', '休息 / 请假 / 病假'), off, Colors.teal, bi('tidak dihitung', '不计入')),
          ]),
        ]),
      ),
    );
  }
}

/// Update Daily PC (ringkasan beranda atasan): total PC masuk, offday, sudah closing, masih NOSELL hari itu.
/// Cakupan mengikuti beranda: MT/RGM/Asisten RGM/Manajer semua area, Trainer area Sales-nya, Sales PC handle-nya.
class UpdateDailyPcCard extends StatelessWidget {
  final List<Map<String, dynamic>> pcs;
  const UpdateDailyPcCard({super.key, required this.pcs});

  @override
  Widget build(BuildContext context) {
    final masuk = pcs.where((p) => p['libur'] == null).toList();
    final off = pcs.length - masuk.length;
    final izin = pcs.where((p) => p['libur'] == 'izin' || p['libur'] == 'sakit').length;
    final closing = masuk.where((p) => toNum(p['unit_hari']) + toNum(p['iot_hari']) > 0).length;
    final nosell = masuk.length - closing;
    String persen(int n) => masuk.isEmpty ? '-' : '${(n / masuk.length * 100).toStringAsFixed(0)}% ${bi('dari PC masuk', '占上班 PC')}';
    Widget kotak(String label, int n, Color c, IconData icon, String sub) => Expanded(
          child: Container(
            margin: const EdgeInsets.all(3),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            decoration: BoxDecoration(
              color: c.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: c.withValues(alpha: 0.3)),
            ),
            child: Row(children: [
              Icon(icon, color: c, size: 26),
              const SizedBox(width: 8),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('$n', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: c, height: 1.1)),
                  Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                  Text(sub, style: TextStyle(fontSize: 10.5, color: Colors.grey.shade700)),
                ]),
              ),
            ]),
          ),
        );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          judulKartu(context, Icons.today, bi('Update Daily PC', 'PC 每日动态'), sub: bi('Hari itu · total ${pcs.length} PC', '当天 · 共 ${pcs.length} 名 PC')),
          Row(children: [
            kotak(bi('Total PC Masuk kerja', '上班 PC 总数'), masuk.length, Colors.blue.shade700, Icons.how_to_reg,
                pcs.isEmpty ? '-' : '${(masuk.length / pcs.length * 100).toStringAsFixed(0)}% ${bi('dari total PC', '占全部 PC')}'),
            kotak(bi('Total PC Offday', '休息 PC 总数'), off, Colors.teal, Icons.beach_access,
                izin > 0 ? bi('termasuk $izin izin/sakit', '含 $izin 名请假/病假') : bi('offday / izin / sakit', '休息 / 请假 / 病假')),
          ]),
          Row(children: [
            kotak(bi('Total PC Sudah Closing', '已成交 PC 总数'), closing, Colors.green.shade700, Icons.check_circle, persen(closing)),
            kotak(bi('Total PC Masih Nosell', '仍未销售 PC 总数'), nosell, Colors.red.shade700, Icons.remove_shopping_cart, persen(nosell)),
          ]),
        ]),
      ),
    );
  }
}
