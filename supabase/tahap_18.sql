-- =====================================================================
-- Daily Report LKA - Tahap 18
--   Akun baru:
--     JENNI WIJAYA        - Asisten RGM (role asrgm, akses setara MT/RGM)
--     RAMA DONA WIJAYANTI - PIC IoT (role pic_iot, melihat semua area, laporan IoT; tidak mengubah data)
--   Keduanya membuat password sendiri saat login pertama (pilih nama di layar login).
-- Jalankan SETELAH tahap_17.sql. Aman dijalankan ulang.
-- =====================================================================
alter table public.profiles drop constraint if exists profiles_role_check;
alter table public.profiles add constraint profiles_role_check check (role in ('rgm', 'asrgm', 'mt', 'manajer', 'pic_iot', 'trainer', 'sales', 'pc'));

create or replace function public.is_mt() returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce(public.my_role() in ('mt', 'rgm', 'asrgm'), false)
$$;

create or replace function public.is_atasan() returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce(public.my_role() in ('rgm', 'asrgm', 'mt', 'manajer', 'pic_iot', 'trainer', 'sales'), false)
$$;

create or replace function public.is_atur_org() returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce(public.my_role() in ('mt', 'rgm', 'asrgm', 'manajer'), false)
$$;

create or replace function public.is_pengubah() returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce(public.my_role() in ('rgm', 'asrgm', 'mt', 'trainer', 'sales'), false)
$$;

create or replace function public.area_cakupan() returns setof int
language sql stable security definer set search_path = public as $$
  select a.id from public.areas a
   where case public.my_role()
           when 'rgm' then true
           when 'asrgm' then true
           when 'mt' then true
           when 'manajer' then true
           when 'pic_iot' then true
           when 'trainer' then a.sales_id in (select sales_id from public.trainer_sales where trainer_id = public.my_profile_id())
           when 'sales' then a.sales_id = public.my_profile_id()
           when 'pc' then a.id = public.store_area(public.my_store_id())
           else false
         end
$$;

create or replace function public.list_login_profiles() returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object(
           'id', p.id, 'nama', p.nama, 'role', p.role, 'email', p.email,
           'toko', coalesce(s.nama, ''),
           'area', coalesce(sa.nama, (select string_agg(a.nama, ', ' order by a.nama) from public.areas a where a.sales_id = p.id), ''),
           'sudah_daftar', p.auth_uid is not null)
         order by case p.role when 'rgm' then -2 when 'asrgm' then -1 when 'mt' then 0 when 'manajer' then 0 when 'pic_iot' then 1 when 'trainer' then 1 when 'sales' then 2 else 3 end, p.nama), '[]'::jsonb)
    from public.profiles p
    left join public.stores s on s.id = p.store_id
    left join public.areas sa on sa.id = s.area_id
   where p.aktif
$$;

create or replace function public.boleh_atur_akun(v public.profiles) returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce((
    v.role not in ('mt', 'rgm', 'asrgm') and (
       public.is_mt()
    or (v.role = 'pc' and public.can_manage_store(v.store_id))
    or (v.role = 'sales' and public.my_role() = 'trainer'
        and exists (select 1 from public.trainer_sales where sales_id = v.id and trainer_id = public.my_profile_id())))
  ), false)
$$;

insert into public.profiles (nama, role, email)
values ('JENNI WIJAYA', 'asrgm', 'asrgm.jenni.wijaya@dailyreportlka.app'),
       ('RAMA DONA WIJAYANTI', 'pic_iot', 'piciot.rama.dona.wijayanti@dailyreportlka.app')
on conflict (email) do nothing;

notify pgrst, 'reload schema';

select 'Tahap 18 siap' as status,
       (select count(*) from public.profiles where role in ('asrgm', 'pic_iot')) as akun_baru_harus_2;
