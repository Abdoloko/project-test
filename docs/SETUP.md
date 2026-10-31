# Setup, launch, and admin guide

## Accounts and inputs the project owner must supply

- A selected Supabase project (none is linked to this app yet) and permission to run the migration.
- Final deployment account/repository connection (Lovable or Vercel), domain decision, support email, privacy contact, and approved public contact language.
- The actual first admin's Auth UUID; manually grant the role using trusted SQL.
- Real businesses, offer terms, expiration dates, logo/photo permission, and a human review contact. No partner is currently represented.
- French and Moroccan Arabic copy review by fluent speakers before public pilot.

## Local and hosted setup

1. `npm ci`, then `npm run dev`.
2. Create a project in Supabase; use a nearby region and review data residency/terms for the intended user base.
3. Apply `supabase/migrations/20261031090000_wasla_mvp.sql` once. CLI is not installed here. For a CLI-managed repo, initialize Supabase, create the migration with `supabase migration new wasla_mvp`, and move/copy the reviewed SQL into the generated migration file before applying it.
4. Configure Auth email confirmation, password reset, and allowed redirect URLs for local and production sites.
5. Create `.env.local` from `.env.example` with the project URL and publishable key only. Add the same public variables to the deployment provider. Do not place secret/service-role keys in Vite variables.
6. The migration creates `listing-images` as a private 5 MB bucket, allows JPEG/PNG/WebP only, and ties reads to listing visibility and uploads to the authenticated owner. Review the policy snippets below; they are included as a reference and should not be re-run after applying the migration.
7. Connect a GitHub repo through Lovable or Vercel; set build command `npm run build` and output `dist`. Add production URL to Supabase Auth redirects. Deploy only after the security and flow checklist passes.
8. Set support/privacy contact, privacy notice, feedback link/QR, moderation schedule, and incident escalation contact.

### Account deletion function

Deploy `supabase/functions/delete-account/index.ts` as `delete-account` with JWT verification enabled. Set server-side secrets `SUPABASE_URL`, `SUPABASE_PUBLISHABLE_KEY`, and `SUPABASE_SERVICE_ROLE_KEY` in the Edge Function environment. The service role key must only live in the function secret store. The handler validates the caller's token, signs out their sessions, then deletes only that authenticated user's Auth record; database foreign keys cascade owned app data. Configure the Auth JWT lifetime and session controls for the risk level because already issued access tokens can remain valid briefly after user deletion.

### Storage policies (apply only after reviewing your chosen Supabase Storage version)

The bucket must be private. Policies use object path segments `user UUID / listing UUID / filename`. Replace the bucket id only if you choose a different name.

```sql
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('listing-images', 'listing-images', false, 5242880, array['image/jpeg','image/png','image/webp']);

create policy "Owner uploads images to own pending listing" on storage.objects
for insert to authenticated with check (
  bucket_id = 'listing-images'
  and (storage.foldername(name))[1] = (select auth.uid())::text
  and exists (select 1 from public.listings l where l.id::text = (storage.foldername(name))[2] and l.owner_id = (select auth.uid()) and l.status = 'pending')
);

create policy "Owner or admin reads owned image; public reads active listing image" on storage.objects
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
```

The client must insert the `listing_images` row after successful upload and remove the object when an image is removed. Consider signed URLs for tighter expiry; do not use a public bucket for unreviewed uploads.

## Admin procedures

- **Grant admin:** user signs up normally; trusted project owner verifies identity and inserts their Auth UUID into private `user_roles`. Revoke by deleting that exact row. Never let users self-assign a role.
- **Listing:** inspect title, price, content, and images; approve, reject with a reason, hide/remove where appropriate; keep a moderation record and notify the seller. Owner can mark approved listing sold.
- **Business:** independently verify business identity/contact and offer terms; set business `status='verified'`, `verified_by`, and `verified_at` as an admin; reject unverifiable submissions.
- **Offer:** confirm business is verified, claims/terms are accurate, expiry is future, and redemption instructions are clear; set `status='active'`, `verified=true`, `moderated_by`, `moderated_at` only after review.
- **Report:** review safely, document action, hide/remove unsafe content promptly, resolve or dismiss and record why. Do not expose reporter identity to the reported party.
- Audit each moderation decision with an `audit_events` row. Limit access to admin accounts, use MFA, and review admin membership regularly.

## Privacy notice draft

WASLA stores your email for sign-in and your display name, language, university, listings, favorites, and reports to operate the pilot. Your email is not shown publicly. Your contact details remain private unless you explicitly opt in to show them on your profile or listing. Approved marketplace items and verified offers are visible to visitors. Avoid adding student ID, sensitive personal data, or another person's contact details. Contact **[owner must add privacy email]** to request access, correction, or account deletion. Deletion is handled by the pilot team until an authenticated deletion workflow is built; associated listings, favorites, and profile records may be deleted with the account. Retention period and legal basis must be reviewed for the pilot's jurisdiction before launch.

## Pilot checklist

- [ ] Complete 30 student and 5–10 business interviews; summarize anonymized evidence and decide whether both pilots merit release.
- [ ] Obtain real partner consent and offer terms; verify them; seed no fake real content.
- [ ] Review Arabic/French copy, privacy notice and contact, account deletion workflow, moderation runbook, and safety guidance.
- [ ] Apply migration to a staging project; run Supabase security/performance advisors; fix issues.
- [ ] Test anon, student, business, and admin permissions directly against the API, including ownership transfer and self-promotion attempts.
- [ ] Test signup, confirmation, login, password reset, listing create/edit/sold/delete, upload restrictions, offer submission/approval/expiry, favorites, reports, admin actions, deletion request, and RTL.
- [ ] Test keyboard, screen reader labels, 360 px and tablet layouts, errors, loading, empty states, and network loss.
- [ ] Set deployment env vars, redirects, domain, HTTPS, support inbox, backups, monitoring, analytics only if privacy-reviewed, and feedback form.
- [ ] Invite a small FSSM pilot cohort; establish review hours and incident response; collect feedback without collecting unnecessary personal data.
- [ ] Review evidence and moderation capacity before expanding beyond FSSM.

## Costs

The build has no custom paid API. Development can use a free-tier hosting/database plan if current limits fit, but provider plan and domain prices vary and are not confirmed here. No spend is necessary before interviews. Avoid buying a domain or upgrading a plan until validation, current pricing, and expected storage/email use are checked. Keep cumulative initial spend under 500 MAD where practical.
