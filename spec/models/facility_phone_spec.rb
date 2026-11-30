# frozen_string_literal: true

require "rails_helper"

RSpec.describe FacilityPhone, type: :model do
  subject(:phone) { build(:facility_phone) }

  it { expect(phone).to be_valid }

  describe "validations" do
    it { expect(phone).to validate_presence_of(:number) }
    it { expect(phone).to validate_presence_of(:country_code) }

    it "rejects letters in the number" do
      phone.number = "1-800-FLOWERS"
      expect(phone).not_to be_valid
      expect(phone.errors[:number]).to include("is not a phone number")
    end

    it "rejects a negative position" do
      phone.position = -1
      expect(phone).not_to be_valid
    end

    it "rejects an incomplete number" do
      phone.number = "234"

      expect(phone).not_to be_valid
      expect(phone.errors[:number]).to include("must be a complete phone number")
    end

    it "rejects a 7-digit local number" do
      phone.number = "555-1234"

      expect(phone).not_to be_valid
    end

    it "rejects a country code with a plus" do
      phone.country_code = "+1"
      expect(phone).not_to be_valid
    end
  end

  describe "normalization" do
    it "squishes the number" do
      phone.number = "  604-555-0100  "
      expect(phone.number).to eq("604-555-0100")
    end
  end

  describe "#e164" do
    it "builds a NANP number" do
      phone.assign_attributes(country_code: "1", number: "604-555-0100")
      expect(phone.e164).to eq("+16045550100")
    end

    it "tolerates a leading 1" do
      phone.assign_attributes(country_code: "1", number: "1-604-555-0100")
      expect(phone.e164).to eq("+16045550100")
    end

    it "returns nil for a 7-digit local number" do
      phone.assign_attributes(country_code: "1", number: "555-1234")
      expect(phone.e164).to be_nil
    end

    it "returns nil when letters are present" do
      phone.assign_attributes(country_code: "1", number: "1-800-FLOWERS")
      expect(phone.e164).to be_nil
    end

    it "builds a non-NANP number" do
      phone.assign_attributes(country_code: "44", number: "20 7946 0018")
      expect(phone.e164).to eq("+442079460018")
    end
  end

  describe "#formatted" do
    it "formats a NANP number" do
      phone.assign_attributes(country_code: "1", number: "604.555.0100")
      expect(phone.formatted).to eq("604-555-0100")
    end

    it "prefixes a non-NANP country code" do
      phone.assign_attributes(country_code: "44", number: "20 7946 0018")
      expect(phone.formatted).to eq("+44 20 7946 0018")
    end
  end

  describe "#display" do
    it "returns the formatted number" do
      phone.assign_attributes(country_code: "1", number: "604.555.0100")
      phone.extension = nil
      expect(phone.display).to eq("604-555-0100")
    end

    it "appends the extension" do
      phone.number = "604-555-0100"
      phone.extension = "214"
      expect(phone.display).to eq("604-555-0100 ext. 214")
    end
  end

  describe ".ordered" do
    let(:facility) { create(:facility) }

    it "orders by position then id" do
      second = create(:facility_phone, facility: facility, position: 1)
      first = create(:facility_phone, facility: facility, position: 0)

      expect(described_class.ordered.to_a).to eq([first, second])
    end
  end

  describe "database constraints" do
    it "rejects an incomplete number inserted around the model" do
      facility = create(:facility)

      expect do
        described_class.insert_all( # rubocop:disable Rails/SkipsModelValidations
          [
            {
              facility_id: facility.id,
              country_code: "1",
              number: "234",
              position: 0,
              created_at: Time.current,
              updated_at: Time.current
            }
          ]
        )
      end.to raise_error(ActiveRecord::StatementInvalid, /facility_phones_number_complete/)
    end
  end
end
