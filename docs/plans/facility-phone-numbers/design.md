# Facility Phone Numbers — Design

## Status: DECIDED — Design A (dedicated `facility_phones` table, additive to `facilities.phone`)

## Created: 2026-11-29

## Updated: 2026-11-29 (table structure settled)

## Issue: linkvan/linkvan-api#131 · Frontend: linkvanproject/linkvan-web#67

## Decision summary

- **Additive only.** `facilities.phone` keeps its current behaviour: same value, same admin field, same
  API field, same sync write. The backfill only reads it; nothing in this feature rewrites or removes
  it. Removal is a future decision outside this design.
- The legacy value is stored **verbatim**: no writer override and no parsing on that path (only the
  existing `clean_data` squish). Parsing exists solely to populate `phones`.
- New table `facility_phones`, one row per number, ordered by `position`.
- The stored `number` is **what the admin typed**. No E.164 column, no parsed national number, no
  letter→digit conversion, no country inference from the digits.
- `country_code` is an **explicit form field** (digits, default `"1"`). The country is structured data;
  it is never mixed into `number`.
- `extension` and `notes` are **free-text attributes** like any other metadata. The extension is
  display-only and never part of the `tel:` URI.
- `e164` is **derived at read time** for the `tel:` link, and is `nil` when the input cannot be trusted.
- Letters in the number itself (vanity spellings) are **not supported** for new input and are not
  copied; a trailing `ext` marker is split into `extension`, not treated as part of the number.
- Backfill **reads** `facilities.phone` and copies only perfect matches; everything else stays where it
  is. Nothing is rewritten or discarded.
- The admin review page is a helper for adding structured numbers where the legacy value was not copied.
  It never modifies `facilities.phone`.
- Primary is **derived**: `position` 0. There is no `primary` boolean.
- Rollout is one backend deploy: table + backfill + API + admin card + review page. `phone` is unchanged
  throughout, and #67 starts consuming `phones` when it is ready.

## Goal

Let a facility have many phone numbers, each with a number and free-text notes, without breaking the
current JSON API or the admin UI, and without a data-cleansing campaign blocking the deploy.

## Current State

- `facilities.phone` is one nullable `string` ([db/schema.rb:87](../../../db/schema.rb:87)), free text, no format validation.
- Admin edits it as a single field in [app/views/admin/facilities/_form_card_details.html.erb:24](../../../app/views/admin/facilities/_form_card_details.html.erb:24);
  permitted as a scalar in [app/controllers/admin/facilities_controller.rb:150](../../../app/controllers/admin/facilities_controller.rb:150).
- The API exposes it through `FacilitySerializer`: complete payloads serialize
  `Facility.attribute_names - %w[website]` ([app/services/facility_serializer.rb:34](../../../app/services/facility_serializer.rb:34));
  list payloads use the fixed `NON_COMPLETE_ATTRIBUTES` list ([app/services/facility_serializer.rb:6](../../../app/services/facility_serializer.rb:6)).
- Other consumers of the column: `Facilities::CsvExporter` (CSV "Phone"), `External::VancouverCity::FacilityBuilder`
  (assigns `phone:` on sync), and the facility show component
  ([app/components/facilities/show_component/details_card_component.html.erb:67](../../../app/components/facilities/show_component/details_card_component.html.erb:67)).
- `Facility` squishes values in `before_validation :clean_data` ([app/models/facility.rb:158](../../../app/models/facility.rb:158)).

### Repo facts that constrain the design

1. **`facilities.id` is `serial` (integer), not bigint.** Declare the FK column as `integer`
   (`t.references` defaults to bigint). `facility_services`/`facility_welcomes` store bigint FKs to
   integer PKs — don't copy that.
2. **Complete API payloads are attribute-driven.** A physical column on `facilities` appears in the API
   automatically unless excluded. New data should live in its own table, so nothing leaks by accident.
3. **`with_associations`** ([app/models/facility.rb:46](../../../app/models/facility.rb:46)) is shared by admin index/export, the API
   index, and the Vancouver syncer. Adding `:phones` there taxes the public list endpoint, which never
   serializes phones.
4. **Admin child resources already have a pattern**: nested controller per child (`facility_services`,
   `facility_welcomes`) rendered on the facility show page. There is no `accepts_nested_attributes_for`
   anywhere yet.
5. **The public API is unauthenticated** with CORS `*`; changes must be additive.
6. **Turbo + Stimulus + importmap** are installed, so row add/remove/reorder is cheap.
7. **No phone-parsing gem is present — and this design does not need one.**
8. **`db:migrate` runs in the Heroku release phase** ([AGENTS.md](../../../AGENTS.md)), so bulk backfills belong in a task,
   not a migration.

## Design A — Dedicated `facility_phones` table (chosen)

### Schema

```ruby
# db/migrate/XXXXXXXXXXXXXX_create_facility_phones.rb
class CreateFacilityPhones < ActiveRecord::Migration[8.1]
  def change
    create_table :facility_phones do |t|
      t.integer :facility_id,  null: false
      t.string  :country_code, limit: 3,  null: false, default: "1"  # digits only, no "+"
      t.string  :number,       limit: 64, null: false                # exactly what was typed
      t.string  :extension,    limit: 20                             # free text, display only
      t.text    :notes
      t.integer :position,     null: false, default: 0
      t.timestamps
    end

    add_index :facility_phones, %i[facility_id position]
    add_foreign_key :facility_phones, :facilities, on_delete: :cascade

    add_check_constraint :facility_phones, "position >= 0",
                         name: "facility_phones_position_non_negative"
    add_check_constraint :facility_phones, "btrim(number) <> ''",
                         name: "facility_phones_number_present"
    add_check_constraint :facility_phones, "country_code ~ '^[1-9][0-9]{0,2}$'",
                         name: "facility_phones_country_code_digits"
  end
end
```

Column roles:

| Column | Role | Notes |
|---|---|---|
| `facility_id` | owner | `integer`, FK `on_delete: :cascade` |
| `country_code` | form field | digits, no `+`, default `"1"`; the `+` belongs to the derived URI |
| `number` | display/dial value | verbatim, squished; format and completeness validated by the model |
| `extension` | attribute | free text; not dialled, not in the URI |
| `notes` | attribute | free text |
| `position` | order | 0-based; the first ordered row by `(position, id)` is the primary (position 0 in the normal case) |

All application writes go through the model: `create!` in the backfill, `save`/`update` in the
controllers, `save!` in the sync, and `update!` in `make_primary`. There is no `insert_all` or
`update_columns` path in this feature.

Deliberately **not** stored: normalized E.164, parsed national number, vanity spelling, label/kind,
soft-delete/audit. No unique index: two rows with the same digits are a data-quality issue, not an
invariant this issue asks for. `(facility_id, position)` also covers the FK lookup, so no separate
`facility_id` index is needed.

### Model

```ruby
# app/models/facility_phone.rb
class FacilityPhone < ApplicationRecord
  NUMBER_FORMAT = /\A[0-9()\-.\s]+\z/   # digits and the usual visual separators; no letters, no "+"
  COUNTRY_CODE_FORMAT = /\A[1-9][0-9]{0,2}\z/
  MAX_NUMBER_LENGTH = 64

  belongs_to :facility, inverse_of: :phones, touch: true

  attribute :country_code, default: "1"

  normalizes :number, with: ->(value) { value&.squish }

  validates :number, presence: true, length: { maximum: MAX_NUMBER_LENGTH }
  validates :number, format: { with: NUMBER_FORMAT, message: "is not a phone number" }
  validates :country_code, presence: true, format: { with: COUNTRY_CODE_FORMAT }
  validates :extension, length: { maximum: 20 }
  validates :position, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validate :number_must_be_complete, if: -> { number.present? && number.match?(NUMBER_FORMAT) }

  scope :ordered, -> { order(:position, :id) }

  def e164 = PhoneNumbers.e164(country_code, number)   # nil when not trustworthy

  def formatted = PhoneNumbers.format(country_code, number)

  private

  def number_must_be_complete
    return if e164.present?

    errors.add(:number, "must be a complete phone number")
  end
end
```

```ruby
# app/models/facility.rb (additions)
has_many :phones, -> { ordered }, class_name: "FacilityPhone",
         dependent: :destroy, inverse_of: :facility, autosave: true
```

`facilities.phone`, `Facility#phone`, `clean_data` and the facility edit form are untouched by this
feature. There is no `phone=` override: the column stores whatever is assigned, and parsing never flows
back into it.

`PhoneNumbers` is deliberately tiny — a small helper, not a parser:

```ruby
# app/models/phone_numbers.rb (or lib/)
module PhoneNumbers
  DEFAULT_COUNTRY_CODE = "1"
  EXTENSION_SUFFIX = /\s*(?:ext\.?|extension|x|#)\s*([0-9]{1,10})\z/i

  module_function

  # "+16045550100" => ["1", "6045550100"]; anything without a leading "+" keeps the default.
  def split_country(value, default: DEFAULT_COUNTRY_CODE)
    str = value.to_s.squish
    return [default, str] unless str.start_with?("+")

    # Any +1 number is NANP; strip the country code and an optional first separator.
    return ["1", str.sub(/\A\+\s*1[\s.-]*/, "").squish] if str.match?(/\A\+\s*1/)

    match = str.match(/\A\+\s*([1-9][0-9]{0,2})[\s(.-]?(.*)\z/m)
    match ? [match[1], match[2].squish] : [default, str]
  end

  # [parts, nil] when the value needs no interpretation, [nil, reason] otherwise.
  def migrate_with_reason(value)
    str = value.to_s.squish
    return [nil, :blank] if str.blank?

    country_code, rest = split_country(str)
    return [nil, :country] unless country_code == "1"

    rest = rest.squish
    extension = nil
    if (match = rest.match(EXTENSION_SUFFIX))
      extension = match[1]
      rest = match.pre_match.squish
    end

    return [nil, :charset] if rest.length > FacilityPhone::MAX_NUMBER_LENGTH

    return [nil, :charset] unless rest.match?(FacilityPhone::NUMBER_FORMAT)

    digits = rest.gsub(/[^0-9]/, "")
    digits = digits[1..] if digits.length == 11 && digits.start_with?("1")
    return [nil, :digits] unless digits.length == 10

    [{ country_code: country_code, number: rest, extension: extension }, nil]
  end

  def migrate(value) = migrate_with_reason(value).first

  # 604-555-0100 for NANP; "+44 20 7946 0018" for other countries.
  def format(country_code, number)
    value = number.to_s
    digits = value.gsub(/[^0-9]/, "")
    return value if digits.empty?

    return "+#{country_code} #{value}" unless country_code == "1"

    digits = digits[1..] if digits.length == 11 && digits.start_with?("1")
    return value unless digits.length == 10

    "#{digits[0, 3]}-#{digits[3, 3]}-#{digits[6, 4]}"
  end

  def e164(country_code, number)
    return nil unless number.to_s.match?(FacilityPhone::NUMBER_FORMAT)

    digits = number.gsub(/[^0-9]/, "")
    # A pasted leading trunk/country "1" is tolerated for NANP.
    digits = digits[1..] if country_code == "1" && digits.length == 11 && digits.start_with?("1")
    return nil unless plausible?(country_code, digits)

    "+#{country_code}#{digits}"
  end

  def plausible?(country_code, digits)
    country_code == "1" ? digits.length == 10 : digits.length.between?(4, 14)
  end
end
```

In practice, "perfectly match" means three things: no country or `+1`; digits and separators only
(space, `-`, `.`, `(`, `)`); and exactly 10 digits after removing separators. A trailing extension is
split off first.

| `facilities.phone` | Migrated? | Stored as |
|---|---|---|
| `604-555-0100`, `(604) 555-0100`, `604.555.0100`, `6045550100` | yes | `number`, no extension |
| `+1 604 555 0100`, `1-604-555-0100` | yes | `number`, no extension |
| `604-555-0100 ext 214`, `604-555-0100x214`, `(604) 555-0100 ext. 214` | yes | `number = "604-555-0100"`, `extension = "214"` |
| `1-800-FLOWERS` | no | letters are not interpreted |
| `555-0100` | no | 7 digits, no area code |
| `123`, `N/A` | no | not a phone number |
| `+44 20 7946 0018` | no | non-`+1` plan |
| blank | no row | nothing to migrate |

Every migrated row therefore has a working `e164`. Extensions are the one thing the script splits,
because a trailing `ext`/`x`/`#` followed by digits is unambiguous. Anything else that needs a human
decision — a missing area code, a foreign plan, a vanity spelling — stays in the review queue.

Consequences:

- `number` is never rewritten. The admin sees what they typed on the next edit.
- New input with letters fails validation with "is not a phone number"; an incomplete number (for
  example a 3-digit or 7-digit local) fails with "must be a complete phone number".
- Values that don't match `migrate` are **not** copied into the table; they stay in
  `facilities.phone` and the facility has no `phones` entries until an admin adds one through the new UI.
- Migrated rows always have an `e164`; anything left behind has no link, which is exactly the review
  signal.
- If letters are supported later, it is a read-time change (add T9 mapping in `e164`) plus relaxing the
  format validation — no migration.

### External sync

The sync keeps assigning `phone:` exactly as today, with the raw mapped string — no parsing on that
path, and no change to the rest of the sync pipeline. Separately, it resolves the same string with
`PhoneNumbers.migrate` and creates or updates the **position-0** row:

```ruby
facility.assign_attributes(phone: mapper.phone)          # unchanged, raw

if (parts = PhoneNumbers.migrate(mapper.phone))
  primary = facility.phones.detect { |phone| phone.position == 0 } || facility.phones.build(position: 0)
  primary.assign_attributes(parts)
else
  Rails.logger.warn("vancouver sync phone unmigratable ...")
end
```

A value that does not migrate is logged and skipped for `phones`, but the raw value is still in
`phone`. If the facility already had a structured primary, that row is left as-is (the last resolvable
value); the review helper only lists facilities with no rows. Parsed parts never flow back into
`phone`.

### Admin UI

**Phones card on the facility view.** The facility show page gets a "Phones" card in the right-hand
column, alongside Services and Welcomes:

- A list ordered by `(position, id)` displays each number in its formatted shape (NANP
  `604-555-0100`, others `+44 …`), with the extension beside it and notes on their own line. The number
  is a `tel:` link built from `e164`; when `e164` is nil it is plain text. The first ordered row is the
  primary and shows a filled star; other rows show an outlined star button that promotes them, plus
  **Edit** and **Remove** icons on the same line as the notes.
- The card header has an **Add Phone** button. Add and edit open a `Shared::ModalCardComponent` with
  country select (default `+1`, stores digits), number, extension and notes. The same modal pattern as
  the services notes editor.
- `Admin::FacilityPhonesController` with `create` / `update` / `destroy` / `make_primary`, nested under
  `resources :facilities` in [config/routes.rb](../../../config/routes.rb). `create` appends
  (`position = max + 1`); `make_primary` moves the row to 0 and shifts the rest in one transaction.
- The existing single `phone` field stays in the facility edit form, unchanged. The card is purely
  additive: a facility can have a legacy `phone`, structured phones, or both.
- The Details card shows the first ordered structured phone (by `(position, id)`), falling back to the
  legacy `phone` only when the facility has no structured rows. The legacy value is never presented as
  the primary once a structured list exists.

**Tools card.** The admin Tools page has a **Backfill Facility Phones** card with Preview (dry run) and
Apply (confirmed). It shows migrated/skipped counts and the first 20 skipped samples, with a link to the
review helper. The legacy column is never written.

**Review helper.** A standalone page, deliberately separate from the facilities index:

- `GET /admin/phone_reviews` (`Admin::PhoneReviewsController#index`), linked from the admin navigation as
  **Phone Reviews**, lists kept facilities with a non-blank `phone` and no `facility_phones` row:
  `Facility.kept.where("btrim(coalesce(phone, '')) <> ''").where.missing(:phones)`.
- Columns: facility name (link to its show page), the legacy value, and an inline **Add phone** form
  (country + number + extension + notes) that posts to the phones controller with `return_to=phone_reviews`
  (whitelisted, not a free-form redirect).
- It only adds structured rows. It never reads from or writes to `facilities.phone`, so the column
  remains exactly as it is. Facilities with a junk legacy value can simply stay listed; there is no
  queue to drain. Unexpected sync values surface here, because the sync still writes `phone`.

### API contract

Complete payload only (`GET /api/facilities/:id`); list payloads are unchanged.

```json
{
  "id": 12,
  "phone": "604-555-0100",
  "phones": [
    { "id": 44, "number": "604-555-0100", "extension": "214", "e164": "+16045550100", "notes": "Reception" },
    { "id": 45, "number": "604-555-0199", "extension": null,    "e164": "+16045550199", "notes": "Bookings" }
  ]
}
```

- Array order is the display order, sorted by `(position, id)`; the first entry is the primary. `position`
  is not exposed.
- `number` is the stored value, so it may not be uniformly formatted. `e164` is the only field safe to
  put in an `href`.
- `phone` is the untouched legacy field and is **not** the primary. Consumers use `phones[0]` as the
  primary and fall back to `phone` only when `phones` is empty. For a sync-sourced facility `phone` stays
  populated (the sync still writes it) even when `phones` is empty because the mapped value did not
  resolve — that is how the admin finds it for review.
- `phones` is additive. #67 uses it when non-empty and `e164` for links. A backfilled row may drop the
  legacy `+1` from its `number` (the country lives in `country_code`), which is fine because `phone`
  still carries the original string.
- `id` is exposed for admin edits; public consumers can ignore it.

### Migration, backfill, rollback

1. DDL migration above — additive, reversible via `drop_table`, no table rewrite.
2. Backfill in a **service + admin Tools card**, not the migration:
   `Facilities::PhoneBackfill.call(dry_run: true)` reports counts and samples; the apply run inserts one
   row per kept facility where `PhoneNumbers.migrate(phone)` returns parts, using `create!` with the
   returned `number` and `extension`.
   - `migrate` lifts an explicit `+1`, splits a trailing `ext`/`x`/`#` + digits into `extension`, and
     keeps the rest verbatim.
   - `phone` is only read. The parsed parts go into `facility_phones` and are never written back to the
     legacy column.
   - Values with no result are **skipped and left untouched** in `facilities.phone`: letters/vanity,
     7-digit locals, blank-ish junk, and non-NANP numbers (we can't validate another country's plan
     without more knowledge than this design has).
   - Each skip is logged with facility id, value and a reason (charset / country / digit count) and
     counted in the summary, so the size of the review queue is known before the task ends.
   - Nothing is rewritten, truncated or discarded. Re-running only picks up facilities that still have a
     matchable `phone` and no phones row.
   - Batched with `in_batches(of: 1_000)`.
3. Nothing else changes: `facilities.phone`, the admin `phone` field and `clean_data` are untouched. The
   sync keeps its `phone:` write and also writes `phones`.
4. Rollback: `drop_table`. No data in `facilities` changes.

### Performance and integrity

- 1–5 rows per facility: `includes(:phones)` is one extra query for a show request, and
  `(facility_id, position)` makes the ordered fetch an index scan.
- Do **not** add `:phones` to `with_associations`; add it only to the admin `load_facility` and the API
  `load_facility`. The CSV export is unchanged and keeps using the legacy column.
- Integrity is structural (FK, non-blank, country format, position) not semantic: duplicate numbers and
  odd formatting are allowed by design.
- Risks: `touch: true` means a phone edit re-sorts the admin list and the API's `updated_at` ordering.
  `make_primary` updates positions with validated saves in one transaction. The legacy `phone`
  and `phones` can disagree; both are kept during coexistence and #67 prefers `phones`.

### Trade-offs

**Wins**: row identity (edit/delete/reorder one number without rewriting a blob), real FK, no parser in
the write path (no legitimate input is rewritten), a feature that ships before the data is clean, and
patterns the repo already uses.

**Costs**: `number` formatting is not uniform across rows; no semantic dedupe or SQL search by phone; no
DB guarantee that a value is dialable. The backfill leaves 7-digit locals, non-`+1` numbers and vanity
spellings behind, so an admin re-enters those through the review helper. `facilities.phone` keeps living
alongside `phones` until a future decision removes it. All of this is acceptable for an admin-curated
directory and is additive to fix later (a derived `e164` column backfilled from `number`).

## Alternatives considered

### B — `jsonb` array on `facilities`

```ruby
add_column :facilities, :phones, :jsonb, null: false, default: []
add_check_constraint :facilities, "jsonb_typeof(phones) = 'array'"
```

Elements `{ number, extension, notes, position }`. Zero extra queries, but: every edit rewrites the
whole array (lost updates between two admins unless `lock_version` is added); no row identity, no FK,
no per-row audit; and because `FacilitySerializer` serializes `attribute_names`, the column auto-leaks
into the public API unless explicitly excluded. Best only if phones are a small display list edited as
a whole — not the case once notes and extensions exist.

### C — Shared polymorphic `phone_numbers`

```ruby
create_table :phone_numbers do |t|
  t.string  :owner_type, null: false
  t.integer :owner_id,   null: false
  t.string  :country_code, limit: 3, null: false
  t.string  :number, limit: 64, null: false
  t.text    :notes
  t.integer :position, null: false, default: 0
  t.timestamps
end
add_index :phone_numbers, %i[owner_type owner_id position]
```

One table for facilities, users, zones. Costs without a second consumer: no FK is possible on a
polymorphic owner (orphan rows), `owner_id` must be `integer` to match today's PKs and locks the design
if a bigint-PK owner appears, `label`/`notes` become the union of every owner's semantics, and it invites
folding `users.phone_number` in — a Devise-adjacent migration for zero product value. Revisit only when
3+ owner types need the same UI and API.

### D — Dedicated table plus shared behavior

Same data structure as A, with `PhoneNumbers` and a small `HasPhoneNumbers` concern (ordered scope,
primary accessor, position sequencing) shared with a future `UserPhone`, and a stable API phone object
shape (`id`, `number`, `extension`, `e164`, `notes`) that a future shared table could emit unchanged.
Upgrade path later: rename the table, add `owner_type`, backfill, swap the association — no API or
frontend change. This is what A already does at the code level, minus the concern; adding the concern
is optional.

## Comparison

| Criterion | A: `facility_phones` | B: `jsonb` on facilities | C: polymorphic | D: A + shared behavior |
|---|---|---|---|---|
| DB integrity | FK + shape checks | Array shape only | No FK, app-level only | Same as A |
| Partial edits / concurrency | Row-level, safe | Whole-array rewrite, lost updates | Row-level, safe | Row-level, safe |
| Ordering | `position`, 0 = primary | Array order | `position` | `position` |
| Admin UI effort | Medium, matches repo pattern | Medium, custom error mapping | High, per-owner glue | Medium |
| API back-compat | Additive, curated | Auto-leaks unless excluded | Per-owner serializers anyway | Additive, curated |
| N+1 / query cost | 1 extra query, easy eager load | Zero extra queries | 1 extra query | 1 extra query |
| Backfill / rollback | Strict-match task; drop table | One `UPDATE`; drop column | A + owner backfill | Strict-match task; drop table |
| Semantics enforced | Shape only | Shape only | Shape only | Shape only |
| Reuse beyond facilities | None (by design) | None | Built in, unused | Behavior yes, table later |
| Complexity now | Low | Low | High | Low |
| Testability | Very good | Value-object tests only | Good but more wiring | Very good |

## Recommendation: A

1. **Row identity is the deciding factor.** Notes, extension and reorder are per-number operations; only
   a table gives them without rewriting a blob or adding optimistic locking.
2. **No parser means no false rejections.** Conversion was solving problems this issue doesn't have
   (search, dedupe, international dialling) at the cost of rejecting legitimate input and rewriting what
   the admin typed. `e164` is derived only for the link, and returns `nil` instead of guessing.
3. **The new feature ships regardless of data quality.** Only perfect matches are copied; everything else
   stays in the column and can be added later through the review helper. Nothing is blocked on cleanup.
4. **It matches the codebase.** Nested child controllers, `dependent: :destroy`, `includes`, and
   `Discardable` conventions apply unchanged; reviewers can compare it to `facility_services`.
5. **It stays small.** Six data columns, no derived E.164, no vanity, no kind, no soft delete.
   Everything deferred is an additive migration.

## Rollout (one deploy)

1. `create_facility_phones`.
2. `Facility` association (`has_many :phones`). `phone` and everything that reads or writes it are
   untouched.
3. `FacilitySerializer` adds the curated `phones` array; `phone` is unchanged.
4. Admin: phones card on the facility show page and the standalone review helper. The facility edit form
   keeps its single `phone` field.
5. Vancouver sync keeps its `phone:` write and also upserts the position-0 phone.
6. Backfill from **Admin → Tools → Backfill Facility Phones** (Preview, then Apply): one row per kept
   facility where
   `PhoneNumbers.migrate` returns parts. Verify: every inserted row derives an `e164`; skipped values are
   logged and counted and stay exactly where they are.
7. Nothing else changes: the CSV exporter still uses the legacy `Phone` column, and no code removes or
   rewrites `facilities.phone`.

A future decision can drop `facilities.phone` once #67 and the admins no longer need it; that is outside
this design and requires no changes here.

## Browser / `tel:` contract

The browser hands the URI to the OS dialer; it does not validate or format. What that means for the
frontend (#67):

- `e164` is the **only** thing that belongs in `href`, as `tel:+16045550100`. Never URL-encode it —
  `%2B` breaks dialling. A bare 10-digit href dials as if local to the visitor's device, which is wrong
  for a visitor from outside Canada.
- Render a link only when `e164` is present; otherwise show `number` as plain text (a 7-digit entry
  would otherwise dial a random local number).
- Do not put the extension in the URI. `;ext=` is broken in practice: Android mis-dials it as
  tones/letters, iOS shows but ignores it. Show "ext. 214" as adjacent text.
- `#` in an href becomes a fragment; `*`/`#` dial strings must be percent-encoded if ever used.
- Desktop has no dialer: the click is a no-op or opens a registered app, so the number must remain
  visible/selectable next to the link.
- iOS auto-detects phone-looking text; #67 may want `<meta name="format-detection" content="telephone=no">`
  so it doesn't re-link or mangle the display string.

## Test plan

- Model: presence, length, letter rejection, incomplete-number rejection, extension/notes length,
  position validation, `ordered` scope, `e164` for 10-digit NANP, 11-digit with leading 1, `+1` input,
  non-NANP, 7-digit (`nil`), letters (`nil`), empty.
- Backfill: stubbing the parser to return an invalid number makes the service raise
  `ActiveRecord::RecordInvalid`, and a normal run creates only valid rows.
- Request/controller: `GET /api/facilities/:id` returns ordered `phones` and unchanged `phone`;
  `GET /api/facilities` payload is byte-compatible with today.
- Admin system spec: card render, add and edit; make-primary link offered for non-primary rows;
  review-page add removes the row and leaves the legacy value. The make-primary action itself is covered
  by the controller spec because it is a Turbo link.
- Review page: `/admin/phone_reviews` returns only facilities with a non-blank legacy `phone` and no
  phones; the inline add removes the row and leaves the legacy value untouched; an incomplete number is
  rejected and leaves the facility in the list.
- Service: `PhoneNumbers.migrate` returns the parts for `604-555-0100`, `(604) 555-0100`,
  `+1 604 555 0100`, `1-604-555-0100`, `6045550100`; returns `number` + `extension = "214"` for
  `604-555-0100 ext 214`, `604-555-0100x214`, `(604) 555-0100 ext. 214`; returns `nil` for
  `1-800-FLOWERS`, `555-1234`, `123`, `N/A`, `+44 20 7946 0018`, blank.
  `Facilities::PhoneBackfill` inserts only matches (with the extension), leaves the rest in
  `facilities.phone`, logs the skip reason, and is idempotent. Vancouver sync keeps `phone` raw and
  writes the position-0 phone; an unmigratable value leaves `phone` set and `phones` empty. A value like
  `604-555-0100 ext 214` leaves `phone` as `"604-555-0100 ext 214"` and creates a row with
  `number = "604-555-0100"`, `extension = "214"`.
- Factory: `factory :facility_phone` with a `:with_extension` trait. The facility factory is unchanged —
  `phone` is still the legacy column.

## Open questions

1. **The "perfect match" predicate** — confirm `PhoneNumbers.migrate`: allowed separators only, NANP `1`
   (or no explicit country), exactly 10 digits after dropping a leading `1`, and a trailing
   `ext`/`x`/`#` + digits split into `extension`. That leaves 7-digit locals, non-`+1` numbers and
   vanity spellings for review.
2. **Review helper** — confirm it stays a standalone `/admin/phone_reviews` page with no clearing
   action. It never touches `facilities.phone`, so facilities with a junk legacy value simply stay listed.
3. **Sync ownership** — sync writes the position-0 phone and overwrites it on each run. Keep that, or
   only fill the primary when the facility has none so admin edits survive?
4. **Kind/label** — deliberately deferred. Add `kind` (string, default `"main"`) only when #67 asks for a
   Fax/Bookings badge.
5. **Country list** — a curated constant (`1`, `44`, `61`, `49`, `33`, `86`, `81`, `91`, `52`, `64`, …)
   vs a countries table. Constant until an admin needs a code that isn't in it.
6. **Duplicates** — no unique index. Should the admin UI warn when the same `number` is added twice to
   one facility?
7. **Extension display** — "ext. 214" appended in Ruby, or left to the frontend? The API exposes
   `extension` separately either way.
8. **CSV** — left unchanged in this design (legacy `Phone` column). Add an `Other Phones` column now for
   consumers that want the structured numbers, or wait until ops ask?
9. **Primary** — the first ordered row by `(position, id)` is primary; position 0 is the normal case.
   Confirm no separate "main" flag is needed.
