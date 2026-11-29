# frozen_string_literal: true

class CreateFacilityPhones < ActiveRecord::Migration[8.1]
  def change
    create_table :facility_phones do |t|
      t.integer :facility_id, null: false
      t.string :country_code, limit: 3, null: false, default: "1"
      t.string :number, limit: 64, null: false
      t.string :extension, limit: 20
      t.text :notes
      t.integer :position, null: false, default: 0
      t.timestamps
    end

    add_index :facility_phones, %i[facility_id position]
    add_foreign_key :facility_phones, :facilities, on_delete: :cascade

    add_check_constraint :facility_phones, "position >= 0",
                         name: "facility_phones_position_non_negative"
    add_check_constraint :facility_phones, "btrim(number) <> ''",
                         name: "facility_phones_number_present"
    add_check_constraint :facility_phones, "country_code ~ '^[1-9][0-9]{0,2}$'",
                         name: "facility_phones_country_code_digits"
  end
end
