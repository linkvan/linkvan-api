# frozen_string_literal: true

namespace :facilities do
  namespace :phones do
    desc "Copy perfect facility phone values into facility_phones (DRY_RUN=false to apply)"
    task backfill: :environment do
      dry_run = ENV.fetch("DRY_RUN", "true") != "false"
      result = Facilities::PhoneBackfill.call(dry_run: dry_run)
      data = result.data

      puts "facility_phones backfill (#{dry_run ? 'dry run' : 'applied'})"
      puts "  migrated: #{data[:migrated_count]}"
      puts "  skipped:  #{data[:skipped_count]}"

      next if data[:skipped_samples].blank?

      puts "  samples:"
      data[:skipped_samples].each do |sample|
        puts "    facility_id=#{sample[:id]} phone=#{sample[:phone].inspect}"
      end
    end
  end
end
