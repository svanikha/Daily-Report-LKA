import 'package:flutter/material.dart';

import '../utils.dart';
import 'sell_out_card.dart' show rupiahSingkat;

/// Kartu Target Weekly PC: unit All Type minggu ini vs target, kekurangan, estimasi, dan bonus weekly.
/// Bonus tier weekly hanya didapat jika unit minggu itu mencapai target minggu itu.
class TargetWeeklyCard extends StatelessWidget {
  final List<Map<String, dynamic>> mingguan;
  final List<Map<String, dynamic>> tier;
  final DateTime tanggal;
  const TargetWeeklyCard({super.key, required this.mingguan, required this.tier, required this.tanggal});

  num _bonus(num unit) {
    num b = 0;
    for (final t in tier) {
      final mx = t['max'];
      if (unit >= toNum(t['min']) && (mx == null || unit <= toNum(mx)) && toNum(t['nilai']) > b) b = toNum(t['nilai']);
    }
    return b;
  }

  @override
  Widget build(BuildContext context) {
    if (mingguan.isEmpty) return const SizedBox.shrink();
    final hari = DateTime(tanggal.year, tanggal.month, tanggal.day);
    DateTime tgl(dynamic v) => DateTime.tryParse('$v') ?? hari;
    final ini = mingguan.firstWhere(
      (w) => !hari.isBefore(tgl(w['mulai'])) && !hari.isAfter(tgl(w['selesai'])),
      orElse: () => mingguan.last,
    );
    final mulai = tgl(ini['mulai']), selesai = tgl(ini['selesai']);
    final total = selesai.difference(mulai).inDays + 1;
    final jalan = (hari.isAfter(selesai) ? selesai : hari).difference(mulai).inDays + 1;
    final sisaHari = total - jalan;
    final unit = toNum(ini['unit']);
    final target = ini['target'] == null ? null : toNum(ini['target']);
    final est = jalan > 0 ? (unit * total / jalan).round() : unit;
    final kurang = target == null ? 0 : (target - unit).clamp(0, 9999);
    final capai = target != null && unit >= target;
    final bonusNow = capai ? _bonus(unit) : 0;
    final bonusTarget = target == null ? _bonus(unit) : _bonus(target);
    final c = target == null ? Colors.blueGrey : (capai ? Colors.green.shade700 : Colors.orange.shade800);
    final cs = Theme.of(context).colorScheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Icon(Icons.date_range, color: cs.primary, size: 20),
            const SizedBox(width: 6),
            Expanded(
              child: Text('TARGET WEEKLY · MINGGU ${ini['minggu']} (TGL ${mulai.day}–${selesai.day})',
                  style: const TextStyle(fontWeight: FontWeight.bold, letterSpacing: 0.3, fontSize: 13)),
            ),
          ]),
          const SizedBox(height: 8),
          if (target == null)
            const Text('Target minggu ini belum keluar. Unit tetap dihitung, bonus weekly menunggu target.',
                style: TextStyle(fontSize: 12))
          else ...[
            Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text('${angka(unit)}', style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: c)),
              Text(' / ${angka(target)} unit', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
              const Spacer(),
              Text(capai ? 'TERCAPAI' : 'Kurang ${angka(kurang)} unit',
                  style: TextStyle(fontWeight: FontWeight.bold, color: c)),
            ]),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: target > 0 ? (unit / target).clamp(0, 1).toDouble() : 0,
                minHeight: 8,
                color: c,
                backgroundColor: c.withValues(alpha: 0.15),
              ),
            ),
          ],
          const SizedBox(height: 6),
          Text(
            'Estimasi akhir minggu ${angka(est)} unit · sisa $sisaHari hari'
            '${target != null && !capai && sisaHari > 0 ? ' · perlu ${(kurang / sisaHari).ceil()} unit/hari' : ''}',
            style: TextStyle(fontSize: 11.5, color: Colors.indigo.shade400, fontWeight: FontWeight.w600),
          ),
          if (tier.isNotEmpty)
            Text(
              capai
                  ? 'Target tercapai · bonus weekly saat ini ${rupiahSingkat(bonusNow)}'
                  : (target == null
                      ? 'Bonus weekly hanya didapat jika target minggu ini tercapai'
                      : 'Tier unit saja belum cukup: capai target ${angka(target)} unit untuk bonus weekly ${rupiahSingkat(bonusTarget)}'),
              style: TextStyle(fontSize: 11.5, color: capai ? Colors.green.shade700 : null, fontWeight: FontWeight.w600),
            ),
          const SizedBox(height: 8),
          Row(children: [
            for (final w in mingguan)
              Expanded(
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  decoration: BoxDecoration(
                    color: w['minggu'] == ini['minggu'] ? cs.primary.withValues(alpha: 0.12) : null,
                    border: Border.all(color: Colors.grey.shade300),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Column(children: [
                    Text('M${w['minggu']}', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                    Text(
                      w['target'] == null ? '${angka(toNum(w['unit']))}/-' : '${angka(toNum(w['unit']))}/${angka(toNum(w['target']))}',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: w['target'] != null && toNum(w['unit']) >= toNum(w['target']) ? Colors.green.shade700 : null,
                      ),
                    ),
                  ]),
                ),
              ),
          ]),
        ]),
      ),
    );
  }
}
