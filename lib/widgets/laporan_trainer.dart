import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../data/lka.dart';
import '../utils.dart';
import 'sell_out_card.dart';
import 'widgets.dart';

/// Laporan harian Trainer: pencapaian area, estimasi (timegone), dan klasifikasi PC.
/// Dibuka dengan mengetuk kartu; bisa dibagikan ke Feishu/Lark sebagai teks.
class LaporanTrainerCard extends StatefulWidget {
  final String nama;
  final DateTime tanggal;
  final HariKerja hk;
  final Map<String, dynamic> bulan;
  final Map<String, dynamic> target;
  final List<Map<String, dynamic>> pcs;
  const LaporanTrainerCard({
    super.key,
    required this.nama,
    required this.tanggal,
    required this.hk,
    required this.bulan,
    required this.target,
    required this.pcs,
  });

  @override
  State<LaporanTrainerCard> createState() => _LaporanTrainerCardState();
}

class _LaporanTrainerCardState extends State<LaporanTrainerCard> {
  bool _buka = false;

  String _pct(num a, num t) => t > 0 ? '${(a / t * 100).toStringAsFixed(0)}%' : '-';

  String _teks() {
    final hk = widget.hk;
    final b = widget.bulan, t = widget.target;
    final pcs = widget.pcs;
    String baris(String label, num capai, num target, String Function(num) f) =>
        '$label : ${f(capai)}${target > 0 ? ' / ${f(target)} (${_pct(capai, target)})' : ''}';
    String est(String label, num capai, num target, String Function(num) f) {
      final e = hk.estimasi(capai);
      return '$label : ${f(e.round())}${target > 0 ? ' (${_pct(e, target)})' : ''}';
    }

    String unit(num v) => '${angka(v)} unit';
    final masuk = pcs.where((p) => p['libur'] == null).toList();
    final offday = pcs.where((p) => p['libur'] != null).toList();
    final closing = masuk.where((p) => toNum(p['unit_hari']) + toNum(p['iot_hari']) > 0).toList();
    final nosell = masuk.where((p) => p['nosell_hari'] == true).toList();
    final under10 = pcs.where((p) => toNum(p['unit']) > 0 && toNum(p['unit']) < 10).toList();
    final nol = pcs.where((p) => toNum(p['unit']) == 0).toList();
    String nama(List<Map<String, dynamic>> l) => l.isEmpty ? '' : '\n${l.map((p) => '  - ${p['pc']} (${p['toko']})').join('\n')}';
    String namaUnit(List<Map<String, dynamic>> l) =>
        l.isEmpty ? '' : '\n${l.map((p) => '  - ${p['pc']} (${p['toko']}): ${angka(toNum(p['unit']))} unit').join('\n')}';

    return [
      'LAPORAN TRAINER ${widget.nama.toUpperCase()}',
      hariTgl(widget.tanggal),
      'Timegone ${hk.timegoneText}',
      '',
      'Pencapaian area',
      baris('Unit', toNum(b['unit']), toNum(t['unit']), unit),
      baris('Value', toNum(b['value']), toNum(t['value']), rupiah),
      baris('IoT', toNum(b['iot']), toNum(t['iot']), unit),
      baris('Tipe Fokus', toNum(b['fokus']), toNum(t['fokus']), unit),
      '',
      'Estimasi pencapaian',
      est('Unit', toNum(b['unit']), toNum(t['unit']), unit),
      est('Value', toNum(b['value']), toNum(t['value']), rupiah),
      est('IoT', toNum(b['iot']), toNum(t['iot']), unit),
      est('Tipe Fokus', toNum(b['fokus']), toNum(t['fokus']), unit),
      '',
      'Klasifikasi PC',
      'Total PC Masuk : ${masuk.length}',
      'Total PC Offday : ${offday.length}${nama(offday)}',
      'Total PC Closing : ${closing.length}',
      'Total PC Nosell : ${nosell.length}${nama(nosell)}',
      'PC Under 10 Unit : ${under10.length}${namaUnit(under10)}',
      'PC 0 Unit : ${nol.length}${nama(nol)}',
    ].join('\n');
  }

  Future<void> _bagikan(String teks) async {
    try {
      await SharePlus.instance.share(ShareParams(text: teks, subject: 'Laporan Trainer ${widget.nama}'));
    } catch (e) {
      if (mounted) showErr(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final teks = _buka ? _teks() : '';
    return Card(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ListTile(
          leading: const Icon(Icons.assignment),
          title: const Text('Laporan Trainer', style: TextStyle(fontWeight: FontWeight.bold)),
          subtitle: Text('Pencapaian, estimasi & klasifikasi PC · ${rupiahSingkat(toNum(widget.bulan['value']))}'),
          trailing: Icon(_buka ? Icons.expand_less : Icons.expand_more),
          onTap: () => setState(() => _buka = !_buka),
        ),
        if (_buka) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: SelectableText(teks, style: const TextStyle(fontSize: 13, height: 1.35)),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: FilledButton.icon(
              onPressed: () => _bagikan(teks),
              icon: const Icon(Icons.share),
              label: const Text('Bagikan ke Feishu/Lark'),
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(44)),
            ),
          ),
        ],
      ]),
    );
  }
}
