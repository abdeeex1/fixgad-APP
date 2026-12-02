# FIXGAD Product and UX Audit

**Audit date:** 2026-11-21

**Scope:** Frontend foundation, navigation, authentication state, localization, and the review-only Phase 2 database architecture. This is a product/UX audit, not a runtime usability study or security certification.

## 1. Executive summary

FIXGAD is currently a **foundation-stage Expo application**, not a usable marketplace. The repository establishes the intended IA, shared authentication shell, customer/Hrayfi mode split, Arabic/French/English foundation, Moroccan Earth visual tokens, and a review-only marketplace backend lifecycle.

The strongest finding is that the backend architecture is materially more complete than the mobile experience. SQL artifacts define the Hrayfi approval trust boundary and lifecycle, but the app has no service catalog, request form, photo upload, location selection, offer comparison, booking, chat, review, or Hrayfi operations.

**Overall maturity:** Foundation / prototype, not launch-ready.

**Primary launch blockers**

1. No end-to-end customer journey: discovery, request creation, offer receipt, booking, chat, completion, and review are absent.
2. No end-to-end Hrayfi journey: application details, documents, approval states, nearby missions, offers, bookings, earnings, and profile management are absent.
3. Hrayfi approval is currently a local constant in the frontend and is always `false`, while backend approval is designed to be database-controlled. UI verification must never replace server authorization.
4. Authentication lacks loading/error and validation polish, and the registration role choice is stored only in local metadata and an AsyncStorage hint.
5. Arabic/RTL support exists at a foundation level, but native RTL behavior, individual screens, forms, translations, and accessibility have not been verified through device testing.
6. The five customer and five Hrayfi tabs include destination concepts but no operational state or primary action.

## 2. Existing project structure

- Expo Router React Native app, intended for mobile and static web export: [app.json](../../app.json)
- Root app provider and route slot: [app/_layout.tsx](../../app/_layout.tsx)
- One shared authentication provider: [src/context/AuthContext.tsx](../../src/context/AuthContext.tsx)
- One shared Supabase client configuration: [src/services/supabase.ts](../../src/services/supabase.ts)
- Shared UI components: [src/components/ui/](../../src/components/ui/)
- Shared theme tokens: [src/theme/tokens.ts](../../src/theme/tokens.ts)
- Arabic, French, and English resources: [src/i18n/index.ts](../../src/i18n/index.ts)
- Language switching and RTL setup: [src/context/LanguageContext.tsx](../../src/context/LanguageContext.tsx)
- Review-only Supabase migrations and RLS: [supabase/migrations/](../../supabase/migrations/)
- Phase 2 architecture: [docs/PHASE2_ARCHITECTURE.md](../../docs/PHASE2_ARCHITECTURE.md)

The README also explicitly defines the current scope as mock/session auth, foundation customer/Hrayfi navigation, and no marketplace operations or database application: [README.md](../../README.md).

## 3. Existing screen inventory

| Area | Screen | Current behavior | Journey completeness |
|---|---|---|---|
| Entry | Welcome | Language choice; customer/Hrayfi intent; login link | Conceptual only |
| Entry | Index/route gate | Welcome, auth, and customer routing | Partial |
| Auth | Login | Email/password, forgot password, registration link | Partial |
| Auth | Register | Email/password/confirmation and initial role hint | Partial |
| Auth | Email confirmation | Confirmation status copy and login button | Partial |
| Auth | Forgot password | Email reset request | Partial |
| Auth | Reset password | New password update | Partial |
| Customer | Home | Foundation state card only | Stub |
| Customer | Requests | Empty-state card only | Stub |
| Customer | Map | Empty-state card only | Stub |
| Customer | Messages | Empty-state card only | Stub |
| Customer | Profile | Hrayfi application switch states, language, logout | Partial |
| Hrayfi | Dashboard | Empty-state card only | Stub |
| Hrayfi | Nearby jobs | Empty-state card only | Stub |
| Hrayfi | Map | Empty-state card only | Stub |
| Hrayfi | Wallet | Empty-state card only | Stub |
| Hrayfi | Profile | Approved text, customer switch, logout | Partial |
| Admin | Separate web dashboard | Not implemented or represented in this app | UNKNOWN |

### Route inventory

- Public: `/welcome`, `/(auth)/login`, `/(auth)/register`, `/(auth)/forgot`, `/(auth)/confirm`, `/(auth)/reset`
- Customer tabs: `home`, `requests`, `map`, `messages`, `profile`
- Hrayfi tabs: `dashboard`, `nearby`, `map`, `wallet`, `profile`

Route definitions and redirects are in [app/_layout.tsx](../../app/_layout.tsx), [app/(customer)/_layout.tsx](../../app/(customer)/_layout.tsx), and [app/(hrayfi)/_layout.tsx](../../app/(hrayfi)/_layout.tsx).

## 4. Customer journey analysis

### 4.1 Registration and onboarding

**Verified**

- Welcome content asks whether the user needs a service or is a Hrayfi.
- The choice is stored as `fixgad.initialRole` and read during registration.
- Registration sends `account_role` and `hrayfi_application` into Supabase auth metadata.
- The backend trigger can create a customer role and, for Hrayfi intent, a pending application.

**Problems**

- **Critical:** Role selection on welcome implies an application choice but is not explained. Hrayfi intent may be mistaken for immediate Hrayfi access.
- Registration is a two-step screen sequence only if welcome is seen; returning or direct registration may not retain clear intent.
- No name, phone, Moroccan locale, address, consent, terms, or privacy context exists.
- No inline validation for email format, password strength, required fields, or confirmation mismatch. Password mismatch produces an English-only error.
- Confirming email has two messages with weak state distinction and no resend-email action or status-specific help.
- Forgot/reset flows lack loading, disabled states, resend, expiry, invalid-link recovery, and localized final states.
- No profile completion or first-request guidance is provided after login.

**UNKNOWN**

- Whether phone/SMS verification is required.
- Whether terms and privacy versions, consent timestamps, or account deletion are required in the launch scope.

### 4.2 Homepage and discovery

**Verified**

- Customer home is a foundation card only.
- There is no category or trade catalog in the mobile UI, despite a review-only Agadir seed for categories and trades.

**Missing**

- Location confirmation and Agadir service-area indication.
- Primary “create a repair request” action.
- Category/trade discovery cards.
- Search.
- Recent or saved requests.
- Nearby Hrayfi activity without exposing private customer/Hrayfi locations.
- Progress/status summaries for active bookings and pending offers.
- Empty state should explain next action, not only say foundation-only.

**UX reference comparison**

- Uber/Glovo-style utility requires one immediate primary action and clear service context.
- inDrive-style marketplace discovery benefits from transparent request and offer states.
- FIXGAD should use this pattern as principles: fast intent capture, visible status, and clear price/offer comparison, not copy a competitor’s visual template.

### 4.3 Creating a repair request

**Missing entirely**

- Category and trade selection.
- Problem title and description.
- Urgency and preferred schedule.
- Address/location selection and pin positioning.
- 2 km, 5 km, and 10 km radius selection.
- Photo upload and remove/reorder controls.
- Draft/save/publish behavior.
- Request preview and confirmation.
- Edit/cancel request.
- Cost expectation or “no fixed price” education.
- Privacy/visibility explanation.

The backend SQL defines `create_service_request`, publishing, cancellation, Geography location, and Agadir radius presets, but no mobile screen calls or exposes these operations: [supabase/migrations/004_lifecycle_rpc.sql](../../supabase/migrations/004_lifecycle_rpc.sql), [supabase/seed/005_agadir_seed.sql](../../supabase/seed/005_agadir_seed.sql).

### 4.4 Photos, location, and privacy

**Missing**

- Camera/gallery/upload affordances.
- Upload progress, retry, file limits, image compression feedback, and photo removal.
- Map pin, address search, saved addresses, and current-location permission copy.
- Privacy controls and precise vs. approximate location explanation.

**Backend evidence**

- Request photos and private Storage policies are defined in the review-only SQL.
- Photo Storage behavior is UNKNOWN until migrations and an approved test project are exercised; no application code implements upload.

### 4.5 Offers and booking

**Missing**

- Offers list and count.
- Hrayfi profile, trade, rating, response time, and verification summary.
- Proposed price, included work, ETA, notes, expiry, and accept/reject actions.
- Request status and offer update notifications.
- Booking confirmation and scheduling details.
- Cancellation, reschedule, dispute, and support flows.
- Completion confirmation and review prompts.

The backend lifecycle supports these concepts through SQL RPCs, including submitted offers, accepted offers, bookings, confirmation, start, completion, and dual-party review functions: [supabase/migrations/004_lifecycle_rpc.sql](../../supabase/migrations/004_lifecycle_rpc.sql).

### 4.6 Messaging

The Messages tab is empty and does not create or open a conversation.

**Missing**

- Conversation list, unread count, booking context, message composer, media, and read states.
- System events for offer accepted, booking confirmed, Hrayfi arrived, and completion.
- Blocking/reporting and customer support escalation.
- Privacy-safe communication.

Backend SQL defines conversations and participant-gated messages, but the mobile implementation is absent.

### 4.7 Completion and reviews

**Missing**

- Dual completion confirmation.
- Rating and written review.
- Issue/dispute reporting.
- Receipt and booking history.
- Rebook, follow-up, favorite Hrayfi, and request closed states.

## 5. Hrayfi journey analysis

### 5.1 Applying to become a Hrayfi

**Verified**

- Customer profile has an Apply to be a Hrayfi action.
- The frontend local application state is `none` or `pending`.
- A Hrayfi registration intent can create a pending backend application.
- The backend trigger creates the application with a pending status and does not grant the Hrayfi role.

**Missing**

- Application form: legal/full name, phone, identity, experience, trades, service areas, radius, portfolio, certificates, consent, and document upload.
- Draft/save and submit states.
- Pending, under-review, additional-info, approved, and rejected screens with reasons.
- Reapply flow.
- Estimated review time and support contact.
- Clear explanation that a customer account remains usable during review.

**Critical inconsistency risk**

The frontend application state is local React state and resets with app/provider state; backend application status must be loaded from the authenticated profile and reflected in the UI. The frontend also has `hrayfiApproved = false` as a fixed constant: [src/context/AuthContext.tsx](../../src/context/AuthContext.tsx). It must not become the source of operational authorization.

### 5.2 Verification and approval

The database trust model is stronger than the app:

- `hrayfi_applications` status is pending on applicant creation.
- Only trusted admin RPCs approve or reject applications.
- Approval creates `hrayfi_profiles.approved_at` and grants the `hrayfi` role.
- Rejection removes the role and withdraws submitted offers.
- RLS and lifecycle RPCs require approval.

Verified references:

- [supabase/migrations/002_schema.sql](../../supabase/migrations/002_schema.sql)
- [supabase/migrations/004_lifecycle_rpc.sql](../../supabase/migrations/004_lifecycle_rpc.sql)
- [supabase/migrations/003_rls.sql](../../supabase/migrations/003_rls.sql)
- [supabase/tests/phase2_rls_test.sql](../../supabase/tests/phase2_rls_test.sql)

### 5.3 Hrayfi dashboard

Missing:

- Availability toggle.
- Pending, active, and completed booking counts.
- Today’s schedule.
- Incoming job feed.
- Earnings summary.
- Verification/availability warnings.
- Empty-state guidance for missing service area or trades.

### 5.4 Missions and offers

Missing:

- Nearby mission list/map/detail.
- Filters for category/trade/radius.
- Mission customer context and service details.
- Accept/decline or send offer actions.
- Price/message validity/ETA form.
- Withdraw and track offer states.
- Notifications and expiry countdown.

Backend RPCs exist for submitting and withdrawing offers and for accepted bookings.

### 5.5 Booking, earnings, and profile

Missing:

- Confirm/start/complete/cancel/dispute booking actions.
- Status timeline.
- Navigation/address context.
- Earnings by period and transaction detail.
- Commission/settlement visibility.
- Trade, portfolio, service areas, availability, and profile settings.
- Identity/document status and support.

The wallet tab is foundation-only. No balance or transaction UI is implemented.

## 6. Role-switching and authorization analysis

### 6.1 Verified frontend behavior

- One auth provider stores `mode` in memory.
- `setMode` prevents switching to Hrayfi unless `hrayfiApproved` is true.
- Customer layout redirects Hrayfi mode users out of customer tabs.
- Hrayfi layout redirects unauthenticated or unapproved users to customer profile.
- Switch actions exist in both profile screens.

Relevant code:

- [src/context/AuthContext.tsx](../../src/context/AuthContext.tsx)
- [app/(customer)/_layout.tsx](../../app/(customer)/_layout.tsx)
- [app/(hrayfi)/_layout.tsx](../../app/(hrayfi)/_layout.tsx)

### 6.2 Security assessment

**Positive**

- Frontend navigation guards match the intended UX concept.
- Backend SQL uses `user_roles`, approval timestamps, RLS, and lifecycle RPC checks rather than a local mode.
- Hrayfi offers require both approved role status and geographic/request eligibility.
- Hrayfi application and role self-grant paths are intentionally constrained.
- SQL test fixtures state that unapproved users have no Hrayfi role and customers cannot self-approve or grant admin.

**UX-critical gaps**

- The frontend `hrayfiApproved` state is hardcoded false and is not derived from Supabase; switching cannot work against real approvals until integrated.
- `hrayfiApplication` is local state and not loaded or synchronized from the database.
- Sign-up metadata is not a security boundary.
- Hrayfi mode is only route state, not a persistent product requirement. Backend authorization must remain authoritative.
- A direct route or stale UI state should not grant operations; layouts and all operational RPC/RLS checks provide the intended defense in depth.

**Required behavior**

1. A user can switch only after backend approval and role grant are confirmed.
2. Switching mode changes UI and navigation only.
3. Backend calls continue to enforce customer/Hrayfi/admin permissions.
4. Pending/rejected/approved states refresh after authentication and application review.
5. Sign-out resets mode safely.
6. Deep links must honor auth, application, and approval guards.

## 7. Navigation analysis

### Strengths

- One application shell for both roles.
- Customer and Hrayfi mode-specific bottom tab groups.
- Shared authentication and profile direction.
- Expo typed routes and file-based navigation foundation.

### Problems

- Five tabs per role is potentially overloaded, especially when the marketplace action is more important than utility pages.
- Customer “Map” and Hrayfi “Map” may duplicate location and mission purposes; the experience has no real map state.
- “Requests” and “Messages” only become useful after marketplace lifecycle implementation.
- Hrayfi “Nearby” and “Map” overlap heavily; they need clear distinct value or should merge.
- No stack/detail route inventory exists for request, offer, booking, conversation, or application detail.
- No in-app notifications center.
- No global bottom role switch; switching is buried in role-specific profile pages.
- No back behavior or deep-link state analysis was verified.
- Bottom tab labels are short but icons are not configured; mobile tap targets and icon-only semantics remain UNKNOWN.
- Tab state can redirect between layouts, but return-mode UX is not defined.

## 8. UI and accessibility audit

### Visual system

**Verified**

- Moroccan Earth palette: forest, cream, terracotta, charcoal, muted text, and border: [src/theme/tokens.ts](../../src/theme/tokens.ts)
- Shared spacing and radius tokens.
- Shared Screen, Card, Button, and Text components.
- Foundations for light status and error colors.

**Problems**

- The palette is present but not fully evaluated for contrast in every combination.
- Primary, secondary, and ghost buttons do not expose a consistent loading state.
- No disabled text state, press feedback beyond opacity, destructive semantics, or success state variants.
- Only title and body text sizes are mostly ad hoc; no documented type scale exists.
- Repeated title styles are duplicated across screens.
- No typography family is configured; [assets/fonts/SpaceMono-Regular.ttf](../../assets/fonts/SpaceMono-Regular.ttf) is unrelated to an evident Moroccan-friendly UI font choice.
- Cards and authentication forms use fixed/rough margins such as `marginTop: 80/100`, which may create inconsistent behavior across device heights.
- No tablet/layout breakpoint behavior is present.
- `supportsTablet` is enabled in app config but app layout and responsive behavior are not verified.

### Mobile responsiveness

**Verified only statically**

- SafeAreaView, flexible screens, and Expo web export are configured.
- Bottom tabs exist.

**UNKNOWN**

- Small-screen overflow.
- Large text.
- Landscape orientation.
- Tablets and desktop web.
- Android keyboard behavior.
- iOS Dynamic Type.
- Safe area on notched devices.

### Accessibility

**Verified**

- Button wrapper sets `accessibilityRole="button"`.
- Pressable and TextInput roles are otherwise not enriched.

**Missing**

- Labels for TextInputs.
- `accessibilityHint` and state for loading/disabled/error.
- Focus order and keyboard navigation on web.
- Focus return after dialogs and mode switches.
- Form error associations.
- Meaningful titles for foundation states.
- Automated contrast and accessibility testing.
- Accessible empty states and status announcements.
- Touch target audit. The configured buttons are 52 px high, but language Pressables in Welcome are not componentized and may be shorter.

### Arabic RTL and localization

**Positive**

- Arabic/French/English resources exist.
- Arabic triggers RTL at app and web document level.
- Device locale is detected.
- Language choice is persisted.

**Gaps**

- Many visible strings are hardcoded in English, including mismatch errors, confirmation/reset states, and wallet detail copy.
- Password mismatch uses an English-only error.
- Welcome language controls use row order, but per-component mirroring and icon direction require native verification.
- Arabic translations are foundation-level and have no product vocabulary audit.
- French apostrophes and Moroccan French terminology need copy review.
- Currency, date, time, address, phone, and notification formats are absent.
- RTL layout, Arabic numerals, bidirectional text, and screen overflow are UNKNOWN.
- Re-applying RTL may require native app restart and is not guaranteed on every platform.

### Marketplace accessibility for Moroccan users

**Recommended but UNKNOWN until research**

- Darija/Arabic/French terminology preferences.
- Phone number entry and local format conventions.
- Whether the app should expose Moroccan dialect copy or formal Arabic.
- Literacy and low-bandwidth form patterns.

## 9. UX problems with file references

| Severity | Finding | Evidence |
|---|---|---|
| Critical | Operational customer and Hrayfi journeys do not exist | Foundation-only home/request/map/message/profile screens |
| Critical | Hrayfi approval is always false in frontend state | [src/context/AuthContext.tsx](../../src/context/AuthContext.tsx) |
| Critical | Application status is not server-synchronized | [src/context/AuthContext.tsx](../../src/context/AuthContext.tsx) |
| Critical | Registration role choice is not a backend authorization boundary | [app/(auth)/register.tsx](../../app/(auth)/register.tsx) |
| Critical | No request creation/photo/location/offer/booking UI | Route inventory and stub screens |
| Critical | No Hrayfi mission/offer/booking/wallet UI | [app/(hrayfi)/](../../app/(hrayfi)/) |
| High | Form validation and loading states are incomplete | [app/(auth)/login.tsx](../../app/(auth)/login.tsx), [app/(auth)/register.tsx](../../app/(auth)/register.tsx) |
| High | Hardcoded English text prevents complete localization | Auth confirm, reset, wallet, and form errors |
| High | No request status and notification system | `messages`, `requests`, and backend notifications are not wired |
| High | Tabs exist before features do | [app/(customer)/_layout.tsx](../../app/(customer)/_layout.tsx), [app/(hrayfi)/_layout.tsx](../../app/(hrayfi)/_layout.tsx) |
| High | Role switch is hidden in profile and has no pending-state explanation | [app/(customer)/profile.tsx](../../app/(customer)/profile.tsx) |
| High | Input fields lack labels, hints, autocomplete, and error associations | Auth screens |
| Medium | Fixed margins and ad hoc styles reduce responsive reliability | Auth and screen styles |
| Medium | Hrayfi Nearby and Map duplicate concepts | [app/(hrayfi)/nearby.tsx](../../app/(hrayfi)/nearby.tsx), [app/(hrayfi)/map.tsx](../../app/(hrayfi)/map.tsx) |
| Medium | Duplicate title styles and no central screen layout patterns | Customer and Hrayfi screen files |
| Medium | Welcome role choice can imply immediate Hrayfi onboarding | [app/welcome.tsx](../../app/welcome.tsx) |
| Medium | No settings/account management, support, or deletion flow | Profile screens |
| Low | Language switch has only tricolor controls; no language names or native labels | Welcome/profile |
| Low | No iconography or illustration system | Shared component inventory |

## 10. Missing screens and features

### Customer

- Service/category discovery.
- Search and filters.
- Request creation wizard with draft/publish.
- Address and pin selection.
- Photo capture/upload.
- Request detail and status timeline.
- Offer list and comparison.
- Hrayfi profile preview.
- Booking confirmation and cancellation/reschedule.
- Chat and notification center.
- Completion confirmation.
- Review/rating/dispute.
- Request history, favorites, saved addresses, and support.

### Hrayfi

- Application and document onboarding.
- Application pending/review/rejected/additional-info states.
- Trade and service-area setup.
- Availability setup.
- Mission feed and mission detail.
- Offer form.
- Offer history and withdrawal.
- Booking management/status timeline.
- Customer location and address detail with privacy safeguards.
- Earnings and transaction detail.
- Hrayfi profile, portfolio, verification, and settings.
- Support/report and suspension states.

### Shared

- Notification center and notification preferences.
- Conversation deep links.
- Loading, empty, offline, retry, and degraded states.
- Account profile, password/phone, consent, privacy, deletion, logout on all devices.
- Deep-link/access recovery.
- Block/report.

### Not implemented

- Admin web dashboard: **UNKNOWN** in this repository.
- Payments: UNKNOWN and no UI should imply payment is processed.
- Real-time updates: UNKNOWN.
- Push notifications: UNKNOWN.
- Identity verification: SQL/application status is defined, but provider and UX are UNKNOWN.

## 11. Recommended improvements

### 11.1 Core journey architecture

1. Replace foundation cards with a concise customer home: one primary action, category shortcuts, active request/booking cards, and location context.
2. Implement a focused request wizard:
   - category/trade
   - problem details
   - location
   - photos
   - radius/schedule
   - review/publish
3. Make requests a state machine with draft, published/open, offered, matched, active, completed, cancelled, and expired states.
4. Make offer comparison a high-trust screen with price, ETA, Hrayfi credibility, message, expiry, and accept/reject.
5. Add booking chat context and a visible status timeline.
6. Implement completion and review as short, low-friction flows.

### 11.2 Hrayfi product architecture

1. Separate application status into its own top-level state:
   - no application
   - draft
   - pending
   - additional information
   - approved
   - rejected
2. Keep approved operational features unreachable until server confirmation.
3. Use the Hrayfi dashboard for schedule, availability, active work, earnings, and next action.
4. Separate mission discovery from map navigation. Nearby jobs should provide actionable cards; Map should provide spatial selection/filtering.
5. Build offer creation into mission detail rather than a standalone tab.
6. Hide wallet until real ledger data exists, or clearly label it as unavailable; do not show fabricated balances.

### 11.3 Navigation

Recommended future customer tabs:

- **Home**
- **Requests**
- **Messages**
- **Profile**

A Map is optional and should serve address/request context or a service area workflow rather than be a permanent top-level destination.

Recommended Hrayfi tabs:

- **Jobs**
- **Bookings**
- **Wallet**
- **Profile**

Dashboard can be the Jobs/Bookings summary; Nearby and Map should become tools or filters within mission discovery.

Role switching belongs in the profile/identity menu and should also be visible in a compact persistent account switcher once a user is approved. Wording should be “Customer mode” and “Hrayfi mode,” never “apply” or “switch roles” for an unapproved user.

### 11.4 Localization and accessibility

1. Move all visible copy into i18n dictionaries.
2. Add strings for validation, loading, success, failure, statuses, permissions, and time/distance/currency.
3. Add RTL-aware alignment, icon rotation, navigation direction, and bidirectional address handling.
4. Add accessibility labels to every input and actionable card.
5. Use 44–48 px minimum targets and test with large text.
6. Add a language switcher with native language names and confirm the app state after RTL changes.
7. Establish one 4/8 px spacing system, text scale, loading and status components, and screen/error patterns.

### 11.5 Security and role model

1. Load approved status and Hrayfi application status from Supabase on session and refresh events.
2. Keep auth metadata for account intent only.
3. Use backend role functions/RLS as the final authority.
4. Prevent UI from exposing Hrayfi controls before backend approval.
5. Refresh approval/rejection state after application review.
6. Test deep links and stale mode state.
7. Keep admin separate from the mobile app.

## 12. Suggested future screen structure

### Shared entry

- Welcome
- Language selection
- Login
- Register
- Email confirmation
- Password recovery/reset
- Account onboarding
- Application status/approval shell

### Customer

- Home
- Category/trade discovery
- Request creation
- Request draft/preview
- Location/photo/details
- Request detail/status
- Offer comparison
- Hrayfi profile preview
- Booking confirmation/detail
- Messages/conversation
- Completion/review
- Dispute/report
- Request history
- Saved addresses
- Profile/settings/support

### Hrayfi

- Application
- Application status
- Hrayfi onboarding/trades/service area
- Dashboard/jobs
- Mission detail
- Offer composer
- Sent offers
- Booking detail/status timeline
- Earnings/wallet
- Profile/portfolio/service area
- Profile/settings/support

### Admin

Separate web dashboard:

- Applications queue
- Application detail and document review
- Approve/reject with reason
- Hrayfis and suspension
- Requests/offers/bookings
- Disputes/reviews
- Financial audit and commissions
- Categories/trades/radius configuration
- Reports/audit log

## 13. Marketplace comparison principles

| Reference principle | What FIXGAD should adopt | What FIXGAD should not copy |
|---|---|---|
| inDrive | Transparent request-to-offer model and clear customer choice | A copy of a specific listing or price layout |
| Uber | Strong status timeline, ETA, location, and single active task | Ride-specific flows or assumptions about arrival |
| Glovo | Fast category discovery and immediate next action | Food/logistics commerce patterns that do not fit repair work |

FIXGAD should be optimized for **trust, problem clarity, and comparison**, not only speed:

- Describe the problem with photos before exposing the customer to offers.
- Let customers compare value and fit, not only a low price.
- Preserve a clear off-platform/inside-platform communication boundary if policy is approved.
- Surface verification, status, and accountability in every booking decision.

## 14. Prioritized implementation roadmap

### Critical

1. Implement server-authoritative Hrayfi approval and application status.
2. Build customer category/service discovery and request creation.
3. Add location, schedule, description, and photo upload flows.
4. Implement request state and offer APIs in the mobile app.
5. Implement offer comparison and booking confirmation.
6. Implement Hrayfi mission discovery, offer submission, and booking management.
7. Enforce role checks in every operational screen/action and retain server-side RLS/RPC checks.
8. Remove/replace foundation-only home and tab stubs before launch.

### High priority

1. Add complete auth validation, loading, recovery, resend, and localized errors.
2. Build application detail and pending/rejected/approved states.
3. Build messaging and notifications.
4. Build completion, review, dispute, cancellation, and support flows.
5. Add mobile and web responsive/accessibility implementation.
6. Complete Arabic RTL and French/English copy.
7. Implement profile and account settings.
8. Add dashboard availability, active jobs, and earnings only with real data.

### Medium priority

1. Add saved addresses, favorites, and request history.
2. Consolidate Nearby/Map jobs into one spatial mission tool.
3. Improve Hrayfi profile and portfolio.
4. Add optional ride/navigation actions and precise arrival context.
5. Add in-app notification preferences.
6. Create a central design-system catalog for components and states.
7. Add empty/loading/offline/retry states.
8. Add app diagnostics and support reporting.

### Low priority

1. Visual refinements, illustrations, and Moroccan Modern brand details.
2. Advanced personalization and recommendations.
3. Analytics-driven category ranking.
4. Referral programs.
5. Advanced Hrayfi availability and subscription features.
6. Expansion tooling for cities beyond Agadir.

## 15. Launch gates

Before a Morocco-wide or even Agadir pilot:

- [ ] At least one complete customer journey works end to end.
- [ ] At least one complete Hrayfi journey works end to end.
- [ ] Hrayfi approval is database-authoritative.
- [ ] Admin approval workflow exists outside the app.
- [ ] Arabic, French, and English flows pass copy and RTL checks.
- [ ] Device, accessibility, and small-screen tests pass.
- [ ] No screen claims operational functionality it cannot perform.
- [ ] Supabase migrations are approved and applied only to the intended environment.
- [ ] Privacy, permissions, support, cancellation, dispute, and review rules are implemented.
- [ ] Notifications and real-time states are verified.
- [ ] No mobile or web route permits unauthorized API operations.

## 16. Exact inspection summary

### Inspected

- Repository structure and package configuration.
- README and current product scope.
- Expo and Expo Router configuration.
- Root, welcome, auth, customer, and Hrayfi layouts/screens.
- Shared UI components and theme.
- Shared AuthContext and LanguageContext.
- Supabase client/environment configuration.
- Phase 2 architecture and ERD documents.
- Review-only SQL migrations for roles, RLS, lifecycle RPCs, storage, and Agadir seed data.
- RLS test matrix and selected role/approval triggers.
- Existing Jest foundation tests.
- Static accessibility, navigation, localization, and role-switching implementation.

### Areas that remain UNVERIFIED

- Production/staging runtime and database state: not contacted.
- Whether the review-only migrations are applied and healthy in any environment.
- PostGIS availability in an approved test project.
- Supabase authentication behavior with real credentials.
- Real Hrayfi approval and application synchronization.
- Camera/gallery/location/photo permission behavior on physical devices.
- Push notifications and real-time messaging.
- Actual backend performance and latency.
- Admin web dashboard implementation.
- Payment and settlement product behavior.
- Responsive behavior on real iOS, Android, tablet, and web devices.
- Arabic RTL on native devices.
- French/Moroccan Arabic copy quality and Darija suitability.
- Accessibility/contrast automated and manual testing.
- User research, task completion metrics, conversion, and abandonment.
- Support, cancellation, dispute, refund, legal, privacy, and identity policies.
- Morocco-wide expansion readiness.
