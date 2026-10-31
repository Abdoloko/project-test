# WASLA build progress

Updated 31 October 2026. No user interviews have been conducted; no business partners or real offers have been added.

| Milestone | State | What exists / what remains |
|---|---|---|
| 1. Validate the idea | Plan ready | Interview guide and blank 30-student / 5–10-business tracker are in `VALIDATION.md`. Interviews and findings remain to be done by the pilot owner. |
| 2. Product specification | Draft complete | MVP scope, roles, journeys, acceptance criteria, assumptions and risks are in `PRODUCT_SPEC.md`. |
| 3. UX foundation | Implemented | Mobile-first French/Arabic storefront, RTL, market/deals screens, forms, navigation and future-service roadmap. Demo content is labelled and cannot be redeemed. |
| 4. MVP build | Implemented, not connected | Supabase client, auth/reset, profiles, market listing CRUD/images, favorites, reports, business and offer submissions, admin queue/category moderation are wired in the app. Configure a real project before persistent flows can run. |
| 5. Database/security | Migration prepared | Normalized schema, RLS, owner/role checks, moderation triggers, private image bucket and deletion Edge Function included. Migration has not been applied to a remote or local Supabase database. |
| 6. Verification | Partial | `npm ci` and `npm run build` pass. Browser smoke checks confirmed category filter, mobile 390px layout, Arabic RTL, and demo offers. Supabase auth/RLS, uploads, admin actions and end-to-end data flows need a connected test project. |
| 7. Pilot launch | Guide ready | Configuration, admin procedure, privacy draft, storage, deployment, cost and pilot checklist are in `SETUP.md`. No domain, hosting, GitHub repo or Supabase project is connected; nothing is deployed. |
| 8. Improve and expand | Roadmap only | Print, Learn, Jobs, Events, Rent, Food remain future ideas. Expansion requires pilot evidence. |

## Inputs needed from the owner

1. Create/select a Supabase project and provide its project URL and publishable key locally; also approve the migration application to that project.
2. Choose the first admin account and use its Auth UUID for the trusted SQL role grant.
3. Supply actual participating business details, offer terms, expiration dates, permission for photos/logos, and a reviewer contact.
4. Add a privacy/support email and decide a retention period; have local privacy language and the Arabic translation reviewed.
5. Connect a GitHub repository through Lovable (or choose Vercel) and configure the deployment account and domain.

These inputs are not present in the workspace. The code and launch materials can be reviewed before any project/account changes.
