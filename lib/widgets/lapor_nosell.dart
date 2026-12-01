import 'package:flutter/material.dart';

import '../services/session.dart';
import '../utils.dart';
import 'widgets.dart';

/// Sales/Trainer/MT: tandai NOSELL sekaligus untuk PC yang belum kirim laporan dan belum ada penjualan
/// pada tanggal itu. PC yang offday/izin/sakit tidak ditampilkan.
class LaporNosellCard extends StatefulWidget {
  final List<Map<String, dynamic>> pcs;
  final DateTime tanggal;
  final VoidCallback onSelesai;
  const LaporNosellCard({super.key, required this.pcs, required this.tanggal, required this.onSelesai});

  @override
  State<LaporNosellCard> createState() => _LaporNosellCardState();
}

class _LaporNosellCardState extends State<LaporNosellCard> {
  final Set<String> _pilih = {};
  bool _busy = false;
  bool _buka = false; // daftar PC muncul hanya setelah kartu diketuk

  List<Map<String, dynamic>> get _calon => [
        for (final p in widget.pcs)
          if (p['libur'] == null &&
              p['laporan_pada'] == null &&
              p['nosell_hari'] != true &&
              toNum(p['unit_hari']) == 0 &&
              toNum(p['iot_hari']) == 0)
            p,
      ];

  int get _sudahNosell => widget.pcs.where((p) => p['nosell_hari'] == true).length;

  Future<void> _simpan() async {
    final calon = {for (final p in _calon) '${p['pc_id']}': p};
    final rows = [
      for (final id in _pilih)
        if (calon[id] != null)
          {
            'pc_id': id,
            'store_id': calon[id]!['store_id'],
            'tanggal': ymd(widget.tanggal),
            'modul': 'penjualan',
            'oleh': Session.current?.id,
          },
    ];
    if (rows.isEmpty) return;
    final ok = await confirmDialog(context, 'Tandai ${rows.length} PC NOSELL?',
        'PC terpilih ditandai NOSELL tanggal ${tglPendek(widget.tanggal)}. Jika PC menambah penjualan di tanggal itu, '
        'tanda NOSELL terhapus otomatis.',
        yes: 'Tandai');
    if (!ok) return;
    setState(() => _busy = true);
    try {
      await Session.db.from('checkins').upsert(rows, onConflict: 'pc_id,tanggal,modul');
      _pilih.clear();
      if (mounted) showMsg(context, '${rows.length} PC ditandai NOSELL');
      widget.onSelesai();
    } catch (e) {
      if (mounted) showErr(context, e);
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final calon = _calon;
    _pilih.removeWhere((id) => !calon.any((p) => '${p['pc_id']}' == id));
    final semua = calon.isNotEmpty && _pilih.length == calon.length;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          InkWell(
            onTap: () => setState(() => _buka = !_buka),
            child: Row(children: [
            const Icon(Icons.report_off, color: Colors.red),
            const SizedBox(width: 8),
            Expanded(
              child: Text('Lapor PC NOSELL · ${tglPendek(widget.tanggal)}',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
            ),
            Pill('NOSELL $_sudahNosell PC', color: _sudahNosell > 0 ? Colors.red.shade700 : Colors.green.shade700),
            Icon(_buka ? Icons.expand_less : Icons.expand_more),
          ]),
          ),
          if (_buka) ...[
          const SizedBox(height: 4),
          Text(
            calon.isEmpty
                ? 'Tidak ada PC yang perlu dilaporkan: semua sudah kirim laporan, ada penjualan, NOSELL, atau libur.'
                : '${calon.length} PC belum kirim laporan dan belum ada penjualan. Pilih yang NOSELL lalu tekan tombol.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          if (calon.isNotEmpty) ...[
            CheckboxListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              value: semua,
              onChanged: _busy
                  ? null
                  : (v) => setState(() {
                        _pilih.clear();
                        if (v == true) _pilih.addAll(calon.map((p) => '${p['pc_id']}'));
                      }),
              title: const Text('Pilih semua', style: TextStyle(fontWeight: FontWeight.w600)),
            ),
            for (final p in calon)
              CheckboxListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                value: _pilih.contains('${p['pc_id']}'),
                onChanged: _busy
                    ? null
                    : (v) => setState(() => v == true ? _pilih.add('${p['pc_id']}') : _pilih.remove('${p['pc_id']}')),
                title: Text('${p['pc']}'),
                subtitle: Text('${p['toko']}'),
              ),
            const SizedBox(height: 6),
            FilledButton.icon(
              onPressed: _busy || _pilih.isEmpty ? null : _simpan,
              icon: busyIcon(_busy, Icons.report_off),
              label: Text('Tandai NOSELL (${_pilih.length} PC)'),
              style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700, minimumSize: const Size.fromHeight(44)),
            ),
          ],
          ],
        ]),
      ),
    );
  }
}
