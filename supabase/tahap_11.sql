-- =====================================================================
-- Daily Report LKA - Tahap 11: PO Reno 17 Series
--   1. Tabel PO Reno 17 (varian + warna + jumlah) yang diisi PC (atau atasan untuk koreksi).
--      Reno 17F 5G 8+128 / Reno 17 5G 8+128 / Reno 17 5G 12+512: Wonder Blue, Cozy Brown.
--      Reno 17F 5G 8+256: Wonder Blue, Cozy Brown, Moonlight White.
--   2. Dashboard PC & atasan: PO dan sell out Reno 17 Series (hari ini & bulan ini, per varian, per area Sales, per PC).
--   3. Jenis target baru 'po' (target PO) dan 'reno17' (target sell out Reno 17 Series) untuk PC, toko, dan Sales.
-- Jalankan SETELAH tahap_10.sql. Aman dijalankan ulang.
-- =====================================================================
-- PO (pre-order) Reno 17 Series per PC: varian + warna + jumlah
create table if not exists public.po_reno17 (
  id uuid primary key default gen_random_uuid(),
  store_id int not null references public.stores(id),
  pc_id uuid not null references public.profiles(id),
  tanggal date not null,
  varian text not null,
  warna text not null,
  qty int not null default 1 check (qty > 0),
  diinput_oleh uuid references public.profiles(id),
  created_at timestamptz not null default now(),
  check (
       (varian in ('Reno 17F 5G 8+128', 'Reno 17 5G 8+128', 'Reno 17 5G 12+512') and warna in ('Wonder Blue', 'Cozy Brown'))
    or (varian = 'Reno 17F 5G 8+256' and warna in ('Wonder Blue', 'Cozy Brown', 'Moonlight White'))
  )
);
create index if not exists po_reno17_store_idx on public.po_reno17(store_id, tanggal);
create index if not exists po_reno17_pc_idx on public.po_reno17(pc_id, tanggal);
alter table public.po_reno17 enable row level security;
drop policy if exists po_reno17_select on public.po_reno17;
create policy po_reno17_select on public.po_reno17 for select to authenticated using (public.can_view_pc(pc_id));
drop policy if exists po_reno17_write on public.po_reno17;
create policy po_reno17_write on public.po_reno17 for all to authenticated
  using (public.can_write_sales(store_id, pc_id, tanggal)) with check (public.can_write_sales(store_id, pc_id, tanggal));
grant select, insert, update, delete on public.po_reno17 to authenticated;

alter table public.store_targets drop constraint if exists store_targets_jenis_check;
alter table public.store_targets add constraint store_targets_jenis_check check (jenis in ('unit', 'value', 'fokus', 'iot', 'iot_value', 'po', 'reno17'));
alter table public.sales_targets drop constraint if exists sales_targets_jenis_check;
alter table public.sales_targets add constraint sales_targets_jenis_check check (jenis in ('unit', 'value', 'fokus', 'iot', 'iot_value', 'po', 'reno17'));
alter table public.pc_targets drop constraint if exists pc_targets_jenis_check;
alter table public.pc_targets add constraint pc_targets_jenis_check check (jenis in ('unit', 'value', 'fokus', 'iot', 'iot_value', 'po', 'reno17'));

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
  po as (
    select x.* from public.po_reno17 x
     where x.tanggal between v_bulan and p_tanggal and x.store_id in (select id from toko)
       and (p_pc is null or x.pc_id = p_pc)
  ),
  tgt_toko as (   -- target toko; jika kosong pakai jumlah target PC di toko itu
    select t.id as store_id, j.jenis,
           coalesce((select nullif(nilai, 0) from public.store_targets st where st.store_id = t.id and st.bulan = v_bulan and st.jenis = j.jenis),
                    (select sum(pt.nilai) from public.pc_targets pt join public.profiles pp on pp.id = pt.pc_id
                      where pp.store_id = t.id and pp.aktif and pt.bulan = v_bulan and pt.jenis = j.jenis), 0) as nilai
      from toko t cross join (values ('unit'), ('value'), ('fokus'), ('iot'), ('iot_value'), ('po'), ('reno17')) j(jenis)
  ),
  bertugas as (select * from pc where libur is null),
  tgt_sales as (   -- target per Sales per jenis: target Sales jika diisi, selain itu jumlah target toko
    select x.sales_id, j.jenis,
           coalesce((select nullif(st.nilai, 0) from public.sales_targets st where st.sales_id = x.sales_id and st.bulan = v_bulan and st.jenis = j.jenis),
                    (select sum(t.nilai) from tgt_toko t join public.stores s2 on s2.id = t.store_id join public.areas a2 on a2.id = s2.area_id
                      where a2.sales_id = x.sales_id and t.jenis = j.jenis), 0) as nilai
      from (select distinct a.sales_id from public.stores st0 join public.areas a on a.id = st0.area_id
             where st0.id in (select id from toko) and a.sales_id is not null) x
     cross join (values ('unit'), ('value'), ('fokus'), ('iot'), ('iot_value'), ('po'), ('reno17')) j(jenis)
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
    -- PO & sell out Reno 17 Series: total, per varian/warna, per area Sales
    'reno17', jsonb_build_object(
      'po_hari', coalesce((select sum(qty) from po where tanggal = p_tanggal), 0),
      'po_bulan', coalesce((select sum(qty) from po), 0),
      'so_hari', coalesce((select sum(qty) from h where nama_produk ~* 'reno\s*17'), 0),
      'so_bulan', coalesce((select sum(qty) from s where nama_produk ~* 'reno\s*17'), 0),
      'varian', (select coalesce(jsonb_agg(jsonb_build_object('varian', varian, 'warna', warna, 'hari', hari, 'bulan', bulan)
                                           order by varian, warna), '[]'::jsonb)
                   from (select varian, warna, coalesce(sum(qty) filter (where tanggal = p_tanggal), 0) as hari, sum(qty) as bulan
                           from po group by 1, 2) v),
      'per_sales', (select coalesce(jsonb_agg(jsonb_build_object(
            'sales_id', x.sales_id, 'sales', (select nama from public.profiles where id = x.sales_id), 'area', x.area,
            'po', coalesce((select sum(o.qty) from po o join public.stores st on st.id = o.store_id join public.areas aa on aa.id = st.area_id
                             where aa.sales_id is not distinct from x.sales_id), 0),
            'so', coalesce((select sum(j.qty) from s j join public.stores st on st.id = j.store_id join public.areas aa on aa.id = st.area_id
                             where j.nama_produk ~* 'reno\s*17' and aa.sales_id is not distinct from x.sales_id), 0),
            'target_po', coalesce((select nilai from tgt_sales t where t.jenis = 'po' and t.sales_id is not distinct from x.sales_id), 0),
            'target_so', coalesce((select nilai from tgt_sales t where t.jenis = 'reno17' and t.sales_id is not distinct from x.sales_id), 0))
          order by x.area), '[]'::jsonb)
          from (select a.sales_id, string_agg(distinct a.nama, ', ') as area
                  from public.stores st0 join public.areas a on a.id = st0.area_id
                 where st0.id in (select id from toko) group by a.sales_id) x)),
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
          'area', ar.nama, 'sales', (select nama from public.profiles where id = ar.sales_id),
          'po', coalesce((select sum(qty) from po where po.pc_id = pc.id), 0),
          'reno17', coalesce((select sum(qty) from s where s.pc_id = pc.id and s.nama_produk ~* 'reno\s*17'), 0),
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
          from pc join public.stores st on st.id = pc.store_id join public.profiles pp on pp.id = pc.id
          join public.areas ar on ar.id = st.area_id) y)
  ) into r;
  return r;
end $$;

create or replace function public.bersihkan_data_lama(p_pemicu text default 'jadwal') returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  v_batas date := public.today_wib() - 365;
  v_bulan date := date_trunc('month', public.today_wib() - 365)::date;
  r jsonb := '{}'::jsonb;
  n int;
begin
  perform set_config('lka.bersih', '1', true);
  delete from public.sales where tanggal < v_batas;                     get diagnostics n = row_count; r := r || jsonb_build_object('penjualan', n);
  delete from public.checkins where tanggal < v_batas;                  get diagnostics n = row_count; r := r || jsonb_build_object('nosell', n);
  delete from public.po_reno17 where tanggal < v_batas;
  delete from public.leasing_checks where tanggal < v_batas;            get diagnostics n = row_count; r := r || jsonb_build_object('cek_limit', n);
  delete from public.daily_reports where tanggal < v_batas;             get diagnostics n = row_count; r := r || jsonb_build_object('laporan', n);
  delete from public.pc_day_status where tanggal < v_batas;             get diagnostics n = row_count; r := r || jsonb_build_object('kehadiran', n);
  delete from public.competitor_sales_detail where tanggal < v_batas;   get diagnostics n = row_count; r := r || jsonb_build_object('ms_rincian', n);
  delete from public.competitor_sales where tanggal < v_batas;          get diagnostics n = row_count; r := r || jsonb_build_object('ms', n);
  delete from public.stok_mutasi where tanggal < v_batas;               get diagnostics n = row_count; r := r || jsonb_build_object('riwayat_stok', n);
  delete from public.stok_update where tanggal < v_batas;               get diagnostics n = row_count; r := r || jsonb_build_object('cek_stok', n);
  delete from public.store_targets where bulan < v_bulan;               get diagnostics n = row_count; r := r || jsonb_build_object('target_toko', n);
  delete from public.pc_targets where bulan < v_bulan;                  get diagnostics n = row_count; r := r || jsonb_build_object('target_pc', n);
  delete from public.pc_target_harian where tanggal < v_batas;          get diagnostics n = row_count; r := r || jsonb_build_object('target_harian', n);
  delete from public.login_log where waktu < now() - interval '365 days'; get diagnostics n = row_count; r := r || jsonb_build_object('riwayat_login', n);
  delete from public.audit_log where waktu < now() - interval '365 days'; get diagnostics n = row_count; r := r || jsonb_build_object('riwayat_perubahan', n);
  delete from public.bersih_log where waktu < now() - interval '365 days';
  -- KPI bulan lama: simpan bulan terakhir tiap Trainer yang masih jadi patokan
  delete from public.kpi_tier k where k.bulan < v_bulan and k.bulan < (select max(bulan) from public.kpi_gaji g where g.trainer_id = k.trainer_id);
  delete from public.kpi_potongan k where k.bulan < v_bulan and k.bulan < (select max(bulan) from public.kpi_gaji g where g.trainer_id = k.trainer_id);
  delete from public.kpi_aturan k where k.bulan < v_bulan and k.bulan < (select max(bulan) from public.kpi_gaji g where g.trainer_id = k.trainer_id);
  delete from public.insentif_produk k where k.bulan < v_bulan and k.bulan < (select max(bulan) from public.kpi_gaji g where g.trainer_id = k.trainer_id);
  delete from public.insentif_lain k where k.bulan < v_bulan and k.bulan < (select max(bulan) from public.kpi_gaji g where g.trainer_id = k.trainer_id);
  delete from public.kpi_fokus k where k.bulan < v_bulan and k.bulan < (select max(bulan) from public.kpi_gaji g where g.trainer_id = k.trainer_id);
  delete from public.kpi_gaji k where k.bulan < v_bulan and k.bulan < (select max(bulan) from public.kpi_gaji g where g.trainer_id = k.trainer_id);
  perform set_config('lka.bersih', '', true);
  insert into public.bersih_log (pemicu, batas, rincian) values (p_pemicu, v_batas, r);
  return r || jsonb_build_object('batas', v_batas);
end $$;

create or replace function public.hapus_pc_permanen(p_pc uuid) returns jsonb
language plpgsql security definer set search_path = public, auth as $$
declare
  v public.profiles;
  n int;
begin
  select * into v from public.profiles where id = p_pc;
  if v.id is null or v.role <> 'pc' then raise exception 'Akun PC tidak ditemukan'; end if;
  if not coalesce(public.is_mt() or (public.my_role() = 'trainer' and public.can_manage_store(v.store_id)), false) then
    raise exception 'Hapus permanen hanya oleh Manajer Trainer atau Trainer wilayahnya';
  end if;
  perform set_config('lka.bersih', '1', true);
  delete from public.sales where pc_id = p_pc;
  get diagnostics n = row_count;
  delete from public.checkins where pc_id = p_pc;
  delete from public.po_reno17 where pc_id = p_pc;
  delete from public.leasing_checks where pc_id = p_pc;
  delete from public.daily_reports where pc_id = p_pc;
  delete from public.pc_day_status where pc_id = p_pc;
  delete from public.pc_targets where pc_id = p_pc;
  delete from public.pc_target_harian where pc_id = p_pc;
  delete from public.login_log where profile_id = p_pc;
  update public.stok_mutasi set oleh = null where oleh = p_pc;
  update public.stok_update set oleh = null where oleh = p_pc;
  update public.competitor_sales set diinput_oleh = null where diinput_oleh = p_pc;
  update public.competitor_sales_detail set diinput_oleh = null where diinput_oleh = p_pc;
  update public.audit_log set oleh = null where oleh = p_pc;
  update public.sales set diinput_oleh = null where diinput_oleh = p_pc;
  update public.leasing_checks set diinput_oleh = null where diinput_oleh = p_pc;
  update public.checkins set oleh = null where oleh = p_pc;
  update public.po_reno17 set diinput_oleh = null where diinput_oleh = p_pc;
  update public.daily_reports set dikirim_oleh = null where dikirim_oleh = p_pc;
  perform set_config('lka.bersih', '', true);
  if v.auth_uid is not null then delete from auth.users where id = v.auth_uid; end if;
  delete from public.profiles where id = p_pc;
  return jsonb_build_object('pc', v.nama, 'penjualan_dihapus', n);
end $$;

notify pgrst, 'reload schema';

select 'Tahap 11 siap' as status,
       (select count(*) from information_schema.tables where table_schema = 'public' and table_name = 'po_reno17') as tabel_po_harus_1;
