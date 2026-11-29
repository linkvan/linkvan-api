# frozen_string_literal: true

class Admin::PhoneReviewsController < Admin::BaseController
  def index
    @facilities = Facility.kept.where("btrim(coalesce(phone, '')) <> ''")
                          .where.missing(:phones)
                          .order(:name)
  end
end
