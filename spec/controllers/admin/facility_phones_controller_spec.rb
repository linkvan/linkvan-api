# frozen_string_literal: true

require "rails_helper"

RSpec.describe Admin::FacilityPhonesController do
  let(:admin_user) { create(:admin_user) }
  let(:facility) { create(:facility) }

  before do
    sign_in admin_user
  end

  describe "POST #create" do
    let(:params) do
      {
        facility_id: facility.id,
        facility_phone: {
          country_code: "1",
          number: "604-555-0100",
          extension: "214",
          notes: "Reception"
        }
      }
    end

    it "creates a phone" do
      expect { post :create, params: params }.to change(facility.phones, :count).by(1)
    end

    it "appends the phone at the end" do
      create(:facility_phone, facility: facility, position: 3)

      post :create, params: params

      expect(facility.phones.order(:position).last.position).to eq(4)
    end

    it "redirects to the facility" do
      post :create, params: params

      expect(response).to redirect_to(admin_facility_path(facility))
      expect(flash[:notice]).to include("added")
    end

    context "when returning to the review page" do
      it "redirects to the review page" do
        post :create, params: params.merge(return_to: "phone_reviews")

        expect(response).to redirect_to(admin_phone_reviews_path)
      end
    end

    context "when returning to the review page with invalid data" do
      it "redirects to the review page with an alert" do
        post :create, params: {
          facility_id: facility.id,
          return_to: "phone_reviews",
          facility_phone: { country_code: "1", number: "234" }
        }

        expect(response).to redirect_to(admin_phone_reviews_path)
        expect(flash[:alert]).to include("must be a complete phone number")
      end
    end

    context "with invalid data" do
      let(:params) do
        {
          facility_id: facility.id,
          facility_phone: { country_code: "1", number: "N/A" }
        }
      end

      it "does not create a phone" do
        expect { post :create, params: params }.not_to change(FacilityPhone, :count)
      end

      it "redirects with an alert" do
        post :create, params: params

        expect(response).to redirect_to(admin_facility_path(facility))
        expect(flash[:alert]).to include("Failed")
      end
    end

    context "with an incomplete number" do
      let(:params) do
        {
          facility_id: facility.id,
          facility_phone: { country_code: "1", number: "234" }
        }
      end

      it "does not create a phone" do
        expect { post :create, params: params }.not_to change(FacilityPhone, :count)
      end

      it "redirects with the completeness error" do
        post :create, params: params

        expect(flash[:alert]).to include("must be a complete phone number")
      end
    end
  end

  describe "PATCH #update" do
    let(:phone) { create(:facility_phone, facility: facility, number: "604-555-0100") }

    it "updates the phone" do
      patch :update, params: { facility_id: facility.id, id: phone.id, facility_phone: { number: "604-555-0199" } }

      expect(phone.reload.number).to eq("604-555-0199")
      expect(response).to redirect_to(admin_facility_path(facility))
    end

    it "rejects invalid data" do
      patch :update, params: { facility_id: facility.id, id: phone.id, facility_phone: { number: "N/A" } }

      expect(phone.reload.number).to eq("604-555-0100")
      expect(flash[:alert]).to include("Failed")
    end
  end

  describe "DELETE #destroy" do
    let!(:phone) { create(:facility_phone, facility: facility) }

    it "removes the phone" do
      expect do
        delete :destroy, params: { facility_id: facility.id, id: phone.id }
      end.to change(FacilityPhone, :count).by(-1)
    end

    it "redirects to the facility" do
      delete :destroy, params: { facility_id: facility.id, id: phone.id }

      expect(response).to redirect_to(admin_facility_path(facility))
    end
  end

  describe "PATCH #make_primary" do
    let!(:primary) { create(:facility_phone, facility: facility, position: 0) }
    let!(:other) { create(:facility_phone, facility: facility, position: 1) }
    let!(:third) { create(:facility_phone, facility: facility, position: 2) }

    it "moves the phone to the front and shifts the rest" do
      patch :make_primary, params: { facility_id: facility.id, id: third.id }

      expect(third.reload.position).to eq(0)
      expect(primary.reload.position).to eq(1)
      expect(other.reload.position).to eq(2)
      expect(response).to redirect_to(admin_facility_path(facility))
    end

    it "does nothing when the phone is already primary" do
      patch :make_primary, params: { facility_id: facility.id, id: primary.id }

      expect(primary.reload.position).to eq(0)
      expect(other.reload.position).to eq(1)
      expect(third.reload.position).to eq(2)
      expect(response).to redirect_to(admin_facility_path(facility))
    end
  end
end
