-- Run only AFTER creating the administrator in Supabase Authentication > Users.
-- Replace the placeholder with that Auth user's UUID (UID), then run this query.
insert into public.admin_users (user_id)
values ('REPLACE_WITH_AUTH_USER_UID')
on conflict (user_id) do nothing;
