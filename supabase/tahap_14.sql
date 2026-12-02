-- =====================================================================
-- Daily Report LKA - Tahap 14
--   1. Insentif A6C [4/64] naik ke 35.000, A6C [4/128] naik ke 45.000 (berlaku bulan ini, semua Trainer).
--   2. Bonus PO Reno 17 Series 50.000/unit (cair 100%) di estimasi gaji & insentif harian.
--   3. Pengumuman di halaman utama semua akun.
-- Jalankan SETELAH tahap_13.sql. Aman dijalankan ulang.
-- =====================================================================
alter table public.insentif_lain drop constraint if exists insentif_lain_kode_check;
alter table public.insentif_lain add constraint insentif_lain_kode_check
  check (kode in ('hp_lt2', 'hp_2to3', 'hp_gt3', 'hp_reno', 'hp_find', 'iot_lain', 'avanto_lt2', 'avanto_2to5', 'avanto_gt5', 'po_reno17'));

create table if not exists public.pengumuman (
  id bigserial primary key,
  teks text not null check (length(trim(teks)) > 0),
  urutan int not null default 0,
  aktif boolean not null default true,
  dibuat_pada timestamptz not null default now()
);
alter table public.pengumuman enable row level security;
drop policy if exists pengumuman_select on public.pengumuman;
create policy pengumuman_select on public.pengumuman for select to authenticated using (true);
drop policy if exists pengumuman_write on public.pengumuman;
create policy pengumuman_write on public.pengumuman for all to authenticated
  using (public.is_atur_org()) with check (public.is_atur_org());
grant select, insert, update, delete on public.pengumuman to authenticated;
grant usage on sequence public.pengumuman_id_seq to authenticated;

insert into public.pengumuman (teks, urutan)
select v.teks, v.urutan from (values ('A6c Naik kelas! Insentif Naik!', 1), ('PO Reno 17 Series Bonus 50K/Unit', 2)) v(teks, urutan)
 where not exists (select 1 from public.pengumuman p where p.teks = v.teks);

update public.produk_master set insentif_awal = 35000 where nama = 'A6C [4/64]';
update public.produk_master set insentif_awal = 45000 where nama = 'A6C [4/128]';

-- Aturan KPI bulan ini untuk setiap Trainer: jika belum ada, salin dari bulan aturan terakhir (bulan lalu tidak berubah).
do $$
declare t uuid; d date; k date := date_trunc('month', public.today_wib())::date;
begin
  for t in select id from public.profiles where role = 'trainer' loop
    d := public.bulan_kpi(t, k);
    if d is null or d = k then continue; end if;
    insert into public.kpi_gaji select trainer_id, k, umr from public.kpi_gaji where trainer_id = t and bulan = d;
    insert into public.kpi_tier (trainer_id, bulan, urutan, nama, value_min, value_max, unit_min, persen_insentif, gaji_persen_umr)
      select trainer_id, k, urutan, nama, value_min, value_max, unit_min, persen_insentif, gaji_persen_umr
        from public.kpi_tier where trainer_id = t and bulan = d;
    insert into public.kpi_potongan (trainer_id, bulan, unit_min, unit_max, potongan)
      select trainer_id, k, unit_min, unit_max, potongan from public.kpi_potongan where trainer_id = t and bulan = d;
    insert into public.kpi_aturan (trainer_id, bulan, jenis, nama, metrik, filter, batas_min, batas_max, nilai, per_unit, grup, urutan)
      select trainer_id, k, jenis, nama, metrik, filter, batas_min, batas_max, nilai, per_unit, grup, urutan
        from public.kpi_aturan where trainer_id = t and bulan = d;
    insert into public.insentif_produk select trainer_id, k, kode, nilai from public.insentif_produk where trainer_id = t and bulan = d;
    insert into public.insentif_lain select trainer_id, k, kode, nilai from public.insentif_lain where trainer_id = t and bulan = d;
    insert into public.kpi_fokus select trainer_id, k, fokus, nilai from public.kpi_fokus where trainer_id = t and bulan = d;
  end loop;
end $$;

-- Insentif A6C & bonus PO Reno 17 untuk bulan ini dan sesudahnya
insert into public.insentif_produk (trainer_id, bulan, kode, nilai)
select g.trainer_id, g.bulan, m.kode, case m.nama when 'A6C [4/64]' then 35000 else 45000 end
  from public.kpi_gaji g cross join public.produk_master m
 where g.bulan >= date_trunc('month', public.today_wib())::date and m.nama in ('A6C [4/64]', 'A6C [4/128]')
on conflict (trainer_id, bulan, kode) do update set nilai = excluded.nilai;

insert into public.insentif_lain (trainer_id, bulan, kode, nilai)
select g.trainer_id, g.bulan, 'po_reno17', 50000
  from public.kpi_gaji g where g.bulan >= date_trunc('month', public.today_wib())::date
on conflict (trainer_id, bulan, kode) do update set nilai = excluded.nilai;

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
    (p_trainer, b, 'bonus', 'Tipe fokus 5-10 unit (30K/unit)', 'unit_fokus', null, 5, 10, 30000, true, 'bonus_fokus', 6),
    (p_trainer, b, 'bonus', 'Tipe fokus 11 unit ke atas (50K/unit)', 'unit_fokus', null, 11, null, 50000, true, 'bonus_fokus', 7),
    (p_trainer, b, 'bonus', 'IoT 10 unit ke atas', 'unit_iot', null, 10, null, 200000, false, 'bonus_iot', 8),
    (p_trainer, b, 'bonus', 'Enco Air 5 Series minimal 3 unit', 'unit_produk', 'Air5', 3, null, 200000, false, 'bonus_enco', 9),
    (p_trainer, b, 'denda', 'A7 Pro + Reno Series 0 unit', 'unit_a7_reno', null, 1, null, 200000, false, null, 1),
    (p_trainer, b, 'denda', 'IoT 0 unit', 'unit_iot', null, 1, null, 100000, false, null, 2),
    (p_trainer, b, 'denda', 'Cek limit Avanto kurang dari 20 kali (10K/kekurangan)', 'cek_limit', 'Avanto', 20, null, 10000, true, null, 3);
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
    v_m := case a.metrik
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
  v_po := coalesce((select nilai from public.insentif_lain where trainer_id = v_trainer and bulan = v_b and kode = 'po_reno17'), 0);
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

select 'Tahap 14 siap' as status,
       (select count(*) from public.pengumuman where aktif) as pengumuman_harus_2,
       (select count(distinct nilai) from public.insentif_produk i join public.produk_master m on m.kode = i.kode
         where m.nama = 'A6C [4/64]' and i.bulan = date_trunc('month', public.today_wib())::date) as a6c64_nilai_harus_1,
       (select min(nilai) from public.insentif_produk i join public.produk_master m on m.kode = i.kode
         where m.nama = 'A6C [4/64]' and i.bulan = date_trunc('month', public.today_wib())::date) as a6c64_harus_35000,
       (select count(*) from public.insentif_lain where kode = 'po_reno17' and bulan = date_trunc('month', public.today_wib())::date) as trainer_bonus_po;
