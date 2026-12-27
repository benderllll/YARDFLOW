-- YARDFLOW Supabase schema. Run in Supabase SQL Editor.
create extension if not exists pgcrypto;
create table if not exists public.profiles (
 id uuid primary key references auth.users(id) on delete cascade,
 full_name text,
 business_name text,
 role text not null default 'customer' check (role in ('customer','seller','admin')),
 created_at timestamptz not null default now()
);
create table if not exists public.seller_applications (
 id uuid primary key default gen_random_uuid(),
 user_id uuid not null references public.profiles(id) on delete cascade,
 business_name text not null,
 description text,
 status text not null default 'pending' check (status in ('pending','approved','rejected')),
 created_at timestamptz not null default now()
);
create table if not exists public.products (
 id uuid primary key default gen_random_uuid(),
 seller_id uuid not null references public.profiles(id),
 name text not null,
 description text,
 price numeric(12,2) not null check(price > 0),
 category text not null default 'Other',
 image_url text,
 status text not null default 'pending' check(status in ('pending','active','rejected','archived')),
 created_at timestamptz not null default now()
);
create table if not exists public.saved_products (
 user_id uuid not null references public.profiles(id) on delete cascade,
 product_id uuid not null references public.products(id) on delete cascade,
 created_at timestamptz not null default now(),
 primary key(user_id,product_id)
);
create table if not exists public.orders (
 id uuid primary key default gen_random_uuid(),
 buyer_id uuid not null references public.profiles(id),
 status text not null default 'pending' check(status in ('pending','accepted','processing','completed','cancelled')),
 total numeric(12,2) not null check(total >= 0),
 notes text,
 created_at timestamptz not null default now()
);
create table if not exists public.order_items (
 id uuid primary key default gen_random_uuid(),
 order_id uuid not null references public.orders(id) on delete cascade,
 product_id uuid references public.products(id),
 seller_id uuid references public.profiles(id),
 product_name text not null,
 unit_price numeric(12,2) not null check(unit_price > 0),
 quantity integer not null check(quantity > 0)
);
create or replace function public.handle_new_user() returns trigger language plpgsql security definer set search_path=public as $$
begin insert into public.profiles(id,full_name) values(new.id,coalesce(new.raw_user_meta_data->>'full_name','')); return new; end; $$;
drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users for each row execute procedure public.handle_new_user();
create or replace function public.is_admin() returns boolean language sql stable security definer set search_path=public as $$
 select exists(select 1 from public.profiles where id=auth.uid() and role='admin'); $$;
create or replace function public.admin_approve_seller(target_user uuid, application uuid) returns void language plpgsql security definer set search_path=public as $$
begin
 if not public.is_admin() then raise exception 'Admin only'; end if;
 update public.profiles p set role='seller', business_name=(select a.business_name from public.seller_applications a where a.id=application and a.user_id=target_user) where p.id=target_user;
 update public.seller_applications a set status='approved' where a.id=application and a.user_id=target_user;
end; $$;
alter table public.profiles enable row level security;
alter table public.seller_applications enable row level security;
alter table public.products enable row level security;
alter table public.saved_products enable row level security;
alter table public.orders enable row level security;
alter table public.order_items enable row level security;
drop policy if exists "profile owner update safe fields" on public.profiles;
drop policy if exists "admins manage profiles" on public.profiles;
create policy "profiles readable by authenticated" on public.profiles for select to authenticated using (true);
create policy "admins manage profiles" on public.profiles for all to authenticated using(public.is_admin()) with check(public.is_admin());
create policy "seller applications own insert" on public.seller_applications for insert to authenticated with check(user_id=auth.uid());
create policy "applications owner or admin read" on public.seller_applications for select to authenticated using(user_id=auth.uid() or public.is_admin());
create policy "admin manage applications" on public.seller_applications for update to authenticated using(public.is_admin()) with check(public.is_admin());
create policy "active products public read" on public.products for select using(status='active' or seller_id=auth.uid() or public.is_admin());
create policy "seller creates own pending products" on public.products for insert to authenticated with check(seller_id=auth.uid() and (exists(select 1 from public.profiles where id=auth.uid() and role in ('seller','admin'))) and status='pending');
create policy "seller edits own products" on public.products for update to authenticated using(seller_id=auth.uid() or public.is_admin()) with check(seller_id=auth.uid() or public.is_admin());
create policy "seller or admin deletes products" on public.products for delete to authenticated using(seller_id=auth.uid() or public.is_admin());
create policy "saved products owner" on public.saved_products for all to authenticated using(user_id=auth.uid()) with check(user_id=auth.uid());
create policy "buyer creates own order" on public.orders for insert to authenticated with check(buyer_id=auth.uid() and status='pending');
create policy "buyer or admin reads orders" on public.orders for select to authenticated using(buyer_id=auth.uid() or public.is_admin());
create policy "admin updates orders" on public.orders for update to authenticated using(public.is_admin()) with check(public.is_admin());
create policy "order items visible to buyer seller admin" on public.order_items for select to authenticated using(exists(select 1 from public.orders o where o.id=order_id and (o.buyer_id=auth.uid() or public.is_admin())) or seller_id=auth.uid());
create policy "buyer inserts order items for own order" on public.order_items for insert to authenticated with check(exists(select 1 from public.orders o where o.id=order_id and o.buyer_id=auth.uid()));
-- After registering your own trusted account, promote it once in SQL Editor:
-- update public.profiles set role='admin' where id='YOUR-AUTH-USER-UUID';
-- Do not expose service_role keys in browser code.
