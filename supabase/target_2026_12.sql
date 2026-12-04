-- =====================================================================
-- Daily Report LKA - Target Desember 2026 (dari gambar tabel target PC)
--   Target PC: value, unit alltype, PO Reno 17, sell out Reno 17, unit IoT.
--     Target 0 (DIAN MARNITA, ADELIA SEKAR PERMATA, TANTRI: unit) tidak disimpan = tanpa target.
--   Target Sales = jumlah target PC di area Sales itu (unit, value, IoT, PO, sell out Reno 17).
--   Target Trainer = jumlah target Sales yang dipegang (otomatis).
--   Target tipe fokus Desember tidak ada di tabel -> tidak diubah.
-- Aman dijalankan ulang (menimpa target Desember). Tetap bisa diedit di aplikasi.
-- =====================================================================

-- 1. Target PC (dicocokkan lewat nama PC, abaikan spasi/titik/tanda kutip)
with v(nama, value_jt, unit, po, reno17, iot) as (values
  ('YUSIAN TANTI', 70, 30, 1, 3, 3),
  ('FAIS CATHERINE', 70, 30, 1, 3, 3),
  ('ZENNY YANI', 70, 30, 1, 3, 3),
  ('DATIK PRIHATIN', 70, 30, 1, 3, 3),
  ('AINUN NISA', 70, 30, 1, 3, 3),
  ('UTIN AMELIA PUTRI DEWI', 70, 30, 1, 3, 3),
  ('MUHAMMAD MAHFUZH AMIN', 70, 30, 1, 3, 3),
  ('EGY FARADILA', 80, 30, 1, 3, 3),
  ('SALWA SYAKILLA RAMADHANI', 80, 30, 1, 3, 3),
  ('LUCI LAUZA SAHIRA', 130, 35, 1, 3, 3),
  ('NUR SYAHRUL RAHMADHANI', 70, 30, 1, 3, 3),
  ('SELVINA RAHMADANI', 70, 30, 1, 3, 3),
  ('TANZILLA NURDHIA ASRA', 70, 30, 1, 3, 3),
  ('ELFIANI KHOLISNA SALSABILA', 70, 30, 1, 3, 3),
  ('UTIN SONIA FEBRIANTI', 70, 30, 1, 3, 3),
  ('FREDI LINTANG KUSUMO', 80, 31, 1, 3, 3),
  ('RIKA MARWATI', 90, 30, 1, 3, 3),
  ('RIRIN ARUM KUSUMA', 130, 35, 1, 3, 3),
  ('NINDI AYU ASTIRA', 70, 30, 2, 3, 3),
  ('KHAIRULLAH AKHMAD', 70, 30, 2, 3, 3),
  ('LIE ERVENDI', 70, 30, 2, 3, 3),
  ('BAYU SUSENO', 180, 40, 1, 3, 3),
  ('LIYANTO', 180, 35, 2, 3, 3),
  ('AGUS SUSILO', 180, 40, 2, 3, 3),
  ('NELA WULANDARI', 70, 30, 2, 3, 3),
  ('DESTI FITRIYANI', 130, 30, 2, 3, 3),
  ('DEVI RUSMALA SARI', 180, 40, 2, 3, 3),
  ('SUMARDI', 180, 40, 2, 3, 3),
  ('KLINDRI KLARANA', 210, 50, 1, 3, 3),
  ('A AN DAENI', 180, 45, 2, 3, 3),
  ('DEWI NOR YULIANTI', 200, 45, 4, 3, 3),
  ('JULKIFLI', 220, 45, 4, 3, 3),
  ('RINA MARDIANA', 280, 60, 4, 3, 3),
  ('OKTAVIANI LESTARI PUTRI', 70, 30, 1, 3, 3),
  ('CHRISTIN PRIATY', 70, 30, 1, 3, 3),
  ('M. RAHMANI', 70, 30, 1, 3, 3),
  ('GIRI ADI LASA', 70, 30, 2, 3, 3),
  ('R. MAWAR DANIATY', 90, 30, 2, 3, 3),
  ('ALMIRA', 180, 35, 2, 3, 3),
  ('NOVIYANA', 180, 40, 2, 3, 3),
  ('KHAIRUL', 180, 45, 2, 3, 3),
  ('AYU PUJI LESTARI', 90, 30, 2, 3, 3),
  ('ROY JHOEDY KUSUMA', 90, 30, 2, 3, 3),
  ('MUHAMMAD SYAUFI', 90, 30, 2, 3, 3),
  ('DZIKRUL HIDAYAH RAMADHANI', 130, 35, 2, 3, 3),
  ('INDRA ARYUDI', 180, 30, 2, 3, 3),
  ('AHMAD AZMAN FIKRI', 180, 45, 2, 3, 3),
  ('DIAN MARNITA', 80, 0, 2, 3, 3),
  ('YULIANA', 90, 30, 2, 3, 3),
  ('RIZKI PUJA AGUSTIN', 130, 30, 2, 3, 3),
  ('REZKI EFENDY RAHMAN', 130, 30, 2, 3, 3),
  ('AHMAD SYAFIQ', 130, 30, 2, 3, 3),
  ('ROMIYADI', 130, 30, 2, 3, 3),
  ('SILVI RESGITA PUTRI RISANTI', 220, 60, 2, 3, 3),
  ('TANIYA', 80, 30, 2, 3, 3),
  ('MARIAM', 90, 30, 2, 3, 3),
  ('HADIJAH', 130, 30, 2, 3, 3),
  ('WAHYU MUHAMMAD IKROM', 130, 35, 2, 3, 3),
  ('NADA', 180, 40, 2, 3, 3),
  ('RESTU NOVITASARI', 180, 40, 2, 3, 3),
  ('SIBUN', 200, 40, 2, 3, 3),
  ('AKHMAD RIFKY MUNADA', 180, 30, 2, 3, 3),
  ('SINTA WULANDARI', 215, 60, 2, 3, 3),
  ('ISTIKAMAH', 230, 65, 2, 3, 3),
  ('SAPITRI', 270, 70, 2, 3, 3),
  ('AYU ANGGRAINI', 200, 40, 2, 3, 3),
  ('MUHAMAD AHYAR', 300, 70, 2, 3, 3),
  ('ARIF ILHAM', 70, 30, 2, 3, 3),
  ('AMELIA DEWI NUGRAHANI', 70, 30, 2, 3, 3),
  ('YENI YUSNIA', 70, 30, 2, 3, 3),
  ('MULIANTHI', 90, 30, 2, 3, 3),
  ('ABELIA SAFIRA', 70, 30, 2, 3, 3),
  ('INDRI SULASTRI', 80, 30, 2, 3, 3),
  ('MISNAWATI', 80, 30, 2, 3, 3),
  ('ERA NOVALLISTI', 180, 40, 2, 3, 3),
  ('NABILA AI''SA PUTRI', 130, 35, 2, 3, 3),
  ('HERLINA', 130, 35, 2, 3, 3),
  ('MUFARIKHAH ANGGRAENI', 130, 35, 2, 3, 3),
  ('HENDRA GUNAWAN', 130, 40, 2, 3, 3),
  ('ZAINAL ABIDIN', 130, 35, 2, 3, 3),
  ('SITI AISYAH', 90, 30, 2, 4, 3),
  ('MUHAMMAD ILHAM MAHDIAN', 130, 30, 2, 4, 3),
  ('NURIYAH', 180, 30, 2, 4, 3),
  ('RABIATUL ADAWIYAH', 220, 45, 2, 4, 3),
  ('ISNA', 240, 50, 2, 5, 3),
  ('NURAHMAN', 70, 30, 2, 3, 3),
  ('THALHAH', 70, 30, 2, 3, 3),
  ('RABIATUL ADHAWIAH', 70, 30, 2, 3, 3),
  ('WAHYUDI AL AMIN', 70, 30, 2, 3, 3),
  ('AHMAD YANI AKBAR', 70, 30, 2, 3, 3),
  ('MELISA', 70, 30, 2, 3, 3),
  ('NOOR. M. RIFQAH', 80, 30, 2, 3, 3),
  ('DARMAWAN', 80, 30, 2, 3, 3),
  ('MUHAMMAD ZAINI', 80, 30, 2, 3, 3),
  ('AHMAD RIDHA', 90, 30, 2, 3, 3),
  ('GITA', 90, 30, 2, 3, 3),
  ('ADELIA SEKAR PERMATA', 90, 0, 2, 3, 3),
  ('MAWADDAH', 130, 35, 2, 3, 3),
  ('JULFIA AYU LESTARI', 130, 35, 2, 3, 3),
  ('SHALEHAH', 180, 45, 2, 3, 3),
  ('HAIKAL', 180, 35, 2, 3, 3),
  ('MUHAMMAD YUDI', 130, 30, 2, 3, 3),
  ('JAINI', 180, 40, 2, 3, 3),
  ('ULFAH', 180, 40, 2, 3, 3),
  ('TANTRI', 90, 0, 2, 3, 3),
  ('SATARIAN', 180, 35, 2, 3, 3),
  ('M. ILHAM NASIR', 90, 30, 2, 4, 3),
  ('SRI SUCI WATI', 180, 35, 2, 3, 3),
  ('NADYA PURNAMA SARI', 180, 40, 2, 4, 3),
  ('NADILA', 200, 40, 4, 4, 3)
)
insert into public.pc_targets (pc_id, bulan, jenis, nilai)
select p.id, date '2026-12-01', j.jenis, j.nilai
  from v
  join public.profiles p on p.role = 'pc'
   and regexp_replace(upper(p.nama), '[^A-Z]', '', 'g') = regexp_replace(upper(v.nama), '[^A-Z]', '', 'g')
 cross join lateral (values ('value', v.value_jt * 1000000), ('unit', v.unit), ('po', v.po),
                            ('reno17', v.reno17), ('iot', v.iot)) j(jenis, nilai)
 where j.nilai > 0
on conflict (pc_id, bulan, jenis) do update set nilai = excluded.nilai;

-- 2. Target Sales = jumlah target PC aktif di area Sales itu
insert into public.sales_targets (sales_id, bulan, jenis, nilai)
select a.sales_id, date '2026-12-01', t.jenis, sum(t.nilai)
  from public.pc_targets t
  join public.profiles p on p.id = t.pc_id and p.role = 'pc' and p.aktif
  join public.stores s on s.id = p.store_id
  join public.areas a on a.id = s.area_id and a.sales_id is not null
 where t.bulan = date '2026-12-01' and t.jenis in ('value', 'unit', 'po', 'reno17', 'iot')
 group by a.sales_id, t.jenis
on conflict (sales_id, bulan, jenis) do update set nilai = excluded.nilai;

-- 3. Cek hasil: jumlah PC & Sales yang punya target, dan nama PC yang tidak ketemu (harus kosong)
select 'Target Desember masuk' as status,
       (select count(distinct pc_id) from public.pc_targets where bulan = date '2026-12-01') as pc_harus_110,
       (select count(distinct sales_id) from public.sales_targets where bulan = date '2026-12-01') as sales,
       (select sum(nilai) from public.pc_targets where bulan = date '2026-12-01' and jenis = 'po') as total_target_po,
       (select sum(nilai) from public.pc_targets where bulan = date '2026-12-01' and jenis = 'reno17') as total_target_sellout_reno17,
       (select string_agg(x.nama, ', ') from (values
          ('YUSIAN TANTI'), ('NUR SYAHRUL RAHMADHANI'), ('OKTAVIANI LESTARI PUTRI'), ('CHRISTIN PRIATY'),
          ('ROY JHOEDY KUSUMA'), ('RIZKI PUJA AGUSTIN'), ('RABIATUL ADAWIYAH'), ('NABILA AI''SA PUTRI'),
          ('KLINDRI KLARANA'), ('HADIJAH'), ('R. MAWAR DANIATY'), ('NOOR. M. RIFQAH'), ('M. ILHAM NASIR'), ('M. RAHMANI')) x(nama)
         where not exists (select 1 from public.profiles p where p.role = 'pc'
                             and regexp_replace(upper(p.nama), '[^A-Z]', '', 'g') = regexp_replace(upper(x.nama), '[^A-Z]', '', 'g'))
       ) as pc_tidak_ketemu;
