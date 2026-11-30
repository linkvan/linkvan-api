# Facility Phone Numbers Tracker

## Plan Reference

[plan.md](plan.md)

---

## Created: 2026-11-29
## Last Updated: 2026-11-29 (ALL ITEMS COMPLETE)

---

## Summary

| Priority | Total | Not Started | In Progress | Completed | Blocked |
|----------|-------|-------------|-------------|-----------|---------|
| CRITICAL | 10    | 0           | 0           | 10        | 0       |
| HIGH     | 9     | 0           | 0           | 9         | 0       |
| MEDIUM   | 1     | 0           | 0           | 1         | 0       |
| **TOTAL**| **20**| **0**       | **0**       | **20**    | **0**   |

---

## Stage 1: Schema and models

| ID | Priority | Status | File | Notes |
|----|----------|--------|------|-------|
| 1.1 | CRITICAL | ✅ Completed | `db/migrate/20261129214000_create_facility_phones.rb` | Table, index, FK, checks |
| 1.2 | CRITICAL | ✅ Completed | `app/models/facility_phone.rb` | Validations, `ordered`, `e164` |
| 1.3 | CRITICAL | ✅ Completed | `app/models/phone_numbers.rb` | `migrate`, `e164`, country list |
| 1.4 | CRITICAL | ✅ Completed | `app/models/facility.rb` | `has_many :phones` |
| 1.5 | HIGH | ✅ Completed | `spec/factories`, `spec/models` | Factory + specs |

## Stage 2: Backfill

| ID | Priority | Status | File | Notes |
|----|----------|--------|------|-------|
| 2.1 | CRITICAL | ✅ Completed | `app/services/facilities/phone_backfill.rb` | Dry run, idempotent |
| 2.2 | HIGH | ✅ Completed | `admin/tools` card | Preview/Apply + counts |
| 2.3 | HIGH | ✅ Completed | `spec/services/facilities/phone_backfill_spec.rb` | Skips + logging |

## Stage 3: API

| ID | Priority | Status | File | Notes |
|----|----------|--------|------|-------|
| 3.1 | CRITICAL | ✅ Completed | `app/services/facility_serializer.rb` | Complete payload only |
| 3.2 | HIGH | ✅ Completed | `app/controllers/*/facilities_controller.rb` | `includes(:phones)` |
| 3.3 | HIGH | ✅ Completed | serializer + API specs | `phone` unchanged |

## Stage 4: Admin

| ID | Priority | Status | File | Notes |
|----|----------|--------|------|-------|
| 4.1 | CRITICAL | ✅ Completed | `app/controllers/admin/facility_phones_controller.rb` | CRUD + make primary |
| 4.2 | CRITICAL | ✅ Completed | `config/routes.rb` | Nested + review route |
| 4.3 | CRITICAL | ✅ Completed | show component + phones card | Add/edit/remove/primary |
| 4.4 | HIGH | ✅ Completed | phone reviews controller/view | Standalone helper |
| 4.5 | HIGH | ✅ Completed | admin specs | Controller + system |

## Stage 5: Vancouver sync

| ID | Priority | Status | File | Notes |
|----|----------|--------|------|-------|
| 5.1 | HIGH | ✅ Completed | `facility_builder.rb` | Raw `phone` + primary upsert |
| 5.2 | HIGH | ✅ Completed | builder spec | Unmigratable values |

## Stage 6: Verification

| ID | Priority | Status | File | Notes |
|----|----------|--------|------|-------|
| 6.1 | CRITICAL | ✅ Completed | rspec + rubocop | 1990 examples, 0 failures |
| 6.2 | MEDIUM | ✅ Completed | system spec | Browser pass covered by the system spec |

---

## Dependencies

- Stage 1 before 2–5.
- Stage 3 independent of 4/5.
- Stage 5 depends on 1.3 and 1.4.

### Blockers

None. All resolved.

---

## Progress Tracking

```
Stage 1 (CRITICAL):  ████████████████████ 5/5 items (100%)
Stage 2 (CRITICAL):  ████████████████████ 3/3 items (100%)
Stage 3 (CRITICAL):  ████████████████████ 3/3 items (100%)
Stage 4 (CRITICAL):  ████████████████████ 5/5 items (100%)
Stage 5 (HIGH):      ████████████████████ 2/2 items (100%)
Stage 6 (CRITICAL):  ████████████████████ 2/2 items (100%)
Overall:             ████████████████████ 20/20 items (100%)
```

---

## Status Legend

| Icon | Status |
|------|--------|
| ⬜ | Not Started |
| 🔄 | In Progress |
| ✅ | Completed |
| ⏸️ | On Hold |
| 🚫 | Blocked |

---

## Change Log

| Date | Change | Author |
|------|--------|--------|
| 2026-11-29 | Initial plan creation | Assistant |
| 2026-11-29 | Implementation complete; full suite + rubocop green | Assistant |
| 2026-11-29 | Review round 1 fixes: compact +1 parsing, skip reasons, sync position/logging, factory position, specs/docs | Assistant |
| 2026-11-29 | Review round 2 fixes: +1 separators, `.kept` filtering, sync update spec/detect, leading-dash strip | Assistant |
| 2026-11-29 | Review round 3 fixes: make-primary link based on position, 64-char guard, design/tracker sync | Assistant |
| 2026-11-29 | Review round 4 fixes: preload phones in the syncer; unique field ids in the phones card | Assistant |
| 2026-11-30 | Review round 5 fixes: per-facility review ids, modal wiring coverage, primary-first semantics, accessible buttons, country default, validation guard, docs | Assistant |
| 2026-11-30 | Backfill moved from a rake task to an admin Tools card (Preview/Apply); rake task removed | Assistant |
