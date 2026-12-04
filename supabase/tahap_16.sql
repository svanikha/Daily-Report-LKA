-- =====================================================================
-- Daily Report LKA - Tahap 16: Leaderboard Reno 17 Heroes (23 Des 2026 - 23 Jan 2027)
--   Semua PC aktif di semua area: unit sell out Reno 17 Series dalam periode, target Reno 17
--   (jumlah target sell out Reno 17 bulan-bulan dalam periode), dan persen pencapaian.
--   Peringkat dihitung di aplikasi: Top unit & Top persen (minimal 3 unit). Hanya informasi.
-- Jalankan SETELAH tahap_15.sql. Aman dijalankan ulang.
-- =====================================================================
create or replace function public.reno17_heroes(p_tanggal date) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare
  v_mulai date := date '2026-12-23';
  v_selesai date := date '2027-01-23';
  v_sampai date := least(p_tanggal, date '2027-01-23');
  r jsonb;
begin
  if public.my_profile_id() is null then raise exception 'Akses ditolak'; end if;
  with s as (
    select x.pc_id, sum(x.qty) as unit from public.sales x
     where x.nama_produk ~* 'reno\s*17' and x.tanggal between v_mulai and v_sampai
     group by x.pc_id
  ), t as (
    select pc_id, sum(nilai) as target from public.pc_targets
     where jenis = 'reno17' and bulan between date_trunc('month', v_mulai)::date and date_trunc('month', greatest(v_mulai, v_sampai))::date
     group by pc_id
  )
  select jsonb_build_object(
    'mulai', v_mulai, 'selesai', v_selesai, 'min_unit', 3,
    'rows', coalesce(jsonb_agg(jsonb_build_object(
        'pc_id', p.id, 'pc', p.nama, 'toko', st.nama, 'area', a.nama,
        'unit', coalesce(s.unit, 0), 'target', coalesce(t.target, 0)) order by coalesce(s.unit, 0) desc, p.nama), '[]'::jsonb))
    into r
    from public.profiles p
    join public.stores st on st.id = p.store_id
    join public.areas a on a.id = st.area_id
    left join s on s.pc_id = p.id
    left join t on t.pc_id = p.id
   where p.role = 'pc' and p.aktif;
  return r;
end $$;
grant execute on function public.reno17_heroes(date) to authenticated;

notify pgrst, 'reload schema';

select 'Tahap 16 siap' as status, (select count(*) from pg_proc where proname = 'reno17_heroes') as fungsi_harus_1;
