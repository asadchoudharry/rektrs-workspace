# OPERQON DESIGN SYSTEM (ODS) v1 — Enterprise Design Standard

**Directive:** Owner, 2026-12-05 ~18:30 PKT — "Our frontend design needs a major upgrade to match enterprise standards like Zoho, Odoo, or SAP. Adopt a strict design system and component library. Clean typography, consistent whitespace, clutter-free interface focused on data readability and intuitive navigation. Professional, modern, effortless."

**Status:** ADOPTED as the standing design standard for every Operqon surface (tenant SPA, customer portal, operator console). It sits on top of the existing Dreams ERP design source (owner order #5, 2026-12-03): Dreams ERP remains the visual source, ODS is the system that disciplines it — tokens, components, patterns, and a design gate. Where a Dreams ERP pattern falls short of the Zoho/Odoo/SAP clarity bar, the enterprise standard wins. POS keeps DreamsPOS patterns, built from ODS components.

---

## 1. Design tokens (single source of truth — no ad-hoc values anywhere)

| Group | Rule |
|---|---|
| Colour | Tenant primary navy `#092C4C`, accent orange `#FE9F43` (DreamsPOS Light). Semantic: success / warning / danger / info, one shade set each. Neutral greys on a fixed 9-step scale. No colour outside the token file. |
| Typography | Nunito Sans. Scale: 12 / 13 / 14 / 16 / 20 / 24 / 32. Base text 14, line-height 1.5. **Tabular figures for all data** (amounts, quantities, dates in tables). Headings semibold, body regular — no other weights in data surfaces. |
| Spacing | 4-pt grid only: 4 / 8 / 12 / 16 / 24 / 32 / 48. Page padding 24, card padding 16/24, form field gap 16, table cell padding 10/16. |
| Radius | 4 (inputs, buttons) / 6 (cards) / 8 (modals). One value per component class, everywhere. |
| Elevation | 3 shadow levels only: raised card, dropdown/popover, modal. Nothing else casts a shadow. |
| Density | Comfortable by default; compact density for data tables. Density is a system setting, not a per-screen choice. |
| Motion | 150–200 ms ease transitions on hover/popover/drawer only. No decorative animation in data surfaces. |

## 2. Layout system

- **App shell:** left navigation (collapsible; grouped modules; icon + label; active state unmistakable), top bar (global search, tenant context, user menu), content area fluid with a readable max measure for forms.
- **Page pattern (every screen):** breadcrumb → page header (title left, ONE primary action right) → filter bar → content → pagination. No exceptions; a user who learns one screen has learned all of them.
- **Forms:** labels above fields, two columns maximum, grouped sections with headings, help text under the field, errors inline at the field — never a wall of fields, never placeholder-as-label.
- **Detail pages:** header summary card + tabs for related records (the finishing-touch rule of 2026-12-04 — tabs, forms, checkboxes, buttons, spacing aligned and settled — is an ODS acceptance item, not a preference).

## 3. Component library (build once, use everywhere — no per-screen reinvention)

Buttons (primary / secondary / ghost / danger; sm / md) · Inputs (text, number, select, multi-select, date, search-with-select) · Checkbox / radio / switch (one aligned style) · **Data Table** (sortable columns, column visibility, filters, pagination, row actions, bulk select, empty state, skeleton loading) · Card · KPI tile · Tabs · Modal · Drawer · Toast · Badge / Tag · Avatar · Pagination · Filter bar · Breadcrumb · Empty state · Error state · Loading skeleton · Print stylesheet (designed print, same as the web standard).

Every component ships with all its states designed: default, hover, focus, disabled, loading, empty, error. A component without its states is not done (R-26).

## 4. UX rules (the clutter-free bar)

1. **Data first.** Records are tables, not card walls. The screen's job is reading and acting on data.
2. **One primary action per screen.** Everything else is secondary/ghost or in a menu.
3. **Same task, same pattern.** List → detail → form behaves identically in every module.
4. **Every state designed.** Empty, loading, error and permission-denied states are part of the surface, never an afterthought.
5. **No dead or decorative elements.** If an element does not help the user decide or act, it is removed.
6. **Navigation is predictable.** Modules in the left nav in business order (Dashboard, Sales, Purchases, Stock, Accounts, HR, CRM, POS, Reports, Settings); nothing hides behind mystery icons.
7. **Readable at a glance.** Contrast ≥ WCAG AA, amounts right-aligned with tabular figures, status always a labelled badge — never colour alone.

## 5. Enforcement — the design gate

- A surface does **not** pass acceptance unless it is built from ODS tokens + components. The loop's acceptance checklist gains a design-gate item alongside the backend-first checks.
- New fleet code that hand-rolls a component that exists in the library is sent back (same discipline as R-20 evidence: no token/component reference, no delivery).
- Visual proof stays the last step, batched into the owner's sitting — backend and design-token checks come first.

## 6. Rollout (feature-lane discipline — one lane, one step, end-to-end)

1. **ODS foundation lane:** token file + core components (buttons, inputs, table, card, modal, toast, badges, states) in the tenant SPA, with a living style-reference page.
2. **Shell lane:** app shell + navigation + page pattern applied.
3. **High-traffic surfaces first:** Dashboard → Sales → POS → Stock → Finance — rebuilt on ODS components.
4. **Long tail via the L2 renderer:** the generic renderer renders through ODS components, so every module it surfaces inherits the system.
5. **Console + portal pass:** the 2026-12-04 Azure/Oracle clarity + campaign/pricing orders execute on ODS (platform palette variant of the same tokens).

Sequencing note: the owner's acceptance-priority order (2026-12-05 ~18:02 PKT) remains the immediate queue — ODS lanes run as their own track and every surface that lands from now on lands ON ODS components, so the wiring count and the design upgrade advance together instead of the design pass re-doing finished surfaces.

*— ODS v1, recorded 2026-12-05. Owner: Asad Ahmad. Custodian: Muse (build loop enforces the design gate).*
