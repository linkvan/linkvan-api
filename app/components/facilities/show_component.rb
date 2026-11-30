# frozen_string_literal: true

class Facilities::ShowComponent < ViewComponent::Base
  attr_reader :facility

  def initialize(facility:)
    super()

    @facility = facility
  end

  def card_id
    dom_id(facility)
  end

  class ShowComponentBase < ViewComponent::Base
    attr_reader :facility

    def initialize(facility:)
      super()

      @facility = facility
    end
  end

  class DetailsCardComponent < ShowComponentBase
    delegate :user, to: :facility

    private

    def switch_status_button
      return if facility.discarded?

      case facility.status
      when :pending_reviews
        new_status = :live
        switch_icon = "fa-toggle-off"
        title = "Switch to Live"
      when :live
        new_status = :pending_reviews
        switch_icon = "fa-toggle-on"
        title = "Switch to Pending Reviews"
      end

      target_url = switch_status_url(new_status)

      link_to target_url, data: { turbo_method: :put } do
        tag.span(class: "icon", title: title) do
          tag.i class: "fas #{switch_icon}"
        end
      end
    end

    def switch_status_url(new_status)
      switch_status_admin_facility_path(id: facility.id, status: new_status)
    end

    def link_to_website
      if facility.invalid_website?
        tag.span facility.website_url
      elsif facility.website_url.present?
        link_to facility.website_url, facility.website_url, target: "_blank", rel: "noopener"
      end
    end

    def status_component
      @status_component ||= Facilities::StatusComponent.new(facility.status)
    end
  end

  class LocationCardComponent < ShowComponentBase
    private

    def static_map_url
      Locations::GoogleMaps::EmbedMapService.call(*coordinates)
    end
  end

  class ServicesCardComponent < ShowComponentBase
    private

    def switch_button(service)
      options = {
        class: "button is-white is-pulled-right",
        title: "",
        data: {}
      }

      if provides_service?(service)
        target_url = switch_service_url(service, :delete)
        options[:data][:turbo_method] = :delete
        options[:title] = "Switch '#{service.name}' service OFF"

        if notes_for(service).present?
          options[:data][:confirm] = [
            "Are you sure you want to turn off '#{service.name}' service for this facility?",
            "Notes associated with this service will also be deleted."
          ].join("\n")
        end
      else
        target_url = switch_service_url(service, :post)
        options[:data][:turbo_method] = :post
        options[:title] = "Switch '#{service.name}' service ON"
      end

      link_to(target_url, **options) do
        render Shared::StatusComponent.new(provides_service?(service))
      end
    end

    def switch_service_url(service, method)
      if method == :delete
        admin_facility_service_path(facility_id: facility.id, service_id: service.id)
      else
        admin_facility_services_path(facility_id: facility.id, service_id: service.id)
      end
    end

    def show_notes_button(service)
      return if facility_service_for(service).blank?

      button_data = { modal_id: note_modal_id(service) }
      tag.with_button class: "button is-white show_notes_button is-pulled-right", title: "Show/Edit Notes", data: button_data do
        tag.span class: "icon" do
          tag.i class: "fas fa-edit"
        end
      end
    end

    def note_modal_id(service)
      "note_modal_#{service.id}"
    end

    def notes_for(service)
      facility_service_for(service)&.note
    end

    def provides_service?(service)
      facility_service_for(service).present?
    end

    def facility_service_for(service)
      facility.facility_services.find_by(service: service)
    end

    def new_facility_service(service)
      facility.facility_services.new(service: service)
    end

    def all_services
      Service.all
    end
  end

  class WelcomesCardComponent < ShowComponentBase
    private

    def switch_button(customer)
      options = {
        class: "button is-white is-pulled-right",
        title: ""
      }

      customer_value = customer_value_for(customer)

      if welcomes?(customer_value)
        target_url = switch_welcome_url(customer, :delete)
        options[:data] = { confirm: "Are you sure you want to turn off welcome '#{customer_value}' for this facility?",
                           turbo_method: :delete }
        options[:title] = "Switch OFF"
      else
        target_url = switch_welcome_url(customer, :post)
        options[:data] = { turbo_method: :post }
        options[:title] = "Switch ON"
      end

      link_to(target_url, **options) do
        render Shared::StatusComponent.new(welcomes?(customer_value))
      end
    end

    def switch_welcome_url(customer, method)
      customer_value = customer_value_for(customer)
      if method == :delete
        admin_facility_welcome_path(id: facility_welcome_for(customer),
                                    customer: customer_value,
                                    facility_id: facility.id)
      else
        admin_facility_welcomes_path(facility_id: facility.id,
                                     customer: customer_value)
      end
    end

    def welcomes?(customer)
      facility.facility_welcomes.exists?(customer: customer_value_for(customer))
    end

    def customer_value_for(customer)
      customer.respond_to?(:value) ? customer.value : customer
    end

    def facility_welcome_for(customer)
      facility.facility_welcomes.find_by(customer: customer_value_for(customer))
    end

    def all_customers
      FacilityWelcome.all_customers
    end
  end

  class ScheduleCardComponent < ShowComponentBase
    private

    def switch_button(schedule)
      options = {
        class: "button is-white is-pulled-right",
        title: "",
        data: {}
      }

      schedule_params = {
        week_day: schedule.week_day,
        closed_all_day: false,
        open_all_day: true
      }

      if schedule.new_record?
        # Create a new Schedule
        target_url = switch_schedule_url(schedule, :create)

        options[:data][:turbo_method] = :post
        options[:title] = "Switch to Open"
      else
        if schedule.closed_all_day?
          # Schedule is closed_all_day. Update it to open_all_day
          schedule_params[:closed_all_day] = false
          schedule_params[:open_all_day] = true
          options[:title] = "Switch to Open"
        else
          # Schedule is open_all_day or set_times. Update it to closed_all_day
          schedule_params[:closed_all_day] = true
          schedule_params[:open_all_day] = false

          if schedule.time_slots.exists?
            options[:data][:confirm] = [
              "Are you sure you want to switch the #{schedule.week_day} schedule to closed all day?",
              "Time Slots associated with this schedule will also be deleted."
            ].join("\n")
          end

          options[:title] = "Switch to Closed"
        end

        target_url = switch_schedule_url(schedule, :update, schedule_params)
        options[:data][:turbo_method] = :put
      end

      link_to(target_url, **options) do
        render Shared::StatusComponent.new(schedule.availability != :closed)
      end
    end

    def switch_schedule_url(schedule, action, schedule_params = nil)
      case action
      when :create
        admin_facility_schedules_path(facility_id: facility.id,
                                      schedule: { week_day: schedule.week_day, closed_all_day: false, open_all_day: true })
      when :update
        admin_facility_schedule_path(facility_id: facility.id,
                                     id: schedule.id,
                                     schedule: schedule_params)
      end
    end

    def full_schedule
      return to_enum(:full_schedule) unless block_given?

      week_days.each do |week_day|
        # data = { week_day: week_day, schedule: schedule_for(week_day) }
        data = schedule_for(week_day)
        yield data
      end
    end

    def week_days
      FacilitySchedule.week_days.values
    end

    def schedule_for(week_day)
      schedules.find_by(week_day: week_day) ||
        FacilitySchedule.new(facility: facility, week_day: week_day)
    end

    def schedule_exists?
      schedules.find_by(week_day: week_day).present?
    end

    def schedules
      facility.schedules
    end

    def link_to_add_time_slot(schedule)
      action = add_time_slot_url(schedule)

      link_to action, class: "button is-pulled-right is-white", title: "Add open time slot" do
        icon_element("fa-plus-square")
      end
    end

    def add_time_slot_url(schedule)
      new_admin_facility_time_slot_path(facility_id: facility.id, schedule_id: schedule.id)
    end

    def link_to_edit(schedule)
      action = edit_schedule_url(schedule)

      link_to action, class: "button is-pulled-right is-white" do
        icon_element("fa-edit")
      end
    end

    def edit_schedule_url(schedule)
      if schedule.new_record?
        new_admin_facility_schedule_path(facility_id: facility.id)
      else
        edit_admin_facility_schedule_path(id: schedule.id, facility_id: facility.id)
      end
    end

    def link_to_destroy(time_slot)
      schedule_id = time_slot.facility_schedule.id

      action = destroy_time_slot_url(time_slot, schedule_id)

      link_to action, class: "button is-pulled-right is-white", data: { turbo_method: :delete } do
        icon_element("fa-trash")
      end
    end

    def destroy_time_slot_url(time_slot, schedule_id)
      admin_facility_time_slot_path(facility_id: facility.id,
                                    schedule_id: schedule_id,
                                    id: time_slot.id)
    end

    def icon_for(_schedule)
      icon_class = "fa-plus-square"

      icon_element(icon_class)
    end

    def icon_element(icon_classes)
      tag.span(class: "icon") do
        tag.i(class: "fas #{icon_classes}")
      end
    end
  end

  class PhonesCardComponent < ShowComponentBase
    delegate :phones, to: :facility

    def primary_phone
      @primary_phone ||= phones.first
    end

    private

    def field_id(phone, field)
      "facility_phone_#{phone.persisted? ? phone.id : 'new'}_#{field}"
    end
  end
end
