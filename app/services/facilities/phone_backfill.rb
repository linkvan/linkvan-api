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
      parts, reason = PhoneNumbers.migrate_with_reason(facility.phone)

      if parts
        migrate_facility(facility, parts)
      else
        skip_facility(facility, reason)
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
    Facility.kept.where("btrim(coalesce(phone, '')) <> ''").where.missing(:phones)
  end

  def migrate_facility(facility, parts)
    @migrated_count += 1
    return if dry_run

    FacilityPhone.create!(parts.merge(facility_id: facility.id, position: 0))
  end

  def skip_facility(facility, reason)
    @skipped_count += 1
    sample = { id: facility.id, phone: facility.phone, reason: reason }
    @skipped_samples << sample if skipped_samples.size < SAMPLE_LIMIT
    Rails.logger.warn(
      "facility_phone backfill skipped facility_id=#{facility.id} " \
      "phone=#{facility.phone.inspect} reason=#{reason}"
    )
  end
end
