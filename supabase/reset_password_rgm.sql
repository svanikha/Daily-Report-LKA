-- Reset password akun RGM (lupa password).
-- Setelah dijalankan: RGM memilih namanya di layar login lalu membuat password baru sendiri.
-- Data RGM (riwayat, pengaturan) tidak berubah; hanya login lamanya yang dihapus.

-- 1) Lihat dulu akun RGM yang akan direset
select id, nama, role, auth_uid is not null as sudah_punya_password from public.profiles where role = 'rgm';

-- 2) Reset
delete from auth.users where id in (select auth_uid from public.profiles where role = 'rgm' and auth_uid is not null);
update public.profiles set auth_uid = null, logged_in = false where role = 'rgm';

-- Cek: harus false (siap buat password baru)
select nama, auth_uid is not null as sudah_punya_password from public.profiles where role = 'rgm';
