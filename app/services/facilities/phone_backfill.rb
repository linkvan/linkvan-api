# frozen_string_literal: true

# Copies values from the legacy facilities.phone column into facility_phones.
# The legacy column is only read; it is never rewritten.
class Facilities::PhoneBackfill < ApplicationService
  SAMPLE_LIMIT = 20

  attr_reader :dry_run, :migrated_count, :skipped_count, :skipped_samples

  def initialize(dry_run: false)
    super()

    @dry_run = dry_run
    @migrated_count = 0
    @skipped_count = 0
    @skipped_samples = []
  end

  def call
    facilities.find_each do |facility|
      parts = PhoneNumbers.migrate(facility.phone)

      if parts
        migrate_facility(facility, parts)
      else
        skip_facility(facility)
      end
    end

    success(
      dry_run: dry_run,
      migrated_count: migrated_count,
      skipped_count: skipped_count,
      skipped_samples: skipped_samples
    )
  end

  def validate
    @errors = []
  end

  private

  def facilities
    Facility.where("btrim(coalesce(phone, '')) <> ''").where.missing(:phones)
  end

  def migrate_facility(facility, parts)
    @migrated_count += 1
    return if dry_run

    now = Time.current
    FacilityPhone.insert_all( # rubocop:disable Rails/SkipsModelValidations
      [
        {
          facility_id: facility.id,
          country_code: parts[:country_code],
          number: parts[:number],
          extension: parts[:extension],
          position: 0,
          created_at: now,
          updated_at: now
        }
      ]
    )
  end

  def skip_facility(facility)
    @skipped_count += 1
    @skipped_samples << { id: facility.id, phone: facility.phone } if skipped_samples.size < SAMPLE_LIMIT
    Rails.logger.warn(
      "facility_phone backfill skipped facility_id=#{facility.id} phone=#{facility.phone.inspect}"
    )
  end
end
