-- Analisa efektivitas aplikasi Daily Report LKA (untuk presentasi).
-- Hanya MEMBACA data, tidak mengubah apa pun. Jalankan di Supabase -> SQL Editor,
-- lalu unduh hasilnya sebagai CSV (tombol "Export" / "Download CSV" di bawah hasil).
-- Hasil: aspek | metrik | bulan | nilai | keterangan  (per bulan sejak aplikasi dipakai).

with
hari_ini as (select (now() at time zone 'Asia/Jakarta')::date as d),
mulai as (select coalesce(least((select min(tanggal) from public.sales), (select min(tanggal) from public.daily_reports)),
                          (select d from hari_ini)) as d),
-- Semua tanggal sejak data pertama s.d. hari ini
tgl as (select g::date as d from generate_series((select d from mulai), (select d from hari_ini), interval '1 day') g),
pc as (select id, store_id, created_at::date as dibuat from public.profiles where role = 'pc' and aktif and store_id is not null),
-- Hari wajib kerja per PC: sejak akun dibuat, dikurangi offday / izin / sakit
pc_hari as (
  select p.id as pc_id, p.store_id, t.d,
         s.status
    from pc p join tgl t on t.d >= p.dibuat
    left join public.pc_day_status s on s.pc_id = p.id and s.tanggal = t.d
),
wajib as (select * from pc_hari where status is null),
lapor as (select pc_id, tanggal, (dikirim_pada at time zone 'Asia/Jakarta') as jam from public.daily_reports),
jual as (
  select pc_id, tanggal,
         sum(qty) filter (where tipe = 'HP') as unit_hp,
         sum(subtotal) filter (where tipe = 'HP') as value_hp,
         sum(qty) filter (where tipe = 'IOT') as unit_iot,
         count(*) as trx,
         count(*) filter (where (created_at at time zone 'Asia/Jakarta')::date = tanggal) as trx_tepat
    from public.sales group by pc_id, tanggal
),
nosell as (select distinct pc_id, tanggal from public.checkins where modul = 'penjualan'),
toko_hari as (select st.id as store_id, t.d from public.stores st join tgl t on true where st.aktif),
bulan as (select distinct date_trunc('month', d)::date as b from tgl),
hasil as (
  -- ============ A. ADOPSI & PENGGUNAAN ============
  select 'A. Adopsi' as aspek, 'Akun aktif - ' || role as metrik, null::date as bulan, count(*)::numeric as nilai,
         'jumlah akun aktif per peran' as keterangan
    from public.profiles where aktif group by role
  union all
  select 'A. Adopsi', 'Sudah membuat password (%) - ' || role, null,
         round(100.0 * count(*) filter (where auth_uid is not null) / nullif(count(*), 0), 1), '% akun yang sudah login pertama kali'
    from public.profiles where aktif group by role
  union all
  select 'A. Adopsi', 'Aktif 7 hari terakhir (%) - ' || role, null,
         round(100.0 * count(*) filter (where last_seen > now() - interval '7 days') / nullif(count(*), 0), 1), '% akun yang membuka aplikasi 7 hari terakhir'
    from public.profiles where aktif group by role
  union all
  select 'A. Adopsi', 'Rata-rata hari buka aplikasi per PC', b.b,
         round((select count(distinct (l.profile_id, (l.waktu at time zone 'Asia/Jakarta')::date))::numeric
                  from public.login_log l join pc on pc.id = l.profile_id
                 where date_trunc('month', l.waktu at time zone 'Asia/Jakarta')::date = b.b) / nullif((select count(*) from pc), 0), 1),
         'hari berbeda PC membuka aplikasi dalam sebulan'
    from bulan b

  -- ============ B. KEPATUHAN LAPORAN HARIAN ============
  union all
  select 'B. Laporan harian', 'Hari wajib lapor (PC-hari)', b.b, count(*), 'PC x hari kerja (tanpa offday/izin/sakit)'
    from wajib w join bulan b on date_trunc('month', w.d) = b.b group by b.b
  union all
  select 'B. Laporan harian', 'Kepatuhan kirim laporan (%)', b.b,
         round(100.0 * count(l.pc_id) / nullif(count(*), 0), 1), 'laporan terkirim ÷ hari wajib lapor'
    from wajib w join bulan b on date_trunc('month', w.d) = b.b
    left join lapor l on l.pc_id = w.pc_id and l.tanggal = w.d group by b.b
  union all
  select 'B. Laporan harian', 'Rata-rata jam kirim laporan (WIB)', date_trunc('month', l.tanggal)::date,
         round(avg(extract(hour from l.jam) + extract(minute from l.jam) / 60.0), 2), 'mis. 20.50 = sekitar pukul 20.30'
    from lapor l group by 3
  union all
  select 'B. Laporan harian', 'PC aktif (lapor/jual/NOSELL) per hari kerja (%)', b.b,
         round(100.0 * count(*) filter (where l.pc_id is not null or j.pc_id is not null or n.pc_id is not null) / nullif(count(*), 0), 1),
         'PC-hari dengan aktivitas apa pun ÷ hari wajib'
    from wajib w join bulan b on date_trunc('month', w.d) = b.b
    left join lapor l on l.pc_id = w.pc_id and l.tanggal = w.d
    left join jual j on j.pc_id = w.pc_id and j.tanggal = w.d
    left join nosell n on n.pc_id = w.pc_id and n.tanggal = w.d
   group by b.b
  union all
  select 'B. Laporan harian', 'PC tidak aktif sama sekali per hari kerja (%)', b.b,
         round(100.0 * count(*) filter (where l.pc_id is null and j.pc_id is null and n.pc_id is null) / nullif(count(*), 0), 1),
         'PC-hari tanpa laporan, penjualan, maupun NOSELL'
    from wajib w join bulan b on date_trunc('month', w.d) = b.b
    left join lapor l on l.pc_id = w.pc_id and l.tanggal = w.d
    left join jual j on j.pc_id = w.pc_id and j.tanggal = w.d
    left join nosell n on n.pc_id = w.pc_id and n.tanggal = w.d
   group by b.b

  -- ============ C. PENJUALAN ============
  union all
  select 'C. Penjualan', 'Transaksi tercatat', date_trunc('month', tanggal)::date, sum(trx), 'baris penjualan diinput' from jual group by 3
  union all
  select 'C. Penjualan', 'Unit HP', date_trunc('month', tanggal)::date, sum(unit_hp), '' from jual group by 3
  union all
  select 'C. Penjualan', 'Value HP (Rp)', date_trunc('month', tanggal)::date, sum(value_hp), '' from jual group by 3
  union all
  select 'C. Penjualan', 'Unit IoT', date_trunc('month', tanggal)::date, sum(unit_iot), '' from jual group by 3
  union all
  select 'C. Penjualan', 'Input di hari yang sama (%)', date_trunc('month', tanggal)::date,
         round(100.0 * sum(trx_tepat) / nullif(sum(trx), 0), 1), 'penjualan diinput pada hari terjadinya (real time)'
    from jual group by 3
  union all
  select 'C. Penjualan', 'Unit HP per PC per hari kerja', b.b,
         round(coalesce(sum(j.unit_hp), 0) / nullif(count(*), 0), 2), 'produktivitas rata-rata'
    from wajib w join bulan b on date_trunc('month', w.d) = b.b
    left join jual j on j.pc_id = w.pc_id and j.tanggal = w.d group by b.b
  union all
  select 'C. Penjualan', 'PC-hari closing (%)', b.b,
         round(100.0 * count(j.pc_id) filter (where coalesce(j.unit_hp, 0) + coalesce(j.unit_iot, 0) > 0) / nullif(count(*), 0), 1),
         'hari kerja dengan minimal 1 penjualan'
    from wajib w join bulan b on date_trunc('month', w.d) = b.b
    left join jual j on j.pc_id = w.pc_id and j.tanggal = w.d group by b.b
  union all
  select 'C. Penjualan', 'PC-hari NOSELL tercatat', date_trunc('month', tanggal)::date, count(*), 'PC menandai NOSELL (tidak ada penjualan)'
    from nosell group by 3

  -- ============ D. PENCAPAIAN TARGET ============
  union all
  select 'D. Target', 'Pencapaian unit HP vs target (%)', t.bulan,
         round(100.0 * coalesce((select sum(qty) from public.sales s where s.tipe = 'HP' and date_trunc('month', s.tanggal) = t.bulan), 0)
               / nullif(sum(t.nilai), 0), 1), 'bulan berjalan = s.d. hari ini (bandingkan dengan timegone)'
    from public.pc_targets t where t.jenis = 'unit' group by t.bulan
  union all
  select 'D. Target', 'Pencapaian value HP vs target (%)', t.bulan,
         round(100.0 * coalesce((select sum(subtotal) from public.sales s where s.tipe = 'HP' and date_trunc('month', s.tanggal) = t.bulan), 0)
               / nullif(sum(t.nilai), 0), 1), ''
    from public.pc_targets t where t.jenis = 'value' group by t.bulan
  union all
  select 'D. Target', 'Pencapaian IoT vs target (%)', t.bulan,
         round(100.0 * coalesce((select sum(qty) from public.sales s where s.tipe = 'IOT' and date_trunc('month', s.tanggal) = t.bulan), 0)
               / nullif(sum(t.nilai), 0), 1), ''
    from public.pc_targets t where t.jenis = 'iot' group by t.bulan
  union all
  select 'D. Target', 'PC punya target unit', bulan, count(distinct pc_id), 'transparansi: target per PC terlihat di aplikasi'
    from public.pc_targets where jenis = 'unit' group by bulan
  union all
  select 'D. Target', 'PO Reno 17 (unit)', date_trunc('month', tanggal)::date, sum(qty), 'dicatat lewat aplikasi' from public.po_reno17 group by 3

  -- ============ E. STOK ============
  union all
  select 'E. Stok', 'Update stok toko per hari (%)', b.b,
         round(100.0 * count(u.store_id) / nullif(count(*), 0), 1), 'toko-hari dengan update stok ÷ toko aktif x hari'
    from toko_hari th join bulan b on date_trunc('month', th.d) = b.b
    left join public.stok_update u on u.store_id = th.store_id and u.tanggal = th.d group by b.b
  union all
  select 'E. Stok', 'Mutasi stok tercatat', date_trunc('month', tanggal)::date, count(*), 'barang masuk, koreksi, terjual (otomatis dari penjualan)'
    from public.stok_mutasi group by 3

  -- ============ F. MS ALLBRAND (DATA KOMPETITOR) ============
  union all
  select 'F. MS Allbrand', 'Toko isi MS per hari (%)', b.b,
         round(100.0 * count(distinct (c.store_id, c.tanggal)) / nullif(count(distinct (th.store_id, th.d)), 0), 1),
         'toko-hari dengan data kompetitor ÷ toko aktif x hari'
    from toko_hari th join bulan b on date_trunc('month', th.d) = b.b
    left join public.competitor_sales c on c.store_id = th.store_id and c.tanggal = th.d group by b.b
  union all
  select 'F. MS Allbrand', 'MS OPPO (%)', b.b,
         round(100.0 * coalesce((select sum(qty) from public.sales s where s.tipe = 'HP' and date_trunc('month', s.tanggal) = b.b
                                   and exists (select 1 from public.competitor_sales c where c.store_id = s.store_id and c.tanggal = s.tanggal)), 0)
               / nullif(coalesce((select sum(qty) from public.sales s where s.tipe = 'HP' and date_trunc('month', s.tanggal) = b.b
                                    and exists (select 1 from public.competitor_sales c where c.store_id = s.store_id and c.tanggal = s.tanggal)), 0)
                        + coalesce((select sum(unit) from public.competitor_sales c where date_trunc('month', c.tanggal) = b.b), 0), 0), 1),
         'OPPO ÷ (OPPO + semua brand), hanya toko-hari yang mengisi MS'
    from bulan b
  union all
  select 'F. MS Allbrand', 'Unit kompetitor - ' || br.nama, date_trunc('month', c.tanggal)::date, sum(c.unit), ''
    from public.competitor_sales c join public.competitor_brands br on br.id = c.brand_id group by br.nama, 3

  -- ============ G. CEK LIMIT LEASING ============
  union all
  select 'G. Cek limit', 'Cek limit dilakukan', date_trunc('month', tanggal)::date, count(*), '' from public.leasing_checks group by 3
  union all
  select 'G. Cek limit', 'Approve (%)', date_trunc('month', tanggal)::date,
         round(100.0 * count(*) filter (where hasil = 'Approve') / nullif(count(*), 0), 1), '' from public.leasing_checks group by 3
  union all
  select 'G. Cek limit', 'Cek limit - ' || leasing, date_trunc('month', tanggal)::date, count(*), '' from public.leasing_checks group by leasing, 3

  -- ============ H. KEHADIRAN ============
  union all
  select 'H. Kehadiran', 'PC-hari ' || status, date_trunc('month', tanggal)::date, count(*), 'dicatat lewat aplikasi'
    from public.pc_day_status group by status, 3

  -- ============ I. PEMANTAUAN ATASAN ============
  union all
  select 'I. Atasan', 'Login/buka aplikasi atasan - ' || p.role, date_trunc('month', l.waktu at time zone 'Asia/Jakarta')::date, count(*), ''
    from public.login_log l join public.profiles p on p.id = l.profile_id
   where p.role in ('rgm', 'asrgm', 'mt', 'manajer', 'pic_iot', 'trainer', 'sales') group by p.role, 3
  union all
  select 'I. Atasan', 'Perubahan data tercatat (audit)', date_trunc('month', waktu at time zone 'Asia/Jakarta')::date, count(*),
         'produk, harga, KPI, target: siapa & kapan'
    from public.audit_log group by 3
  union all
  select 'I. Atasan', 'Penjualan diinput/dikoreksi atasan', date_trunc('month', tanggal)::date, count(*), 'koreksi oleh Sales/Trainer/MT'
    from public.sales s where s.diinput_oleh is not null and s.diinput_oleh <> s.pc_id group by 3

  -- ============ J. VOLUME DATA ============
  union all
  select 'J. Volume data', 'Total ' || x.k, null, x.n, 'baris data tersimpan'
    from (values ('penjualan', (select count(*) from public.sales)::numeric),
                 ('laporan harian', (select count(*) from public.daily_reports)::numeric),
                 ('data MS kompetitor', (select count(*) from public.competitor_sales)::numeric),
                 ('cek limit', (select count(*) from public.leasing_checks)::numeric),
                 ('mutasi stok', (select count(*) from public.stok_mutasi)::numeric),
                 ('toko aktif', (select count(*) from public.stores where aktif)::numeric),
                 ('hari data', (select count(*) from tgl)::numeric)) x(k, n)
)
select aspek, metrik, to_char(bulan, 'YYYY-MM') as bulan, nilai, keterangan
  from hasil
 order by aspek, metrik, bulan nulls first;
