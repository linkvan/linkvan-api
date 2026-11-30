# frozen_string_literal: true

class FacilityPhone < ApplicationRecord
  # Digits plus the usual visual separators. No letters, no leading "+".
  NUMBER_FORMAT = /\A[0-9()\-.\s]+\z/
  COUNTRY_CODE_FORMAT = /\A[1-9][0-9]{0,2}\z/
  MAX_NUMBER_LENGTH = 64

  belongs_to :facility, inverse_of: :phones, touch: true

  normalizes :number, with: ->(value) { value&.squish }

  validates :number, presence: true, length: { maximum: MAX_NUMBER_LENGTH }
  validates :number, format: { with: NUMBER_FORMAT, message: "is not a phone number" }
  validates :country_code, presence: true, format: { with: COUNTRY_CODE_FORMAT }
  validates :extension, length: { maximum: 20 }
  validates :position, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validate :number_must_be_complete, if: -> { number.present? }

  scope :ordered, -> { order(:position, :id) }

  def e164
    PhoneNumbers.e164(country_code, number)
  end

  def formatted
    PhoneNumbers.format(country_code, number)
  end

  def display
    extension.present? ? "#{formatted} ext. #{extension}" : formatted
  end

  private

  def number_must_be_complete
    return if e164.present?

    errors.add(:number, "must be a complete phone number")
  end
end
