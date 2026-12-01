import '../services/session.dart';
import '../utils.dart';

/// Cara bayar penjualan (disimpan di sales.metode + sales.cara_bayar).
const cashViaList = ['Transfer', 'Tunai'];
const kreditViaList = ['Avanto', 'Kredivo', 'HCI', 'Indodana', 'Kreditplus', 'Akulaku', 'Yesscredit'];

/// Kategori user (pembeli), disimpan di sales.kategori_user.
const kategoriUserList = ['Walk-in', 'Databased', 'Online'];

/// Leasing untuk cek limit (sama dengan pilihan Kredit di penjualan).
const leasingList = kreditViaList;

/// Batas laporan malam PC: 22.30 WIB.
const batasLaporanText = '22.30';

DateTime batasLaporanPada(DateTime tanggal) => DateTime(tanggal.year, tanggal.month, tanggal.day, 22, 30);

bool lewatBatasLaporan([DateTime? wib]) {
  final w = wib ?? wibNow();
  return w.hour * 60 + w.minute >= 22 * 60 + 30;
}

/// Segmen harga MS Allbrand.
const segmenList = ['lt3', '3to6', 'gt6'];
const segmenLabel = {'lt3': '< 3 jt', '3to6': '3 jt - 6 jt', 'gt6': '6 jt up'};

/// Segmen yang berlaku untuk satu brand (Apple hanya 6 jt up).
List<String> segmenBrand(String nama) => nama.toLowerCase() == 'apple' ? const ['gt6'] : segmenList;

/// Hari kerja & timegone dalam satu bulan.
/// timegone = tanggal / jumlah hari di bulan itu (10/30 = 33%).
/// sisa hari kerja = hari berjalan s.d. akhir bulan (termasuk hari ini) dikurangi offday PC.
class HariKerja {
  final int hariKe;
  final int totalHari;
  final int sisaHariKerja;
  final int offdaySisa;
  const HariKerja({required this.hariKe, required this.totalHari, required this.sisaHariKerja, required this.offdaySisa});

  factory HariKerja.dari(DateTime tanggal, {int offdaySisa = 0}) {
    final total = monthEnd(tanggal).day;
    final sisa = total - tanggal.day + 1 - offdaySisa;
    return HariKerja(hariKe: tanggal.day, totalHari: total, sisaHariKerja: sisa < 0 ? 0 : sisa, offdaySisa: offdaySisa);
  }

  double get timegone => hariKe / totalHari * 100;
  /// Estimasi akhir bulan mengikuti timegone: capaian ÷ timegone (mis. 30 unit di timegone 50% → 60 unit).
  num estimasi(num capai) => timegone > 0 ? capai * 100 / timegone : capai;

  String get timegoneText => '$hariKe/$totalHari = ${timegone.toStringAsFixed(0)}%';

  num perHari(num target, num capai) {
    final kurang = target - capai;
    if (kurang <= 0 || sisaHariKerja <= 0) return 0;
    return kurang / sisaHariKerja;
  }
}

/// Jenis target bulanan (per toko dan per PC).
class TargetDef {
  final String jenis;
  final String label;
  final bool rupiah;
  const TargetDef(this.jenis, this.label, {this.rupiah = false});
}

const targetDefs = [
  TargetDef('unit', 'Unit HP'),
  TargetDef('value', 'Value HP', rupiah: true),
  TargetDef('fokus', 'Tipe fokus (unit)'),
  TargetDef('iot', 'Unit IoT'),
  TargetDef('iot_value', 'Value IoT', rupiah: true),
];

/// Filter data beranda & kartu bersama. Semua null = seluruh cakupan akun.
class Cakupan {
  final String? trainerId;
  final String? salesId;
  final int? storeId;
  final String? pcId;
  const Cakupan({this.trainerId, this.salesId, this.storeId, this.pcId});

  Map<String, dynamic> get params =>
      {'p_sales': salesId, 'p_store': storeId, 'p_pc': pcId, if (trainerId != null) 'p_trainer': trainerId};
  String get key => '${trainerId ?? ''}|${salesId ?? ''}|${storeId ?? ''}|${pcId ?? ''}';
  bool get semua => trainerId == null && salesId == null && storeId == null && pcId == null;

  @override
  bool operator ==(Object other) => other is Cakupan && other.key == key;

  @override
  int get hashCode => key.hashCode;
}

/// Satu PC pada satu tanggal: konteks semua layar input harian.
/// Stok & MS Allbrand memakai [storeId] (per toko); penjualan, cek limit, laporan memakai [pcId].
class PcHari {
  final String pcId;
  final String pcNama;
  final int storeId;
  final String toko;
  final int areaId;
  final String area;
  final DateTime tanggal;

  /// offday | izin | null
  final String? libur;

  const PcHari({
    required this.pcId,
    required this.pcNama,
    required this.storeId,
    required this.toko,
    required this.areaId,
    this.area = '',
    required this.tanggal,
    this.libur,
  });

  factory PcHari.dariProfil(Profile p) => PcHari(
        pcId: p.id,
        pcNama: p.nama,
        storeId: p.storeId!,
        toko: p.toko,
        areaId: p.areaId ?? 0,
        area: p.area,
        tanggal: wibToday(),
      );

  PcHari salin({DateTime? tanggal, String? libur, bool hapusLibur = false, int? areaId, String? area}) => PcHari(
        pcId: pcId,
        pcNama: pcNama,
        storeId: storeId,
        toko: toko,
        areaId: areaId ?? this.areaId,
        area: area ?? this.area,
        tanggal: tanggal == null ? this.tanggal : dateOnly(tanggal),
        libur: hapusLibur ? null : (libur ?? (tanggal == null ? this.libur : null)),
      );

  String get tgl => ymd(tanggal);
  bool get hariIni => isSameDay(tanggal, wibToday());
  bool get milikSaya => Session.current?.id == pcId;

  /// Sama dengan server can_write_daily / can_write_pc (stok, cek limit, tanda nihil).
  /// PC: datanya sendiri, tanggal berapa pun s.d. hari ini, tanpa batas jam.
  bool get bolehIsiHarian {
    final me = Session.current;
    if (me == null || tanggal.isAfter(wibToday())) return false;
    if (me.isPc) return milikSaya;
    if (!me.bolehUbah) return false; // Manajer LKA hanya melihat
    return true; // atasan: koreksi data PC di cakupannya (dijaga server)
  }

  /// Sama dengan server can_write_sales.
  bool get bolehIsiPenjualan => bolehIsiHarian;

  /// Kirim laporan harian tetap hanya hari ini sebelum batas jam laporan.
  bool get bolehKirimLaporan => (Session.current?.isPc ?? false) && milikSaya && hariIni && !lewatBatasLaporan();

  String get alasanTerkunci => 'Tanggal ini belum bisa diisi.';
}

/// Label kehadiran PC: OFFDAY / IZIN / SAKIT.
String labelLibur(String status) => switch (status) { 'izin' => 'IZIN', 'sakit' => 'SAKIT', _ => 'OFFDAY' };

String jamMenit(DateTime d) => '${d.hour.toString().padLeft(2, '0')}.${d.minute.toString().padLeft(2, '0')}';

/// Skor ranking pencapaian (PC / Sales / Trainer): rata-rata % capai terhadap target
/// Unit, Value, dan Tipe fokus (hanya yang punya target). -1 jika belum ada target sama sekali.
num skorCapai(Map<String, dynamic> r) {
  final p = <num>[
    for (final k in const ['unit', 'value', 'fokus'])
      if (toNum(r['target_$k']) > 0) toNum(r[k]) / toNum(r['target_$k']) * 100,
  ];
  return p.isEmpty ? -1 : p.reduce((a, b) => a + b) / p.length;
}

/// Urutan ranking: skor % tertinggi, lalu value, lalu unit.
int urutCapai(Map<String, dynamic> a, Map<String, dynamic> b) {
  final k = skorCapai(b).compareTo(skorCapai(a));
  if (k != 0) return k;
  final v = toNum(b['value']).compareTo(toNum(a['value']));
  return v != 0 ? v : toNum(b['unit']).compareTo(toNum(a['unit']));
}
