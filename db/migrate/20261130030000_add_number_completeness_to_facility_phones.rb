# frozen_string_literal: true

class AddNumberCompletenessToFacilityPhones < ActiveRecord::Migration[8.1]
  def change
    digits = "length(regexp_replace(number, '[^0-9]', '', 'g'))"
    first_digit = "left(regexp_replace(number, '[^0-9]', '', 'g'), 1)"

    expression = <<~SQL.squish
      number ~ '^[0-9() .-]+$'
      AND (
        (country_code = '1' AND (
          #{digits} = 10
          OR (#{digits} = 11 AND #{first_digit} = '1')
        ))
        OR (country_code <> '1' AND #{digits} BETWEEN 4 AND 14)
      )
    SQL

    add_check_constraint :facility_phones, expression, name: "facility_phones_number_complete"
  end
end
