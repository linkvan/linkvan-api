# frozen_string_literal: true

require "ostruct"
require "bigdecimal"
require "bigdecimal/util"

class Facility < ApplicationRecord
  include Discardable

  belongs_to :user, optional: true
  belongs_to :zone, optional: true

  has_many :facility_welcomes, dependent: :destroy, autosave: true
  has_many :facility_services, dependent: :destroy, autosave: true
  has_many :services, through: :facility_services
  has_many :schedules, class_name: "FacilitySchedule", dependent: :destroy, autosave: true
  has_many :time_slots, through: :schedules
  has_many :phones, -> { ordered }, class_name: "FacilityPhone",
                                    dependent: :destroy, inverse_of: :facility, autosave: true

  enum :discard_reason, {
    closed: "closed",
    duplicated: "duplicated",
    sync_removed: "sync_removed"
  }, prefix: true, default: nil

  validates :name, presence: true
  validates :external_id, uniqueness: { allow_nil: true }
  validate :validate_website

  with_options if: :verified? do
    validates :lat, :long, presence: true
  end

  before_validation :clean_data
  # is_impressionable

  scope :live, -> { kept.is_verified }
  scope :is_verified, -> { where(verified: true) }
  scope :pending_reviews, -> { kept.where(verified: false) }
  scope :name_search, ->(name) { where(arel_table[:name].matches("%#{name}%")) }
  scope :address_search, ->(value) { where(arel_table[:address].matches("%#{value}%")) }
  scope :with_service, ->(service_key_or_name) { joins(:services).where(services: Service.exact_search(service_key_or_name)) }
  scope :without_services, -> { where.not(facility_services: FacilityService.all) }
  scope :without_welcomes, -> { where.not(facility_welcomes: FacilityWelcome.all) }
  scope :external, -> { where.not(external_id: nil) }
  scope :not_external, -> { where(external_id: nil) }
  scope :with_associations, lambda {
    includes(
      :zone,
      :facility_welcomes,
      { facility_services: [:service] },
      { schedules: [:time_slots] }
    )
  }

  def discard_reason_none?
    discard_reason.nil?
  end

  def managed_by?(user_or_user_id)
    f_user = if user_or_user_id.respond_to? :id
               user_or_user_id
             else
               User.find_by(id: user_or_user_id)
             end

    return false if f_user.blank?

    # Case Facility's User is the same
    user_id == f_user.id || f_user.manages.exists?(id: id)
  end

  def self.managed_by(user)
    user.manages
  end

  def self.adjusted_current_time
    # Returns current server time subtracted by 8 hours.
    8.hours.ago
  end

  def self.statuses
    %i[live pending_reviews discarded]
  end

  def external?
    external_id.present?
  end

  def status
    if discarded?
      :discarded
    elsif verified?
      :live
    else
      :pending_reviews
    end
  end

  def update_status(new_status)
    case new_status.to_sym
    when :live
      assign_attributes(verified: true)
    when :pending_reviews
      assign_attributes(verified: false)
    end

    save
  end

  def valid_website?
    website.blank? || website_uri.present?
  end

  def invalid_website?
    !valid_website?
  end

  def website_url
    return nil if website.blank?

    if valid_website? && website_uri.scheme.blank?
      "https://#{website}"
    else
      website
    end
  end

  def coordinates
    [lat, long]
  end

  def coord
    GeoLocation.coord(lat, long)
  end

  def distance_in_meters(to_coord: nil, to_lat: nil, to_long: nil, to_facility: nil)
    distance(to_coord: to_coord, to_lat: to_lat, to_long: to_long, to_facility: to_facility).to_meters
  end

  def distance_in_kms(to_coord: nil, to_lat: nil, to_long: nil, to_facility: nil)
    distance(to_coord: to_coord, to_lat: to_lat, to_long: to_long, to_facility: to_facility).to_kilometers
  end

  private

  def website_uri
    URI.parse(website) if website.present?
  rescue URI::InvalidURIError
    nil
  end

  def validate_website
    errors.add(:website, "is invalid") if invalid_website?
  end

  def clean_data
    # strips whitespaces from beginning and end
    %i[name phone website address].each do |attrb|
      # squish (ActiveSupport's more in-depth strip whitespaces)
      send("#{attrb}=", send(attrb)&.squish)
    end

    %i[notes].each do |attrb|
      send("#{attrb}=", send(attrb)&.strip)
    end

    # handles discard
    self.discard_reason = nil if undiscarded?
  end

  def distance(to_coord: nil, to_lat: nil, to_long: nil, to_facility: nil)
    to_coord = to_facility.coord if to_facility.respond_to?(:coord) && to_coord.blank?
    to_coord = GeoLocation.coord(to_lat, to_long) if to_coord.blank?

    GeoLocation.distance(coord, to_coord) # .to_kilometers
  end
end
