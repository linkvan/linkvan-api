# frozen_string_literal: true

require "rails_helper"
require_relative "../../support/shared_contexts/admin_authentication"

RSpec.describe "Facility phones", type: :system do
  include_context "with admin authentication"

  let!(:facility) { create(:facility, name: "Phone Test Facility", phone: nil) }
  let(:card_selector) { "#facility_phones_#{facility.id}" }

  it "shows the phones card" do
    visit admin_facility_path(facility)

    expect(page).to have_css(card_selector)
    expect(page).to have_content("Phones")
  end

  it "adds a phone number" do
    visit admin_facility_path(facility)

    within("#phone_modal_new", visible: :all) do
      fill_in "facility_phone[number]", with: "604-555-0100", visible: :all
      fill_in "facility_phone[extension]", with: "214", visible: :all
      click_button "Add", visible: :all
    end

    expect(page).to have_content("Phone added successfully")
    expect(page).to have_content("604-555-0100")
  end

  it "updates a phone number" do
    phone = create(:facility_phone, facility: facility, number: "604-555-0100")

    visit admin_facility_path(facility)

    within("#phone_modal_#{phone.id}", visible: :all) do
      fill_in "facility_phone[number]", with: "604-555-0199", visible: :all
      click_button "Save", visible: :all
    end

    expect(page).to have_content("Phone updated successfully")
    expect(facility.reload.phones.first.number).to eq("604-555-0199")
    expect(page).to have_content("604-555-0199")
  end

  it "shows the formatted number" do
    create(:facility_phone, facility: facility, number: "604.555.0100")

    visit admin_facility_path(facility)

    expect(page).to have_content("604-555-0100")
  end

  it "links the number for dialling" do
    create(:facility_phone, facility: facility, number: "604-555-0100")

    visit admin_facility_path(facility)

    expect(page).to have_link("604-555-0100", href: "tel:+16045550100")
  end

  it "rejects an incomplete number from the review helper" do
    facility.update!(phone: "555-1234")

    visit admin_phone_reviews_path

    within("#phone_review_form_#{facility.id}") do
      fill_in "Phone number", with: "234"
      click_button "Add"
    end

    expect(page).to have_content("Failed to add phone")
    expect(facility.reload.phones).to be_empty
  end

  it "shows the structured primary in the details card" do
    facility.update!(phone: "555-1234")
    create(:facility_phone, facility: facility, number: "604-555-0100")

    visit admin_facility_path(facility)

    expect(page).to have_link("604-555-0100", href: "tel:+16045550100")
    expect(page).to have_no_content("555-1234")
  end

  it "offers Make primary for a row that is not primary" do
    create(:facility_phone, facility: facility, position: 0)
    phone = create(:facility_phone, facility: facility, position: 1)

    visit admin_facility_path(facility)

    expect(page).to have_selector(
      "a[title='Make primary'][href='#{make_primary_admin_facility_phone_path(facility, phone)}'] i.far.fa-star"
    )
  end

  it "shows a filled star for the primary row" do
    create(:facility_phone, facility: facility, position: 0)

    visit admin_facility_path(facility)

    expect(page).to have_selector("i.fas.fa-star")
    expect(page).to have_no_selector("a[title='Make primary']")
  end

  it "treats the first row as primary even without position 0" do
    create(:facility_phone, facility: facility, position: 1)

    visit admin_facility_path(facility)

    expect(page).to have_selector("span[title='Primary phone'] i.fas.fa-star")
    expect(page).to have_no_selector("a[title='Make primary']")
  end

  it "wires the modal openers" do
    phone = create(:facility_phone, facility: facility)

    visit admin_facility_path(facility)

    expect(page).to have_selector("button[data-modal-id='phone_modal_new']")
    expect(page).to have_selector("#phone_modal_new")
    expect(page).to have_selector("button[data-modal-id='phone_modal_#{phone.id}']")
    expect(page).to have_selector("#phone_modal_#{phone.id}")
  end

  it "renders the review helper" do
    facility.update!(phone: "555-1234")

    visit admin_phone_reviews_path

    expect(page).to have_content("Phone review")
    expect(page).to have_content("555-1234")
    expect(page).to have_link("Phone Test Facility")
  end

  it "adds a number from the review helper and keeps the legacy value" do
    facility.update!(phone: "555-1234")

    visit admin_phone_reviews_path

    within("#phone_review_form_#{facility.id}") do
      fill_in "Phone number", with: "604-555-0100"
      fill_in "Notes", with: "From review"
      click_button "Add"
    end

    expect(page).to have_content("Phone added successfully")
    expect(page).to have_content("Nothing to review")
    expect(facility.reload.phone).to eq("555-1234")
    expect(facility.phones.first.notes).to eq("From review")
  end

  it "keeps each review form independent" do
    facility.update!(phone: "555-1234")
    other = create(:facility, name: "Other Review", phone: "555-0000")

    visit admin_phone_reviews_path

    within("#phone_review_form_#{facility.id}") do
      fill_in "Phone number", with: "604-555-0100"
      click_button "Add"
    end

    expect(facility.reload.phones.count).to eq(1)
    expect(other.reload.phones).to be_empty
  end
end
