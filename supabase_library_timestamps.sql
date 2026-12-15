-- Track the most recent change to a user's library for dated offline/cloud backups.
-- Run once in the Supabase SQL editor after the library tables are installed.

alter table public.user_settings
  add column if not exists library_updated_at timestamptz;

-- Establish a baseline for existing libraries. Future writes keep it current.
insert into public.user_settings (user_id, library_updated_at)
select distinct user_id, now()
from public.books
where user_id is not null
on conflict (user_id) do update
  set library_updated_at = coalesce(public.user_settings.library_updated_at, excluded.library_updated_at);

create or replace function public.touch_library_updated_at()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  changed_row jsonb;
  target_user_id uuid;
  related_id uuid;
begin
  changed_row := case when tg_op = 'DELETE' then to_jsonb(old) else to_jsonb(new) end;

  if changed_row ? 'user_id' and nullif(changed_row->>'user_id', '') is not null then
    target_user_id := (changed_row->>'user_id')::uuid;
  elsif changed_row ? 'owner_id' and nullif(changed_row->>'owner_id', '') is not null then
    target_user_id := (changed_row->>'owner_id')::uuid;
  elsif changed_row ? 'book_id' and nullif(changed_row->>'book_id', '') is not null then
    related_id := (changed_row->>'book_id')::uuid;
    select user_id into target_user_id from public.books where id = related_id;
  elsif changed_row ? 'challenge_id' and nullif(changed_row->>'challenge_id', '') is not null then
    related_id := (changed_row->>'challenge_id')::uuid;
    select user_id into target_user_id from public.reading_challenges where id = related_id;
  end if;

  if target_user_id is not null then
    insert into public.user_settings (user_id, library_updated_at)
    values (target_user_id, now())
    on conflict (user_id) do update
      set library_updated_at = excluded.library_updated_at;
  end if;

  if tg_op = 'DELETE' then
    return old;
  end if;
  return new;
end;
$$;

drop trigger if exists touch_library_timestamp_books on public.books;
create trigger touch_library_timestamp_books
after insert or update or delete on public.books
for each row execute function public.touch_library_updated_at();

drop trigger if exists touch_library_timestamp_reading_sessions on public.reading_sessions;
create trigger touch_library_timestamp_reading_sessions
after insert or update or delete on public.reading_sessions
for each row execute function public.touch_library_updated_at();

drop trigger if exists touch_library_timestamp_editions on public.editions;
create trigger touch_library_timestamp_editions
after insert or update or delete on public.editions
for each row execute function public.touch_library_updated_at();

drop trigger if exists touch_library_timestamp_short_stories on public.short_stories;
create trigger touch_library_timestamp_short_stories
after insert or update or delete on public.short_stories
for each row execute function public.touch_library_updated_at();

drop trigger if exists touch_library_timestamp_book_collections on public.book_collections;
create trigger touch_library_timestamp_book_collections
after insert or update or delete on public.book_collections
for each row execute function public.touch_library_updated_at();

drop trigger if exists touch_library_timestamp_collections on public.collections;
create trigger touch_library_timestamp_collections
after insert or update or delete on public.collections
for each row execute function public.touch_library_updated_at();

drop trigger if exists touch_library_timestamp_series on public.series;
create trigger touch_library_timestamp_series
after insert or update or delete on public.series
for each row execute function public.touch_library_updated_at();

drop trigger if exists touch_library_timestamp_reading_challenges on public.reading_challenges;
create trigger touch_library_timestamp_reading_challenges
after insert or update or delete on public.reading_challenges
for each row execute function public.touch_library_updated_at();

drop trigger if exists touch_library_timestamp_reading_challenge_wins on public.reading_challenge_wins;
create trigger touch_library_timestamp_reading_challenge_wins
after insert or update or delete on public.reading_challenge_wins
for each row execute function public.touch_library_updated_at();

comment on column public.user_settings.library_updated_at is
  'Server-side timestamp updated whenever a user''s library or reading history changes.';
