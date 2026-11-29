# frozen_string_literal: true

require "rails_helper"

RSpec.describe Admin::PhoneReviewsController do
  let(:admin_user) { create(:admin_user) }

  before do
    sign_in admin_user
  end

  describe "GET #index" do
    let!(:needs_review) { create(:facility, phone: "555-1234") }

    before do
      create(:facility, phone: "604-555-0100").tap { |facility| create(:facility_phone, facility: facility) }
      create(:facility, phone: nil)
    end

    it "lists only facilities with a legacy phone and no structured phones" do
      get :index

      expect(assigns(:facilities)).to contain_exactly(needs_review)
      expect(response).to have_http_status(:success)
    end

    it "excludes discarded facilities" do
      discarded = create(:facility, phone: "555-1234")
      discarded.discard

      get :index

      expect(assigns(:facilities)).not_to include(discarded)
    end
  end
end
