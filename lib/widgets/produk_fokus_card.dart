import 'package:flutter/material.dart';

import '../theme.dart';
import '../bahasa.dart';
import '../data/lka.dart';
import '../utils.dart';
import 'reno17_card.dart';

final _reReno17 = RegExp(r'reno\s*17', caseSensitive: false);

/// Apakah tipe fokus ini bagian dari Reno 17 Series.
bool isReno17(String label) => _reReno17.hasMatch(label);

/// Kartu PRODUK FOKUS paling atas di dashboard (PC & atasan).
/// Daftar tipe fokus mengikuti pengaturan KPI > Tipe fokus (Trainer/MT/RGM): dihapus = hilang, ditambah = muncul.
/// Jika Reno 17 Series termasuk produk fokus, kartu PO & sell out Reno 17 tampil paling atas (highlight utama).
class ProdukFokusCard extends StatelessWidget {
  final List<Map<String, dynamic>> fokus;
  final Map<String, dynamic> reno17;
  final Map<String, dynamic> target;
  final HariKerja hk;
  final DateTime tanggal;
  final VoidCallback? onTapPo;
  final String? labelTombolPo;
  final VoidCallback? onTapRiwayat;
  const ProdukFokusCard({
    super.key,
    required this.fokus,
    required this.reno17,
    required this.target,
    required this.hk,
    required this.tanggal,
    this.onTapPo,
    this.labelTombolPo,
    this.onTapRiwayat,
  });

  @override
  Widget build(BuildContext context) {
    if (fokus.isEmpty) return const SizedBox.shrink();
    final list = [...fokus]..sort((a, b) {
        final ra = isReno17('${a['label']}') ? 0 : 1, rb = isReno17('${b['label']}') ? 0 : 1;
        return ra != rb ? ra.compareTo(rb) : toNum(b['bulan']).compareTo(toNum(a['bulan']));
      });
    final adaReno = list.any((f) => isReno17('${f['label']}'));
    final total = list.fold<num>(0, (a, f) => a + toNum(f['bulan']));
    final totalHari = list.fold<num>(0, (a, f) => a + toNum(f['hari']));
    final tgt = toNum(target['fokus']);
    final cs = Theme.of(context).colorScheme;

    return Column(children: [
      if (adaReno)
        Container(
          margin: const EdgeInsets.only(bottom: 4),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: LinearGradient(colors: [cs.primary, cs.tertiary]),
            boxShadow: [BoxShadow(color: cs.primary.withValues(alpha: 0.25), blurRadius: 10, offset: const Offset(0, 3))],
          ),
          padding: const EdgeInsets.all(3),
          child: Reno17Card(data: reno17, target: target, hk: hk, onTap: onTapPo, labelTombol: labelTombolPo),
        ),
      Card(
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTapRiwayat,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Icon(Icons.local_fire_department, color: Colors.orange.shade700, size: 20),
                const SizedBox(width: 6),
                Expanded(
                  child: Text('${bi('PRODUK FOKUS', '重点产品')} · ${namaBulan(tanggal).toUpperCase()}',
                      style: const TextStyle(fontWeight: FontWeight.bold, letterSpacing: 0.5)),
                ),
                Text('${angka(total)} ${bi('unit', '台')}${tgt > 0 ? ' · ${(total / tgt * 100).toStringAsFixed(0)}%' : ''}',
                    style: TextStyle(fontWeight: FontWeight.bold, color: cs.primary)),
              ]),
              Text(
                '${bi('Hari ini', '今日')} +${angka(totalHari)} · ${bi('Estimasi', '预估')} ${angka(hk.estimasi(total).round())}'
                '${tgt > 0 ? ' ${bi('dari target', '/ 目标')} ${angka(tgt)}' : ''}${onTapRiwayat != null ? ' · ${bi('ketuk untuk riwayat', '点击查看记录')}' : ''}',
                style: const TextStyle(fontSize: 11.5),
              ),
              const SizedBox(height: 6),
              for (final f in list)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(children: [
                    Icon(isReno17('${f['label']}') ? Icons.star : Icons.circle,
                        size: isReno17('${f['label']}') ? 16 : 8, color: isReno17('${f['label']}') ? Colors.amber.shade700 : cs.primary),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text('${f['label']}',
                          style: TextStyle(fontWeight: isReno17('${f['label']}') ? FontWeight.bold : FontWeight.w500, fontSize: 13)),
                    ),
                    if (toNum(f['hari']) > 0) Text('+${angka(toNum(f['hari']))}  ', style: const TextStyle(fontSize: 11)),
                    Text('${angka(toNum(f['bulan']))} unit', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    SizedBox(
                      width: 64,
                      child: Text('est ${angka(hk.estimasi(toNum(f['bulan'])).round())}',
                          textAlign: TextAlign.right, style: TextStyle(fontSize: 11, color: warnaEstimasi)),
                    ),
                  ]),
                ),
            ]),
          ),
        ),
      ),
    ]);
  }
}
