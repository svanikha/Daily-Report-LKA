import 'package:flutter/material.dart';

import '../bahasa.dart';
import '../services/session.dart';
import '../utils.dart';
import 'widgets.dart';

/// Pengumuman di halaman utama semua akun (di atas produk fokus), sebagai penanda program/insentif terbaru.
/// MT / RGM / Manajer LKA bisa menambah & menghapus pengumuman langsung dari kartu ini.
class PengumumanCard extends StatefulWidget {
  const PengumumanCard({super.key});

  @override
  State<PengumumanCard> createState() => _PengumumanCardState();
}

class _PengumumanCardState extends State<PengumumanCard> {
  static List<Map<String, dynamic>>? _cache;
  static DateTime? _cachePada;
  List<Map<String, dynamic>> _list = _cache ?? [];

  bool get _bolehAtur {
    final r = Session.current?.role;
    return r == 'mt' || r == 'rgm' || r == 'asrgm' || r == 'manajer';
  }

  @override
  void initState() {
    super.initState();
    _muat();
  }

  Future<void> _muat({bool paksa = false}) async {
    if (!paksa && _cache != null && _cachePada != null && DateTime.now().difference(_cachePada!) < const Duration(minutes: 10)) {
      return;
    }
    try {
      final res = await Session.db.from('pengumuman').select('id,teks').eq('aktif', true).order('urutan').order('id');
      _cache = asList(res);
      _cachePada = DateTime.now();
      if (mounted) setState(() => _list = _cache!);
    } catch (_) {
      // Tabel belum ada / offline: kartu tidak tampil.
    }
  }

  Future<void> _tambah() async {
    final c = TextEditingController();
    final teks = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(bi('Tambah pengumuman', '添加公告')),
        content: TextField(
          controller: c,
          autofocus: true,
          maxLines: 3,
          minLines: 1,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(hintText: 'Contoh: PO Reno 17 Series Bonus 50K/Unit'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(ctx, c.text.trim()), child: const Text('Simpan')),
        ],
      ),
    );
    if (teks == null || teks.isEmpty) return;
    try {
      final urutan = _list.length + 1;
      await Session.db.from('pengumuman').insert({'teks': teks, 'urutan': urutan});
      await _muat(paksa: true);
      if (mounted) showMsg(context, 'Pengumuman tampil di halaman utama semua akun');
    } catch (e) {
      if (mounted) showErr(context, e);
    }
  }

  Future<void> _hapus(Map<String, dynamic> p) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus pengumuman?'),
        content: Text('"${p['teks']}" tidak akan tampil lagi di halaman utama.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Hapus')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await Session.db.from('pengumuman').update({'aktif': false}).eq('id', p['id']);
      await _muat(paksa: true);
    } catch (e) {
      if (mounted) showErr(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_list.isEmpty && !_bolehAtur) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: const LinearGradient(colors: [Color(0xFFFF8A00), Color(0xFFE52E71)]),
        boxShadow: [BoxShadow(color: const Color(0xFFE52E71).withValues(alpha: 0.25), blurRadius: 10, offset: const Offset(0, 3))],
      ),
      padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const Icon(Icons.campaign, color: Colors.white, size: 20),
          const SizedBox(width: 6),
          Expanded(
            child: Text(bi('PENGUMUMAN', '公告'),
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, letterSpacing: 1, fontSize: 12)),
          ),
          if (_bolehAtur)
            IconButton(
              tooltip: bi('Tambah pengumuman', '添加公告'),
              visualDensity: VisualDensity.compact,
              onPressed: _tambah,
              icon: const Icon(Icons.add_circle, color: Colors.white),
            ),
        ]),
        if (_list.isEmpty)
          Text(bi('Belum ada pengumuman. Ketuk + untuk menambah.', '暂无公告。点击 + 添加。'), style: const TextStyle(color: Colors.white, fontSize: 12)),
        for (final p in _list)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(children: [
              const Icon(Icons.star_rounded, color: Color(0xFFFFE66D), size: 20),
              const SizedBox(width: 6),
              Expanded(
                child: Text('${p['teks']}',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15)),
              ),
              if (_bolehAtur)
                IconButton(
                  tooltip: 'Hapus',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => _hapus(p),
                  icon: const Icon(Icons.close, color: Colors.white70, size: 18),
                ),
            ]),
          ),
      ]),
    );
  }
}
