import 'package:flutter/material.dart';

import '../../data/lka.dart';
import '../../data/reno17.dart';
import '../../services/cache_data.dart';
import '../../services/session.dart';
import '../../utils.dart';
import '../../widgets/widgets.dart';

/// PO Reno 17 Series satu PC: tambah PO (varian, warna, jumlah) per tanggal dan riwayat bulan ini.
class PoReno17Screen extends StatefulWidget {
  final PcHari toko;
  const PoReno17Screen({super.key, required this.toko});

  @override
  State<PoReno17Screen> createState() => _PoReno17ScreenState();
}

class _PoReno17ScreenState extends State<PoReno17Screen> {
  bool _loading = true;
  bool _busy = false;
  bool _changed = false;
  String? _error;
  List<Map<String, dynamic>> _rows = [];
  late DateTime _tgl = widget.toko.tanggal;

  PcHari get t => widget.toko;
  DateTime get _awal => DateTime(_tgl.year, _tgl.month, 1);

  bool get _boleh {
    final me = Session.current;
    if (me == null || _tgl.isAfter(wibToday())) return false;
    return (me.isPc && me.id == t.pcId) || me.bolehUbah;
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final akhir = DateTime(_awal.year, _awal.month + 1, 0);
      _rows = asList(await Session.db
          .from('po_reno17')
          .select('id,tanggal,varian,warna,qty,created_at')
          .eq('pc_id', t.pcId)
          .gte('tanggal', ymd(_awal))
          .lte('tanggal', ymd(akhir))
          .order('tanggal', ascending: false)
          .order('created_at', ascending: false));
    } catch (e) {
      _error = errMsg(e);
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _pilihTanggal() async {
    final d = await showDatePicker(context: context, initialDate: _tgl, firstDate: DateTime(2026, 1, 1), lastDate: wibToday());
    if (d == null) return;
    final pindahBulan = d.month != _tgl.month || d.year != _tgl.year;
    setState(() => _tgl = dateOnly(d));
    if (pindahBulan) _load();
  }

  Future<void> _tambah() async {
    String varian = varianReno17.keys.first;
    String warna = varianReno17[varian]!.first;
    var qty = 1;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text('PO Reno 17 · ${tglPendek(_tgl)}'),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            DropdownButtonFormField<String>(
              initialValue: varian,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Varian'),
              items: [for (final v in varianReno17.keys) DropdownMenuItem(value: v, child: Text(v))],
              onChanged: (v) => setD(() {
                varian = v!;
                if (!varianReno17[varian]!.contains(warna)) warna = varianReno17[varian]!.first;
              }),
            ),
            const SizedBox(height: 12),
            const Text('Warna', style: TextStyle(fontSize: 12)),
            Wrap(spacing: 6, children: [
              for (final w in varianReno17[varian]!)
                ChoiceChip(label: Text(w), selected: warna == w, onSelected: (_) => setD(() => warna = w)),
            ]),
            const SizedBox(height: 8),
            Row(children: [
              const Text('Jumlah'),
              const Spacer(),
              IconButton(onPressed: qty > 1 ? () => setD(() => qty--) : null, icon: const Icon(Icons.remove_circle_outline)),
              Text('$qty', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              IconButton(onPressed: () => setD(() => qty++), icon: const Icon(Icons.add_circle_outline)),
            ]),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Simpan')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    setState(() => _busy = true);
    try {
      await Session.db.from('po_reno17').insert({
        'store_id': t.storeId,
        'pc_id': t.pcId,
        'tanggal': ymd(_tgl),
        'varian': varian,
        'warna': warna,
        'qty': qty,
        'diinput_oleh': Session.current?.id,
      });
      _changed = true;
      await CacheData.bersihkan();
      if (mounted) showMsg(context, 'PO $varian $warna x$qty tersimpan');
      await _load();
    } catch (e) {
      if (mounted) showErr(context, e);
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _hapus(Map<String, dynamic> r) async {
    final ok = await confirmDialog(context, 'Hapus PO ini?', '${r['varian']} · ${r['warna']} x${r['qty']} (${r['tanggal']})',
        yes: 'Hapus');
    if (!ok) return;
    try {
      await Session.db.from('po_reno17').delete().eq('id', '${r['id']}');
      _changed = true;
      await CacheData.bersihkan();
      await _load();
    } catch (e) {
      if (mounted) showErr(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final total = _rows.fold<num>(0, (a, r) => a + toNum(r['qty']));
    final hariIni = _rows.where((r) => r['tanggal'] == ymd(_tgl)).fold<num>(0, (a, r) => a + toNum(r['qty']));
    final perVarian = <String, num>{};
    for (final r in _rows) {
      final k = '${r['varian']} · ${r['warna']}';
      perVarian[k] = (perVarian[k] ?? 0) + toNum(r['qty']);
    }
    final perTgl = <String, List<Map<String, dynamic>>>{};
    for (final r in _rows) {
      perTgl.putIfAbsent('${r['tanggal']}', () => []).add(r);
    }
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.pop(context, _changed);
      },
      child: Scaffold(
        appBar: AppBar(
          title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('PO Reno 17 Series'),
            Text('${t.pcNama} · ${t.toko}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.normal)),
          ]),
          actions: [IconButton(onPressed: _pilihTanggal, icon: const Icon(Icons.calendar_month), tooltip: 'Pilih tanggal')],
        ),
        floatingActionButton: _boleh && !_loading
            ? FloatingActionButton.extended(
                onPressed: _busy ? null : _tambah,
                icon: busyIcon(_busy, Icons.add),
                label: Text('Tambah PO ${tglPendek(_tgl)}'),
              )
            : null,
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? ErrorRetry(error: _error!, onRetry: _load)
                : RefreshIndicator(
                    onRefresh: _load,
                    child: ListView(padding: const EdgeInsets.fromLTRB(12, 8, 12, 96), children: [
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('PO ${namaBulan(_tgl)}: ${angka(total)} unit',
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                            Text('Tanggal ${tglPendek(_tgl)}: ${angka(hariIni)} unit', style: Theme.of(context).textTheme.bodySmall),
                            const Divider(),
                            if (perVarian.isEmpty) const Text('Belum ada PO bulan ini'),
                            for (final e in perVarian.entries)
                              Row(children: [
                                Expanded(child: Text(e.key, style: const TextStyle(fontSize: 13))),
                                Text('${angka(e.value)} unit', style: const TextStyle(fontWeight: FontWeight.w600)),
                              ]),
                          ]),
                        ),
                      ),
                      for (final e in perTgl.entries) ...[
                        SectionHeader(tglPendek(parseDate(e.key))),
                        for (final r in e.value)
                          Card(
                            margin: const EdgeInsets.only(bottom: 4),
                            child: ListTile(
                              dense: true,
                              leading: const Icon(Icons.phone_android),
                              title: Text('${r['varian']}'),
                              subtitle: Text('${r['warna']}'),
                              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                                Text('x${r['qty']}', style: const TextStyle(fontWeight: FontWeight.bold)),
                                if ((Session.current?.isPc ?? false) || (Session.current?.bolehUbah ?? false))
                                  IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => _hapus(r)),
                              ]),
                            ),
                          ),
                      ],
                    ]),
                  ),
      ),
    );
  }
}
