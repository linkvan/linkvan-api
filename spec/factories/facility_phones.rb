FactoryBot.define do
  factory :facility_phone do
    facility factory: :facility

    country_code { "1" }
    number { "604-555-0100" }
    sequence(:position)

    trait :with_extension do
      extension { "214" }
    end
  end
end
