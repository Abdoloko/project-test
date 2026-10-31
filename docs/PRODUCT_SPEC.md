# WASLA MVP product specification

## Product and pilot

WASLA (وصلة) connects students with useful student services and local businesses. Initial pilot: FSSM, Marrakech. Currency: MAD. Slogan: **كلشي قريب ليك / Everything within your reach.** The product begins with Market and Deals only. Demo data is labelled and must not imply a real partner, offer, user, or validation result.

## Personas and permissions

| Role | Capabilities |
|---|---|
| Visitor | Browse approved, active listings and verified, unexpired offers; sign up; read privacy/help content. |
| Student | Manage own listings; mark active listing sold; save/remove own favorites; report content; edit own profile; choose whether public contact appears. |
| Business owner | Submit business for review; after verification manage that business and submit/manage offers. Cannot set verification or offer approval. |
| Admin | Assigned out-of-band by a trusted database owner; review listing, business, offer, and report queues; approve/reject/hide/remove; record audit event. |

Authorization lives in RLS and database constraints/triggers. No user metadata or frontend state grants roles. Private `user_roles` is writable only through trusted SQL/administration. Business owners self-submit a business; they do not self-verify.

## Pages and key journeys

1. **Market** (`/`): search, category and price filters, sort, listing cards, favorites, report, create listing, listing detail/contact flow.
2. **Deals** (`/deals`): approved verified offers, expiry/redemption instructions, business submission entry point.
3. **Authentication** (`/login`): email/password signup, sign-in, reset-password, confirmation states.
4. **Profile** (`/account`): display name, French/Arabic preference, university, opt-in public contact, sign-out, account deletion request.
5. **Business submission** (`/business/apply`): name, category, location, public contact, status tracking.
6. **Admin** (`/admin`): queue counts and review actions for pending listings, business applications, offers, and reports.
7. **Privacy/help** (`/privacy`): short notice, reporting, account deletion request, support contact configuration.

Student flow: browse → filter → open item → contact seller through the opted-in public channel → save/report. Seller flow: sign in → create item and photos → pending review → approved → edit or mark sold. Business flow: submit profile → wait for review → create expiring offer → admin verifies → listing is public until expiry. Admin flow: inspect submission/report → approve/reject with reason → audit event → owner sees updated status.

## Acceptance criteria

- Mobile layout is usable at 360 px wide; French and Arabic strings render, and Arabic uses RTL for page direction and controls.
- Public API queries expose only active listings and verified, unexpired offers. No private email is in public payloads.
- Search is case-insensitive; category, price, condition, and location can be filtered; sort is stable.
- Only the owner can edit/delete their rows. Ownership cannot be changed during update. Moderation status cannot be forged by owners.
- New user signup assigns no elevated role; public contact requires an explicit opt-in with an explanation.
- Image upload is limited to image MIME types, <=5 MB, max eight images, and owner paths; pending listing images are not anonymously readable.
- Reports are private to reporter/admin. Admin review actions create immutable audit records.
- Empty, loading, validation, success, and error states explain next steps.
- Demo content has a visible “demo” mark and is never presented as verified content.

## Assumptions to validate

- FSSM students have a sufficiently frequent used-item problem, and local search/group workarounds are fragmented.
- Students want locally redeemable deals, and businesses can honor a student offer without complex verification.
- A lightweight review process is sustainable for the pilot team; the school domain is not necessarily available to all students.
- Direct seller contact is acceptable only with explicit public-contact consent; private messaging is a later decision.
- Free pilot hosting/storage limits fit the expected traffic. No one has validated willingness to pay.

## Risks and controls

- Fraud/scams: report button, restricted contact exposure, visible status, human review; define an incident process before launch.
- Fake discounts: require evidence/terms, admin verification, expiration and review; never label a business verified before human review.
- Unsafe in-person exchanges: advise public campus meeting points; avoid handling cash or delivery.
- RLS mistakes: apply migration to staging, test anon/student/owner/admin roles directly with publishable key, run database security advisors.
- Privacy: collect minimal account data, clarify contact opt-in, process deletion requests manually until a secure deletion function exists.
- Moderation overload: cap pilot submissions and set review cadence; expand only with capacity and evidence.

## Later roadmap (not MVP)

After evidence and capacity: Print, Learn, Jobs, Events, Rent, then Food. Before each service, define a specific user problem, workflow, revenue assumption, operating cost, validation experiment, and safety/privacy review. Do not build the whole list before the pilot.
