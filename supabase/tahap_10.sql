-- =====================================================================
-- Daily Report LKA - Tahap 10
--   1. MT, RGM, dan Manajer LKA bisa menambah/mengubah Trainer & Sales, area, dan Sales pemilik area.
--   2. Beranda: tipe fokus & target fokus per PC (untuk estimasi pencapaian PC).
--   3. Gabung area SAMPIT KOTA 1 + SAMPIT KOTA 2 menjadi "SAMPIT KOTA" (Sales M. KASMIRI).
--      Toko & stok SAMPIT KOTA 2 dipindah (riwayat penjualan tetap utuh); akun Sales WIGA dinonaktifkan (resign);
--      target Sales WIGA bulan ini dan seterusnya ditambahkan ke M. KASMIRI.
-- Jalankan SETELAH tahap_9.sql. Aman dijalankan ulang.
-- =====================================================================
create or replace function public.is_atur_org() returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce(public.my_role() in ('mt', 'rgm', 'manajer'), false)
$$;

create or replace function public.simpan_atasan(p_id uuid, p_nama text, p_role text, p_aktif boolean default true) returns uuid
language plpgsql security definer set search_path = public, auth as $$
declare v public.profiles; v_id uuid;
begin
  if not public.is_atur_org() then raise exception 'Hanya MT, RGM, atau Manajer LKA'; end if;
  if p_role not in ('trainer', 'sales') then raise exception 'Jabatan harus Trainer atau Sales'; end if;
  if coalesce(trim(p_nama), '') = '' then raise exception 'Nama wajib diisi'; end if;
  if p_id is null then
    insert into public.profiles (nama, role, email) values (trim(p_nama), p_role, public.email_baru(p_role)) returning id into v_id;
    return v_id;
  end if;
  select * into v from public.profiles where id = p_id;
  if v.id is null or v.role not in ('trainer', 'sales') then raise exception 'Akun tidak ditemukan'; end if;
  if v.role <> p_role then raise exception 'Jabatan tidak bisa diubah. Buat akun baru.'; end if;
  if not coalesce(p_aktif, true) and v.auth_uid is not null then delete from auth.users where id = v.auth_uid; end if;
  update public.profiles set nama = trim(p_nama), aktif = coalesce(p_aktif, true),
         auth_uid = case when coalesce(p_aktif, true) then auth_uid end
   where id = p_id;
  return p_id;
end $$;

create or replace function public.simpan_area(p_id int, p_nama text, p_sales uuid) returns int
language plpgsql security definer set search_path = public as $$
declare v_id int;
begin
  if not public.is_atur_org() then raise exception 'Hanya MT, RGM, atau Manajer LKA'; end if;
  if coalesce(trim(p_nama), '') = '' then raise exception 'Nama area wajib diisi'; end if;
  if p_sales is not null and not exists (select 1 from public.profiles where id = p_sales and role = 'sales') then
    raise exception 'Sales tidak ditemukan';
  end if;
  if p_id is null then
    insert into public.areas (nama, sales_id) values (trim(p_nama), p_sales) returning id into v_id;
    return v_id;
  end if;
  update public.areas set nama = trim(p_nama), sales_id = p_sales where id = p_id;
  return p_id;
end $$;

create or replace function public.set_trainer_sales(p_sales uuid, p_trainer uuid) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not public.is_atur_org() then raise exception 'Hanya MT, RGM, atau Manajer LKA'; end if;
  if p_trainer is null then
    delete from public.trainer_sales where sales_id = p_sales;
    return;
  end if;
  if not exists (select 1 from public.profiles where id = p_trainer and role = 'trainer') then raise exception 'Trainer tidak ditemukan'; end if;
  insert into public.trainer_sales (sales_id, trainer_id) values (p_sales, p_trainer)
  on conflict (sales_id) do update set trainer_id = excluded.trainer_id;
  perform public.kpi_awal(p_trainer, public.today_wib());
end $$;

create or replace function public.beranda(p_tanggal date, p_sales uuid default null, p_store int default null,
                                          p_pc uuid default null, p_trainer uuid default null) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare
  v_bulan date := date_trunc('month', p_tanggal)::date;
  r jsonb;
begin
  if not public.is_atasan() then raise exception 'Akses ditolak'; end if;
  with toko as (select public.toko_filter(p_sales, p_store, p_pc, p_trainer) as id),
  pc as (
    select p.id, p.nama, p.store_id, (select d.status from public.pc_day_status d where d.pc_id = p.id and d.tanggal = p_tanggal) as libur,
           greatest(v_bulan, (p.created_at at time zone 'Asia/Jakarta')::date) as mulai
      from public.profiles p where p.id in (select public.pc_filter(p_sales, p_store, p_pc, p_trainer))
  ),
  s as (
    select x.* from public.sales x
     where x.tanggal between v_bulan and p_tanggal and x.store_id in (select id from toko)
       and (p_pc is null or x.pc_id = p_pc)
  ),
  h as (select * from s where tanggal = p_tanggal),
  tgt_toko as (   -- target toko; jika kosong pakai jumlah target PC di toko itu
    select t.id as store_id, j.jenis,
           coalesce((select nullif(nilai, 0) from public.store_targets st where st.store_id = t.id and st.bulan = v_bulan and st.jenis = j.jenis),
                    (select sum(pt.nilai) from public.pc_targets pt join public.profiles pp on pp.id = pt.pc_id
                      where pp.store_id = t.id and pp.aktif and pt.bulan = v_bulan and pt.jenis = j.jenis), 0) as nilai
      from toko t cross join (values ('unit'), ('value'), ('fokus'), ('iot'), ('iot_value')) j(jenis)
  ),
  bertugas as (select * from pc where libur is null),
  tgt_sales as (   -- target per Sales per jenis: target Sales jika diisi, selain itu jumlah target toko
    select x.sales_id, j.jenis,
           coalesce((select nullif(st.nilai, 0) from public.sales_targets st where st.sales_id = x.sales_id and st.bulan = v_bulan and st.jenis = j.jenis),
                    (select sum(t.nilai) from tgt_toko t join public.stores s2 on s2.id = t.store_id join public.areas a2 on a2.id = s2.area_id
                      where a2.sales_id = x.sales_id and t.jenis = j.jenis), 0) as nilai
      from (select distinct a.sales_id from public.stores st0 join public.areas a on a.id = st0.area_id
             where st0.id in (select id from toko) and a.sales_id is not null) x
     cross join (values ('unit'), ('value'), ('fokus'), ('iot'), ('iot_value')) j(jenis)
  ),
  tt_toko as (   -- toko per Trainer (lewat Sales area toko)
    select ts.trainer_id, st.id as store_id
      from public.stores st join public.areas a on a.id = st.area_id join public.trainer_sales ts on ts.sales_id = a.sales_id
     where st.id in (select id from toko)
  ),
  -- NOSELL bulan ini per PC = tanggal yang diisi PC sebagai NOSELL di kalender penjualan.
  pc_ns as (
    select pc.id, pc.store_id,
           (select count(*) from public.checkins c
             where c.pc_id = pc.id and c.modul = 'penjualan' and c.tanggal between v_bulan and p_tanggal) as nosell
      from pc
  )
  select jsonb_build_object(
    'hari', jsonb_build_object(
      'unit', coalesce((select sum(qty) from h where (tipe = 'HP' or (tipe = 'IOT' and harga >= 2000000))), 0),
      'value', coalesce((select sum(subtotal) from h where (tipe = 'HP' or (tipe = 'IOT' and harga >= 2000000))), 0),
      'fokus', coalesce((select sum(qty) from h where fokus is not null), 0),
      'iot', coalesce((select sum(qty) from h where tipe = 'IOT'), 0),
      'iot_value', coalesce((select sum(subtotal) from h where tipe = 'IOT'), 0)),
    'bulan', jsonb_build_object(
      'unit', coalesce((select sum(qty) from s where (tipe = 'HP' or (tipe = 'IOT' and harga >= 2000000))), 0),
      'value', coalesce((select sum(subtotal) from s where (tipe = 'HP' or (tipe = 'IOT' and harga >= 2000000))), 0),
      'fokus', coalesce((select sum(qty) from s where fokus is not null), 0),
      'iot', coalesce((select sum(qty) from s where tipe = 'IOT'), 0),
      'iot_value', coalesce((select sum(subtotal) from s where tipe = 'IOT'), 0)),
    'target', case when p_pc is not null
                   then (select coalesce(jsonb_object_agg(jenis, nilai), '{}'::jsonb) from public.pc_targets
                          where pc_id = p_pc and bulan = v_bulan)
                   when p_store is not null then (select coalesce(jsonb_object_agg(jenis, total), '{}'::jsonb)
                           from (select jenis, sum(nilai) as total from tgt_toko group by jenis) t)
                   else (select coalesce(jsonb_object_agg(jenis, total), '{}'::jsonb)
                           from (select jenis, sum(nilai) as total from tgt_sales group by jenis) t) end,
    'nosell_total', coalesce((select sum(nosell) from pc_ns), 0),
    'produktivitas', jsonb_build_object(
      'pc_bertugas', (select count(*) from bertugas),
      'pc_menjual', (select count(distinct pc_id) from h where pc_id in (select id from bertugas)),
      'pc_total', (select count(*) from pc),
      'unit_bulan', coalesce((select sum(qty) from s where (tipe = 'HP' or (tipe = 'IOT' and harga >= 2000000))), 0)),
    'laporan', jsonb_build_object(
      'wajib', (select count(*) from bertugas),
      'sudah', (select count(*) from public.daily_reports d where d.tanggal = p_tanggal and d.pc_id in (select id from bertugas)),
      'belum', (select coalesce(jsonb_agg(jsonb_build_object('pc_id', b.id, 'pc', b.nama, 'toko', st.nama) order by st.nama, b.nama), '[]'::jsonb)
                  from bertugas b join public.stores st on st.id = b.store_id
                 where not exists (select 1 from public.daily_reports d where d.pc_id = b.id and d.tanggal = p_tanggal))),
    'stok', jsonb_build_object(
      'total', (select count(*) from toko),
      'sudah', (select count(*) from public.stok_update sd where sd.tanggal = p_tanggal and sd.store_id in (select id from toko)),
      'toko', (select coalesce(jsonb_agg(jsonb_build_object(
                   'store_id', st.id, 'toko', st.nama, 'area', a.nama, 'area_id', st.area_id,
                   'update', (select sd.terakhir from public.stok_update sd where sd.store_id = st.id and sd.tanggal = p_tanggal),
                   'pc', (select coalesce(jsonb_agg(pp.nama order by pp.nama), '[]'::jsonb) from public.profiles pp
                           where pp.store_id = st.id and pp.role = 'pc' and pp.aktif))
                 order by a.nama, st.nama), '[]'::jsonb)
                 from public.stores st join public.areas a on a.id = st.area_id where st.id in (select id from toko))),
    'per_sales', (select coalesce(jsonb_agg(x order by coalesce((x->>'unit')::numeric / nullif((x->>'target_unit')::numeric, 0), -1) desc, (x->>'value')::numeric desc), '[]'::jsonb) from (
        select jsonb_build_object(
          'sales_id', a.sales_id,
          'sales', (select nama from public.profiles where id = a.sales_id),
          'area', string_agg(distinct a.nama, ', '),
          'trainer', (select p.nama from public.trainer_sales ts join public.profiles p on p.id = ts.trainer_id where ts.sales_id = a.sales_id),
          'unit', coalesce((select sum(qty) from s join public.stores st on st.id = s.store_id join public.areas aa on aa.id = st.area_id
                             where (s.tipe = 'HP' or (s.tipe = 'IOT' and s.harga >= 2000000)) and aa.sales_id is not distinct from a.sales_id), 0),
          'value', coalesce((select sum(subtotal) from s join public.stores st on st.id = s.store_id join public.areas aa on aa.id = st.area_id
                              where (s.tipe = 'HP' or (s.tipe = 'IOT' and s.harga >= 2000000)) and aa.sales_id is not distinct from a.sales_id), 0),
          'target_unit', coalesce((select nilai from tgt_sales t where t.jenis = 'unit' and t.sales_id is not distinct from a.sales_id), 0),

          'target_value', coalesce((select nilai from tgt_sales t where t.jenis = 'value' and t.sales_id is not distinct from a.sales_id), 0),

          'fokus', coalesce((select sum(qty) from s join public.stores st on st.id = s.store_id join public.areas aa on aa.id = st.area_id
                              where s.fokus is not null and aa.sales_id is not distinct from a.sales_id), 0),
          'target_fokus', coalesce((select nilai from tgt_sales t where t.jenis = 'fokus' and t.sales_id is not distinct from a.sales_id), 0),

          'iot', coalesce((select sum(qty) from s join public.stores st on st.id = s.store_id join public.areas aa on aa.id = st.area_id
                            where s.tipe = 'IOT' and aa.sales_id is not distinct from a.sales_id), 0),
          'target_iot', coalesce((select nilai from tgt_sales t where t.jenis = 'iot' and t.sales_id is not distinct from a.sales_id), 0),

          'nosell', coalesce((select sum(n.nosell) from pc_ns n join public.stores st on st.id = n.store_id join public.areas aa on aa.id = st.area_id
                               where aa.sales_id is not distinct from a.sales_id), 0),
          'toko', count(distinct st0.id),
          'pc', (select count(*) from pc join public.stores st on st.id = pc.store_id join public.areas aa on aa.id = st.area_id
                  where aa.sales_id is not distinct from a.sales_id)) as x
          from public.stores st0 join public.areas a on a.id = st0.area_id
         where st0.id in (select id from toko)
         group by a.sales_id) y),
    'per_trainer', (select coalesce(jsonb_agg(x order by coalesce((x->>'unit')::numeric / nullif((x->>'target_unit')::numeric, 0), -1) desc, (x->>'value')::numeric desc), '[]'::jsonb) from (
        select jsonb_build_object(
          'trainer_id', tt.trainer_id,
          'trainer', (select nama from public.profiles where id = tt.trainer_id),
          'sales', (select string_agg(p.nama, ', ' order by p.nama) from public.trainer_sales x join public.profiles p on p.id = x.sales_id
                     where x.trainer_id = tt.trainer_id),
          'unit', coalesce((select sum(qty) from s where (s.tipe = 'HP' or (s.tipe = 'IOT' and s.harga >= 2000000)) and s.store_id in (select store_id from tt_toko where trainer_id = tt.trainer_id)), 0),
          'value', coalesce((select sum(subtotal) from s where (s.tipe = 'HP' or (s.tipe = 'IOT' and s.harga >= 2000000)) and s.store_id in (select store_id from tt_toko where trainer_id = tt.trainer_id)), 0),
          'fokus', coalesce((select sum(qty) from s where s.fokus is not null and s.store_id in (select store_id from tt_toko where trainer_id = tt.trainer_id)), 0),
          'target_unit', coalesce((select sum(nilai) from tgt_sales t where t.jenis = 'unit' and t.sales_id in (select sales_id from public.trainer_sales where trainer_id = tt.trainer_id)), 0),
          'target_value', coalesce((select sum(nilai) from tgt_sales t where t.jenis = 'value' and t.sales_id in (select sales_id from public.trainer_sales where trainer_id = tt.trainer_id)), 0),
          'target_fokus', coalesce((select sum(nilai) from tgt_sales t where t.jenis = 'fokus' and t.sales_id in (select sales_id from public.trainer_sales where trainer_id = tt.trainer_id)), 0),
          'iot', coalesce((select sum(qty) from s where s.tipe = 'IOT' and s.store_id in (select store_id from tt_toko where trainer_id = tt.trainer_id)), 0),
          'target_iot', coalesce((select sum(nilai) from tgt_sales t where t.jenis = 'iot' and t.sales_id in (select sales_id from public.trainer_sales where trainer_id = tt.trainer_id)), 0),
          'nosell', coalesce((select sum(n.nosell) from pc_ns n where n.store_id in (select store_id from tt_toko where trainer_id = tt.trainer_id)), 0),
          'toko', (select count(*) from tt_toko where trainer_id = tt.trainer_id),
          'pc', (select count(*) from pc where pc.store_id in (select store_id from tt_toko where trainer_id = tt.trainer_id))) as x
          from (select distinct trainer_id from tt_toko) tt) y),
    'per_pc', (select coalesce(jsonb_agg(x order by coalesce((x->>'unit')::numeric / nullif((x->>'target_unit')::numeric, 0), -1) desc, (x->>'value')::numeric desc, x->>'pc'), '[]'::jsonb) from (
        select jsonb_build_object(
          'pc_id', pc.id, 'pc', pc.nama, 'store_id', pc.store_id, 'toko', st.nama, 'libur', pc.libur,
          'unit', coalesce((select sum(qty) from s where s.pc_id = pc.id and (tipe = 'HP' or (tipe = 'IOT' and harga >= 2000000))), 0),
          'value', coalesce((select sum(subtotal) from s where s.pc_id = pc.id and (tipe = 'HP' or (tipe = 'IOT' and harga >= 2000000))), 0),
          'unit_hari', coalesce((select sum(qty) from h where h.pc_id = pc.id and (tipe = 'HP' or (tipe = 'IOT' and harga >= 2000000))), 0),
          'iot', coalesce((select sum(qty) from s where s.pc_id = pc.id and tipe = 'IOT'), 0),
          'fokus', coalesce((select sum(qty) from s where s.pc_id = pc.id and fokus is not null), 0),
          'target_fokus', (select nilai from public.pc_targets where pc_id = pc.id and bulan = v_bulan and jenis = 'fokus'),
          'nosell', (select nosell from pc_ns where pc_ns.id = pc.id),
          'iot_hari', coalesce((select sum(qty) from h where h.pc_id = pc.id and tipe = 'IOT'), 0),
          'nosell_hari', exists (select 1 from public.checkins c where c.pc_id = pc.id and c.tanggal = p_tanggal and c.modul = 'penjualan'),
          'stok_hari', exists (select 1 from public.stok_update u where u.store_id = pc.store_id and u.tanggal = p_tanggal),
          'target_unit', (select nilai from public.pc_targets where pc_id = pc.id and bulan = v_bulan and jenis = 'unit'),
          'target_value', (select nilai from public.pc_targets where pc_id = pc.id and bulan = v_bulan and jenis = 'value'),
          'laporan_pada', (select dikirim_pada from public.daily_reports d where d.pc_id = pc.id and d.tanggal = p_tanggal),
          -- Keaktifan memakai aplikasi bulan ini: jumlah hari PC kirim laporan / input penjualan / tandai NOSELL
          'hari_aktif', (select count(distinct z.tgl) from (
              select d.tanggal as tgl from public.daily_reports d where d.pc_id = pc.id and d.tanggal between v_bulan and p_tanggal
              union select s.tanggal from s where s.pc_id = pc.id
              union select c.tanggal from public.checkins c where c.pc_id = pc.id and c.tanggal between v_bulan and p_tanggal) z),
          'target_iot', (select nilai from public.pc_targets where pc_id = pc.id and bulan = v_bulan and jenis = 'iot'),
          'last_seen', pp.last_seen, 'logged_in', pp.logged_in, 'sudah_daftar', pp.auth_uid is not null) as x
          from pc join public.stores st on st.id = pc.store_id join public.profiles pp on pp.id = pc.id) y)
  ) into r;
  return r;
end $$;

grant execute on function public.is_atur_org() to authenticated;

do $$
declare
  a1 int := (select id from public.areas where nama = 'SAMPIT KOTA 1');
  a2 int := (select id from public.areas where nama = 'SAMPIT KOTA 2');
  v_wiga uuid := (select id from public.profiles where email = 'sales.wiga.bintang.pratama@dailyreportlka.app');
  v_kas uuid;
  p record;
  v_baru int;
begin
  if a1 is null or a2 is null then
    raise notice 'Area SAMPIT KOTA 1/2 tidak ditemukan (mungkin sudah digabung)';
    return;
  end if;
  v_kas := (select sales_id from public.areas where id = a1);

  -- Petakan setiap produk SAMPIT KOTA 2 ke produk SAMPIT KOTA 1 (kode sama, lalu nama sama; jika tidak ada, salin)
  for p in select * from public.products where area_id = a2 loop
    v_baru := coalesce(
      (select id from public.products where area_id = a1 and kode = p.kode),
      (select id from public.products where area_id = a1 and tipe = p.tipe and nama = p.nama));
    if v_baru is null then
      insert into public.products (area_id, kode, tipe, nama, grup, harga, fokus, urutan, aktif)
      values (a1, p.kode, p.tipe, p.nama, p.grup, p.harga, p.fokus, p.urutan, p.aktif)
      returning id into v_baru;
    end if;
    -- stok toko SAMPIT KOTA 2: gabungkan ke produk baru
    insert into public.stok (store_id, product_id, qty, updated_at)
    select store_id, v_baru, qty, updated_at from public.stok where product_id = p.id
    on conflict (store_id, product_id) do update set qty = public.stok.qty + excluded.qty;
    delete from public.stok where product_id = p.id;
    update public.stok_mutasi set product_id = v_baru where product_id = p.id;
    update public.products set aktif = false where id = p.id;
  end loop;

  update public.stores set area_id = a1 where area_id = a2;
  update public.areas set nama = 'SAMPIT KOTA 2 (digabung)', sales_id = null, aktif = false where id = a2;
  update public.areas set nama = 'SAMPIT KOTA' where id = a1;

  -- Target Sales WIGA bulan ini dan seterusnya -> Sales SAMPIT KOTA
  if v_wiga is not null and v_kas is not null then
    insert into public.sales_targets (sales_id, bulan, jenis, nilai)
    select v_kas, bulan, jenis, nilai from public.sales_targets
     where sales_id = v_wiga and bulan >= date_trunc('month', public.today_wib()::timestamp)::date
    on conflict (sales_id, bulan, jenis) do update set nilai = public.sales_targets.nilai + excluded.nilai;
    delete from public.sales_targets where sales_id = v_wiga and bulan >= date_trunc('month', public.today_wib()::timestamp)::date;
  end if;

  -- Sales WIGA resign: nonaktif
  if v_wiga is not null then
    delete from public.trainer_sales where sales_id = v_wiga;
    delete from auth.users where id = (select auth_uid from public.profiles where id = v_wiga);
    update public.profiles set aktif = false, auth_uid = null where id = v_wiga;
  end if;
end $$;

notify pgrst, 'reload schema';

select 'Tahap 10 siap' as status,
       (select count(*) from public.areas where nama = 'SAMPIT KOTA' and aktif) as area_sampit_kota_harus_1,
       (select count(*) from public.stores s join public.areas a on a.id = s.area_id where a.nama = 'SAMPIT KOTA' and s.aktif) as toko_sampit_kota,
       (select count(*) from public.stores s join public.areas a on a.id = s.area_id where a.nama like 'SAMPIT KOTA 2%') as toko_area_lama_harus_0;
