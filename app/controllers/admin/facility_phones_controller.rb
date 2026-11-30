# frozen_string_literal: true

class Admin::FacilityPhonesController < Admin::BaseController
  before_action :load_facility
  before_action :load_phone, only: %i[update destroy make_primary]

  def create
    @phone = @facility.phones.new(phone_params)
    @phone.position = next_position

    if @phone.save
      redirect_after success_message("added")
    else
      redirect_after error_message("add"), type: :alert
    end
  end

  def update
    if @phone.update(phone_params)
      redirect_after success_message("updated")
    else
      redirect_after error_message("update"), type: :alert
    end
  end

  def destroy
    if @phone.destroy
      redirect_after success_message("removed")
    else
      redirect_after error_message("remove"), type: :alert
    end
  end

  def make_primary
    already_primary = "Phone #{@phone.number} is already the primary number for #{@facility.name}."
    return redirect_after(already_primary) if @phone == @facility.phones.first

    FacilityPhone.transaction do
      @phone.update!(position: 0)

      @facility.phones.where.not(id: @phone.id).ordered.each_with_index do |phone, index|
        phone.update!(position: index + 1)
      end
    end

    redirect_after "Phone #{@phone.number} is now the primary number for #{@facility.name}."
  end

  private

  def load_facility
    @facility = Facility.find(params[:facility_id])
  end

  def load_phone
    @phone = @facility.phones.find(params[:id])
  end

  def next_position
    (@facility.phones.maximum(:position) || -1) + 1
  end

  def phone_params
    params.expect(facility_phone: %i[country_code number extension notes])
  end

  def redirect_after(message, type: :notice)
    path = if params[:return_to] == "phone_reviews"
             admin_phone_reviews_path
           else
             admin_facility_path(@facility)
           end

    redirect_to path, type => message
  end

  def success_message(action)
    "Phone #{action} successfully for #{@facility.name}."
  end

  def error_message(action)
    "Failed to #{action} phone for #{@facility.name}. Errors: #{@phone.errors.full_messages.join('; ')}"
  end
end
