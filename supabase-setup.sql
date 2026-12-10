-- วางทั้งหมดในหน้า SQL Editor ของ Supabase แล้วกด Run
create table profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  username text unique not null check (username ~ '^[a-z0-9_]{3,20}$'),
  created_at timestamptz default now()
);
create table accounts (
  id uuid primary key references auth.users(id) on delete cascade,
  email text not null
);
create table admins (
  id uuid primary key references auth.users(id) on delete cascade
);
create table follows (
  follower uuid references profiles(id) on delete cascade,
  followee uuid references profiles(id) on delete cascade,
  status text not null default 'pending' check (status in ('pending','accepted')),
  created_at timestamptz default now(),
  primary key (follower, followee),
  check (follower <> followee)
);
create table dm_messages (
  id bigserial primary key,
  sender uuid references profiles(id) on delete cascade,
  recipient uuid references profiles(id) on delete cascade,
  body text not null check (char_length(body) between 1 and 2000),
  created_at timestamptz default now()
);
create table open_messages (
  id bigserial primary key,
  sender uuid references profiles(id) on delete cascade,
  body text not null check (char_length(body) between 1 and 2000),
  created_at timestamptz default now()
);

alter table profiles enable row level security;
alter table accounts enable row level security;
alter table admins enable row level security;
alter table follows enable row level security;
alter table dm_messages enable row level security;
alter table open_messages enable row level security;

create policy "profiles_read" on profiles for select to authenticated using (true);
create policy "profiles_insert_own" on profiles for insert to authenticated with check (id = auth.uid());

create policy "accounts_insert_own" on accounts for insert to authenticated with check (id = auth.uid());
create policy "accounts_read" on accounts for select to authenticated
  using (id = auth.uid() or exists (select 1 from admins a where a.id = auth.uid()));

create policy "admins_read_self" on admins for select to authenticated using (id = auth.uid());

create policy "follows_read" on follows for select to authenticated
  using (follower = auth.uid() or followee = auth.uid());
create policy "follows_insert" on follows for insert to authenticated
  with check (follower = auth.uid() and status = 'pending');
create policy "follows_accept" on follows for update to authenticated
  using (followee = auth.uid()) with check (followee = auth.uid() and status = 'accepted');
create policy "follows_delete" on follows for delete to authenticated
  using (follower = auth.uid() or followee = auth.uid());

create policy "dm_read" on dm_messages for select to authenticated
  using (sender = auth.uid() or recipient = auth.uid());
create policy "dm_insert" on dm_messages for insert to authenticated
  with check (
    sender = auth.uid()
    and exists (
      select 1 from follows f
      where f.status = 'accepted'
        and ((f.follower = auth.uid() and f.followee = recipient)
          or (f.followee = auth.uid() and f.follower = recipient))
    )
  );

create policy "open_read" on open_messages for select to authenticated using (true);
create policy "open_insert" on open_messages for insert to authenticated with check (sender = auth.uid());

-- ตั้งแอดมิน: สมัครบัญชีของคุณพัดในเว็บก่อน แล้วคัดลอก UID จาก Authentication → Users มาแทนค่าด้านล่าง
-- insert into admins (id) values ('ใส่-UID-ที่นี่');
