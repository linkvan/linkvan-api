# Facility Phone Numbers

## Status: COMPLETE

## Created: 2026-11-29

## Goal

Add multiple phone numbers per facility (`facility_phones`) without changing the existing
`facilities.phone` column, its admin field or its API field. Backfill perfect matches from the legacy
column, expose the new list in the API, add an admin card plus a review helper, and feed the new table
from the Vancouver sync.

Design: [design.md](design.md)

## Current State

- `facilities.phone` is a single nullable string, edited in the facility form and serialized as `phone`.
- No structured phone model exists.
- The Vancouver sync writes `phone:` from the mapped record.

## Target State

- `facility_phones` table with `facility_id`, `country_code`, `number`, `extension`, `notes`, `position`.
- `FacilityPhone` model, `PhoneNumbers` helper, `Facility has_many :phones`.
- `phones` array in the complete API payload; `phone` untouched.
- Backfill service + admin Tools card copying only perfect matches (extension split), logging skips.
- Admin phones card on the facility show page and a standalone `/admin/phone_reviews` helper.
- Vancouver sync keeps writing `phone` raw and also upserts the position-0 phone.

## Analysis Summary

- No migration of the legacy column; removal is out of scope.
- Parsing (`PhoneNumbers.migrate`) applies only to the new table.
- Primary is derived from `position` 0; no `primary` boolean.
- No unique index, no soft delete on phones.

## Priority System

- **CRITICAL** - Core feature and data integrity
- **HIGH** - API/admin surfaces and sync
- **MEDIUM** - Review helper, CSV/no-op decisions
- **LOW** - Polish

---

## Implementation Stages

### Stage 1: Schema and models

#### 1.1 Create `facility_phones`
- **Priority:** CRITICAL
- **Type:** Migration
- **Location:** `db/migrate/20261129214000_create_facility_phones.rb`
- **Description:** Table, composite index, FK `on_delete: :cascade`, check constraints.
- **Status:** Complete

#### 1.2 `FacilityPhone` model
- **Priority:** CRITICAL
- **Location:** `app/models/facility_phone.rb`
- **Description:** association, squish, format/position validations, `ordered`, `e164`.
- **Status:** Complete

#### 1.3 `PhoneNumbers` helper
- **Priority:** CRITICAL
- **Location:** `app/models/phone_numbers.rb`
- **Description:** `split_country`, `migrate`/`migrate_with_reason`, `e164`, country list.
- **Status:** Complete

#### 1.4 `Facility has_many :phones`
- **Priority:** CRITICAL
- **Location:** `app/models/facility.rb`
- **Status:** Complete

#### 1.5 Factory and model specs
- **Priority:** HIGH
- **Location:** `spec/factories/facility_phones.rb`, `spec/models/facility_phone_spec.rb`,
  `spec/models/phone_numbers_spec.rb`
- **Status:** Complete

### Stage 2: Backfill

#### 2.1 `Facilities::PhoneBackfill`
- **Priority:** CRITICAL
- **Location:** `app/services/facilities/phone_backfill.rb`
- **Description:** dry run, `where.missing(:phones)`, `create!`, skip logging, idempotent.
- **Status:** Complete

#### 2.2 Admin Tools card
- **Priority:** HIGH
- **Location:** `app/controllers/admin/tools_controller.rb`, `app/views/admin/tools/index.html.erb`,
  `config/routes.rb`
- **Command:** Admin → Tools → **Backfill Facility Phones** (Preview, then Apply)
- **Description:** dry run and apply buttons; shows migrated/skipped counts and skipped samples.
- **Status:** Complete

#### 2.3 Backfill specs
- **Priority:** HIGH
- **Location:** `spec/services/facilities/phone_backfill_spec.rb`
- **Status:** Complete

### Stage 3: API

#### 3.1 `phones` in `FacilitySerializer`
- **Priority:** CRITICAL
- **Location:** `app/services/facility_serializer.rb`
- **Description:** complete payload only; `id`, `number`, `extension`, `e164`, `notes`.
- **Status:** Complete

#### 3.2 Eager loading
- **Priority:** HIGH
- **Location:** `app/controllers/api/facilities_controller.rb`,
  `app/controllers/admin/facilities_controller.rb`
- **Status:** Complete

#### 3.3 API specs
- **Priority:** HIGH
- **Location:** `spec/services/facility_serializer_spec.rb`,
  `spec/controllers/api/facilities_controller_spec.rb`
- **Status:** Complete

### Stage 4: Admin

#### 4.1 `Admin::FacilityPhonesController`
- **Priority:** CRITICAL
- **Location:** `app/controllers/admin/facility_phones_controller.rb`
- **Description:** `create`, `update`, `destroy`, `make_primary`; `return_to=phone_reviews` redirect.
- **Status:** Complete

#### 4.2 Routes
- **Priority:** CRITICAL
- **Location:** `config/routes.rb`
- **Status:** Complete

#### 4.3 Phones card
- **Priority:** CRITICAL
- **Location:** `app/components/facilities/show_component.rb`,
  `app/components/facilities/show_component/phones_card_component.html.erb`
- **Description:** inline edit rows, add form, remove, make primary.
- **Status:** Complete

#### 4.4 Review helper
- **Priority:** HIGH
- **Location:** `app/controllers/admin/phone_reviews_controller.rb`,
  `app/views/admin/phone_reviews/index.html.erb`
- **Status:** Complete

#### 4.5 Admin specs
- **Priority:** HIGH
- **Location:** `spec/controllers/admin/facility_phones_controller_spec.rb`,
  `spec/controllers/admin/phone_reviews_controller_spec.rb`,
  `spec/system/admin/facility_phones_system_spec.rb`
- **Status:** Complete

### Stage 5: Vancouver sync

#### 5.1 Sync writes `phones`
- **Priority:** HIGH
- **Location:** `app/services/external/vancouver_city/facility_builder.rb`
- **Description:** keeps `phone:` raw; also upserts position-0 phone from `PhoneNumbers.migrate`.
- **Status:** Complete

#### 5.2 Sync specs
- **Priority:** HIGH
- **Location:** `spec/services/external/vancouver_city/facility_builder_spec.rb`
- **Status:** Complete

### Stage 6: Verification

#### 6.1 Full suite + rubocop
- **Priority:** CRITICAL
- **Command:** `bin/rspec` (docker path in this worktree), `bin/rubocop`
- **Result:** 1990 examples, 0 failures; RuboCop clean on all changed files.
- **Status:** Complete

#### 6.2 Browser check
- **Priority:** MEDIUM
- **Description:** card rendering, modal wiring, add/edit and the review form are covered by
  `spec/system/admin/facility_phones_system_spec.rb`.
- **Status:** Complete (covered by system spec)

---

## Quality Checks

### Stage Completion Criteria
- [x] Migrations run on a fresh test DB
- [x] Specs pass
- [x] `phone` payload/field unchanged
- [x] No N+1 on the API show and admin show

---

## Rollback Plan

1. Revert the deploy (code).
2. `bin/rails db:rollback` to drop `facility_phones` if needed.
3. No changes to `facilities` or its data.

---

## Related Documentation

- [design.md](design.md)
- [AGENTS.md](../../../AGENTS.md)
