# frozen_string_literal: true

require "rails_helper"

RSpec.describe Facilities::PhoneBackfill, type: :service do
  describe ".call" do
    let!(:matchable) { create(:facility, phone: "604-555-0100") }
    let!(:with_extension) { create(:facility, phone: "604-555-0199 ext 214") }
    let!(:unmatchable) { create(:facility, phone: "N/A") }
    let!(:blank) { create(:facility, phone: nil) }

    before do
      create(:facility, phone: "604-555-0111").tap { |facility| create(:facility_phone, facility: facility) }
    end

    it "creates rows for matchable values only" do
      expect { described_class.call }.to change(FacilityPhone, :count).by(2)
    end

    it "splits the extension" do
      described_class.call

      phone = with_extension.reload.phones.first
      expect(phone.number).to eq("604-555-0199")
      expect(phone.extension).to eq("214")
      expect(phone.position).to eq(0)
    end

    it "leaves the legacy phone untouched" do
      described_class.call

      expect(matchable.reload.phone).to eq("604-555-0100")
      expect(unmatchable.reload.phone).to eq("N/A")
    end

    it "does not create a row for a blank phone" do
      described_class.call

      expect(blank.reload.phones).to be_empty
    end

    it "skips discarded facilities" do
      discarded = create(:facility, phone: "604-555-0123")
      discarded.discard

      described_class.call

      expect(discarded.reload.phones).to be_empty
    end

    it "returns the counts and samples" do
      data = described_class.call.data

      expect(data[:migrated_count]).to eq(2)
      expect(data[:skipped_count]).to eq(1)
      expect(data[:skipped_samples].first).to include(id: unmatchable.id, phone: "N/A", reason: :charset)
    end

    it "does not write on a dry run" do
      expect { described_class.call(dry_run: true) }.not_to change(FacilityPhone, :count)
    end

    it "is idempotent" do
      described_class.call

      expect { described_class.call }.not_to change(FacilityPhone, :count)
    end

    it "creates only valid rows" do
      described_class.call

      expect(FacilityPhone.all).to all(be_valid)
    end

    it "does not bypass model validation" do
      allow(PhoneNumbers).to receive(:migrate_with_reason)
        .and_return([{ country_code: "1", number: "234", extension: nil }, nil])

      expect { described_class.call }.to raise_error(ActiveRecord::RecordInvalid)
    end

    it "logs skipped values" do
      allow(Rails.logger).to receive(:warn)

      described_class.call

      expect(Rails.logger).to have_received(:warn).with(/skipped facility_id=#{unmatchable.id}.*reason=charset/)
    end
  end
end
