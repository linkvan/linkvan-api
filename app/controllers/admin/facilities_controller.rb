# frozen_string_literal: true

class Admin::FacilitiesController < Admin::BaseController
  before_action :load_services_dropdown, only: [:index]
  before_action :load_welcomes_dropdown, only: [:index]
  before_action :load_facility, only: %i[show edit update destroy switch_status]

  def index
    facilities = apply_filters(Facility.all).with_associations.order(updated_at: :desc)
    @pagy, @facilities = pagy(facilities)
  end

  def export
    facilities = apply_filters(Facility.all).with_associations.order(updated_at: :desc)
    result = Facilities::CsvExporter.call(facilities)

    send_data result.data,
              filename: "facilities-#{Date.current.iso8601}.csv",
              type: "text/csv; charset=utf-8",
              disposition: "attachment"
  end

  def show; end

  def new
    @facility = Facility.new(
      zone: current_user.zones.first
    )
  end

  def edit; end

  def create
    @facility = Facility.new(new_facility_params)

    if @facility.save
      redirect_to [:admin, @facility], notice: "Successfully created facility (id: #{@facility.id})"
    else
      flash.now[:alert] = "Failed to create facility. Errors: #{@facility.errors.full_messages.join('; ')}"

      render action: :new, status: :unprocessable_content
    end
  end

  def update
    if params[:undiscard].present?
      if @facility.undiscard
        redirect_to [:admin, @facility], notice: "Successfully undiscarded facility (id: #{@facility.id})"
      else
        redirect_to [:admin, @facility], notice: "Failed to undiscarded facility (id: #{@facility.id}). Errors: #{@facility.errors.full_messages}"
      end
    elsif @facility.update(facility_params)
      redirect_to [:admin, @facility], notice: "Successfully updated facility (id: #{@facility.id})"
    else
      flash.now[:alert] = "Failed to update facility (id: #{@facility.id}). Errors: #{@facility.errors.full_messages.join('; ')}"

      render action: :edit, status: :unprocessable_content
    end
  end

  def destroy
    @facility.assign_attributes(discard_facility_params)

    if @facility.discard
      flash[:notice] = "Successfully discarded Facility #{@facility.name} (id: #{@facility.id})"
      redirect_back_or_to(admin_facility_path(@facility))
    else
      # Error when turning Welcome on.
      flash[:alert] = "Failed to discard Facility #{@facility.name} (id: #{@facility.id}). Errors: #{@facility.errors.full_messages.join('; ')}"
      render action: :show, status: :unprocessable_content
    end
  end

  def switch_status
    new_status = params.permit(:status).fetch(:status, nil)

    if @facility.update_status(new_status)
      flash[:notice] = "Successfully switched Facility #{@facility.name} (id: #{@facility.id}) status to #{new_status}"
    else
      flash[:alert] = "Failed to discard Facility #{@facility.name} (id: #{@facility.id}). Errors: #{@facility.errors.full_messages.join('; ')}"
    end

    redirect_back_or_to(admin_facility_path(@facility))
  end

  private

  def apply_filters(facilities)
    facilities = filter_by_status(facilities)
    facilities = filter_by_service(facilities)
    facilities = filter_by_welcome(facilities)
    filter_by_search(facilities)
  end

  def filter_by_status(facilities)
    case params[:status]
    when "live" then facilities.live
    when "pending_reviews" then facilities.pending_reviews
    when "discarded" then facilities.discarded
    else facilities
    end
  end

  def filter_by_service(facilities)
    if params[:service] == "none"
      facilities.without_services
    elsif params[:service].present?
      facilities.with_service(params[:service])
    else
      facilities
    end
  end

  def filter_by_welcome(facilities)
    if params[:welcome_customer] == "none"
      facilities.without_welcomes
    elsif params[:welcome_customer].present?
      facilities.joins(:facility_welcomes)
                .where(facility_welcomes: { customer: params[:welcome_customer] })
    else
      facilities
    end
  end

  def filter_by_search(facilities)
    if params[:q].present?
      facilities.name_search(params[:q]).or(facilities.address_search(params[:q]))
    else
      facilities
    end
  end

  def load_facility
    @facility = Facility.with_associations.includes(:phones).find(params[:id])
  end

  def load_services_dropdown
    @services_dropdown = [["No Services", :none]] + Service.pluck(:name, :key)
  end

  def load_welcomes_dropdown
    @welcomes_dropdown = [["No Welcomes", :none]] + FacilityWelcome.customers.map { |k, v| [k.titleize, v] }
  end

  def new_facility_params
    facility_params.merge(user: current_user)
  end

  def facility_params
    params.expect(facility: %i[verified name phone website notes])
  end

  def discard_facility_params
    params.expect(facility: [:discard_reason])
  end
end
