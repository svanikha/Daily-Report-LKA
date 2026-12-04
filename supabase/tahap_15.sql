-- =====================================================================
-- Daily Report LKA - Tahap 15: KPI & insentif PC Desember 2026
--   Metrik baru: unit Reno 17, unit PO Reno 17 (dengan periode), PC Bintang, bonus weekly.
--   Aturan bonus & denda Desember untuk SEMUA Trainer (menimpa aturan bonus/denda Desember):
--     Bonus All Type 30/40/50/60/70+ unit, IoT 10 unit, Air5 3 unit,
--     Reno 17: PO 11-22 Des 50K/unit, First Sale 23 Des 50K/unit, Pickup 23-31 Des 30K/unit,
--              reguler min 3 unit 80K/unit (23-31 Des), PC Bintang 50K/100K/150K, bonus weekly 100K/150K/200K.
--     Denda standar: no sale Reno 17 200K, no sale IoT 200K, cek limit Avanto < 10 kali 100K.
--     Denda Palangkaraya (Trainer yang memegang area PKY): Reno 17 50K per kekurangan dari 4 unit,
--       IoT 40K per kekurangan dari 5 unit, cek limit Avanto < 10 kali 100K.
--   Bonus PO lama (insentif_lain po_reno17) dijadikan 0 untuk Desember agar tidak dobel.
-- Jalankan SETELAH tahap_14.sql. Aman dijalankan ulang.
-- =====================================================================
alter table public.kpi_aturan drop constraint if exists kpi_aturan_metrik_check;
alter table public.kpi_aturan add constraint kpi_aturan_metrik_check check (metrik in ('unit_hp', 'value_hp', 'unit_fokus', 'unit_a7_reno',
  'unit_iot', 'unit_produk', 'cek_limit', 'unit_reno17', 'unit_po', 'pc_bintang', 'unit_mingguan'));

do $$
declare
  t uuid;
  k date := date '2026-12-01';
  d date;
  pky boolean;
begin
  for t in select id from public.profiles where role = 'trainer' loop
    -- pastikan aturan Desember ada (salin dari bulan aturan terakhir)
    d := public.bulan_kpi(t, k);
    if d is null then
      perform public.kpi_awal(t, k);
    elsif d < k then
      insert into public.kpi_gaji select trainer_id, k, umr from public.kpi_gaji where trainer_id = t and bulan = d;
      insert into public.kpi_tier (trainer_id, bulan, urutan, nama, value_min, value_max, unit_min, persen_insentif, gaji_persen_umr)
        select trainer_id, k, urutan, nama, value_min, value_max, unit_min, persen_insentif, gaji_persen_umr
          from public.kpi_tier where trainer_id = t and bulan = d;
      insert into public.kpi_potongan (trainer_id, bulan, unit_min, unit_max, potongan)
        select trainer_id, k, unit_min, unit_max, potongan from public.kpi_potongan where trainer_id = t and bulan = d;
      insert into public.insentif_produk select trainer_id, k, kode, nilai from public.insentif_produk where trainer_id = t and bulan = d;
      insert into public.insentif_lain select trainer_id, k, kode, nilai from public.insentif_lain where trainer_id = t and bulan = d;
      insert into public.kpi_fokus select trainer_id, k, fokus, nilai from public.kpi_fokus where trainer_id = t and bulan = d;
    end if;
    pky := exists (select 1 from public.areas a where a.nama ilike 'PKY%' and public.area_trainer(a.id) = t);
    delete from public.kpi_aturan where trainer_id = t and bulan = k;
    insert into public.kpi_aturan (trainer_id, bulan, jenis, nama, metrik, filter, batas_min, batas_max, nilai, per_unit, grup, urutan) values
      (t, k, 'bonus', 'Bonus All Type 30 unit', 'unit_hp', null, 30, null, 300000, false, 'bonus_hp', 1),
      (t, k, 'bonus', 'Bonus All Type 40 unit', 'unit_hp', null, 40, null, 400000, false, 'bonus_hp', 2),
      (t, k, 'bonus', 'Bonus All Type 50 unit', 'unit_hp', null, 50, null, 500000, false, 'bonus_hp', 3),
      (t, k, 'bonus', 'Bonus All Type 60 unit', 'unit_hp', null, 60, null, 600000, false, 'bonus_hp', 4),
      (t, k, 'bonus', 'Bonus All Type 70 unit ke atas', 'unit_hp', null, 70, null, 800000, false, 'bonus_hp', 5),
      (t, k, 'bonus', 'IoT 10 unit ke atas', 'unit_iot', null, 10, null, 200000, false, 'bonus_iot', 6),
      (t, k, 'bonus', 'Enco Air5 Series minimal 3 unit', 'unit_produk', 'Air5', 3, null, 200000, false, 'bonus_enco', 7),
      (t, k, 'bonus', 'PO Reno 17 Series 11-22 Des (50K/unit)', 'unit_po', '2026-12-11..2026-12-22', 1, null, 50000, true, null, 10),
      (t, k, 'bonus', 'Pickup First Sale Reno 17 23 Des (50K/unit)', 'unit_reno17', '2026-12-23..2026-12-23', 1, null, 50000, true, null, 11),
      (t, k, 'bonus', 'Pickup Reno 17 Series 23-31 Des (30K/unit)', 'unit_reno17', '2026-12-23..2026-12-31', 1, null, 30000, true, null, 12),
      (t, k, 'bonus', 'Reno 17 reguler min. 3 unit 23-31 Des (80K/unit)', 'unit_reno17', '2026-12-23..2026-12-31', 3, null, 80000, true, null, 13),
      (t, k, 'bonus', 'PC Bintang Junior (AT 40 + Reno 17 3 unit)', 'pc_bintang', '40', 3, null, 50000, false, 'pc_bintang', 20),
      (t, k, 'bonus', 'PC Bintang Senior (AT 40 + Reno 17 5 unit)', 'pc_bintang', '40', 5, null, 100000, false, 'pc_bintang', 21),
      (t, k, 'bonus', 'PC Bintang Elite (AT 40 + Reno 17 7 unit)', 'pc_bintang', '40', 7, null, 150000, false, 'pc_bintang', 22),
      (t, k, 'bonus', 'Bonus weekly 10-13 unit', 'unit_mingguan', null, 10, 13, 100000, false, null, 30),
      (t, k, 'bonus', 'Bonus weekly 14-16 unit', 'unit_mingguan', null, 14, 16, 150000, false, null, 31),
      (t, k, 'bonus', 'Bonus weekly 17 unit ke atas', 'unit_mingguan', null, 17, null, 200000, false, null, 32);
    if pky then
      insert into public.kpi_aturan (trainer_id, bulan, jenis, nama, metrik, filter, batas_min, batas_max, nilai, per_unit, grup, urutan) values
        (t, k, 'denda', 'Reno 17 Series kurang dari 4 unit (50K/kekurangan)', 'unit_reno17', null, 4, null, 50000, true, null, 1),
        (t, k, 'denda', 'IoT kurang dari 5 unit (40K/kekurangan)', 'unit_iot', null, 5, null, 40000, true, null, 2),
        (t, k, 'denda', 'Cek limit Avanto kurang dari 10 kali', 'cek_limit', 'Avanto', 10, null, 100000, false, null, 3);
    else
      insert into public.kpi_aturan (trainer_id, bulan, jenis, nama, metrik, filter, batas_min, batas_max, nilai, per_unit, grup, urutan) values
        (t, k, 'denda', 'No sale Reno 17 Series', 'unit_reno17', null, 1, null, 200000, false, null, 1),
        (t, k, 'denda', 'No sale IoT', 'unit_iot', null, 1, null, 200000, false, null, 2),
        (t, k, 'denda', 'Cek limit Avanto kurang dari 10 kali', 'cek_limit', 'Avanto', 10, null, 100000, false, null, 3);
    end if;
  end loop;
end $$;

-- Bonus PO lama (50K semua tanggal) diganti aturan PO 11-22 Des
update public.insentif_lain set nilai = 0 where kode = 'po_reno17' and bulan = date '2026-12-01';

create or replace function public.kpi_awal(p_trainer uuid, p_bulan date) returns void
language plpgsql security definer set search_path = public as $$
declare b date := date_trunc('month', p_bulan)::date;
begin
  if exists (select 1 from public.kpi_gaji where trainer_id = p_trainer) then return; end if;
  insert into public.kpi_gaji values (p_trainer, b, 3724700);
  insert into public.kpi_tier (trainer_id, bulan, urutan, nama, value_min, value_max, unit_min, persen_insentif, gaji_persen_umr) values
    (p_trainer, b, 1, 'Tier 1', 160000000, null, null, 100, null),
    (p_trainer, b, 2, 'Tier 2', 130000000, 160000000, null, 90, null),
    (p_trainer, b, 3, 'Tier 3', 90000000, 130000000, null, 70, null),
    (p_trainer, b, 4, 'Tier 4', 70000000, 90000000, null, 60, null),
    (p_trainer, b, 5, 'Tier 5', null, 70000000, 15, 100, 50),
    (p_trainer, b, 6, 'Tier 6', null, 70000000, 10, 50, 50),
    (p_trainer, b, 7, 'Tier 7', null, 70000000, null, 0, 50);
  insert into public.kpi_potongan (trainer_id, bulan, unit_min, unit_max, potongan) values
    (p_trainer, b, 70, null, 0),
    (p_trainer, b, 60, 69, 1200000),
    (p_trainer, b, 50, 59, 1300000),
    (p_trainer, b, 40, 49, 1400000),
    (p_trainer, b, 0, 39, 1500000);
  insert into public.kpi_aturan (trainer_id, bulan, jenis, nama, metrik, filter, batas_min, batas_max, nilai, per_unit, grup, urutan) values
    (p_trainer, b, 'bonus', 'Bonus HP 30 unit', 'unit_hp', null, 30, null, 300000, false, 'bonus_hp', 1),
    (p_trainer, b, 'bonus', 'Bonus HP 40 unit', 'unit_hp', null, 40, null, 400000, false, 'bonus_hp', 2),
    (p_trainer, b, 'bonus', 'Bonus HP 50 unit', 'unit_hp', null, 50, null, 500000, false, 'bonus_hp', 3),
    (p_trainer, b, 'bonus', 'Bonus HP 60 unit', 'unit_hp', null, 60, null, 600000, false, 'bonus_hp', 4),
    (p_trainer, b, 'bonus', 'Bonus HP 70 unit ke atas', 'unit_hp', null, 70, null, 800000, false, 'bonus_hp', 5),
    (p_trainer, b, 'bonus', 'IoT 10 unit ke atas', 'unit_iot', null, 10, null, 200000, false, 'bonus_iot', 8),
    (p_trainer, b, 'bonus', 'Enco Air 5 Series minimal 3 unit', 'unit_produk', 'Air5', 3, null, 200000, false, 'bonus_enco', 9),
    (p_trainer, b, 'bonus', 'PC Bintang Junior (AT 40 + Reno 17 3 unit)', 'pc_bintang', '40', 3, null, 50000, false, 'pc_bintang', 20),
    (p_trainer, b, 'bonus', 'PC Bintang Senior (AT 40 + Reno 17 5 unit)', 'pc_bintang', '40', 5, null, 100000, false, 'pc_bintang', 21),
    (p_trainer, b, 'bonus', 'PC Bintang Elite (AT 40 + Reno 17 7 unit)', 'pc_bintang', '40', 7, null, 150000, false, 'pc_bintang', 22),
    (p_trainer, b, 'bonus', 'Bonus weekly 10-13 unit', 'unit_mingguan', null, 10, 13, 100000, false, null, 30),
    (p_trainer, b, 'bonus', 'Bonus weekly 14-16 unit', 'unit_mingguan', null, 14, 16, 150000, false, null, 31),
    (p_trainer, b, 'bonus', 'Bonus weekly 17 unit ke atas', 'unit_mingguan', null, 17, null, 200000, false, null, 32),
    (p_trainer, b, 'denda', 'No sale Reno 17 Series', 'unit_reno17', null, 1, null, 200000, false, null, 1),
    (p_trainer, b, 'denda', 'No sale IoT', 'unit_iot', null, 1, null, 200000, false, null, 2),
    (p_trainer, b, 'denda', 'Cek limit Avanto kurang dari 10 kali', 'cek_limit', 'Avanto', 10, null, 100000, false, null, 3);
  insert into public.insentif_lain (trainer_id, bulan, kode, nilai) values
    (p_trainer, b, 'hp_lt2', 15000), (p_trainer, b, 'hp_2to3', 30000), (p_trainer, b, 'hp_gt3', 50000),
    (p_trainer, b, 'hp_reno', 100000), (p_trainer, b, 'hp_find', 120000), (p_trainer, b, 'iot_lain', 0),
    (p_trainer, b, 'avanto_lt2', 15000), (p_trainer, b, 'avanto_2to5', 20000), (p_trainer, b, 'avanto_gt5', 25000),
    (p_trainer, b, 'po_reno17', 50000);
  insert into public.insentif_produk (trainer_id, bulan, kode, nilai)
  select p_trainer, b, kode, insentif_awal from public.produk_master where insentif_awal is not null
  on conflict do nothing;
end $$;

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

create or replace function public.insentif_harian(p_pc uuid, p_tanggal date) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare
  v_trainer uuid;
  v_b date;
  v_persen numeric := 100;
  v_tier text;
  v_est jsonb;
  r jsonb;
  v_po bigint;
begin
  if not public.can_view_pc(p_pc) then raise exception 'Akses ditolak'; end if;
  v_trainer := public.area_trainer(public.store_area(public.pc_store(p_pc)));
  v_b := public.bulan_kpi(v_trainer, p_tanggal);
  if v_b is null then return jsonb_build_object('ada_aturan', false); end if;
  v_po := coalesce((select nilai from public.insentif_lain where trainer_id = v_trainer and bulan = v_b and kode = 'po_reno17'), 0)
        + coalesce((select sum(k.nilai) from public.kpi_aturan k
                     where k.trainer_id = v_trainer and k.bulan = v_b and k.jenis = 'bonus' and k.metrik = 'unit_po' and k.per_unit and k.batas_min <= 1
                       and (k.filter is null or k.filter !~ '^\d{4}-\d{2}-\d{2}\.\.\d{4}-\d{2}-\d{2}$'
                            or p_tanggal between split_part(k.filter, '..', 1)::date and split_part(k.filter, '..', 2)::date)), 0);
  begin
    v_est := public.estimasi_gaji(p_pc, p_tanggal);
    v_persen := coalesce((v_est->>'persen_insentif')::numeric, 100);
    v_tier := v_est->>'tier';
  exception when others then null;
  end;
  with x as (
    select s.tipe, s.nama_produk, s.qty, s.created_at,
           public.insentif_unit(v_trainer, v_b, s.kode, s.tipe, s.grup, s.harga) as per_unit,
           case when s.cara_bayar = 'Avanto' then coalesce((select l.nilai from public.insentif_lain l
              where l.trainer_id = v_trainer and l.bulan = v_b and l.kode =
                case when s.harga < 2000000 then 'avanto_lt2' when s.harga < 5000000 then 'avanto_2to5' else 'avanto_gt5' end), 0)
           else 0 end as per_avanto
      from public.sales s
     where s.pc_id = p_pc and s.tanggal = p_tanggal
  )
  select jsonb_build_object(
    'ada_aturan', true,
    'tier', v_tier,
    'persen_hp', v_persen,
    'total_hp', coalesce((select sum(qty * per_unit) from x where tipe = 'HP'), 0),
    'total_hp_tier', coalesce((select sum(qty * per_unit) from x where tipe = 'HP'), 0) * v_persen / 100,
    'total_iot', coalesce((select sum(qty * per_unit) from x where tipe = 'IOT'), 0),
    'total_iot_tier', coalesce((select sum(qty * per_unit) from x where tipe = 'IOT'), 0) * v_persen / 100,
    -- Insentif tambahan Avanto: 100%, tanpa pengaruh KPI
    'total_avanto', coalesce((select sum(qty * per_avanto) from x where per_avanto > 0), 0),
    'avanto', coalesce((select jsonb_agg(jsonb_build_object('nama', nama_produk, 'qty', qty, 'per_unit', per_avanto, 'insentif', qty * per_avanto)
                order by created_at) from x where per_avanto > 0), '[]'::jsonb),
    -- Bonus PO Reno 17 Series hari ini: 100%
    'total_po', coalesce((select sum(o.qty) from public.po_reno17 o where o.pc_id = p_pc and o.tanggal = p_tanggal), 0) * v_po,
    'po', coalesce((select jsonb_agg(jsonb_build_object('nama', o.varian || ' ' || o.warna, 'qty', o.qty, 'per_unit', v_po, 'insentif', o.qty * v_po)
                order by o.created_at) from public.po_reno17 o where o.pc_id = p_pc and o.tanggal = p_tanggal and v_po > 0), '[]'::jsonb),
    'rows', coalesce((select jsonb_agg(jsonb_build_object(
                'tipe', tipe, 'nama', nama_produk, 'qty', qty, 'per_unit', per_unit, 'insentif', qty * per_unit)
                order by tipe, created_at) from x), '[]'::jsonb)
  ) into r;
  return r;
end $$;

notify pgrst, 'reload schema';

select 'Tahap 15 siap' as status,
       (select count(distinct trainer_id) from public.kpi_aturan where bulan = date '2026-12-01' and metrik = 'unit_mingguan') as trainer_aturan_baru,
       (select string_agg(distinct p.nama, ', ') from public.kpi_aturan k join public.profiles p on p.id = k.trainer_id
         where k.bulan = date '2026-12-01' and k.jenis = 'denda' and k.nilai = 50000) as trainer_denda_palangkaraya;
