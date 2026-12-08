import 'package:flutter/foundation.dart' show ValueNotifier;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../bahasa.dart';
import '../utils.dart';

class Profile {
  final String id;
  final String nama;

  /// mt, trainer, sales, pc
  final String role;
  final int? storeId;
  final String toko;
  final int? areaId;
  final String area;
  final String email;
  final String? sales;
  final String? trainer;

  const Profile({
    required this.id,
    required this.nama,
    required this.role,
    this.storeId,
    this.toko = '',
    this.areaId,
    this.area = '',
    required this.email,
    this.sales,
    this.trainer,
  });

  bool get isPc => role == 'pc';
  bool get isSales => role == 'sales';
  bool get isTrainer => role == 'trainer';
  /// MT dan RGM (RGM: di atas Manajer LKA, akses setara MT).
  bool get isMt => role == 'mt' || role == 'rgm' || role == 'asrgm';
  bool get isRgm => role == 'rgm';
  /// Hanya akun MT (tanpa RGM / Asisten RGM): satu-satunya yang bisa melihat laporan gambar orang lain.
  bool get isMtUtama => role == 'mt';

  /// PIC IoT: melihat semua area (fokus pencapaian IoT), tanpa mengubah data.
  bool get isPicIot => role == 'pic_iot';

  /// Manajer LKA: melihat semua area seperti MT, tanpa bisa mengubah data.
  bool get isManajer => role == 'manajer';
  bool get lihatSemua => isMt || isManajer || isPicIot;
  bool get bolehUbah => !isManajer && !isPicIot;

  /// MT, Trainer, dan Sales memakai beranda atasan.
  bool get usesAdminHome => !isPc;

  String get roleLabel => labelRole(role);

  /// Ringkasan cakupan untuk judul layar.
  String get cakupan => switch (role) {
        'rgm' || 'asrgm' || 'mt' || 'manajer' || 'pic_iot' => bi('Semua area', '全部区域'),
        'trainer' => 'Wilayah Trainer',
        'sales' => area.isEmpty ? 'Belum punya area' : 'Area $area',
        _ => toko,
      };

  factory Profile.fromMap(Map<String, dynamic> m) => Profile(
        id: m['id'] as String,
        nama: (m['nama'] ?? '') as String,
        role: (m['role'] ?? 'pc') as String,
        storeId: m['store_id'] == null ? null : toNum(m['store_id']).toInt(),
        toko: (m['toko'] ?? '') as String,
        areaId: m['area_id'] == null ? null : toNum(m['area_id']).toInt(),
        area: (m['area'] ?? '') as String,
        email: (m['email'] ?? '') as String,
        sales: m['sales'] as String?,
        trainer: m['trainer'] as String?,
      );
}

String labelRole(String role) => switch (role) {
      'pc' => bi('Product Consultant', '促销员 (PC)'),
      'sales' => bi('Sales', '销售 (Sales)'),
      'trainer' => bi('Trainer', '培训师 (Trainer)'),
      'rgm' => 'RGM',
      'asrgm' => bi('Asisten RGM', 'RGM 助理'),
      'pic_iot' => bi('PIC IoT', 'IoT 负责人'),
      'mt' => bi('Manajer Trainer', '培训经理 (MT)'),
      'manajer' => bi('Manajer LKA', 'LKA 经理'),
      _ => role,
    };

class Session {
  static Profile? current;

  /// Naik setiap data akun berubah, agar tampilan ikut diperbarui.
  static final perubahan = ValueNotifier<int>(0);

  static SupabaseClient get db => Supabase.instance.client;

  static Future<Profile?> load() async {
    if (db.auth.currentSession == null) {
      current = null;
      segarkanBahasa();
      return null;
    }
    final res = await db.rpc('my_profile');
    if (res == null) {
      current = null;
      segarkanBahasa();
      return null;
    }
    current = Profile.fromMap(asMap(res));
    segarkanBahasa();
    return current;
  }
}
