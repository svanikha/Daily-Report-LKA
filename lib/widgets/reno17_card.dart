import 'package:flutter/material.dart';

import '../data/lka.dart';
import '../utils.dart';

/// Kartu PO & Sell out Reno 17 Series (produk fokus bulan ini).
/// PC: pencapaian sendiri. Atasan: total cakupan + tabel per area Sales.
class Reno17Card extends StatelessWidget {
  final Map<String, dynamic> data;
  final Map<String, dynamic> target;
  final HariKerja hk;
  final VoidCallback? onTap;
  final String? labelTombol;
  const Reno17Card({super.key, required this.data, required this.target, required this.hk, this.onTap, this.labelTombol});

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
        Text('${angka(capai)} unit', style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold, color: c)),
        Text(ada ? 'dari ${angka(tgt)} · ${_pct(capai, tgt)}' : 'Target menyusul', style: const TextStyle(fontSize: 11)),
        Text('Estimasi ${angka(est.round())}${ada ? ' (${_pct(est, tgt)})' : ''}',
            style: TextStyle(fontSize: 11, color: Colors.indigo.shade400, fontWeight: FontWeight.w600)),
        if (hari > 0) Text('+${angka(hari)} hari ini', style: const TextStyle(fontSize: 11)),
      ]),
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
            const Text('Produk fokus', style: TextStyle(fontSize: 11)),
          ]),
          const SizedBox(height: 8),
          IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Expanded(child: _kotak(context, 'PO Reno 17', toNum(data['po_bulan']), toNum(target['po']), toNum(data['po_hari']))),
              const SizedBox(width: 8),
              Expanded(
                  child: _kotak(context, 'Sell out Reno 17', toNum(data['so_bulan']), toNum(target['reno17']), toNum(data['so_hari']))),
            ]),
          ),
          if (varian.isNotEmpty) ...[
            const SizedBox(height: 10),
            const Text('PO per varian', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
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
            const Text('Per area Sales', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                headingRowHeight: 32,
                dataRowMinHeight: 30,
                dataRowMaxHeight: 40,
                columnSpacing: 14,
                horizontalMargin: 4,
                headingTextStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                columns: const [
                  DataColumn(label: Text('Area · Sales')),
                  DataColumn(label: Text('PO'), numeric: true),
                  DataColumn(label: Text('% PO'), numeric: true),
                  DataColumn(label: Text('Sell out'), numeric: true),
                  DataColumn(label: Text('% SO'), numeric: true),
                ],
                rows: [
                  for (final s in perSales)
                    DataRow(cells: [
                      DataCell(Text('${s['area']} · ${s['sales'] ?? '-'}', style: const TextStyle(fontSize: 12))),
                      DataCell(Text(angka(toNum(s['po'])))),
                      DataCell(Text(_pct(toNum(s['po']), toNum(s['target_po'])))),
                      DataCell(Text(angka(toNum(s['so'])))),
                      DataCell(Text(_pct(toNum(s['so']), toNum(s['target_so'])))),
                    ]),
                ],
              ),
            ),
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
