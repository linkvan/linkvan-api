# frozen_string_literal: true

require "rails_helper"

RSpec.describe PhoneNumbers do
  describe ".split_country" do
    it "returns the default when there is no plus" do
      expect(described_class.split_country("604-555-0100")).to eq(%w[1 604-555-0100])
    end

    it "lifts an explicit country code with a separator" do
      expect(described_class.split_country("+44 20 7946 0018")).to eq(["44", "20 7946 0018"])
    end

    it "lifts a compact +1 number" do
      expect(described_class.split_country("+16045550100")).to eq(%w[1 6045550100])
    end

    it "lifts a +1 number with separators after the country code" do
      expect(described_class.split_country("+1604 555 0100")).to eq(["1", "604 555 0100"])
      expect(described_class.split_country("+1-604-555-0100")).to eq(%w[1 604-555-0100])
    end

    it "squishes surrounding whitespace" do
      expect(described_class.split_country("  +1 604 555 0100  ")).to eq(["1", "604 555 0100"])
    end
  end

  describe ".migrate" do
    it "returns parts for a 10-digit NANP number" do
      expect(described_class.migrate("604-555-0100"))
        .to eq(country_code: "1", number: "604-555-0100", extension: nil)
    end

    it "accepts a leading +1" do
      expect(described_class.migrate("+1 604 555 0100"))
        .to eq(country_code: "1", number: "604 555 0100", extension: nil)
    end

    it "accepts a compact +1 number" do
      expect(described_class.migrate("+16045550100"))
        .to eq(country_code: "1", number: "6045550100", extension: nil)
    end

    it "accepts a +1 number with a separator after the country code" do
      expect(described_class.migrate("+1604-555-0100"))
        .to eq(country_code: "1", number: "604-555-0100", extension: nil)
    end

    it "accepts an 11-digit value with a leading 1" do
      expect(described_class.migrate("1-604-555-0100"))
        .to eq(country_code: "1", number: "1-604-555-0100", extension: nil)
    end

    it "splits a trailing extension" do
      expect(described_class.migrate("604-555-0100 ext 214"))
        .to eq(country_code: "1", number: "604-555-0100", extension: "214")
    end

    it "splits x and # extensions" do
      expect(described_class.migrate("604-555-0100x214")[:extension]).to eq("214")
      expect(described_class.migrate("604-555-0100 #214")[:extension]).to eq("214")
    end

    it "splits an extension with trailing whitespace" do
      expect(described_class.migrate("  604-555-0100 ext 214  "))
        .to eq(country_code: "1", number: "604-555-0100", extension: "214")
    end

    it "rejects letters" do
      expect(described_class.migrate("1-800-FLOWERS")).to be_nil
    end

    it "rejects a 7-digit local number" do
      expect(described_class.migrate("555-1234")).to be_nil
    end

    it "rejects a value longer than the column cap" do
      value = "6045550100#{'-' * 60}"

      expect(described_class.migrate(value)).to be_nil
      expect(described_class.migrate_with_reason(value).last).to eq(:charset)
    end

    it "rejects junk" do
      expect(described_class.migrate("N/A")).to be_nil
      expect(described_class.migrate("123")).to be_nil
      expect(described_class.migrate("")).to be_nil
      expect(described_class.migrate(nil)).to be_nil
    end

    it "rejects non-NANP numbers" do
      expect(described_class.migrate("+44 20 7946 0018")).to be_nil
    end
  end

  describe ".migrate_with_reason" do
    it "classifies why a value was skipped" do
      expect(described_class.migrate_with_reason("N/A").last).to eq(:charset)
      expect(described_class.migrate_with_reason("+44 20 7946 0018").last).to eq(:country)
      expect(described_class.migrate_with_reason("555-1234").last).to eq(:digits)
      expect(described_class.migrate_with_reason(nil).last).to eq(:blank)
    end

    it "returns no reason for a match" do
      expect(described_class.migrate_with_reason("604-555-0100").last).to be_nil
    end
  end

  describe ".e164" do
    it "composes NANP" do
      expect(described_class.e164("1", "604-555-0100")).to eq("+16045550100")
    end

    it "returns nil when not plausible" do
      expect(described_class.e164("1", "555-1234")).to be_nil
    end
  end

  describe ".format" do
    it "formats NANP numbers" do
      expect(described_class.format("1", "6045550100")).to eq("604-555-0100")
      expect(described_class.format("1", "604.555.0100")).to eq("604-555-0100")
      expect(described_class.format("1", "1-604-555-0100")).to eq("604-555-0100")
    end

    it "prefixes a non-NANP country code" do
      expect(described_class.format("44", "20 7946 0018")).to eq("+44 20 7946 0018")
    end

    it "returns the raw text when it cannot format" do
      expect(described_class.format("1", "555-1234")).to eq("555-1234")
      expect(described_class.format("1", "N/A")).to eq("N/A")
    end
  end
end
