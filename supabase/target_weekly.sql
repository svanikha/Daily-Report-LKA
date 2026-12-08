-- Update TARGET WEEKLY PC (template, dipakai ulang setiap minggu).
-- Bonus weekly (tier 10-13 / 14-16 / 17+ unit) hanya didapat jika unit All Type minggu itu >= target minggu itu.
-- PC yang tidak ada di daftar ini TIDAK dapat bonus weekly minggu itu.
--
-- Cara pakai:
--   1. Ganti BULAN dan MINGGU di bawah (minggu 1 = tgl 1-7, 2 = 8-14, 3 = 15-21, 4 = 22-akhir bulan).
--   2. Isi daftar (nama PC, target). Nama dicocokkan tanpa memperhatikan spasi, titik, dan tanda kutip.
--   3. Jalankan semua. Menjalankan ulang akan menimpa target lama minggu itu.
--   4. Lihat hasil "nama tidak ditemukan" di bawah: perbaiki ejaan nama lalu jalankan ulang.

with param as (select date '2026-12-01' as bulan, 2 as minggu),   -- <== GANTI DI SINI
v(nama, target) as (values
  ('NAMA PC 1', 10),
  ('NAMA PC 2', 14)
  -- tambahkan baris lain, pisahkan dengan koma
)
insert into public.pc_targets (pc_id, bulan, jenis, nilai)
select p.id, (select bulan from param), 'minggu_' || (select minggu from param), v.target
  from v join public.profiles p on p.role = 'pc'
   and regexp_replace(upper(p.nama), '[^A-Z]', '', 'g') = regexp_replace(upper(v.nama), '[^A-Z]', '', 'g')
on conflict (pc_id, bulan, jenis) do update set nilai = excluded.nilai;

-- Cek jumlah PC yang sudah punya target per minggu
select jenis, count(*) as jumlah_pc
  from public.pc_targets where bulan = date '2026-12-01' and jenis like 'minggu_%'
 group by jenis order by jenis;

-- Pengumuman di aplikasi (opsional; ganti teksnya)
-- insert into public.pengumuman (teks, urutan)
-- select 'Target Weekly Minggu 2 (8-14 Des) sudah keluar! Capai targetmu untuk bonus weekly', 3
--  where not exists (select 1 from public.pengumuman where teks like 'Target Weekly Minggu 2%');
