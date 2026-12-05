-- =====================================================================
-- Daily Report LKA - Tahap 17
--   1. Produk fokus Desember: HANYA Reno 17 Series (semua area). Produk fokus lain dilepas,
--      penjualan Desember selain Reno 17 tidak lagi dihitung sebagai tipe fokus.
--   2. Target weekly per PC (minggu 1 = 1-7 Des, dari "Target W1 Des.xlsx"). Minggu 2-4 menyusul.
--      Bonus weekly (tier 10-13 / 14-16 / 17+) hanya didapat jika unit minggu itu >= target minggu itu.
--   3. Kartu Target Weekly di dashboard PC + pengumuman.
-- Jalankan SETELAH tahap_16.sql. Aman dijalankan ulang.
-- =====================================================================
alter table public.pc_targets drop constraint if exists pc_targets_jenis_check;
alter table public.pc_targets add constraint pc_targets_jenis_check check (jenis in ('unit', 'value', 'fokus', 'iot', 'iot_value', 'po', 'reno17',
  'minggu_1', 'minggu_2', 'minggu_3', 'minggu_4'));

-- 1. Produk fokus hanya Reno 17 Series
update public.products set fokus = case when nama ~* 'reno\s*17' then 'Reno 17 Series' else null end
 where fokus is distinct from (case when nama ~* 'reno\s*17' then 'Reno 17 Series' else null end);
update public.produk_master set fokus = case when nama ~* 'reno\s*17' then 'Reno 17 Series' else null end
 where fokus is distinct from (case when nama ~* 'reno\s*17' then 'Reno 17 Series' else null end);
delete from public.kpi_fokus where bulan >= date '2026-12-01' and fokus <> 'Reno 17 Series';
-- Penjualan Desember: label tipe fokus mengikuti aturan baru (stok toko tidak berubah)
do $$
begin
  perform set_config('lka.bersih', '1', true);
  update public.sales set fokus = case when nama_produk ~* 'reno\s*17' then 'Reno 17 Series' else null end
   where tanggal >= date '2026-12-01'
     and fokus is distinct from (case when nama_produk ~* 'reno\s*17' then 'Reno 17 Series' else null end);
end $$;

-- 2. Target weekly minggu 1 (dicocokkan lewat nama PC, abaikan spasi/titik/tanda kutip)
with v(nama, target) as (values
  ('SRI SUCI WATI', 10),
  ('JAINI', 10),
  ('MAWADDAH', 10),
  ('HAIKAL', 10),
  ('RABIATUL ADHAWIAH', 10),
  ('NOOR. M. RIFQAH', 10),
  ('TANTRI', 10),
  ('SAPITRI', 14),
  ('SILVI RESGITA PUTRI RISANTI', 14),
  ('ISTIKAMAH', 14),
  ('SINTA WULANDARI', 14),
  ('AHMAD AZMAN FIKRI', 14),
  ('NURMAULIDDAH', 10),
  ('DZIKRUL HIDAYAH RAMADHANI', 10),
  ('BAYU SUSENO', 10),
  ('LIYANTO', 10),
  ('A AN DAENI', 10),
  ('SUMARDI', 10),
  ('EGY FARADILA', 10),
  ('NUR RAHMANINGSIH', 10),
  ('AGUS SUSILO', 10),
  ('RIKA MARWATI', 10),
  ('ELFIANI KHOLISNA SALSABILA', 10),
  ('AINUN NISA', 10),
  ('MUHAMMAD MAHFUZH AMIN', 10),
  ('SELVINA RAHMADANI', 10),
  ('ZENNY YANI', 10),
  ('DATIK PRIHATIN', 10),
  ('YUSIAN TANTI', 10),
  ('SHALEHAH', 10),
  ('NADYA PURNAMA SARI', 10),
  ('ULFAH', 10),
  ('SATARIAN', 10),
  ('GITA', 10),
  ('DARMAWAN', 10),
  ('AHMAD YANI AKBAR', 10),
  ('ADELIA SEKAR PERMATA', 10),
  ('M. ILHAM NASIR', 10),
  ('WAHYUDI AL AMIN', 10),
  ('THALHAH', 10),
  ('NURAHMAN', 10),
  ('KLINDRI KLARANA', 14),
  ('JULKIFLI', 14),
  ('DEWI NOR YULIANTI', 10),
  ('DEVI RUSMALA SARI', 10),
  ('LUCI LAUZA SAHIRA', 10),
  ('SALWA SYAKILLA RAMADHANI', 10),
  ('UTIN SONIA FEBRIANTI', 10),
  ('NINDI AYU ASTIRA', 10),
  ('LIE ERVENDI', 10),
  ('KHAIRULLAH AKHMAD', 10),
  ('FAIS CATHERINE', 10),
  ('RINA MARDIANA', 14),
  ('RIRIN ARUM KUSUMA', 10),
  ('DESTI FITRIYANI', 10),
  ('FREDI LINTANG KUSUMO', 10),
  ('UTIN AMELIA PUTRI DEWI', 10),
  ('NELA WULANDARI', 10),
  ('NUR SYAHRUL RAHMADHANI', 10),
  ('TANZILLA NURDHIA ASRA', 10),
  ('MUHAMAD AHYAR', 17),
  ('RESTU NOVITASARI', 10),
  ('KHAIRUL', 10),
  ('AKHMAD RIFKY MUNADA', 10),
  ('SIBUN', 10),
  ('NADA', 10),
  ('AYU ANGGRAINI', 10),
  ('DIAN MARNITA', 10),
  ('MARIAM', 10),
  ('YULIANA', 10),
  ('TANIYA', 10),
  ('M. RAHMANI', 10),
  ('RIZKI PUJA AGUSTIN', 10),
  ('REZKI EFENDY RAHMAN', 10),
  ('R. MAWAR DANIATY', 10),
  ('AYU PUJI LESTARI', 10),
  ('ROY JHOEDY KUSUMA', 10),
  ('CHRISTIN PRIATY', 10),
  ('OKTAVIANI LESTARI PUTRI', 10),
  ('ALMIRA', 10),
  ('ROMIYADI', 10),
  ('NOVIYANA', 10),
  ('GIRI ADI LASA', 10),
  ('INDRA ARYUDI', 10),
  ('HADIJAH', 10),
  ('WAHYU MUHAMMAD IKROM', 10),
  ('MUHAMMAD SYAUFI', 10),
  ('AHMAD SYAFIQ', 10),
  ('NADILA', 14),
  ('JULFIA AYU LESTARI', 10),
  ('MUHAMMAD ZAINI', 10),
  ('MUHAMMAD YUDI', 10),
  ('AHMAD RIDHA', 10),
  ('MELISA', 10),
  ('ISNA', 14),
  ('HENDRA GUNAWAN', 10),
  ('RABIATUL ADAWIYAH', 10),
  ('ERA NOVALLISTI', 10),
  ('MULIANTHI', 10),
  ('ZAINAL ABIDIN', 10),
  ('MUFARIKHAH ANGGRAENI', 10),
  ('MUHAMMAD ILHAM MAHDIAN', 10),
  ('HERLINA', 10),
  ('NABILA AI''SA PUTRI', 10),
  ('SITI AISYAH', 10),
  ('NURIYAH', 10),
  ('MISNAWATI', 10),
  ('INDRI SULASTRI', 10),
  ('ABELIA SAFIRA', 10),
  ('YENI YUSNIA', 10),
  ('AMELIA DEWI NUGRAHANI', 10),
  ('ARIF ILHAM', 10)
)
insert into public.pc_targets (pc_id, bulan, jenis, nilai)
select p.id, date '2026-12-01', 'minggu_1', v.target
  from v join public.profiles p on p.role = 'pc'
   and regexp_replace(upper(p.nama), '[^A-Z]', '', 'g') = regexp_replace(upper(v.nama), '[^A-Z]', '', 'g')
on conflict (pc_id, bulan, jenis) do update set nilai = excluded.nilai;

-- 3. Pengumuman
insert into public.pengumuman (teks, urutan)
select 'Target Weekly Minggu 1 (1-7 Des) sudah keluar! Capai targetmu untuk bonus weekly', 3
 where not exists (select 1 from public.pengumuman where teks like 'Target Weekly Minggu 1%');

create or replace function public.estimasi_gaji(p_pc uuid, p_tanggal date) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare
  v_store int := public.pc_store(p_pc);
  v_trainer uuid;
  v_awal date := date_trunc('month', p_tanggal)::date;
  v_b date;
  v_umr bigint;
  v_unit numeric; v_value numeric; v_fokus numeric; v_a7reno numeric; v_iot numeric;
  v_ins_hp numeric; v_ins_iot numeric;
  t record;
  v_tier_nama text;
  v_persen numeric := 0;
  v_gpu numeric;
  v_pot bigint;
  v_gaji numeric;
  a record;
  v_m numeric;
  v_amt numeric;
  v_bonus jsonb := '[]'::jsonb;
  v_denda jsonb := '[]'::jsonb;
  v_grup jsonb := '{}'::jsonb;
  v_tot_bonus numeric := 0;
  v_tot_denda numeric := 0;
  v_tiers jsonb;
  v_d1 date; v_d2 date; v_w int; v_wu numeric;
begin
  if not public.can_view_pc(p_pc) then raise exception 'Akses ditolak'; end if;
  v_trainer := public.area_trainer(public.store_area(v_store));
  if v_trainer is null then return jsonb_build_object('ada_aturan', false, 'alasan', 'Area ini belum punya Trainer'); end if;
  v_b := public.bulan_kpi(v_trainer, p_tanggal);
  if v_b is null then return jsonb_build_object('ada_aturan', false); end if;
  select umr into v_umr from public.kpi_gaji where trainer_id = v_trainer and bulan = v_b;
  v_umr := coalesce((select umr from public.areas where id = public.store_area(v_store)), v_umr); -- UMR khusus area (Sampit)

  -- Unit & value HP: termasuk IoT seharga 2 jt ke atas
  select coalesce(sum(s.qty) filter (where s.tipe = 'HP' or (s.tipe = 'IOT' and s.harga >= 2000000)), 0),
         coalesce(sum(s.subtotal) filter (where s.tipe = 'HP' or (s.tipe = 'IOT' and s.harga >= 2000000)), 0),
         coalesce(sum(s.qty) filter (where s.fokus is not null), 0),
         coalesce(sum(s.qty) filter (where s.fokus = 'A7 Pro' or s.grup = 'Reno Series'), 0),
         coalesce(sum(s.qty) filter (where s.tipe = 'IOT'), 0),
         coalesce(sum(s.qty * public.insentif_unit(v_trainer, v_b, s.kode, s.tipe, s.grup, s.harga)) filter (where s.tipe = 'HP'), 0),
         coalesce(sum(s.qty * public.insentif_unit(v_trainer, v_b, s.kode, s.tipe, s.grup, s.harga)) filter (where s.tipe = 'IOT'), 0)
    into v_unit, v_value, v_fokus, v_a7reno, v_iot, v_ins_hp, v_ins_iot
    from public.sales s
   where s.pc_id = p_pc and s.tanggal between v_awal and p_tanggal;

  for t in select * from public.kpi_tier where trainer_id = v_trainer and bulan = v_b order by urutan, id loop
    if (t.value_min is null or v_value >= t.value_min)
       and (t.value_max is null or v_value < t.value_max)
       and (t.unit_min is null or v_unit >= t.unit_min) then
      v_tier_nama := t.nama;
      v_persen := t.persen_insentif;
      v_gpu := t.gaji_persen_umr;
      exit;
    end if;
  end loop;

  select potongan into v_pot from public.kpi_potongan
   where trainer_id = v_trainer and bulan = v_b and v_unit >= unit_min and (unit_max is null or v_unit <= unit_max)
   order by unit_min desc limit 1;
  if v_gpu is not null then
    v_gaji := v_umr * v_gpu / 100;
    v_pot := null;
  else
    v_gaji := v_umr - coalesce(v_pot, 0);
  end if;

  for a in select * from public.kpi_aturan where trainer_id = v_trainer and bulan = v_b order by jenis, urutan, id loop
    -- Periode khusus (filter 'YYYY-MM-DD..YYYY-MM-DD') untuk metrik Reno 17 / PO
    v_d1 := v_awal; v_d2 := p_tanggal;
    if a.metrik in ('unit_reno17', 'unit_po') and a.filter ~ '^\d{4}-\d{2}-\d{2}\.\.\d{4}-\d{2}-\d{2}$' then
      v_d1 := greatest(v_awal, split_part(a.filter, '..', 1)::date);
      v_d2 := least(p_tanggal, split_part(a.filter, '..', 2)::date);
    end if;
    -- Bonus weekly: dinilai per minggu (1-7, 8-14, 15-21, 22-akhir bulan), dijumlah antar minggu
    if a.metrik = 'unit_mingguan' then
      if a.jenis = 'bonus' then
        for v_w in 1..4 loop
          v_d1 := v_awal + (v_w - 1) * 7;
          v_d2 := least(p_tanggal, case when v_w = 4 then (v_awal + interval '1 month - 1 day')::date else v_awal + v_w * 7 - 1 end);
          continue when v_d1 > p_tanggal;
          v_wu := coalesce((select sum(x.qty) from public.sales x where x.pc_id = p_pc and x.tanggal between v_d1 and v_d2
                              and (x.tipe = 'HP' or (x.tipe = 'IOT' and x.harga >= 2000000))), 0);
          -- wajib mencapai target minggu itu (jika target sudah diunggah)
          continue when v_wu < coalesce((select pt.nilai from public.pc_targets pt where pt.pc_id = p_pc and pt.bulan = v_awal
                                            and pt.jenis = 'minggu_' || v_w), 0);
          if v_wu >= a.batas_min and (a.batas_max is null or v_wu <= a.batas_max) then
            v_bonus := v_bonus || jsonb_build_array(jsonb_build_object(
              'nama', a.nama || ' (minggu ' || v_w || ')', 'grup', null, 'capai', v_wu, 'jumlah', a.nilai));
          end if;
        end loop;
      end if;
      continue;
    end if;
    v_m := case a.metrik
      when 'unit_reno17' then coalesce((select sum(x.qty) from public.sales x where x.pc_id = p_pc and x.tanggal between v_d1 and v_d2
                                          and x.nama_produk ~* 'reno\s*17'), 0)
      when 'unit_po' then coalesce((select sum(o.qty) from public.po_reno17 o where o.pc_id = p_pc and o.tanggal between v_d1 and v_d2), 0)
      when 'pc_bintang' then case when v_unit >= coalesce(nullif(regexp_replace(coalesce(a.filter, ''), '[^0-9]', '', 'g'), '')::numeric, 0)
                                  then coalesce((select sum(x.qty) from public.sales x where x.pc_id = p_pc and x.tanggal between v_awal and p_tanggal
                                                   and x.nama_produk ~* 'reno\s*17'), 0) else 0 end
      when 'unit_hp' then v_unit
      when 'value_hp' then v_value
      when 'unit_fokus' then v_fokus
      when 'unit_a7_reno' then v_a7reno
      when 'unit_iot' then v_iot
      when 'unit_produk' then coalesce((select sum(x.qty) from public.sales x
                                          where x.pc_id = p_pc and x.tanggal between v_awal and p_tanggal
                                            and x.nama_produk ilike '%' || coalesce(a.filter, '') || '%'), 0)
      when 'cek_limit' then coalesce((select count(*) from public.leasing_checks x
                                        where x.pc_id = p_pc and x.tanggal between v_awal and p_tanggal
                                          and (a.filter is null or x.leasing = a.filter)), 0)
      else 0 end;
    if a.jenis = 'bonus' then
      if v_m >= a.batas_min and (a.batas_max is null or v_m <= a.batas_max) then
        v_amt := case when a.per_unit then a.nilai * v_m else a.nilai end;
        if a.grup is not null and coalesce((v_grup ->> a.grup)::numeric, -1) >= v_amt then
          continue;
        end if;
        if a.grup is not null then
          v_bonus := coalesce((select jsonb_agg(e) from jsonb_array_elements(v_bonus) e where e ->> 'grup' is distinct from a.grup), '[]'::jsonb);
          v_grup := v_grup || jsonb_build_object(a.grup, v_amt);
        end if;
        v_bonus := v_bonus || jsonb_build_array(jsonb_build_object('nama', a.nama, 'grup', a.grup, 'capai', v_m, 'jumlah', v_amt));
      end if;
    else
      if v_m < a.batas_min then
        v_amt := case when a.per_unit then a.nilai * (a.batas_min - v_m) else a.nilai end;
        v_denda := v_denda || jsonb_build_array(jsonb_build_object('nama', a.nama, 'capai', v_m, 'target', a.batas_min, 'jumlah', v_amt));
      end if;
    end if;
  end loop;
  -- Bonus tipe fokus: nilai per unit x unit terjual tipe itu bulan ini
  for a in
    select k.fokus, k.nilai, coalesce(sum(s.qty), 0) as unit
      from public.kpi_fokus k
      join public.sales s on s.fokus = k.fokus and s.pc_id = p_pc and s.tanggal between v_awal and p_tanggal
     where k.trainer_id = v_trainer and k.bulan = v_b and k.nilai > 0
     group by k.fokus, k.nilai
  loop
    if a.unit > 0 then
      v_bonus := v_bonus || jsonb_build_array(jsonb_build_object(
        'nama', 'Tipe fokus ' || a.fokus || ' (' || a.nilai || '/unit)', 'grup', null, 'capai', a.unit, 'jumlah', a.nilai * a.unit));
    end if;
  end loop;
  -- Insentif tambahan Avanto per unit sesuai harga
  for a in
    select case when s.harga < 2000000 then 'avanto_lt2' when s.harga < 5000000 then 'avanto_2to5' else 'avanto_gt5' end as kode,
           sum(s.qty) as unit
      from public.sales s
     where s.pc_id = p_pc and s.tanggal between v_awal and p_tanggal and s.cara_bayar = 'Avanto'
     group by 1
  loop
    v_amt := coalesce((select nilai from public.insentif_lain where trainer_id = v_trainer and bulan = v_b and kode = a.kode), 0);
    if v_amt > 0 then
      v_bonus := v_bonus || jsonb_build_array(jsonb_build_object(
        'nama', 'Insentif Avanto ' || case a.kode when 'avanto_lt2' then '< 2 jt' when 'avanto_2to5' then '2-5 jt' else '5 jt ke atas' end
                || ' (' || v_amt || '/unit)',
        'grup', null, 'capai', a.unit, 'jumlah', v_amt * a.unit));
    end if;
  end loop;
  -- Bonus PO Reno 17 Series per unit (100%)
  v_amt := coalesce((select nilai from public.insentif_lain where trainer_id = v_trainer and bulan = v_b and kode = 'po_reno17'), 0);
  v_m := coalesce((select sum(o.qty) from public.po_reno17 o where o.pc_id = p_pc and o.tanggal between v_awal and p_tanggal), 0);
  if v_amt > 0 and v_m > 0 then
    v_bonus := v_bonus || jsonb_build_array(jsonb_build_object(
      'nama', 'Bonus PO Reno 17 Series (' || v_amt || '/unit)', 'grup', null, 'capai', v_m, 'jumlah', v_amt * v_m));
  end if;
  select coalesce(sum((e ->> 'jumlah')::numeric), 0) into v_tot_bonus from jsonb_array_elements(v_bonus) e;
  select coalesce(sum((e ->> 'jumlah')::numeric), 0) into v_tot_denda from jsonb_array_elements(v_denda) e;

  select coalesce(jsonb_agg(jsonb_build_object('nama', nama, 'value_min', value_min, 'value_max', value_max,
                                               'unit_min', unit_min, 'persen', persen_insentif, 'gaji_persen_umr', gaji_persen_umr)
                            order by urutan, id), '[]'::jsonb)
    into v_tiers from public.kpi_tier where trainer_id = v_trainer and bulan = v_b;

  return jsonb_build_object(
    'ada_aturan', true,
    'bulan_aturan', v_b,
    'trainer', (select nama from public.profiles where id = v_trainer),
    'umr', v_umr,
    'unit_hp', v_unit, 'value_hp', v_value, 'unit_fokus', v_fokus, 'unit_a7_reno', v_a7reno, 'unit_iot', v_iot,
    'tier', v_tier_nama,
    'persen_insentif', v_persen,
    'gaji_persen_umr', v_gpu,
    'potongan', v_pot,
    'gaji_pokok', round(v_gaji),
    'insentif_hp_penuh', v_ins_hp,
    'insentif_hp', round(v_ins_hp * v_persen / 100),
    'insentif_iot_penuh', v_ins_iot,
    'insentif_iot', round(v_ins_iot * v_persen / 100),
    'bonus', v_bonus,
    'denda', v_denda,
    'total_bonus', v_tot_bonus,
    'total_denda', v_tot_denda,
    'total', round(v_gaji + (v_ins_hp + v_ins_iot) * v_persen / 100 + v_tot_bonus - v_tot_denda),
    'tiers', v_tiers
  );
end $$;

create or replace function public.rekap_pc(p_pc uuid, p_tanggal date) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare
  v_bulan date := date_trunc('month', p_tanggal)::date;
  v_akhir date := (date_trunc('month', p_tanggal) + interval '1 month - 1 day')::date;
  v_store int := public.pc_store(p_pc);
  v_area int := public.store_area(v_store);
  r jsonb;
begin
  if not public.can_view_pc(p_pc) then raise exception 'Akses ditolak'; end if;
  with s as (
    select x.*, public.segmen_harga(x.harga) as segmen from public.sales x
     where x.pc_id = p_pc and x.tanggal between v_bulan and p_tanggal
  ), h as (select * from s where tanggal = p_tanggal),
  ts as (  -- penjualan HP semua PC di toko (untuk MS Allbrand toko)
    select x.qty, x.tanggal, public.segmen_harga(x.harga) as segmen from public.sales x
     where x.store_id = v_store and x.tipe = 'HP' and x.tanggal between v_bulan and p_tanggal
  ),
  k as (select c.* from public.competitor_sales c where c.store_id = v_store and c.tanggal between v_bulan and p_tanggal),
  kd as (
    select d.*, b.nama as brand, b.urutan
      from public.competitor_sales_detail d join public.competitor_brands b on b.id = d.brand_id
     where d.store_id = v_store and d.tanggal = p_tanggal
  )
  select jsonb_build_object(
    'pc_id', p_pc,
    'pc', (select nama from public.profiles where id = p_pc),
    'store_id', v_store,
    'toko', (select nama from public.stores where id = v_store),
    'area_id', v_area,
    'area', (select nama from public.areas where id = v_area),
    'sales', (select p.nama from public.areas a join public.profiles p on p.id = a.sales_id where a.id = v_area),
    'trainer', (select nama from public.profiles where id = public.area_trainer(v_area)),
    'pc_lain', (select coalesce(jsonb_agg(nama order by nama), '[]'::jsonb) from public.profiles
                 where store_id = v_store and role = 'pc' and aktif and id <> p_pc),
    'libur', (select status from public.pc_day_status where pc_id = p_pc and tanggal = p_tanggal),
    'offday_sisa', (select count(*) from public.pc_day_status where pc_id = p_pc and tanggal >= p_tanggal and tanggal <= v_akhir),
    'target_harian', (select jsonb_strip_nulls(jsonb_build_object('unit', t.unit, 'value', t.value, 'fokus', t.fokus, 'iot', t.iot,
                              'oleh', (select nama from public.profiles where id = t.updated_by)))
                        from public.pc_target_harian t where t.pc_id = p_pc and t.tanggal = p_tanggal),
    'hari_akhir', extract(day from v_akhir)::int,
    'hari', jsonb_build_object(
      'unit', coalesce((select sum(qty) from h where (tipe = 'HP' or (tipe = 'IOT' and harga >= 2000000))), 0),
      'value', coalesce((select sum(subtotal) from h where (tipe = 'HP' or (tipe = 'IOT' and harga >= 2000000))), 0),
      'fokus', coalesce((select sum(qty) from h where fokus is not null), 0),
      'iot', coalesce((select sum(qty) from h where tipe = 'IOT'), 0),
      'iot_value', coalesce((select sum(subtotal) from h where tipe = 'IOT'), 0),
      'kompetitor', coalesce((select sum(unit) from k where tanggal = p_tanggal), 0),
      'toko_unit', coalesce((select sum(qty) from ts where tanggal = p_tanggal), 0)),
    'bulan', jsonb_build_object(
      'unit', coalesce((select sum(qty) from s where (tipe = 'HP' or (tipe = 'IOT' and harga >= 2000000))), 0),
      'value', coalesce((select sum(subtotal) from s where (tipe = 'HP' or (tipe = 'IOT' and harga >= 2000000))), 0),
      'fokus', coalesce((select sum(qty) from s where fokus is not null), 0),
      'iot', coalesce((select sum(qty) from s where tipe = 'IOT'), 0),
      'iot_value', coalesce((select sum(subtotal) from s where tipe = 'IOT'), 0),
      'kompetitor', coalesce((select sum(unit) from k), 0),
      'toko_unit', coalesce((select sum(qty) from ts), 0)),
    'target', (select coalesce(jsonb_object_agg(jenis, nilai), '{}'::jsonb)
                 from public.pc_targets where pc_id = p_pc and bulan = v_bulan),
    'penjualan', (select coalesce(jsonb_agg(jsonb_build_object(
                      'nama', nama_produk, 'tipe', tipe, 'qty', qty, 'subtotal', subtotal, 'kategori_user', kategori_user,
                      'metode', metode, 'cara_bayar', cara_bayar) order by created_at), '[]'::jsonb) from h),
    'nihil_penjualan', exists (select 1 from public.checkins where pc_id = p_pc and tanggal = p_tanggal and modul = 'penjualan'),
    'cek_limit', (select coalesce(jsonb_agg(jsonb_build_object('id', l.id, 'leasing', l.leasing, 'hasil', l.hasil,
                                                               'limit', l.limit_disetujui) order by l.created_at), '[]'::jsonb)
                    from public.leasing_checks l where l.pc_id = p_pc and l.tanggal = p_tanggal),
    'nihil_cek_limit', exists (select 1 from public.checkins where pc_id = p_pc and tanggal = p_tanggal and modul = 'cek_limit'),
    'cek_limit_bulan', (select jsonb_build_object('total', count(*), 'approve', count(*) filter (where hasil = 'Approve'),
                                                  'reject', count(*) filter (where hasil = 'Reject'))
                          from public.leasing_checks where pc_id = p_pc and tanggal between v_bulan and p_tanggal),
    'kompetitor_terisi', exists (select 1 from public.competitor_sales where store_id = v_store and tanggal = p_tanggal),
    'ms_oppo', jsonb_build_object(
      'lt3', coalesce((select sum(qty) from ts where tanggal = p_tanggal and segmen = 'lt3'), 0),
      '3to6', coalesce((select sum(qty) from ts where tanggal = p_tanggal and segmen = '3to6'), 0),
      'gt6', coalesce((select sum(qty) from ts where tanggal = p_tanggal and segmen = 'gt6'), 0)),
    'ms_detail', (select coalesce(jsonb_agg(jsonb_build_object('brand', brand, 'segmen', segmen, 'unit', unit)
                                            order by urutan, segmen), '[]'::jsonb) from kd),
    'ms_brands', (select coalesce(jsonb_agg(jsonb_build_object('nama', b.nama,
                      'todate', coalesce((select sum(c.unit) from k c where c.brand_id = b.id), 0)) order by b.urutan), '[]'::jsonb)
                    from public.competitor_brands b where b.aktif),
    'cash_unit', coalesce((select sum(qty) from h where tipe = 'HP' and metode = 'Cash'), 0),
    'kredit_unit', coalesce((select sum(qty) from h where tipe = 'HP' and metode = 'Kredit'), 0),
    'kredit_top', (select cara_bayar from h where metode = 'Kredit' group by cara_bayar order by sum(qty) desc limit 1),
    'stok_waktu', (select pertama from public.stok_update where store_id = v_store and tanggal = p_tanggal),
    'stok_update', (select terakhir from public.stok_update where store_id = v_store and tanggal = p_tanggal),
    'stok_awal_pada', (select stok_awal_pada from public.stores where id = v_store),
    'stok_kosong_fokus', (select coalesce(jsonb_agg(p.nama order by p.urutan), '[]'::jsonb)
                            from public.products p
                            left join public.stok sd on sd.product_id = p.id and sd.store_id = v_store
                           where p.area_id = v_area and p.fokus is not null and p.aktif and coalesce(sd.qty, 0) <= 0),
    -- Produk fokus aktif di area PC ini: sell out PC per tipe
    'fokus_list', (select coalesce(jsonb_agg(jsonb_build_object(
          'label', l.label,
          'bulan', coalesce((select sum(qty) from s where s.fokus = l.label), 0),
          'hari', coalesce((select sum(qty) from h where h.fokus = l.label), 0)) order by l.label), '[]'::jsonb)
        from (select distinct p.fokus as label from public.products p
               where p.aktif and p.fokus is not null and p.area_id = v_area) l),
    -- Target weekly: per minggu (1-7, 8-14, 15-21, 22-akhir), unit All Type vs target, plus tier bonus weekly
    'mingguan', (select coalesce(jsonb_agg(jsonb_build_object(
          'minggu', w.n, 'mulai', w.d1, 'selesai', w.d2,
          'target', (select t.nilai from public.pc_targets t where t.pc_id = p_pc and t.bulan = v_bulan and t.jenis = 'minggu_' || w.n),
          'unit', coalesce((select sum(qty) from s where s.tanggal between w.d1 and w.d2
                              and (s.tipe = 'HP' or (s.tipe = 'IOT' and s.harga >= 2000000))), 0)) order by w.n), '[]'::jsonb)
        from (select n, (v_bulan + (n - 1) * 7) as d1,
                     case when n = 4 then v_akhir else v_bulan + n * 7 - 1 end as d2
                from generate_series(1, 4) n) w),
    'tier_mingguan', (select coalesce(jsonb_agg(jsonb_build_object('min', k.batas_min, 'max', k.batas_max, 'nilai', k.nilai)
                                                order by k.batas_min), '[]'::jsonb)
        from public.kpi_aturan k
       where k.metrik = 'unit_mingguan' and k.jenis = 'bonus'
         and k.trainer_id = public.area_trainer(v_area)
         and k.bulan = public.bulan_kpi(public.area_trainer(v_area), p_tanggal)),
    -- PO & sell out Reno 17 Series (produk fokus)
    'reno17', (select jsonb_build_object(
        'po_hari', coalesce(sum(o.qty) filter (where o.tanggal = p_tanggal), 0),
        'po_bulan', coalesce(sum(o.qty), 0),
        'so_hari', coalesce((select sum(qty) from h where nama_produk ~* 'reno\s*17'), 0),
        'so_bulan', coalesce((select sum(qty) from s where nama_produk ~* 'reno\s*17'), 0),
        'varian', coalesce((select jsonb_agg(jsonb_build_object('varian', v.varian, 'warna', v.warna, 'hari', v.hari, 'bulan', v.bulan)
                                             order by v.varian, v.warna)
                              from (select varian, warna, coalesce(sum(qty) filter (where tanggal = p_tanggal), 0) as hari, sum(qty) as bulan
                                      from public.po_reno17 where pc_id = p_pc and tanggal between v_bulan and p_tanggal group by 1, 2) v), '[]'::jsonb))
      from public.po_reno17 o where o.pc_id = p_pc and o.tanggal between v_bulan and p_tanggal),
    'laporan', (select to_jsonb(x) from public.daily_reports x where x.pc_id = p_pc and x.tanggal = p_tanggal),
    'kurang', to_jsonb(public.laporan_kurang(p_pc, p_tanggal))
  ) into r;
  return r;
end $$;

notify pgrst, 'reload schema';

select 'Tahap 17 siap' as status,
       (select count(*) from public.products where fokus = 'Reno 17 Series') as produk_reno17,
       (select count(*) from public.products where fokus is not null and fokus <> 'Reno 17 Series') as fokus_lain_harus_0,
       (select count(*) from public.pc_targets where bulan = date '2026-12-01' and jenis = 'minggu_1') as pc_target_w1_harus_112;
