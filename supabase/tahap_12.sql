-- =====================================================================
-- Daily Report LKA - Tahap 12: PC & toko pindah area
--   1. PC bisa dipindah ke toko di area mana pun (pindah area / pindah Trainer).
--   2. Toko pindah area: stok toko ikut dipetakan ke list produk area baru (riwayat penjualan tetap utuh).
--   3. Toko DUNIA ELEKTRONIK (PC KLINDRI KLARANA) dipindah ke area PANGKALANBUN 1 (Sales M. Hendy Gunawan,
--      Trainer ELSA PERMATA SARI).
-- Aman dijalankan ulang.
-- =====================================================================
create or replace function public.pindah_area_toko(p_store int, p_area int) returns void
language plpgsql security definer set search_path = public as $$
declare
  v_lama int := (select area_id from public.stores where id = p_store);
  p record;
  v_baru int;
begin
  if v_lama is null then raise exception 'Toko tidak ditemukan'; end if;
  if v_lama = p_area then return; end if;
  if not exists (select 1 from public.areas where id = p_area) then raise exception 'Area tidak ditemukan'; end if;
  for p in select pr.* from public.products pr
            where pr.area_id = v_lama
              and (exists (select 1 from public.stok k where k.store_id = p_store and k.product_id = pr.id)
                   or exists (select 1 from public.stok_mutasi m where m.store_id = p_store and m.product_id = pr.id)) loop
    v_baru := coalesce(
      (select id from public.products where area_id = p_area and kode = p.kode),
      (select id from public.products where area_id = p_area and tipe = p.tipe and nama = p.nama));
    if v_baru is null then
      insert into public.products (area_id, kode, tipe, nama, grup, harga, fokus, urutan, aktif)
      values (p_area, p.kode, p.tipe, p.nama, p.grup, p.harga, p.fokus, p.urutan, p.aktif)
      returning id into v_baru;
    end if;
    insert into public.stok (store_id, product_id, qty, updated_at)
    select store_id, v_baru, qty, updated_at from public.stok where store_id = p_store and product_id = p.id
    on conflict (store_id, product_id) do update set qty = public.stok.qty + excluded.qty;
    delete from public.stok where store_id = p_store and product_id = p.id;
    update public.stok_mutasi set product_id = v_baru where store_id = p_store and product_id = p.id;
  end loop;
  update public.stores set area_id = p_area where id = p_store;
end $$;

create or replace function public.simpan_pc(p_id uuid, p_nama text, p_store int, p_aktif boolean default true) returns uuid
language plpgsql security definer set search_path = public, auth as $$
declare
  v public.profiles;
  v_id uuid;
begin
  if coalesce(trim(p_nama), '') = '' then raise exception 'Nama PC wajib diisi'; end if;
  if not exists (select 1 from public.stores where id = p_store and aktif) then raise exception 'Toko tidak ditemukan'; end if;
  if p_id is null then
    if not public.can_manage_store(p_store) then raise exception 'Toko ini di luar cakupan kamu'; end if;
    insert into public.profiles (nama, role, store_id, email)
    values (trim(p_nama), 'pc', p_store, public.email_baru('pc'))
    returning id into v_id;
    return v_id;
  end if;
  select * into v from public.profiles where id = p_id;
  if v.id is null or v.role <> 'pc' then raise exception 'Akun PC tidak ditemukan'; end if;
  if not public.can_manage_store(v.store_id) then raise exception 'PC ini di luar cakupan kamu'; end if;
  -- Pindah toko boleh ke area mana pun (PC pindah area / pindah Trainer)
  if not public.is_pengubah() then raise exception 'Akses ditolak'; end if;
  if not coalesce(p_aktif, true) and v.auth_uid is not null then delete from auth.users where id = v.auth_uid; end if;
  update public.profiles
     set nama = trim(p_nama), store_id = p_store, aktif = coalesce(p_aktif, true),
         auth_uid = case when coalesce(p_aktif, true) then auth_uid end
   where id = p_id;
  return p_id;
end $$;

create or replace function public.simpan_toko(p_id int, p_nama text, p_area int, p_aktif boolean default true) returns int
language plpgsql security definer set search_path = public as $$
declare
  v public.stores;
  v_id int;
begin
  if coalesce(trim(p_nama), '') = '' then raise exception 'Nama toko wajib diisi'; end if;
  if not public.is_pengubah() or not public.in_cakupan(p_area) then raise exception 'Area ini di luar cakupan kamu'; end if;
  if p_id is null then
    insert into public.stores (nama, area_id) values (trim(p_nama), p_area) returning id into v_id;
    return v_id;
  end if;
  select * into v from public.stores where id = p_id;
  if v.id is null then raise exception 'Toko tidak ditemukan'; end if;
  if not public.can_manage_store(p_id) then raise exception 'Toko ini di luar cakupan kamu'; end if;
  if v.area_id <> p_area and not public.is_mt() then raise exception 'Pindah area hanya oleh Manajer Trainer'; end if;
  if not coalesce(p_aktif, true) and exists (select 1 from public.profiles where store_id = p_id and role = 'pc' and aktif) then
    raise exception 'Pindahkan atau nonaktifkan PC di toko ini terlebih dahulu';
  end if;
  if v.area_id <> p_area then perform public.pindah_area_toko(p_id, p_area); end if;
  update public.stores set nama = trim(p_nama), aktif = coalesce(p_aktif, true) where id = p_id;
  return p_id;
end $$;

revoke execute on function public.pindah_area_toko(int, int) from public, anon, authenticated;

-- Pindahkan toko DUNIA ELEKTRONIK ke PANGKALANBUN 1
select public.pindah_area_toko(s.id, (select id from public.areas where nama = 'PANGKALANBUN 1'))
  from public.stores s
 where s.nama ilike '%dunia elektronik%' and s.aktif;

notify pgrst, 'reload schema';

select s.nama as toko, a.nama as area,
       (select nama from public.profiles where id = a.sales_id) as sales,
       (select p.nama from public.trainer_sales ts join public.profiles p on p.id = ts.trainer_id where ts.sales_id = a.sales_id) as trainer,
       (select string_agg(p.nama, ', ') from public.profiles p where p.store_id = s.id and p.role = 'pc' and p.aktif) as pc
  from public.stores s join public.areas a on a.id = s.area_id
 where s.nama ilike '%dunia elektronik%';
