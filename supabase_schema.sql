-- FriendVerse V2 starter schema for Supabase (PostgreSQL)
-- Run in Supabase SQL Editor. Review policies before production launch.

create extension if not exists pgcrypto;

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  username text unique not null check (char_length(username) between 3 and 24),
  display_name text not null default '',
  avatar_url text,
  bio text not null default '',
  created_at timestamptz not null default now()
);

create table if not exists public.friendships (
  id uuid primary key default gen_random_uuid(),
  requester_id uuid not null references public.profiles(id) on delete cascade,
  addressee_id uuid not null references public.profiles(id) on delete cascade,
  status text not null default 'pending' check (status in ('pending','accepted','blocked')),
  created_at timestamptz not null default now(),
  unique(requester_id, addressee_id),
  check (requester_id <> addressee_id)
);

create table if not exists public.conversations (
  id uuid primary key default gen_random_uuid(),
  title text,
  is_group boolean not null default false,
  created_by uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now()
);

create table if not exists public.conversation_members (
  conversation_id uuid not null references public.conversations(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  joined_at timestamptz not null default now(),
  primary key(conversation_id,user_id)
);

create table if not exists public.messages (
  id uuid primary key default gen_random_uuid(),
  conversation_id uuid not null references public.conversations(id) on delete cascade,
  sender_id uuid not null references public.profiles(id) on delete cascade,
  body text,
  media_path text,
  created_at timestamptz not null default now(),
  check (body is not null or media_path is not null)
);

create table if not exists public.snaps (
  id uuid primary key default gen_random_uuid(),
  sender_id uuid not null references public.profiles(id) on delete cascade,
  recipient_id uuid not null references public.profiles(id) on delete cascade,
  media_path text not null,
  caption text not null default '',
  views_used integer not null default 0 check (views_used between 0 and 2),
  expires_at timestamptz not null default (now() + interval '7 days'),
  created_at timestamptz not null default now()
);

create table if not exists public.playlists (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references public.profiles(id) on delete cascade,
  title text not null,
  is_shared boolean not null default false,
  created_at timestamptz not null default now()
);

create table if not exists public.playlist_tracks (
  id uuid primary key default gen_random_uuid(),
  playlist_id uuid not null references public.playlists(id) on delete cascade,
  added_by uuid not null references public.profiles(id) on delete cascade,
  title text not null,
  external_url text,
  storage_path text,
  created_at timestamptz not null default now(),
  check (external_url is not null or storage_path is not null)
);

create table if not exists public.quizzes (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references public.profiles(id) on delete cascade,
  title text not null,
  created_at timestamptz not null default now()
);

create table if not exists public.quiz_questions (
  id uuid primary key default gen_random_uuid(),
  quiz_id uuid not null references public.quizzes(id) on delete cascade,
  question text not null,
  options jsonb not null,
  correct_option integer not null,
  created_at timestamptz not null default now()
);

create table if not exists public.game_rooms (
  id uuid primary key default gen_random_uuid(),
  game_type text not null check (game_type in ('dots_boxes','hide_seek','runner','fruit_slice')),
  host_id uuid not null references public.profiles(id) on delete cascade,
  room_state jsonb not null default '{}'::jsonb,
  status text not null default 'waiting' check (status in ('waiting','playing','finished')),
  created_at timestamptz not null default now()
);

create table if not exists public.game_room_members (
  room_id uuid not null references public.game_rooms(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  score integer not null default 0,
  joined_at timestamptz not null default now(),
  primary key(room_id,user_id)
);

-- Enable RLS on all user data tables.
alter table public.profiles enable row level security;
alter table public.friendships enable row level security;
alter table public.conversations enable row level security;
alter table public.conversation_members enable row level security;
alter table public.messages enable row level security;
alter table public.snaps enable row level security;
alter table public.playlists enable row level security;
alter table public.playlist_tracks enable row level security;
alter table public.quizzes enable row level security;
alter table public.quiz_questions enable row level security;
alter table public.game_rooms enable row level security;
alter table public.game_room_members enable row level security;

-- Profiles: authenticated members can browse basic profiles; only owner edits own profile.
create policy "profiles visible to authenticated" on public.profiles
for select to authenticated using (true);
create policy "users insert own profile" on public.profiles
for insert to authenticated with check (auth.uid() = id);
create policy "users update own profile" on public.profiles
for update to authenticated using (auth.uid() = id) with check (auth.uid() = id);

-- Friendship rows visible to participants; requester creates; participants can update status.
create policy "friendships participants read" on public.friendships
for select to authenticated using (auth.uid() = requester_id or auth.uid() = addressee_id);
create policy "requester creates friendship" on public.friendships
for insert to authenticated with check (auth.uid() = requester_id);
create policy "participants update friendship" on public.friendships
for update to authenticated using (auth.uid() = requester_id or auth.uid() = addressee_id)
with check (auth.uid() = requester_id or auth.uid() = addressee_id);

-- SECURITY DEFINER helpers avoid recursive RLS checks on membership tables.
create or replace function public.is_conversation_member(cid uuid)
returns boolean language sql stable security definer set search_path=public
as $$ select exists(select 1 from public.conversation_members m where m.conversation_id=cid and m.user_id=auth.uid()) $$;
create or replace function public.is_conversation_creator(cid uuid)
returns boolean language sql stable security definer set search_path=public
as $$ select exists(select 1 from public.conversations c where c.id=cid and c.created_by=auth.uid()) $$;
create or replace function public.is_game_room_member(rid uuid)
returns boolean language sql stable security definer set search_path=public
as $$ select exists(select 1 from public.game_room_members m where m.room_id=rid and m.user_id=auth.uid()) $$;

-- Conversation metadata and messages are restricted to members.
create policy "members read conversations" on public.conversations
for select to authenticated using (public.is_conversation_member(id));
create policy "authenticated create conversations" on public.conversations
for insert to authenticated with check (auth.uid() = created_by);
create policy "members read membership" on public.conversation_members
for select to authenticated using (public.is_conversation_member(conversation_id));
create policy "creator adds members" on public.conversation_members
for insert to authenticated with check (
  public.is_conversation_creator(conversation_id) or user_id=auth.uid()
);
create policy "members read messages" on public.messages
for select to authenticated using (public.is_conversation_member(conversation_id));
create policy "members send own messages" on public.messages
for insert to authenticated with check (
  sender_id=auth.uid() and public.is_conversation_member(conversation_id)
);

-- Snaps: sender and recipient only. IMPORTANT: view counting/deletion must be done by a trusted
-- server-side function/Edge Function with row locking, not by trusting browser updates.
create policy "snap participants read" on public.snaps
for select to authenticated using (auth.uid()=sender_id or auth.uid()=recipient_id);
create policy "sender creates snap" on public.snaps
for insert to authenticated with check (auth.uid()=sender_id);
-- Deliberately no client update/delete policy for views_used or media deletion.

-- Playlist visibility: owner can manage; shared playlists visible to signed-in users.
create policy "playlist read" on public.playlists
for select to authenticated using (owner_id=auth.uid() or is_shared=true);
create policy "owner creates playlist" on public.playlists
for insert to authenticated with check (owner_id=auth.uid());
create policy "owner updates playlist" on public.playlists
for update to authenticated using (owner_id=auth.uid()) with check (owner_id=auth.uid());
create policy "owner deletes playlist" on public.playlists
for delete to authenticated using (owner_id=auth.uid());
create policy "tracks read via playlist" on public.playlist_tracks
for select to authenticated using (
  exists(select 1 from public.playlists p where p.id=playlist_id and (p.owner_id=auth.uid() or p.is_shared))
);
create policy "playlist owner adds tracks" on public.playlist_tracks
for insert to authenticated with check (
  added_by=auth.uid() and exists(select 1 from public.playlists p where p.id=playlist_id and p.owner_id=auth.uid())
);

-- Quizzes: owner creates/reads their quizzes; questions are readable to authenticated users
-- only if quiz is shared in a later production extension. Keep private by default.
create policy "quiz owner read" on public.quizzes
for select to authenticated using (owner_id=auth.uid());
create policy "quiz owner create" on public.quizzes
for insert to authenticated with check (owner_id=auth.uid());
create policy "quiz owner questions read" on public.quiz_questions
for select to authenticated using (exists(select 1 from public.quizzes q where q.id=quiz_id and q.owner_id=auth.uid()));
create policy "quiz owner questions create" on public.quiz_questions
for insert to authenticated with check (exists(select 1 from public.quizzes q where q.id=quiz_id and q.owner_id=auth.uid()));

-- Game rooms are visible to members; host creates room. Membership invites need server-side validation.
create policy "game members read rooms" on public.game_rooms
for select to authenticated using (public.is_game_room_member(id));
create policy "host creates game room" on public.game_rooms
for insert to authenticated with check (host_id=auth.uid());
create policy "game members read room members" on public.game_room_members
for select to authenticated using (public.is_game_room_member(room_id));
create policy "user joins self" on public.game_room_members
for insert to authenticated with check (user_id=auth.uid());

-- Before enabling Realtime, add public.messages and public.game_rooms to the Realtime publication
-- in Supabase Dashboard. Test every policy using two separate test accounts.
