-- Corrige perfis de contas criadas antes da instalação do schema do Pimbi.
-- Execute no Supabase SQL Editor uma única vez.

drop policy if exists "Users can insert own profile" on public.profiles;
create policy "Users can insert own profile" on public.profiles
  for insert to authenticated
  with check ((select auth.uid()) = id);

insert into public.profiles (id, display_name)
select
  users.id,
  coalesce(users.raw_user_meta_data ->> 'full_name', split_part(users.email, '@', 1), '')
from auth.users as users
on conflict (id) do nothing;
