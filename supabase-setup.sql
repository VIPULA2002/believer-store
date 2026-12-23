-- BELIEVER store: Supabase database setup
-- Supabase dashboard > SQL Editor > New query > paste this whole file > Run (once).

create extension if not exists pgcrypto;

-- ---------- admins ----------
create table if not exists public.admins (
  user_id uuid primary key references auth.users on delete cascade
);
alter table public.admins enable row level security;
drop policy if exists "admins see themselves" on public.admins;
create policy "admins see themselves" on public.admins for select to authenticated using (user_id = auth.uid());

create or replace function public.is_admin() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.admins where user_id = auth.uid())
$$;

-- ---------- products ----------
create table if not exists public.products (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  description text not null default '',
  category text not null default '',
  price numeric(10,2) not null check (price >= 0),
  compare_price numeric(10,2),
  sizes text[] not null default '{}',
  colors text[] not null default '{}',
  badge text not null default '',
  images text[] not null default '{}',
  active boolean not null default true,
  sold_out boolean not null default false,
  created_at timestamptz not null default now()
);
alter table public.products add column if not exists colors text[] not null default '{}';
alter table public.products add column if not exists badge text not null default '';
alter table public.products enable row level security;
drop policy if exists "anyone reads visible products" on public.products;
create policy "anyone reads visible products" on public.products for select using (active or public.is_admin());
drop policy if exists "admins insert products" on public.products;
create policy "admins insert products" on public.products for insert to authenticated with check (public.is_admin());
drop policy if exists "admins update products" on public.products;
create policy "admins update products" on public.products for update to authenticated using (public.is_admin()) with check (public.is_admin());
drop policy if exists "admins delete products" on public.products;
create policy "admins delete products" on public.products for delete to authenticated using (public.is_admin());

-- ---------- settings (one row) ----------
create table if not exists public.settings (
  id int primary key default 1 check (id = 1),
  store_phone text not null default '',
  store_email text not null default '',
  store_address text not null default '',
  whatsapp text not null default '',
  bank_name text not null default '',
  bank_account_name text not null default '',
  bank_account_no text not null default '',
  bank_branch text not null default '',
  delivery_fee numeric(10,2) not null default 400,
  free_delivery_over numeric(10,2) not null default 15000
);
insert into public.settings (id) values (1) on conflict do nothing;
alter table public.settings enable row level security;
drop policy if exists "anyone reads settings" on public.settings;
create policy "anyone reads settings" on public.settings for select using (true);
drop policy if exists "admins update settings" on public.settings;
create policy "admins update settings" on public.settings for update to authenticated using (public.is_admin()) with check (public.is_admin());

-- ---------- orders ----------
create sequence if not exists public.order_seq start 1001;
create table if not exists public.orders (
  id uuid primary key default gen_random_uuid(),
  order_no text unique not null default ('BLV-' || nextval('public.order_seq')),
  customer_name text not null,
  phone text not null,
  email text,
  address text not null,
  city text not null,
  note text,
  items jsonb not null,
  subtotal numeric(10,2) not null,
  delivery_fee numeric(10,2) not null,
  total numeric(10,2) not null,
  payment_method text not null check (payment_method in ('cod','bank')),
  payment_status text not null default 'pending' check (payment_status in ('pending','paid','refunded')),
  status text not null default 'new' check (status in ('new','confirmed','shipped','delivered','cancelled')),
  slip_path text,
  created_at timestamptz not null default now()
);
alter table public.orders enable row level security;
-- Customers never read or write this table directly: they go through place_order() below.
drop policy if exists "admins read orders" on public.orders;
create policy "admins read orders" on public.orders for select to authenticated using (public.is_admin());
drop policy if exists "admins update orders" on public.orders;
create policy "admins update orders" on public.orders for update to authenticated using (public.is_admin()) with check (public.is_admin());
drop policy if exists "admins delete orders" on public.orders;
create policy "admins delete orders" on public.orders for delete to authenticated using (public.is_admin());

-- Places an order. Prices and delivery are taken from the database, never from the browser.
create or replace function public.place_order(p_customer jsonb, p_items jsonb, p_payment text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  it jsonb; pr public.products%rowtype; q int; v_size text; v_color text;
  v_items jsonb := '[]'::jsonb; v_sub numeric := 0; v_fee numeric; v_total numeric;
  s public.settings%rowtype; v_no text;
begin
  if p_payment not in ('cod','bank') then raise exception 'Invalid payment method'; end if;
  if coalesce(trim(p_customer->>'name'),'') = '' or coalesce(trim(p_customer->>'phone'),'') = ''
     or coalesce(trim(p_customer->>'address'),'') = '' or coalesce(trim(p_customer->>'city'),'') = '' then
    raise exception 'Please fill in your name, phone, address and city';
  end if;
  if jsonb_typeof(p_items) <> 'array' or jsonb_array_length(p_items) = 0 or jsonb_array_length(p_items) > 30 then
    raise exception 'Your bag is empty';
  end if;
  for it in select * from jsonb_array_elements(p_items) loop
    select * into pr from public.products where id = (it->>'product_id')::uuid and active and not sold_out;
    if not found then raise exception 'A product in your bag is no longer available'; end if;
    q := greatest(1, least(20, coalesce((it->>'qty')::int, 1)));
    v_size := coalesce(it->>'size', '');
    if cardinality(pr.sizes) > 0 and not (v_size = any(pr.sizes)) then
      raise exception 'Please choose a size for %', pr.name;
    end if;
    v_color := coalesce(it->>'color', '');
    if cardinality(pr.colors) = 1 and v_color = '' then v_color := pr.colors[1]; end if;
    if cardinality(pr.colors) > 0 and not (v_color = any(pr.colors)) then
      raise exception 'Please choose a colour for %', pr.name;
    end if;
    v_items := v_items || jsonb_build_object('product_id', pr.id, 'name', pr.name, 'size', v_size, 'color', v_color, 'qty', q, 'price', pr.price, 'image', coalesce(pr.images[1], ''));
    v_sub := v_sub + pr.price * q;
  end loop;
  select * into s from public.settings where id = 1;
  v_fee := case when coalesce(s.free_delivery_over, 0) > 0 and v_sub >= s.free_delivery_over then 0 else coalesce(s.delivery_fee, 0) end;
  v_total := v_sub + v_fee;
  insert into public.orders (customer_name, phone, email, address, city, note, items, subtotal, delivery_fee, total, payment_method)
  values (left(trim(p_customer->>'name'),120), left(trim(p_customer->>'phone'),30), left(nullif(trim(p_customer->>'email'),''),120),
          left(trim(p_customer->>'address'),400), left(trim(p_customer->>'city'),80), left(nullif(trim(p_customer->>'note'),''),500),
          v_items, v_sub, v_fee, v_total, p_payment)
  returning order_no into v_no;
  return jsonb_build_object('order_no', v_no, 'subtotal', v_sub, 'delivery_fee', v_fee, 'total', v_total);
end $$;
revoke all on function public.place_order(jsonb, jsonb, text) from public;
grant execute on function public.place_order(jsonb, jsonb, text) to anon, authenticated;

-- Links an uploaded bank slip to its order (order number + phone must match).
create or replace function public.attach_slip(p_order_no text, p_phone text, p_path text)
returns void language plpgsql security definer set search_path = public as $$
begin
  if p_path not like (p_order_no || '/%') then raise exception 'Invalid slip path'; end if;
  update public.orders set slip_path = p_path
   where order_no = p_order_no and phone = p_phone and payment_method = 'bank' and status <> 'cancelled';
  if not found then raise exception 'No bank-transfer order found with that order number and phone'; end if;
end $$;
revoke all on function public.attach_slip(text, text, text) from public;
grant execute on function public.attach_slip(text, text, text) to anon, authenticated;

-- ---------- storage ----------
insert into storage.buckets (id, name, public) values ('products', 'products', true) on conflict (id) do nothing;
insert into storage.buckets (id, name, public) values ('slips', 'slips', false) on conflict (id) do nothing;

drop policy if exists "admins upload product photos" on storage.objects;
create policy "admins upload product photos" on storage.objects for insert to authenticated with check (bucket_id = 'products' and public.is_admin());
drop policy if exists "admins delete product photos" on storage.objects;
create policy "admins delete product photos" on storage.objects for delete to authenticated using (bucket_id = 'products' and public.is_admin());
drop policy if exists "customers upload slips" on storage.objects;
create policy "customers upload slips" on storage.objects for insert to anon, authenticated with check (bucket_id = 'slips');
drop policy if exists "admins read slips" on storage.objects;
create policy "admins read slips" on storage.objects for select to authenticated using (bucket_id = 'slips' and public.is_admin());

-- ---------- make yourself admin ----------
-- 1. Authentication > Users > Add user (your email + a strong password, tick "Auto confirm").
-- 2. Then run this line with your email:
-- insert into public.admins (user_id) select id from auth.users where email = 'you@example.com';
