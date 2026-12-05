import 'package:flutter/material.dart';

import '../../services/presence_service.dart';
import '../../services/session.dart';
import '../../utils.dart';
import '../../widgets/status_online.dart';
import '../../widgets/widgets.dart';

/// Riwayat login Sales & Trainer (untuk RGM, Asisten RGM, MT, Manajer LKA):
/// status online, login terakhir, terakhir aktif. Ketuk nama untuk riwayat login / buka aplikasi / keluar.
class RiwayatLoginScreen extends StatefulWidget {
  const RiwayatLoginScreen({super.key});

  @override
  State<RiwayatLoginScreen> createState() => _RiwayatLoginScreenState();
}

class _RiwayatLoginScreenState extends State<RiwayatLoginScreen> {
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _rows = [];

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
      _rows = asList(await Session.db
          .from('profiles')
          .select('id,nama,role,aktif,auth_uid,logged_in,last_seen,last_login')
          .inFilter('role', ['trainer', 'sales'])
          .eq('aktif', true)
          .order('nama'));
    } catch (e) {
      _error = errMsg(e);
    }
    if (mounted) setState(() => _loading = false);
  }

  Widget _tile(Map<String, dynamic> p) {
    final s = StatusOnline.dari(p, parseWib);
    return Card(
      margin: const EdgeInsets.only(bottom: 4),
      child: ListTile(
        leading: LampuOnline(online: s.online, size: 14),
        title: Text('${p['nama']}', style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          StatusOnlineRow(status: s),
          Text('Login terakhir: ${s.lastLogin == null ? '-' : waktuSingkat(s.lastLogin!)}',
              style: const TextStyle(fontSize: 11.5)),
        ]),
        trailing: const Icon(Icons.history),
        onTap: () => showRiwayatLogin(context, '${p['id']}', '${p['nama']}', s),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final trainer = _rows.where((p) => p['role'] == 'trainer').toList();
    final sales = _rows.where((p) => p['role'] == 'sales').toList();
    int online(List<Map<String, dynamic>> l) => l.where((p) => StatusOnline.dari(p, parseWib).online).length;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Riwayat login Sales & Trainer'),
        actions: [IconButton(onPressed: _load, icon: const Icon(Icons.refresh), tooltip: 'Muat ulang')],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? ErrorRetry(error: _error!, onRetry: _load)
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(padding: const EdgeInsets.all(12), children: [
                    InfoBanner(
                      'Lampu hijau = sedang online (aplikasi terbuka < ${PresenceService.batasOnline.inMinutes} menit lalu). '
                      'Ketuk nama untuk melihat riwayat login, buka aplikasi, dan keluar.',
                      icon: Icons.info_outline,
                    ),
                    SectionHeader('Trainer · ${online(trainer)}/${trainer.length} online'),
                    for (final p in trainer) _tile(p),
                    SectionHeader('Sales · ${online(sales)}/${sales.length} online'),
                    for (final p in sales) _tile(p),
                  ]),
                ),
    );
  }
}
