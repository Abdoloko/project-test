# WASLA (وصلة)

Mobile-first student marketplace and local deals pilot for FSSM, Marrakech. Slogan: **كلشي قريب ليك — Everything within your reach.**

## Status

This is an MVP implementation scaffold with a bilingual French/Arabic interface, a clearly labelled local demo mode, a Supabase migration with row-level security, and pilot documentation. The live Supabase project, accounts, business partners, and content have not been connected or invented. In local demo mode, listing actions that require persistence explain the missing setup; no demo card represents a real person or verified business.

## Run locally

Requires Node.js 22.12+ (Vite 8 requirement) and npm.

```sh
npm ci
npm run dev
```

The current folder is `outputs/wasla`. Copy `.env.example` to `.env.local` only after creating/selecting a Supabase project, applying the migration, and copying that project's URL and **publishable** key. Never put a secret/service-role key in this app.

```env
VITE_SUPABASE_URL=https://<project-ref>.supabase.co
VITE_SUPABASE_PUBLISHABLE_KEY=sb_publishable_...
```

## Database setup

1. Create a Supabase project in a nearby EU region that meets your privacy requirements.
2. Apply `supabase/migrations/20261031090000_wasla_mvp.sql` through Supabase CLI or the SQL editor. The Supabase CLI is not installed in this workspace, so no CLI-generated migration history or remote database change was made.
3. In **Authentication → URL Configuration**, add the eventual local and deployment redirect URLs. Configure email confirmation and password reset templates.
4. To grant the first admin, find the account UUID in Auth and run the commented `insert into private.user_roles` statement at the end of the migration as the trusted project owner. Never add an admin signup option. Grant is performed out-of-band via SQL; the client cannot access this table.
5. Create a private storage bucket `listing-images` with 5 MB max object size and MIME allowlist `image/jpeg,image/png,image/webp`. Add Storage policies from `docs/SETUP.md` before enabling image upload.
6. Configure backups, observability, CAPTCHA/rate limits, and production Auth email delivery before a public pilot.

## Product scope

Launch: WASLA Market, WASLA Deals, student profiles/auth, business submissions, reports, moderation, and admin queue. Roadmap only: Print, Learn, Jobs, Events, Rent, Food. See `docs/PRODUCT_SPEC.md` and `docs/VALIDATION.md`.

## Database model

`profiles`, `categories`, `listings`, `listing_images`, `businesses`, `offers`, `favorites`, `reports`, `audit_events`, and private `user_roles`. All public-schema tables have RLS. Public browsing returns only active listings and verified, unexpired offers. Profile email is never copied to the public profile. Owner update policies include `WITH CHECK`; server triggers protect moderation fields and prevent owner/role transfer.

## Current limitations

- Local demo records are static examples and visibly labelled. No actual partner or offer is asserted.
- A Supabase project is not selected; persistent flows are unavailable until configured.
- The account-deletion Edge Function is included but must be deployed and configured with server-side secrets before the request control can work.
- Demo images load from Unsplash and are marked as examples; live listings use private WASLA Storage objects and signed URLs.
- Business profile management is currently submission-oriented; editing a previously submitted business profile and display of offer redemption instructions should be checked against a connected Supabase project before pilot.
- No launch, deployment, user interviews, or real-world validation has occurred.

## Verification

Run `npm ci && npm run build`. Manual test checklist is in `docs/SETUP.md`. Record only flows actually exercised and record the device/browser and result.
