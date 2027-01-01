import 'package:flutter/material.dart';

import '../theme.dart';
import '../bahasa.dart';
import '../services/cache_data.dart';
import '../services/session.dart';
import '../utils.dart';
import 'sell_out_card.dart' show rupiahSingkat;

/// Hadiah Reno 17 Heroes (informasi): peringkat by unit & by persen pencapaian target Reno 17.
const _hadiahUnit = [(3, 800000), (6, 500000), (8, 300000)];
const _hadiahPersen = [(2, 800000), (4, 500000), (7, 300000)];

int? _hadiah(int rank, List<(int, int)> tingkat) {
  for (final t in tingkat) {
    if (rank <= t.$1) return t.$2;
  }
  return null;
}

/// Leaderboard Reno 17 Heroes di ringkasan depan semua akun. Ringkas; daftar Top terbuka saat diketuk.
class Reno17HeroesCard extends StatefulWidget {
  final DateTime tanggal;
  const Reno17HeroesCard({super.key, required this.tanggal});

  @override
  State<Reno17HeroesCard> createState() => _Reno17HeroesCardState();
}

class _Reno17HeroesCardState extends State<Reno17HeroesCard> {
  Map<String, dynamic>? _d;
  bool _buka = false;
  String _by = 'unit';

  @override
  void initState() {
    super.initState();
    _muat();
  }

  @override
  void didUpdateWidget(Reno17HeroesCard old) {
    super.didUpdateWidget(old);
    if (!isSameDay(old.tanggal, widget.tanggal)) _muat();
  }

  Future<void> _muat() async {
    try {
      final r = await CacheData.rpc('reno17_heroes', {'p_tanggal': ymd(widget.tanggal)});
      if (mounted) setState(() => _d = asMap(r));
    } catch (_) {
      // fungsi belum ada / offline: kartu disembunyikan
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    if (d == null) return const SizedBox.shrink();
    final minUnit = toNum(d['min_unit']).toInt();
    final mulai = DateTime.tryParse('${d['mulai']}');
    final belum = mulai != null && widget.tanggal.isBefore(mulai);
    final semua = asList(d['rows']).where((r) => toNum(r['unit']) >= minUnit).toList();
    num pct(Map<String, dynamic> r) => toNum(r['target']) > 0 ? toNum(r['unit']) / toNum(r['target']) * 100 : -1;
    final byUnit = [...semua]..sort((a, b) => toNum(b['unit']).compareTo(toNum(a['unit'])));
    final byPersen = semua.where((r) => toNum(r['target']) > 0).toList()..sort((a, b) => pct(b).compareTo(pct(a)));
    final myId = Session.current?.id;
    final rankU = byUnit.indexWhere((r) => r['pc_id'] == myId);
    final rankP = byPersen.indexWhere((r) => r['pc_id'] == myId);
    final cs = Theme.of(context).colorScheme;

    String ringkas;
    if (belum) {
      ringkas = bi('Periode 23 Des – 23 Jan · minimal $minUnit unit · ketuk untuk detail', '活动期 12月23日 – 1月23日 · 最少 $minUnit 台 · 点击查看详情');
    } else if (myId != null && Session.current?.role == 'pc') {
      ringkas = rankU >= 0
          ? 'Kamu #${rankU + 1} by unit${rankP >= 0 ? ' · #${rankP + 1} by %' : ''} · ketuk untuk Top'
          : 'Jual minimal $minUnit unit Reno 17 untuk masuk ranking · ketuk untuk Top';
    } else {
      ringkas = byUnit.isEmpty
          ? bi('Belum ada PC dengan minimal $minUnit unit · ketuk untuk detail', '尚无 PC 达到 $minUnit 台 · 点击查看详情')
          : bi('Top: ${byUnit.first['pc']} (${angka(toNum(byUnit.first['unit']))} unit) · ketuk untuk Top',
              '第一名：${byUnit.first['pc']}（${angka(toNum(byUnit.first['unit']))} 台）· 点击查看排行');
    }

    final list = _by == 'unit' ? byUnit : byPersen;
    final hadiah = _by == 'unit' ? _hadiahUnit : _hadiahPersen;
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => setState(() => _buka = !_buka),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Icon(Icons.emoji_events, color: Colors.amber.shade700, size: 22),
              const SizedBox(width: 8),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('LEADERBOARD RENO 17 HEROES', style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 0.5)),
                  Text(ringkas, style: const TextStyle(fontSize: 11.5)),
                ]),
              ),
              Icon(_buka ? Icons.expand_less : Icons.expand_more),
            ]),
            if (_buka) ...[
              const SizedBox(height: 8),
              Text(
                bi('Periode 23 Des 2026 – 23 Jan 2027, minimal $minUnit unit. '
                    'Hadiah by unit: Top 3 800K, Top 6 500K, Top 8 300K. By % target: Top 2 800K, Top 4 500K, Top 7 300K.',
                    '活动期 2026年12月23日 – 2027年1月23日，最少 $minUnit 台。'
                    '按台数奖励：前3名 800K，前6名 500K，前8名 300K。按目标完成率：前2名 800K，前4名 500K，前7名 300K。'),
                style: TextStyle(fontSize: 11, color: Colors.grey.shade700),
              ),
              const SizedBox(height: 8),
              SegmentedButton<String>(
                showSelectedIcon: false,
                style: const ButtonStyle(visualDensity: VisualDensity.compact),
                segments: [
                  ButtonSegment(value: 'unit', label: Text(bi('Top unit', '台数排行'))),
                  ButtonSegment(value: 'persen', label: Text(bi('Top % target', '完成率排行'))),
                ],
                selected: {_by},
                onSelectionChanged: (v) => setState(() => _by = v.first),
              ),
              const SizedBox(height: 6),
              if (list.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: Text(
                      belum
                          ? bi('Ranking mulai 23 Des.', '排名从 12月23日 开始。')
                          : (_by == 'persen'
                              ? bi('Belum ada PC dengan target Reno 17 dan minimal $minUnit unit.', '尚无有 Reno 17 目标且达到 $minUnit 台的 PC。')
                              : bi('Belum ada PC dengan minimal $minUnit unit.', '尚无 PC 达到 $minUnit 台。')),
                      textAlign: TextAlign.center),
                ),
              for (var i = 0; i < list.length && i < 15; i++)
                Container(
                  decoration: BoxDecoration(
                    color: list[i]['pc_id'] == myId ? cs.primary.withValues(alpha: 0.10) : null,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
                  child: Row(children: [
                    SizedBox(
                      width: 28,
                      child: Text('#${i + 1}',
                          style: TextStyle(fontWeight: FontWeight.bold, color: i < 3 ? Colors.amber.shade800 : null)),
                    ),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${list[i]['pc']}', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                        Text('${list[i]['toko']} · ${list[i]['area']}', style: const TextStyle(fontSize: 11)),
                      ]),
                    ),
                    Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                      Text(
                        _by == 'unit'
                            ? '${angka(toNum(list[i]['unit']))} ${bi('unit', '台')}'
                            : '${pct(list[i]).toStringAsFixed(0)}%',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      if (_hadiah(i + 1, hadiah) != null)
                        Text(rupiahSingkat(_hadiah(i + 1, hadiah)!),
                            style: TextStyle(fontSize: 11, color: warnaNaik, fontWeight: FontWeight.w600)),
                    ]),
                  ]),
                ),
            ],
          ]),
        ),
      ),
    );
  }
}
