# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_11_30_030000) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "action_text_rich_texts", force: :cascade do |t|
    t.text "body"
    t.datetime "created_at", null: false
    t.string "name", null: false
    t.bigint "record_id", null: false
    t.string "record_type", null: false
    t.datetime "updated_at", null: false
    t.index ["record_type", "record_id", "name"], name: "index_action_text_rich_texts_uniqueness", unique: true
  end

  create_table "active_storage_attachments", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.datetime "created_at", precision: nil, null: false
    t.string "name", null: false
    t.bigint "record_id", null: false
    t.string "record_type", null: false
    t.index ["blob_id"], name: "index_active_storage_attachments_on_blob_id"
    t.index ["record_type", "record_id", "name", "blob_id"], name: "index_active_storage_attachments_uniqueness", unique: true
  end

  create_table "active_storage_blobs", force: :cascade do |t|
    t.bigint "byte_size", null: false
    t.string "checksum"
    t.string "content_type"
    t.datetime "created_at", precision: nil, null: false
    t.string "filename", null: false
    t.string "key", null: false
    t.text "metadata"
    t.string "service_name", null: false
    t.index ["key"], name: "index_active_storage_blobs_on_key", unique: true
  end

  create_table "active_storage_variant_records", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.string "variation_digest", null: false
    t.index ["blob_id", "variation_digest"], name: "index_active_storage_variant_records_uniqueness", unique: true
  end

  create_table "alerts", id: :serial, force: :cascade do |t|
    t.boolean "active"
    t.datetime "created_at", precision: nil, null: false
    t.string "title"
    t.datetime "updated_at", precision: nil, null: false
  end

  create_table "events", force: :cascade do |t|
    t.string "action_name", null: false
    t.string "controller_name", null: false
    t.datetime "created_at", null: false
    t.decimal "lat"
    t.decimal "long"
    t.string "request_ip"
    t.jsonb "request_params"
    t.string "request_url", null: false
    t.string "request_user_agent"
    t.datetime "updated_at", null: false
    t.bigint "visit_id", null: false
    t.index ["visit_id"], name: "index_events_on_visit_id"
  end

  create_table "facilities", id: :serial, force: :cascade do |t|
    t.string "address"
    t.datetime "created_at", precision: nil
    t.datetime "deleted_at"
    t.string "discard_reason"
    t.string "external_id"
    t.decimal "lat"
    t.decimal "long"
    t.string "name"
    t.text "notes"
    t.string "phone"
    t.datetime "updated_at", precision: nil
    t.integer "user_id"
    t.boolean "verified", default: false
    t.string "website"
    t.integer "zone_id"
    t.index ["external_id"], name: "index_facilities_on_external_id", unique: true, where: "(external_id IS NOT NULL)"
    t.index ["user_id"], name: "index_facilities_on_user_id"
    t.index ["zone_id"], name: "index_facilities_on_zone_id"
  end

  create_table "facility_phones", force: :cascade do |t|
    t.integer "facility_id", null: false
    t.string "country_code", limit: 3, default: "1", null: false
    t.string "number", limit: 64, null: false
    t.string "extension", limit: 20
    t.text "notes"
    t.integer "position", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["facility_id", "position"], name: "index_facility_phones_on_facility_id_and_position"
    t.check_constraint "\"position\" >= 0", name: "facility_phones_position_non_negative"
    t.check_constraint "btrim(number::text) <> ''::text", name: "facility_phones_number_present"
    t.check_constraint "country_code::text ~ '^[1-9][0-9]{0,2}$'::text", name: "facility_phones_country_code_digits"
    t.check_constraint "number::text ~ '^[0-9() .-]+$'::text AND (country_code::text = '1'::text AND (length(regexp_replace(number::text, '[^0-9]'::text, ''::text, 'g'::text)) = 10 OR length(regexp_replace(number::text, '[^0-9]'::text, ''::text, 'g'::text)) = 11 AND \"left\"(regexp_replace(number::text, '[^0-9]'::text, ''::text, 'g'::text), 1) = '1'::text) OR country_code::text <> '1'::text AND length(regexp_replace(number::text, '[^0-9]'::text, ''::text, 'g'::text)) >= 4 AND length(regexp_replace(number::text, '[^0-9]'::text, ''::text, 'g'::text)) <= 14)", name: "facility_phones_number_complete"
  end

  create_table "facility_schedules", force: :cascade do |t|
    t.boolean "closed_all_day", default: false, null: false
    t.datetime "created_at", null: false
    t.bigint "facility_id"
    t.boolean "open_all_day", default: false, null: false
    t.datetime "updated_at", null: false
    t.string "week_day", null: false
    t.index ["facility_id", "week_day"], name: "index_facility_schedules_on_facility_id_and_week_day", unique: true
    t.index ["facility_id"], name: "index_facility_schedules_on_facility_id"
  end

  create_table "facility_services", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "facility_id", null: false
    t.text "note"
    t.bigint "service_id", null: false
    t.datetime "updated_at", null: false
    t.index ["facility_id", "service_id"], name: "index_facility_services_on_facility_id_and_service_id", unique: true
    t.index ["facility_id"], name: "index_facility_services_on_facility_id"
    t.index ["service_id"], name: "index_facility_services_on_service_id"
  end

  create_table "facility_time_slots", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "facility_schedule_id"
    t.integer "from_hour", null: false
    t.integer "from_min", null: false
    t.integer "to_hour", null: false
    t.integer "to_min", null: false
    t.datetime "updated_at", null: false
    t.index ["facility_schedule_id"], name: "index_facility_time_slots_on_facility_schedule_id"
  end

  create_table "facility_welcomes", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "customer", null: false
    t.bigint "facility_id", null: false
    t.datetime "updated_at", null: false
    t.index ["facility_id", "customer"], name: "index_facility_welcomes_on_facility_id_and_customer", unique: true
    t.index ["facility_id"], name: "index_facility_welcomes_on_facility_id"
  end

  create_table "impressions", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "event_id", null: false
    t.bigint "impressionable_id", null: false
    t.string "impressionable_type", null: false
    t.datetime "updated_at", null: false
    t.index ["event_id", "impressionable_type", "impressionable_id"], name: "uk_index_impressions_on_event_and_impressionable", unique: true
    t.index ["event_id"], name: "index_impressions_on_event_id"
    t.index ["impressionable_type", "impressionable_id"], name: "index_impressions_on_impressionable"
  end

  create_table "notices", id: :serial, force: :cascade do |t|
    t.datetime "created_at", precision: nil, null: false
    t.string "notice_type"
    t.boolean "published"
    t.string "slug"
    t.string "title"
    t.datetime "updated_at", precision: nil, null: false
    t.index ["slug"], name: "index_notices_on_slug", unique: true
  end

  create_table "old_analytics", id: :serial, force: :cascade do |t|
    t.string "cookieID"
    t.boolean "dirClicked", default: false
    t.string "dirType"
    t.decimal "facility"
    t.decimal "lat", null: false
    t.decimal "long", null: false
    t.string "service", null: false
    t.string "sessionID"
    t.datetime "time", precision: nil
  end

  create_table "old_impressions", id: :serial, force: :cascade do |t|
    t.string "action_name"
    t.string "controller_name"
    t.datetime "created_at", precision: nil
    t.integer "impressionable_id"
    t.string "impressionable_type"
    t.string "ip_address"
    t.text "message"
    t.text "referrer"
    t.string "request_hash"
    t.string "session_hash"
    t.datetime "updated_at", precision: nil
    t.integer "user_id"
    t.string "view_name"
    t.index ["controller_name", "action_name", "ip_address"], name: "controlleraction_ip_index"
    t.index ["controller_name", "action_name", "request_hash"], name: "controlleraction_request_index"
    t.index ["controller_name", "action_name", "session_hash"], name: "controlleraction_session_index"
    t.index ["impressionable_type", "impressionable_id", "ip_address"], name: "poly_ip_index"
    t.index ["impressionable_type", "impressionable_id", "request_hash"], name: "poly_request_index"
    t.index ["impressionable_type", "impressionable_id", "session_hash"], name: "poly_session_index"
    t.index ["impressionable_type", "message", "impressionable_id"], name: "impressionable_type_message_index"
    t.index ["user_id"], name: "index_old_impressions_on_user_id"
  end

  create_table "old_listed_options", id: :serial, force: :cascade do |t|
    t.integer "analytic_id"
    t.string "facility", null: false
    t.decimal "position", null: false
    t.string "sessionID", null: false
    t.datetime "time", precision: nil, null: false
    t.decimal "total", null: false
    t.index ["analytic_id"], name: "index_old_listed_options_on_analytic_id"
  end

  create_table "services", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "key", null: false
    t.string "name", null: false
    t.datetime "updated_at", null: false
    t.index ["key"], name: "index_services_on_key", unique: true
    t.index ["name"], name: "index_services_on_name", unique: true
  end

  create_table "statuses", id: :serial, force: :cascade do |t|
    t.string "changetype"
    t.datetime "created_at", precision: nil, null: false
    t.integer "fid"
    t.datetime "updated_at", precision: nil, null: false
  end

  create_table "users", id: :serial, force: :cascade do |t|
    t.boolean "activation_email_sent", default: false
    t.boolean "admin", default: false
    t.datetime "created_at", precision: nil
    t.string "email", default: "", null: false
    t.string "encrypted_password", default: "", null: false
    t.string "name"
    t.string "organization"
    t.string "phone_number"
    t.datetime "remember_created_at", precision: nil
    t.datetime "reset_password_sent_at", precision: nil
    t.string "reset_password_token"
    t.datetime "updated_at", precision: nil
    t.boolean "verified", default: false
    t.index ["email"], name: "index_users_on_email", unique: true
    t.index ["reset_password_token"], name: "index_users_on_reset_password_token", unique: true
  end

  create_table "users_zones", id: false, force: :cascade do |t|
    t.integer "user_id", null: false
    t.integer "zone_id", null: false
    t.index ["user_id", "zone_id"], name: "index_users_zones_on_user_id_and_zone_id"
    t.index ["zone_id", "user_id"], name: "index_users_zones_on_zone_id_and_user_id"
  end

  create_table "visits", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.decimal "lat"
    t.decimal "long"
    t.string "session_id", null: false
    t.datetime "updated_at", null: false
    t.string "uuid", null: false
    t.index ["session_id"], name: "index_visits_on_session_id"
    t.index ["uuid", "session_id"], name: "index_visits_on_uuid_and_session_id", unique: true
    t.index ["uuid"], name: "index_visits_on_uuid"
  end

  create_table "zones", id: :serial, force: :cascade do |t|
    t.datetime "created_at", precision: nil, null: false
    t.text "description"
    t.string "name", null: false
    t.datetime "updated_at", precision: nil, null: false
  end

  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "facilities", "zones"
  add_foreign_key "facility_phones", "facilities", on_delete: :cascade
  add_foreign_key "facility_services", "facilities"
  add_foreign_key "facility_services", "services"
  add_foreign_key "facility_welcomes", "facilities"
end
