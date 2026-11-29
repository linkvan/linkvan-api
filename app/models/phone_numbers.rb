# frozen_string_literal: true

# Helpers for the structured phone numbers introduced alongside the legacy
# facilities.phone column. Parsing here is only used to populate the new table;
# the legacy column is never rewritten.
module PhoneNumbers
  DEFAULT_COUNTRY_CODE = "1"

  # Trailing "ext 214", "x214", "extension 214" or "#214".
  EXTENSION_SUFFIX = /\s*(?:ext\.?|extension|x|#)\s*([0-9]{1,10})\z/i

  COUNTRIES = [
    ["+1 Canada / US", "1"],
    ["+44 United Kingdom", "44"],
    ["+61 Australia", "61"],
    ["+64 New Zealand", "64"],
    ["+49 Germany", "49"],
    ["+33 France", "33"],
    ["+52 Mexico", "52"],
    ["+81 Japan", "81"],
    ["+86 China", "86"],
    ["+91 India", "91"]
  ].freeze

  module_function

  # "+16045550100" => ["1", "6045550100"]; anything without a leading "+" keeps the default.
  def split_country(value, default: DEFAULT_COUNTRY_CODE)
    str = value.to_s.squish
    return [default, str] unless str.start_with?("+")

    # Any +1 number is NANP; strip the country code and an optional first separator.
    return ["1", str.sub(/\A\+\s*1[\s.-]*/, "").squish] if str.match?(/\A\+\s*1/)

    match = str.match(/\A\+\s*([1-9][0-9]{0,2})[\s(.-]?(.*)\z/m)

    match ? [match[1], match[2].squish] : [default, str]
  end

  # Returns [parts, nil] for a value that needs no human interpretation, or [nil, reason].
  # Used by the backfill and the external sync only.
  def migrate_with_reason(value)
    str = value.to_s.squish
    return [nil, :blank] if str.blank?

    country_code, rest = split_country(str)
    return [nil, :country] unless country_code == "1"

    rest = rest.squish
    extension = nil
    if (match = rest.match(EXTENSION_SUFFIX))
      extension = match[1]
      rest = match.pre_match.squish
    end

    return [nil, :charset] if rest.length > FacilityPhone::MAX_NUMBER_LENGTH

    return [nil, :charset] unless rest.match?(FacilityPhone::NUMBER_FORMAT)

    digits = rest.gsub(/[^0-9]/, "")
    digits = digits[1..] if digits.length == 11 && digits.start_with?("1")
    return [nil, :digits] unless digits.length == 10

    [{ country_code: country_code, number: rest, extension: extension }, nil]
  end

  def migrate(value)
    migrate_with_reason(value).first
  end

  # Human-readable number. NANP numbers get the familiar 604-555-0100 shape;
  # anything else keeps its national text with the country code in front.
  def format(country_code, number)
    value = number.to_s
    digits = value.gsub(/[^0-9]/, "")
    return value if digits.empty?

    return "+#{country_code} #{value}" unless country_code == "1"

    digits = digits[1..] if digits.length == 11 && digits.start_with?("1")
    return value unless digits.length == 10

    "#{digits[0, 3]}-#{digits[3, 3]}-#{digits[6, 4]}"
  end

  # Best-effort E.164 for a stored row. nil when the value cannot be trusted.
  def e164(country_code, number)
    return nil unless number.to_s.match?(FacilityPhone::NUMBER_FORMAT)

    digits = number.gsub(/[^0-9]/, "")
    digits = digits[1..] if country_code == "1" && digits.length == 11 && digits.start_with?("1")
    return nil unless plausible?(country_code, digits)

    "+#{country_code}#{digits}"
  end

  def plausible?(country_code, digits)
    country_code == "1" ? digits.length == 10 : digits.length.between?(4, 14)
  end
end
