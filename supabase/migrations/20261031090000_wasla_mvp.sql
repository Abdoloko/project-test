-- WASLA MVP schema. Admins are granted through private.user_roles using SQL only.
create extension if not exists pgcrypto with schema extensions;
create schema if not exists private;
revoke all on schema private from public, anon, authenticated;

create type public.profile_language as enum ('fr', 'ar');
create type public.moderation_status as enum ('pending', 'active', 'rejected', 'hidden', 'removed');
create type public.listing_status as enum ('pending', 'active', 'sold', 'rejected', 'hidden', 'removed');
create type public.item_condition as enum ('new', 'like_new', 'very_good', 'good', 'fair');
create type public.business_status as enum ('pending', 'verified', 'rejected', 'suspended');
create type public.report_status as enum ('open', 'reviewing', 'resolved', 'dismissed');
create type public.report_target as enum ('listing', 'business', 'offer');

create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  display_name text not null default '' check (char_length(display_name) <= 80),
  preferred_language public.profile_language not null default 'fr',
  university text not null default 'FSSM' check (char_length(university) <= 100),
  public_contact text check (public_contact is null or char_length(public_contact) <= 120),
  contact_is_public boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint profile_contact_opt_in check (contact_is_public = false or public_contact is not null)
);

create table private.user_roles (
  user_id uuid not null references auth.users(id) on delete cascade,
  role text not null check (role in ('admin')),
  granted_at timestamptz not null default now(),
  granted_by uuid references auth.users(id) on delete set null,
  primary key (user_id, role)
);
revoke all on private.user_roles from public, anon, authenticated;

create or replace function private.is_admin()
returns boolean
language sql stable security definer
set search_path = ''
as $$
  select exists (select 1 from private.user_roles r where r.user_id = (select auth.uid()) and r.role = 'admin');
$$;
revoke all on function private.is_admin() from public, anon;
grant execute on function private.is_admin() to anon, authenticated;

-- Narrow auth-gated boolean only, so the client can show/hide its admin entry point.
-- All actual reads and writes remain protected by RLS on their target tables.
create or replace function public.is_current_user_admin()
returns boolean language sql stable security definer
set search_path = ''
as $$
  select (select auth.uid()) is not null and exists (
    select 1 from private.user_roles r where r.user_id = (select auth.uid()) and r.role = 'admin'
  );
$$;
revoke all on function public.is_current_user_admin() from public, anon;
grant execute on function public.is_current_user_admin() to authenticated;
grant usage on schema private to anon, authenticated;

create table public.categories (
  id uuid primary key default gen_random_uuid(),
  kind text not null check (kind in ('market', 'deal')),
  slug text not null,
  label_fr text not null,
  label_ar text not null,
  sort_order integer not null default 0,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  unique (kind, slug)
);

create table public.listings (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references auth.users(id) on delete cascade,
  category_id uuid references public.categories(id) on delete set null,
  title text not null check (char_length(title) between 3 and 100),
  description text not null check (char_length(description) between 5 and 2000),
  price numeric(10,2) not null check (price >= 0 and price <= 1000000),
  condition public.item_condition not null,
  location text not null default 'FSSM, Marrakech' check (char_length(location) <= 120),
  status public.listing_status not null default 'pending',
  moderated_by uuid references auth.users(id) on delete set null,
  moderated_at timestamptz,
  moderation_note text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.listing_images (
  id uuid primary key default gen_random_uuid(),
  listing_id uuid not null references public.listings(id) on delete cascade,
  storage_path text not null unique,
  position smallint not null default 0 check (position between 0 and 7),
  created_at timestamptz not null default now(),
  unique (listing_id, position)
);

create table public.businesses (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references auth.users(id) on delete cascade,
  name text not null check (char_length(name) between 2 and 120),
  description text not null default '' check (char_length(description) <= 1200),
  category_id uuid references public.categories(id) on delete set null,
  location text not null check (char_length(location) <= 160),
  contact_public text check (contact_public is null or char_length(contact_public) <= 120),
  status public.business_status not null default 'pending',
  submitted_at timestamptz not null default now(),
  verified_by uuid references auth.users(id) on delete set null,
  verified_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.offers (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses(id) on delete cascade,
  title text not null check (char_length(title) between 3 and 120),
  description text not null check (char_length(description) between 5 and 1500),
  category_id uuid references public.categories(id) on delete set null,
  location text not null check (char_length(location) <= 160),
  redemption_instructions text not null check (char_length(redemption_instructions) between 3 and 500),
  starts_at timestamptz not null default now(),
  expires_at timestamptz not null,
  status public.moderation_status not null default 'pending',
  verified boolean not null default false,
  moderated_by uuid references auth.users(id) on delete set null,
  moderated_at timestamptz,
  moderation_note text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint offer_expiry_after_start check (expires_at > starts_at)
);

create table public.favorites (
  user_id uuid not null references auth.users(id) on delete cascade,
  listing_id uuid not null references public.listings(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (user_id, listing_id)
);

create table public.reports (
  id uuid primary key default gen_random_uuid(),
  reporter_id uuid not null references auth.users(id) on delete cascade,
  target_type public.report_target not null,
  listing_id uuid references public.listings(id) on delete cascade,
  business_id uuid references public.businesses(id) on delete cascade,
  offer_id uuid references public.offers(id) on delete cascade,
  reason text not null check (char_length(reason) between 4 and 80),
  details text not null default '' check (char_length(details) <= 1000),
  status public.report_status not null default 'open',
  action_taken text,
  reviewed_by uuid references auth.users(id) on delete set null,
  reviewed_at timestamptz,
  created_at timestamptz not null default now(),
  constraint report_exactly_one_target check (
    (target_type = 'listing' and listing_id is not null and business_id is null and offer_id is null) or
    (target_type = 'business' and business_id is not null and listing_id is null and offer_id is null) or
    (target_type = 'offer' and offer_id is not null and listing_id is null and business_id is null)
  )
);

create table public.audit_events (
  id uuid primary key default gen_random_uuid(),
  actor_id uuid not null references auth.users(id) on delete restrict,
  action text not null check (action in ('listing_approved','listing_rejected','listing_hidden','listing_removed','offer_approved','offer_rejected','offer_hidden','business_verified','business_rejected','report_resolved','report_dismissed','category_changed')),
  entity_type text not null check (entity_type in ('listing','offer','business','report','category')),
  entity_id uuid not null,
  note text check (note is null or char_length(note) <= 1000),
  created_at timestamptz not null default now()
);

create index listings_public_browse_idx on public.listings (status, category_id, price, created_at desc);
create index listings_owner_idx on public.listings (owner_id, created_at desc);
create index listing_images_listing_idx on public.listing_images (listing_id, position);
create index businesses_owner_idx on public.businesses (owner_id, created_at desc);
create index offers_public_browse_idx on public.offers (status, verified, expires_at, category_id);
create index offers_business_idx on public.offers (business_id, created_at desc);
create index reports_queue_idx on public.reports (status, created_at desc);
create index audit_events_entity_idx on public.audit_events (entity_type, entity_id, created_at desc);

create or replace function public.set_updated_at()
returns trigger language plpgsql set search_path = '' as $$
begin new.updated_at = now(); return new; end $$;
create trigger profiles_updated_at before update on public.profiles for each row execute function public.set_updated_at();
create trigger listings_updated_at before update on public.listings for each row execute function public.set_updated_at();
create trigger businesses_updated_at before update on public.businesses for each row execute function public.set_updated_at();
create trigger offers_updated_at before update on public.offers for each row execute function public.set_updated_at();

-- New accounts get only a basic profile; submitted metadata never grants roles.
create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  insert into public.profiles (id, display_name, preferred_language)
  values (new.id, coalesce(new.raw_user_meta_data->>'display_name',''),
    case when new.raw_user_meta_data->>'preferred_language' = 'ar' then 'ar'::public.profile_language else 'fr'::public.profile_language end);
  return new;
end $$;
revoke all on function public.handle_new_user() from public, anon, authenticated;
create trigger on_auth_user_created after insert on auth.users for each row execute function public.handle_new_user();

-- Owners can update listing details; moderation fields remain protected. Owners may mark active listings sold.
create or replace function public.protect_listing_moderation()
returns trigger language plpgsql set search_path = '' as $$
begin
  if not private.is_admin() then
    if new.owner_id <> old.owner_id then raise exception 'Listing owner cannot be changed'; end if;
    if new.moderated_by is distinct from old.moderated_by or new.moderated_at is distinct from old.moderated_at or new.moderation_note is distinct from old.moderation_note then raise exception 'Moderation fields are admin-only'; end if;
    if new.status is distinct from old.status and not (old.status = 'active' and new.status = 'sold') then raise exception 'Owners may only mark an active listing sold'; end if;
    if old.status = 'active' and new.status = 'active' and row(new.category_id,new.title,new.description,new.price,new.condition,new.location) is distinct from row(old.category_id,old.title,old.description,old.price,old.condition,old.location) then
      new.status = 'pending'; new.moderated_by = null; new.moderated_at = null; new.moderation_note = null;
    end if;
  end if;
  return new;
end $$;
create trigger listings_protect_moderation before update on public.listings for each row execute function public.protect_listing_moderation();

create or replace function public.protect_business_verification()
returns trigger language plpgsql set search_path = '' as $$
begin
  if not private.is_admin() then
    if new.owner_id <> old.owner_id then raise exception 'Business owner cannot be changed'; end if;
    if new.status is distinct from old.status or new.verified_by is distinct from old.verified_by or new.verified_at is distinct from old.verified_at then raise exception 'Business verification is admin-only'; end if;
    if old.status = 'verified' and row(new.name,new.description,new.category_id,new.location,new.contact_public) is distinct from row(old.name,old.description,old.category_id,old.location,old.contact_public) then
      new.status = 'pending'; new.verified_by = null; new.verified_at = null;
    end if;
  end if;
  return new;
end $$;
create trigger businesses_protect_verification before update on public.businesses for each row execute function public.protect_business_verification();

create or replace function public.protect_offer_verification()
returns trigger language plpgsql set search_path = '' as $$
begin
  if not private.is_admin() then
    if new.business_id <> old.business_id then raise exception 'Offer business cannot be changed'; end if;
    if new.status is distinct from old.status or new.verified is distinct from old.verified or new.moderated_by is distinct from old.moderated_by or new.moderated_at is distinct from old.moderated_at or new.moderation_note is distinct from old.moderation_note then raise exception 'Offer moderation is admin-only'; end if;
    if old.status = 'active' and row(new.title,new.description,new.category_id,new.location,new.redemption_instructions,new.starts_at,new.expires_at) is distinct from row(old.title,old.description,old.category_id,old.location,old.redemption_instructions,old.starts_at,old.expires_at) then
      new.status = 'pending'; new.verified = false; new.moderated_by = null; new.moderated_at = null; new.moderation_note = null;
    end if;
  end if;
  return new;
end $$;
create trigger offers_protect_verification before update on public.offers for each row execute function public.protect_offer_verification();

-- Public API permissions are narrow; RLS controls every visible row.
grant usage on schema public to anon, authenticated;
grant select on public.categories to anon, authenticated;
grant select on public.listings, public.listing_images, public.businesses, public.offers to anon, authenticated;
grant select, insert, update, delete on public.profiles, public.listings, public.listing_images, public.businesses, public.offers, public.favorites, public.reports to authenticated;
grant select, insert, update, delete on public.categories, public.audit_events to authenticated;
revoke all on public.profiles from anon;
grant select (id, display_name, public_contact, contact_is_public) on public.profiles to anon;
revoke insert, update, delete on public.categories, public.audit_events from anon, authenticated;
grant insert, update, delete on public.categories to authenticated;
grant insert on public.audit_events to authenticated;

alter table public.profiles enable row level security;
alter table public.categories enable row level security;
alter table public.listings enable row level security;
alter table public.listing_images enable row level security;
alter table public.businesses enable row level security;
alter table public.offers enable row level security;
alter table public.favorites enable row level security;
alter table public.reports enable row level security;
alter table public.audit_events enable row level security;

create policy "Profile owner or admin reads profile" on public.profiles for select to authenticated using ((select auth.uid()) = id or (select private.is_admin()));
create policy "Opted-in profile contact is public" on public.profiles for select to anon, authenticated using (contact_is_public = true and public_contact is not null);
create policy "Profile owner inserts profile" on public.profiles for insert to authenticated with check ((select auth.uid()) = id);
create policy "Profile owner updates profile" on public.profiles for update to authenticated using ((select auth.uid()) = id or (select private.is_admin())) with check ((select auth.uid()) = id or (select private.is_admin()));

create policy "Active categories are public" on public.categories for select to anon, authenticated using (is_active or (select private.is_admin()));
create policy "Admins manage categories" on public.categories for all to authenticated using ((select private.is_admin())) with check ((select private.is_admin()));

create policy "Public sees active listings and owners see theirs" on public.listings for select to anon, authenticated using ((status = 'active') or ((select auth.uid()) = owner_id) or (select private.is_admin()));
create policy "Student creates own pending listing" on public.listings for insert to authenticated with check ((select auth.uid()) = owner_id and status = 'pending' and moderated_by is null and moderated_at is null and moderation_note is null);
create policy "Owner or admin updates listing" on public.listings for update to authenticated using ((select auth.uid()) = owner_id or (select private.is_admin())) with check (((select auth.uid()) = owner_id and owner_id = (select auth.uid())) or (select private.is_admin()));
create policy "Owner or admin deletes listing" on public.listings for delete to authenticated using ((select auth.uid()) = owner_id or (select private.is_admin()));

create policy "Images follow listing visibility" on public.listing_images for select to anon, authenticated using (exists (select 1 from public.listings l where l.id = listing_id and (l.status = 'active' or l.owner_id = (select auth.uid()) or (select private.is_admin()))));
create policy "Owner adds listing images" on public.listing_images for insert to authenticated with check ((storage.foldername(storage_path))[1] = (select auth.uid())::text and (storage.foldername(storage_path))[2] = listing_id::text and exists (select 1 from public.listings l where l.id = listing_id and l.owner_id = (select auth.uid()) and l.status in ('pending','active')));
create policy "Owner or admin removes listing images" on public.listing_images for delete to authenticated using (exists (select 1 from public.listings l where l.id = listing_id and (l.owner_id = (select auth.uid()) or (select private.is_admin()))));

create policy "Verified businesses are public" on public.businesses for select to anon, authenticated using (status = 'verified' or owner_id = (select auth.uid()) or (select private.is_admin()));
create policy "Business owner submits profile" on public.businesses for insert to authenticated with check (owner_id = (select auth.uid()) and status = 'pending' and verified_by is null and verified_at is null);
create policy "Business owner or admin edits profile" on public.businesses for update to authenticated using (owner_id = (select auth.uid()) or (select private.is_admin())) with check (owner_id = (select auth.uid()) or (select private.is_admin()));
create policy "Business owner or admin deletes profile" on public.businesses for delete to authenticated using (owner_id = (select auth.uid()) or (select private.is_admin()));

create policy "Verified active unexpired offers are public" on public.offers for select to anon, authenticated using ((status = 'active' and verified and starts_at <= now() and expires_at > now() and exists (select 1 from public.businesses b where b.id = business_id and b.status = 'verified')) or exists (select 1 from public.businesses b where b.id = business_id and b.owner_id = (select auth.uid())) or (select private.is_admin()));
create policy "Verified business owner submits offer" on public.offers for insert to authenticated with check (status = 'pending' and verified = false and moderated_by is null and moderated_at is null and moderation_note is null and exists (select 1 from public.businesses b where b.id = business_id and b.owner_id = (select auth.uid()) and b.status = 'verified'));
create policy "Business owner or admin updates offer" on public.offers for update to authenticated using (exists (select 1 from public.businesses b where b.id = business_id and b.owner_id = (select auth.uid())) or (select private.is_admin())) with check (exists (select 1 from public.businesses b where b.id = business_id and b.owner_id = (select auth.uid())) or (select private.is_admin()));
create policy "Business owner or admin deletes offer" on public.offers for delete to authenticated using (exists (select 1 from public.businesses b where b.id = business_id and b.owner_id = (select auth.uid())) or (select private.is_admin()));

create policy "Users manage own favorites" on public.favorites for select to authenticated using (user_id = (select auth.uid()) or (select private.is_admin()));
create policy "Users add own favorite to active listing" on public.favorites for insert to authenticated with check (user_id = (select auth.uid()) and exists (select 1 from public.listings l where l.id = listing_id and l.status = 'active'));
create policy "Users remove own favorite" on public.favorites for delete to authenticated using (user_id = (select auth.uid()) or (select private.is_admin()));

create policy "Reporters and admins read reports" on public.reports for select to authenticated using (reporter_id = (select auth.uid()) or (select private.is_admin()));
create policy "Authenticated users report content" on public.reports for insert to authenticated with check (reporter_id = (select auth.uid()) and status = 'open' and reviewed_by is null);
create policy "Admin updates report review" on public.reports for update to authenticated using ((select private.is_admin())) with check ((select private.is_admin()));

create policy "Admins read audit events" on public.audit_events for select to authenticated using ((select private.is_admin()));
create policy "Admins insert audit events" on public.audit_events for insert to authenticated with check ((select private.is_admin()) and actor_id = (select auth.uid()));

-- Small starter taxonomy. These are categories, not marketplace content.
insert into public.categories (kind, slug, label_fr, label_ar, sort_order) values
 ('market','books','Livres','كتب',1),('market','electronics','Électronique','إلكترونيات',2),('market','supplies','Fournitures','لوازم',3),('market','home','Maison','المنزل',4),('market','other','Autre','أخرى',5),
 ('deal','cafes','Cafés','مقاهي',1),('deal','food','Restaurants','مطاعم',2),('deal','services','Services','خدمات',3),('deal','learning','Apprentissage','تعلم',4),('deal','other','Autre','أخرى',5);

-- Private bucket; reads are allowed only for images attached to active listings or by the owner/admin.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('listing-images', 'listing-images', false, 5242880, array['image/jpeg','image/png','image/webp'])
on conflict (id) do update set public=false, file_size_limit=5242880, allowed_mime_types=array['image/jpeg','image/png','image/webp'];

create policy "Owner uploads images to own pending listing" on storage.objects
for insert to authenticated with check (
  bucket_id = 'listing-images'
  and (storage.foldername(name))[1] = (select auth.uid())::text
  and exists (select 1 from public.listings l where l.id::text = (storage.foldername(name))[2] and l.owner_id = (select auth.uid()) and l.status in ('pending','active'))
);
create policy "Listing image reads follow listing visibility" on storage.objects
for select to anon, authenticated using (
  bucket_id = 'listing-images' and exists (
    select 1 from public.listing_images i join public.listings l on l.id=i.listing_id
    where i.storage_path=name and (l.status='active' or l.owner_id=(select auth.uid()) or (select private.is_admin()))
  )
);
create policy "Owner or admin deletes listing image" on storage.objects
for delete to authenticated using (
  bucket_id='listing-images' and exists (
    select 1 from public.listing_images i join public.listings l on l.id=i.listing_id
    where i.storage_path=name and (l.owner_id=(select auth.uid()) or (select private.is_admin()))
  )
);

-- Run manually as a trusted project owner after confirming the user's Auth ID:
-- insert into private.user_roles (user_id, role) values ('<AUTH_USER_UUID>', 'admin');
