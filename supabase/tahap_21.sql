-- tahap_21: data laporan gambar PIC IoT (kategori IoT terjual per PC + Watch 5 Series).
-- Hanya membaca data. Jalankan setelah tahap_20. Aman dijalankan ulang.
-- Watch 5 Series dikenali dari nama produk yang mengandung "Watch 5" (produk baru otomatis ikut terhitung).
create or replace function public.laporan_iot(p_tanggal date) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare
  v_bulan date := date_trunc('month', p_tanggal)::date;
  r jsonb;
begin
  if not public.is_atasan() then raise exception 'Akses ditolak'; end if;
  with pc as (select public.pc_filter(null, null, null, null) as id),
  s as (
    select x.pc_id, x.tanggal, x.qty, x.nama_produk, coalesce(nullif(trim(x.grup), ''), 'Lainnya') as grup
      from public.sales x
     where x.tipe = 'IOT' and x.tanggal between v_bulan and p_tanggal and x.pc_id in (select id from pc)
  ),
  w as (select * from s where s.nama_produk ~* 'watch\s*5')
  select jsonb_build_object(
    'per_pc', (select coalesce(jsonb_agg(jsonb_build_object(
        'pc_id', pc.id,
        'grup_hari', (select coalesce(jsonb_object_agg(grup, q), '{}'::jsonb) from (
                        select grup, sum(qty) as q from s where s.pc_id = pc.id and s.tanggal = p_tanggal group by grup) z),
        'grup_bulan', (select coalesce(jsonb_object_agg(grup, q), '{}'::jsonb) from (
                        select grup, sum(qty) as q from s where s.pc_id = pc.id group by grup) z),
        'watch5_hari', coalesce((select sum(qty) from w where w.pc_id = pc.id and w.tanggal = p_tanggal), 0),
        'watch5_bulan', coalesce((select sum(qty) from w where w.pc_id = pc.id), 0))), '[]'::jsonb)
      from pc),
    'watch5_produk', (select coalesce(jsonb_agg(jsonb_build_object('produk', nama_produk, 'hari', hari, 'bulan', bulan)
                                                order by bulan desc, nama_produk), '[]'::jsonb) from (
        select nama_produk, sum(qty) filter (where tanggal = p_tanggal) as hari, sum(qty) as bulan
          from w group by nama_produk) z)
  ) into r;
  return r;
end $$;

grant execute on function public.laporan_iot(date) to authenticated;

-- Cek: harus 1
select count(*) as fungsi_ok from pg_proc where proname = 'laporan_iot';
