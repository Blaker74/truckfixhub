-- Stage separately from the existing repair community. No historical data is imported.
create table public.hub_members (
 id uuid primary key default auth.uid() references auth.users on delete cascade,
 company text not null check(length(trim(company)) between 1 and 70),
 town text not null check(length(trim(town)) between 1 and 70),
 trade text not null check(length(trade) between 1 and 40),
 bio text not null default '' check(length(bio)<=350)
);
create table public.hub_posts (
 id uuid primary key default gen_random_uuid(),
 owner uuid not null default auth.uid() references public.hub_members on delete cascade,
 topic text not null check(topic in ('Discussion','Parts','Truck down','Marketplace','Jobs','Open bays')),
 town text not null check(length(trim(town)) between 1 and 70),
 body text not null check(length(trim(body)) between 1 and 1500),
 closed boolean not null default false, created timestamptz not null default now()
);
create table public.hub_replies (
 id uuid primary key default gen_random_uuid(),
 owner uuid not null default auth.uid() references public.hub_members on delete cascade,
 post uuid not null references public.hub_posts on delete cascade,
 body text not null check(length(trim(body)) between 1 and 800),
 created timestamptz not null default now()
);
create table public.hub_likes (
 owner uuid default auth.uid() references public.hub_members on delete cascade,
 post uuid references public.hub_posts on delete cascade, primary key(owner,post)
);
create table public.hub_follows (
 owner uuid default auth.uid() references public.hub_members on delete cascade,
 peer uuid references public.hub_members on delete cascade, primary key(owner,peer),check(owner<>peer)
);
create table public.hub_messages (
 id uuid primary key default gen_random_uuid(),
 owner uuid not null default auth.uid() references public.hub_members on delete cascade,
 peer uuid not null references public.hub_members on delete cascade,check(owner<>peer),
 body text not null check(length(trim(body)) between 1 and 800),
 created timestamptz not null default now()
);
create index on public.hub_posts(created desc);
create index on public.hub_replies(post,created);
create index on public.hub_likes(post);
create index on public.hub_messages(peer,created);
create index on public.hub_messages(owner,created);
do $$
declare t text; k text;
begin
 foreach t in array array['hub_members','hub_posts','hub_replies','hub_likes','hub_follows','hub_messages'] loop
 k := case when t='hub_members' then 'id' else 'owner' end;
 execute format('alter table public.%I enable row level security',t);
 execute format('revoke all on public.%I from public, anon, authenticated',t);
 execute format('grant select,delete on public.%I to authenticated',t);
 execute format('create policy own_insert on public.%I for insert to authenticated with check (%I=(select auth.uid()))',t,k);
 execute format('create policy own_delete on public.%I for delete to authenticated using (%I=(select auth.uid()))',t,k);
 if t not in ('hub_messages','hub_follows') then
 execute format('create policy read_network on public.%I for select to authenticated using (true)',t);
 end if;
 end loop;
end $$;
grant insert(company,town,trade,bio),update(company,town,trade,bio) on public.hub_members to authenticated;
grant insert(body,town,topic),update(closed) on public.hub_posts to authenticated;
grant insert(post,body) on public.hub_replies to authenticated;
grant insert(post) on public.hub_likes to authenticated;
grant insert(peer) on public.hub_follows to authenticated;
grant insert(peer,body) on public.hub_messages to authenticated;
create policy edit_member on public.hub_members for update to authenticated using(id=(select auth.uid())) with check(id=(select auth.uid()));
create policy close_post on public.hub_posts for update to authenticated using(owner=(select auth.uid())) with check(owner=(select auth.uid()));
create policy read_follows on public.hub_follows for select to authenticated using(owner=(select auth.uid()));
create policy read_messages on public.hub_messages for select to authenticated using((select auth.uid()) in (owner,peer));

create index on public.hub_follows(peer);
create index on public.hub_posts(owner);
create index on public.hub_replies(owner);
notify pgrst, 'reload schema';