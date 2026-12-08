-- Reset password akun PIC IoT (lupa password).
-- Setelah dijalankan: PIC IoT memilih namanya di layar login lalu membuat password baru sendiri.
-- Data PIC IoT tidak berubah; hanya login lamanya yang dihapus.

-- 1) Lihat dulu akun PIC IoT yang akan direset
select id, nama, role, auth_uid is not null as sudah_punya_password from public.profiles where role = 'pic_iot';

-- 2) Reset
delete from auth.users where id in (select auth_uid from public.profiles where role = 'pic_iot' and auth_uid is not null);
update public.profiles set auth_uid = null, logged_in = false where role = 'pic_iot';

-- Cek: harus false (siap buat password baru)
select nama, auth_uid is not null as sudah_punya_password from public.profiles where role = 'pic_iot';
