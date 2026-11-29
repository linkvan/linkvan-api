FactoryBot.define do
  factory :facility_phone do
    facility factory: :facility

    country_code { "1" }
    number { "604-555-0100" }
    position { 0 }

    trait :secondary do
      position { 1 }
    end

    trait :with_extension do
      extension { "214" }
    end
  end
end
