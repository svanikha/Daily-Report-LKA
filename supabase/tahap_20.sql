-- tahap_20: RGM, Asisten RGM, MT & Manajer LKA bisa melihat riwayat login Sales & Trainer.
-- Jalankan setelah tahap_19. Aman dijalankan ulang.
drop policy if exists login_log_select on public.login_log;
create policy login_log_select on public.login_log for select to authenticated
  using (public.can_view_pc(profile_id) or public.is_atur_org());

-- Cek: harus 1
select count(*) as policy_ok from pg_policies where tablename = 'login_log' and policyname = 'login_log_select';
