begin;

create table if not exists public.quizpro_players (
  user_id uuid primary key references auth.users (id) on delete cascade,
  nickname text not null check (char_length(btrim(nickname)) between 1 and 24),
  created_at timestamptz not null default now()
);

create unique index if not exists quizpro_players_nickname_lower_idx
  on public.quizpro_players (lower(nickname));

alter table public."quizpro-scores"
  add column if not exists user_id uuid references auth.users (id) on delete cascade;

do $$
declare
  policy record;
begin
  for policy in
    select policyname
    from pg_policies
    where schemaname = 'public'
      and tablename = 'quizpro-scores'
  loop
    execute format('drop policy %I on public.%I', policy.policyname, 'quizpro-scores');
  end loop;
end
$$;

alter table public.quizpro_players enable row level security;
alter table public."quizpro-scores" enable row level security;

create policy "Authenticated users can read player names"
  on public.quizpro_players for select to authenticated
  using (true);

create policy "Authenticated users can read leaderboard"
  on public."quizpro-scores" for select to authenticated
  using (true);

create policy "Users can add their own scores"
  on public."quizpro-scores" for insert to authenticated
  with check (auth.uid() = user_id);

create or replace function public.quizpro_create_player()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  player_nickname text;
begin
  player_nickname := btrim(new.raw_user_meta_data ->> 'nickname');
  if player_nickname is null or char_length(player_nickname) not between 1 and 24 then
    raise exception 'A nickname between 1 and 24 characters is required';
  end if;

  insert into public.quizpro_players (user_id, nickname)
  values (new.id, player_nickname);
  return new;
end;
$$;

drop trigger if exists quizpro_create_player on auth.users;
create trigger quizpro_create_player
  after insert on auth.users
  for each row execute function public.quizpro_create_player();

create or replace function public.quizpro_set_score_player()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.user_id is not null then
    select nickname into new.player
    from public.quizpro_players
    where user_id = new.user_id;
    if new.player is null then
      raise exception 'No player profile exists for this account';
    end if;
  end if;
  return new;
end;
$$;

drop trigger if exists quizpro_set_score_player on public."quizpro-scores";
create trigger quizpro_set_score_player
  before insert on public."quizpro-scores"
  for each row execute function public.quizpro_set_score_player();

create or replace function public.delete_my_quizpro_account()
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null then
    raise exception 'Authentication required';
  end if;

  delete from auth.users where id = auth.uid();
end;
$$;

revoke all on function public.delete_my_quizpro_account() from public;
grant execute on function public.delete_my_quizpro_account() to authenticated;

grant select on public.quizpro_players to authenticated;
grant select, insert on public."quizpro-scores" to authenticated;

commit;
