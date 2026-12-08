-- tahap_22: bonus weekly WAJIB punya target.
-- Sebelumnya: jika target minggu itu belum diunggah, target dianggap 0 sehingga PC yang mencapai tier
-- (10-13 / 14-16 / 17+) langsung dapat bonus. Sekarang: bonus weekly hanya keluar jika PC punya target
-- minggu itu dan unit minggu itu >= target. Target diunggah lewat SQL (lihat target_weekly.sql).
-- Jalankan setelah tahap_21. Aman dijalankan ulang.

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
          -- wajib punya target minggu itu DAN unit >= target; tanpa target (belum diunggah) = belum dapat bonus
          continue when v_wu < coalesce((select pt.nilai from public.pc_targets pt where pt.pc_id = p_pc and pt.bulan = v_awal
                                            and pt.jenis = 'minggu_' || v_w and pt.nilai > 0), 999999);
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

-- Cek: harus 1
select count(*) as fungsi_ok from pg_proc where proname = 'estimasi_gaji';
