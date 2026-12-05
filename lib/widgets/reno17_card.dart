import 'package:flutter/material.dart';

import '../bahasa.dart';
import '../data/lka.dart';
import '../utils.dart';

/// Kartu PO & Sell out Reno 17 Series (produk fokus bulan ini).
/// PC: pencapaian sendiri. Atasan: total cakupan + tabel per area Sales.
class Reno17Card extends StatefulWidget {
  final Map<String, dynamic> data;
  final Map<String, dynamic> target;
  final HariKerja hk;
  final VoidCallback? onTap;
  final String? labelTombol;
  const Reno17Card({super.key, required this.data, required this.target, required this.hk, this.onTap, this.labelTombol});

  @override
  State<Reno17Card> createState() => _Reno17CardState();
}

class _Reno17CardState extends State<Reno17Card> {
  /// Ranking per area Sales: 'po' atau 'so' (sell out), tidak dijejerkan.
  String _by = 'so';
  Map<String, dynamic> get data => widget.data;
  Map<String, dynamic> get target => widget.target;
  HariKerja get hk => widget.hk;
  VoidCallback? get onTap => widget.onTap;
  String? get labelTombol => widget.labelTombol;

  String _pct(num a, num t) => t > 0 ? '${(a / t * 100).toStringAsFixed(0)}%' : '-';

  Widget _kotak(BuildContext context, String label, num capai, num tgt, num hari) {
    final ada = tgt > 0;
    final aman = ada && capai / tgt * 100 >= hk.timegone;
    final c = !ada ? Colors.blueGrey : (aman ? Colors.green.shade700 : Colors.red.shade700);
    final est = hk.estimasi(capai);
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: c.withValues(alpha: 0.25)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
        Text('${angka(capai)} ${bi('unit', '台')}', style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold, color: c)),
        Text(ada ? '${bi('dari', '目标')} ${angka(tgt)} · ${_pct(capai, tgt)}' : bi('Target menyusul', '目标待定'), style: const TextStyle(fontSize: 11)),
        Text('${bi('Estimasi', '预估')} ${angka(est.round())}${ada ? ' (${_pct(est, tgt)})' : ''}',
            style: TextStyle(fontSize: 11, color: Colors.indigo.shade400, fontWeight: FontWeight.w600)),
        if (hari > 0) Text('+${angka(hari)} ${bi('hari ini', '今日')}', style: const TextStyle(fontSize: 11)),
      ]),
    );
  }

  /// Tabel ranking area Sales untuk satu ukuran (PO atau Sell out), urut % target tertinggi.
  Widget _rankingSales(List<Map<String, dynamic>> perSales) {
    final k = _by, kt = _by == 'po' ? 'target_po' : 'target_so';
    num pct(Map<String, dynamic> s) => toNum(s[kt]) > 0 ? toNum(s[k]) / toNum(s[kt]) * 100 : -1;
    final urut = [...perSales]..sort((a, b) {
        final c = pct(b).compareTo(pct(a));
        return c != 0 ? c : toNum(b[k]).compareTo(toNum(a[k]));
      });
    Color warna(Map<String, dynamic> s) =>
        toNum(s[kt]) <= 0 ? Colors.blueGrey : (pct(s) >= hk.timegone ? Colors.green.shade700 : Colors.red.shade700);
    const st = TextStyle(fontSize: 12);
    return Table(
      columnWidths: const {0: FixedColumnWidth(26), 1: FlexColumnWidth(2.4)},
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      children: [
        TableRow(
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: Colors.grey.shade400))),
          children: [
            for (final h in ['#', bi('Area · Sales', '区域 · 销售'), _by == 'po' ? 'PO' : bi('Sell out', '零售'), bi('Target', '目标'), '%', bi('Est.', '预估')])
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Text(h, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold)),
              ),
          ],
        ),
        for (var i = 0; i < urut.length; i++)
          TableRow(children: [
            Text('${i + 1}', textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Text('${urut[i]['area']}\n${urut[i]['sales'] ?? '-'}', textAlign: TextAlign.center, style: st),
            ),
            Text(angka(toNum(urut[i][k])), textAlign: TextAlign.center, style: st.copyWith(fontWeight: FontWeight.bold)),
            Text(toNum(urut[i][kt]) > 0 ? angka(toNum(urut[i][kt])) : '-', textAlign: TextAlign.center, style: st),
            Text(_pct(toNum(urut[i][k]), toNum(urut[i][kt])),
                textAlign: TextAlign.center, style: st.copyWith(fontWeight: FontWeight.bold, color: warna(urut[i]))),
            Text(angka(hk.estimasi(toNum(urut[i][k])).round()),
                textAlign: TextAlign.center, style: st.copyWith(color: Colors.indigo.shade400)),
          ]),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final varian = asList(data['varian']);
    final perSales = asList(data['per_sales']);
    final c = Theme.of(context).colorScheme.primary;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Icon(Icons.star, size: 18, color: c),
            const SizedBox(width: 6),
            const Expanded(child: Text('RENO 17 SERIES', style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 0.5))),
            Text(bi('Produk fokus', '重点产品'), style: const TextStyle(fontSize: 11)),
          ]),
          const SizedBox(height: 8),
          IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Expanded(child: _kotak(context, 'PO Reno 17', toNum(data['po_bulan']), toNum(target['po']), toNum(data['po_hari']))),
              const SizedBox(width: 8),
              Expanded(
                  child: _kotak(context, bi('Sell out Reno 17', 'Reno 17 零售'), toNum(data['so_bulan']), toNum(target['reno17']), toNum(data['so_hari']))),
            ]),
          ),
          if (varian.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(bi('PO per varian', '各型号 PO'), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
            for (final v in varian)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(children: [
                  Expanded(child: Text('${v['varian']} · ${v['warna']}', style: const TextStyle(fontSize: 12.5))),
                  if (toNum(v['hari']) > 0) Text('+${angka(toNum(v['hari']))}  ', style: const TextStyle(fontSize: 11)),
                  Text('${angka(toNum(v['bulan']))} unit', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                ]),
              ),
          ],
          if (perSales.length > 1) ...[
            const SizedBox(height: 10),
            Row(children: [
              Expanded(
                  child: Text(bi('Ranking per area Sales', '各销售区域排名'), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold))),
              SegmentedButton<String>(
                showSelectedIcon: false,
                style: const ButtonStyle(visualDensity: VisualDensity.compact, tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                segments: [
                  ButtonSegment(value: 'po', label: Text(bi('By PO', '按 PO'), style: const TextStyle(fontSize: 12))),
                  ButtonSegment(value: 'so', label: Text(bi('By Sell out', '按零售'), style: const TextStyle(fontSize: 12))),
                ],
                selected: {_by},
                onSelectionChanged: (v) => setState(() => _by = v.first),
              ),
            ]),
            const SizedBox(height: 4),
            _rankingSales(perSales),
          ],
          if (onTap != null) ...[
            const SizedBox(height: 8),
            FilledButton.tonalIcon(
              onPressed: onTap,
              icon: const Icon(Icons.add_shopping_cart),
              label: Text(labelTombol ?? 'Input PO Reno 17'),
            ),
          ],
        ]),
      ),
    );
  }
}
