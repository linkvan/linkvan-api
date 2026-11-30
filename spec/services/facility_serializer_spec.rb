require "rails_helper"

RSpec.shared_context "with the correct attributes" do
  facility_attribs = %i[id name phone lat long services schedule zone updated_at]

  # All included Facility atributes
  facility_attribs.each do |field|
    it { is_expected.to include(field) }
  end

  schedule_attribs = %i[schedule_monday schedule_tuesday schedule_wednesday schedule_thursday schedule_friday schedule_saturday schedule_sunday]

  schedule_attribs.each do |schedule_attr|
    it { expect(returned_data[:schedule]).to have_key(schedule_attr) }
  end

  describe "website" do
    before do
      facility.website = website
    end

    context "when protocol is missing" do
      let(:website) { "www.facility.com/path" }
      let(:expected_website) { "https://#{website}" }

      it { expect(returned_data[:website]).to eq(expected_website) }
    end

    context "when protocol is present" do
      let(:website) { "http://www.facility.com/path" }
      let(:expected_website) { website }

      it { expect(returned_data[:website]).to eq(expected_website) }
    end
  end
end

describe FacilitySerializer do
  let(:first_facility_service) { create(:facility_service, facility: facility) }
  let(:second_facility_service) { create(:facility_service, facility: facility) }

  let(:always_closed_facility) { create(:close_all_day_facility, :with_services) }
  let(:all_day_facility) { create(:open_all_day_facility, :with_services) }
  let(:now_open_facility) { create(:open_facility, :with_services) }
  let(:now_open2_facility) { create(:open_facility_with_2_time_slots) }

  describe "#call" do
    subject(:returned_data) { call.data }

    let(:call) { described_class.call(facility) }

    context "when complete" do
      subject(:returned_keys) { returned_data.stringify_keys.keys }

      let(:call) { described_class.call(facility, complete: true) }
      let(:facility) { now_open_facility }
      let(:expected_keys) { Facility.attribute_names + %w[schedule zone services welcomes phones] }

      it { expect(returned_keys.count).to eq(expected_keys.count) }
      it { is_expected.to match_array(expected_keys) }
    end

    context "with phones" do
      let(:facility) { create(:facility) }

      before do
        create(:facility_phone, facility: facility, number: "604-555-0100", extension: "214", notes: "Reception")
      end

      it "serializes the phone list" do
        expect(returned_data[:phones]).to contain_exactly(
          a_hash_including(
            number: "604-555-0100",
            extension: "214",
            e164: "+16045550100",
            notes: "Reception"
          )
        )
      end
    end

    context "with multiple phones" do
      let(:facility) { create(:facility) }

      before do
        create(:facility_phone, facility: facility, position: 1, number: "604-555-0199")
        create(:facility_phone, facility: facility, position: 0, number: "604-555-0100")
      end

      it "orders them by position" do
        expect(returned_data[:phones].pluck(:number))
          .to eq(%w[604-555-0100 604-555-0199])
      end
    end

    context "when not complete" do
      let(:call) { described_class.call(facility, complete: false) }
      let(:facility) { create(:facility) }

      it "does not include phones" do
        expect(returned_data).not_to have_key(:phones)
      end
    end

    context "when facility is always closed" do
      let(:facility) { always_closed_facility }

      it_behaves_like "with the correct attributes"

      it { expect(returned_data[:services].count).to eq(facility.services.count) }
    end

    context "when facility is always open" do
      let(:facility) { all_day_facility }

      it_behaves_like "with the correct attributes"

      it { expect(returned_data[:services].count).to eq(facility.services.count) }
    end

    context "when facility has time slots" do
      context "with 1 time slot" do
        let(:facility) { now_open_facility }

        it_behaves_like "with the correct attributes"

        it { expect(returned_data[:services].count).to eq(facility.services.count) }
      end

      context "with 2 time slots" do
        let(:facility) { now_open2_facility }

        it_behaves_like "with the correct attributes"
      end
    end
  end
end
