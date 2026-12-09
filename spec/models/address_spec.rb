# frozen_string_literal: true

# == Schema Information
#
# Table name: addresses
#
#  id               :bigint           not null, primary key
#  city             :string
#  country_code     :string           default("US"), not null
#  latitude         :float
#  longitude        :float
#  postcode         :string           not null
#  street_address   :string           not null
#  street_address2  :string
#  street_address3  :string
#  neighbourhood_id :bigint
#
# Indexes
#
#  index_addresses_on_neighbourhood_id  (neighbourhood_id)
#
# Foreign Keys
#
#  fk_rails_...  (neighbourhood_id => neighbourhoods.id)
#
require "rails_helper"

RSpec.describe Address, type: :model do
  describe "associations" do
    it { is_expected.to have_many(:events) }
    it { is_expected.to have_many(:partners) }
    it { is_expected.to belong_to(:neighbourhood).optional }
  end

  describe "validations" do
    it { is_expected.to validate_presence_of(:street_address) }
    it { is_expected.to validate_presence_of(:country_code) }
    it { is_expected.to validate_presence_of(:postcode) }
  end

  describe "postcode normalization" do
    it "normalizes UK postcodes on assignment" do
      # Test normalization with valid UK postcodes (UKPostcode gem only handles UK format)
      test_address = described_class.new
      test_address.postcode = "  m15  5dd  "
      expect(test_address.postcode).to eq("M15 5DD")
    end

    it "handles various UK postcode formats" do
      address = described_class.new
      [
        ["   M15 5DD", "M15 5DD"],
        ["m155dd  ", "M15 5DD"],
        ["  M15   5DD ", "M15 5DD"],
        ["SW1A 1AA", "SW1A 1AA"]
      ].each do |input, expected|
        address.postcode = input
        expect(address.postcode).to eq(expected), "Expected '#{input}' to normalize to '#{expected}'"
      end
    end

    it "normalizes US ZIP codes on assignment" do
      address = described_class.new
      address.postcode = " 14546 "
      expect(address.postcode).to eq("14546")
      address.postcode = "14546-1234"
      expect(address.postcode).to eq("14546-1234")
      address.postcode = "145461234"
      expect(address.postcode).to eq("14546-1234")
    end
  end

  describe "street line normalization" do
    it "expands street suffix and directional abbreviations" do
      expect(described_class.normalize_street_line("61 Main St")).to eq("61 main street")
      expect(described_class.normalize_street_line("61 Main Street")).to eq("61 main street")
      expect(described_class.normalize_street_line("N Main St.")).to eq("north main street")
      expect(described_class.normalize_street_line("221B Baker Street")).to eq("221b baker street")
    end

    it "ignores case, spacing and punctuation" do
      expect(described_class.normalize_street_line("  61, MAIN   st ")).to eq("61 main street")
    end

    it "leaves a leading 'St' that is not a suffix alone" do
      expect(described_class.normalize_street_line("St Mary's Church")).to eq("st mary s church")
    end

    it "makes same_building_as? tolerate abbreviation differences" do
      a = described_class.new(street_address: "61 Main St", postcode: "14546")
      b = described_class.new(street_address: "61 Main Street", postcode: "14546")
      c = described_class.new(street_address: "62 Main Street", postcode: "14546")
      d = described_class.new(street_address: "61 Main Street", postcode: "14547")

      expect(a.same_building_as?(b)).to be true
      expect(a.same_building_as?(c)).to be false
      expect(a.same_building_as?(d)).to be false
    end

    it "matches any street line with shares_building_line_with?" do
      venue_first = described_class.new(street_address: "Smith Warren Post #367 - American Legion",
                                        street_address2: "61 Main St", postcode: "14546")
      partner = described_class.new(street_address: "61 Main Street", postcode: "14546")
      other_postcode = described_class.new(street_address: "61 Main Street", postcode: "14547")
      other_building = described_class.new(street_address: "62 Main Street", postcode: "14546")

      expect(venue_first.shares_building_line_with?(partner)).to be true
      expect(venue_first.shares_building_line_with?(other_postcode)).to be false
      expect(venue_first.shares_building_line_with?(other_building)).to be false
    end
  end

  describe "US ZIP code addresses (Scottsville, NY)" do
    let!(:new_york) do
      create(:neighbourhood, name: "New York", name_abbr: "NY", unit: :region, unit_code_key: "FIPS",
                             unit_code_value: "36000000", level: 4)
    end
    let!(:scottsville) do
      # The town is the district: the geocoder's codes carry the town code (SCOTTSVL),
      # not the ZIP, so the address lands on the town node
      create(:neighbourhood, name: "Scottsville", unit: :district, unit_code_key: "TOWN",
                             unit_code_value: "SCOTTSVL", level: 2, parent: new_york)
    end

    it "defaults country_code to US" do
      expect(described_class.new.country_code).to eq("US")
    end

    it "accepts a ZIP as a valid postcode and geocodes it to the seeded neighbourhood" do
      address = described_class.new(street_address: "123 Main St", postcode: "14546", country_code: "US")

      expect(address).to be_valid
      expect(address.neighbourhood).to eq(scottsville)
      expect(address.latitude).to be_within(0.001).of(43.0246)
      expect(address.longitude).to be_within(0.001).of(-77.7743)
      expect(address.city).to eq("Scottsville")
    end

    it "keeps a manually adjusted pin when the address is geocoded" do
      address = described_class.new(street_address: "23 Main St", postcode: "14546", country_code: "US",
                                    latitude: 43.0111, longitude: -77.7555)

      expect(address).to be_valid
      # the pin set by hand wins over the geocoded one...
      expect(address.latitude).to eq(43.0111)
      expect(address.longitude).to eq(-77.7555)
      # ...but the postcode is still resolved for the neighbourhood and city
      expect(address.neighbourhood).to eq(scottsville)
      expect(address.city).to eq("Scottsville")
    end

    it "re-geocodes the pin when both coordinates were cleared" do
      address = described_class.create!(street_address: "23 Main St", postcode: "14546", city: "Scottsville",
                                        country_code: "US", latitude: 43.0111, longitude: -77.7555)
      address.update!(latitude: nil, longitude: nil, postcode: "14546-1234")

      expect(address.reload.latitude).to be_within(0.001).of(43.0246)
      expect(address.longitude).to be_within(0.001).of(-77.7743)
    end

    it "rejects a malformed postal code" do
      address = described_class.new(street_address: "123 Main St", postcode: "ABCDE", country_code: "US")

      expect(address).not_to be_valid
      expect(address.errors[:postcode]).to include("not recognised as a postcode or ZIP code")
    end

    it "infers the state from the neighbourhood's region" do
      address = described_class.new(street_address: "23 Main St", postcode: "14546", country_code: "US")
      address.valid?

      expect(address.us_address?).to be true
      expect(address.state).to eq("NY")
    end

    it "formats US addresses as 'City, ST ZIP' on one line, not UK-style separate postcode line" do
      address = described_class.new(street_address: "23 Main St", postcode: "14546", country_code: "US")
      address.valid?

      expect(address.all_address_lines).to eq(["23 Main St", "Scottsville, NY 14546"])
      expect(address.to_s).to eq("23 Main St, Scottsville, NY 14546")
    end

    it "does not show a bare state line left over from location text as its own address line" do
      address = described_class.new(street_address: "61 Main St", street_address2: "NY", postcode: "14546", country_code: "US")
      address.valid?

      expect(address.street_lines).to eq(["61 Main St"])
      expect(address.all_address_lines).to eq(["61 Main St", "Scottsville, NY 14546"])
      expect(address.to_s).to eq("61 Main St, Scottsville, NY 14546")
      expect(address.full_street_address).to eq("61 Main St")
    end

    it "drops state and country lines repeating the place from imported location text" do
      address = described_class.build_from_components(["61 Main St", "Scottsville", "NY", "USA"], "14546")

      expect(address).to be_present
      expect(address.street_lines).to eq(["61 Main St"])
    end

    it "includes addressRegion in JSON-LD for US addresses only" do
      address = described_class.new(street_address: "23 Main St", postcode: "14546", country_code: "US")
      address.valid?
      expect(address.to_json_ld["addressRegion"]).to eq("NY")

      uk = described_class.new(street_address: "1 High St", city: "Millbrook", postcode: "ZZMB 1RS", country_code: "GB")
      expect(uk.us_address?).to be false
      expect(uk.to_json_ld).not_to have_key("addressRegion")
      expect(uk.all_address_lines).to eq(["1 High St", "Millbrook", "ZZMB 1RS"])
    end
  end

  describe "geocoding with ward" do
    context "with valid Normal Island postcode" do
      let(:address) do
        build(:address,
              street_address: "123 Main Street",
              postcode: "ZZMB 1RS",
              country_code: "ZZ")
      end

      it "is valid and assigns neighbourhood" do
        expect(address).to be_valid
        expect(address.neighbourhood).to be_present
      end

      it "sets latitude and longitude" do
        address.valid?
        expect(address.latitude).to be_present
        expect(address.longitude).to be_present
      end
    end

    context "with unknown postcode" do
      before do
        # Stub geocoder to return empty for unknown postcodes
        allow(Geocoder).to receive(:search).and_return([])
      end

      it "adds error for postcode not found" do
        # Use valid UK format postcode that passes format validation
        address = described_class.new(
          street_address: "123 Unknown Street",
          postcode: "ZZ99 9ZZ",  # Valid UK format but unknown location
          country_code: "GB"
        )
        # Manually invoke geocode validation (normally runs before_validation)
        address.valid?
        expect(address).not_to be_valid
        expect(address.errors[:postcode]).to include("was not found")
        expect(address.unreadable_reason).to eq(:postcode_not_found)
      end
    end

    context "with postcode that has no mapped neighbourhood" do
      before do
        # Stub geocoder to return a response but with unmapped ward and district codes
        mock_data = {
          "latitude" => 50.0,
          "longitude" => -1.0,
          "codes" => { "admin_ward" => "UNMAPPED1", "admin_district" => "UNMAPPED2" }
        }
        mock_result = double("GeocoderResult", data: mock_data)
        allow(Geocoder).to receive(:search).and_return([mock_result])
      end

      it "adds error for unmapped neighbourhood" do
        # Use valid UK format postcode
        address = described_class.new(
          street_address: "123 Unmapped Street",
          postcode: "ZZ11 1ZZ",  # Valid UK format
          country_code: "GB"
        )
        address.valid?
        expect(address).not_to be_valid
        expect(address.errors[:postcode]).to include("has been found but could not be mapped to a neighborhood at this time")
        expect(address.unreadable_reason).to eq(:outside_neighbourhoods)
      end
    end

    context "with postcode whose ward is unknown but district is known" do
      let!(:district) { create(:millbrook_district) }

      before do
        mock_data = {
          "latitude" => 53.5,
          "longitude" => -1.5,
          "codes" => {
            "admin_ward" => "E05099999",                 # unknown new ward
            "admin_district" => district.unit_code_value  # known district
          }
        }
        mock_result = double("GeocoderResult", data: mock_data)
        allow(Geocoder).to receive(:search).and_return([mock_result])
      end

      it "assigns the district as neighbourhood via fallback" do
        address = described_class.new(
          street_address: "123 Redistricted Street",
          postcode: "ZZ11 2ZZ",
          country_code: "GB"
        )
        address.valid?
        expect(address).to be_valid
        expect(address.neighbourhood).to eq(district)
      end
    end
  end

  describe "#missing_values?" do
    it "returns true when all fields are blank" do
      address = described_class.new
      expect(address.missing_values?).to be true
    end

    it "returns false when any field has value" do
      address = described_class.new(street_address: "123 Main St")
      expect(address.missing_values?).to be false
    end
  end

  describe "#full_street_address" do
    it "joins all street address lines" do
      address = build(:address,
                      street_address: "Line 1",
                      street_address2: "Line 2",
                      street_address3: "Line 3")
      expect(address.full_street_address).to eq("Line 1, Line 2, Line 3")
    end

    it "skips blank lines" do
      address = build(:address,
                      street_address: "Line 1",
                      street_address2: "",
                      street_address3: "Line 3")
      expect(address.full_street_address).to eq("Line 1, Line 3")
    end
  end

  describe "#all_address_lines" do
    it "includes all non-blank address components" do
      address = build(:riverside_address)
      lines = address.all_address_lines
      expect(lines).to include(address.street_address)
      expect(lines).to include(address.postcode)
    end
  end

  describe "#to_s" do
    it "returns comma-separated address lines" do
      address = build(:address,
                      street_address: "123 Main St",
                      city: "Millbrook",
                      postcode: "ZZMB 1RS")
      expect(address.to_s).to include("123 Main St")
      expect(address.to_s).to include("ZZMB 1RS")
    end
  end

  describe "when the postcode lookup service isn't responding" do
    before { allow(Geocoder).to receive(:search).and_raise(Geocoder::LookupTimeout) }

    it "says the postcode couldn't be checked, not that it wasn't found", :aggregate_failures do
      address = described_class.new(street_address: "1 High Street", postcode: "ZZ11 1ZZ", country_code: "GB")

      expect(address).not_to be_valid
      expect(address.errors.details[:postcode].first[:error]).to eq(:lookup_unavailable)
      expect(address.errors[:postcode].first).to include("isn't responding")
      expect(address.unreadable_reason).to eq(:lookup_unavailable)
    end
  end

  describe ".build_from_components" do
    before do
      create(:riverside_ward) # Ensure neighbourhood exists for geocoding
    end

    it "creates address from component array" do
      components = ["Street Line 1", "Line 2", "Line 3"]
      address = described_class.build_from_components(components, "ZZMB 1RS")
      expect(address).to be_persisted
      expect(address.street_address).to eq("Street Line 1")
      expect(address.street_address2).to eq("Line 2")
      expect(address.street_address3).to eq("Line 3")
    end

    it "returns nil for blank components" do
      expect(described_class.build_from_components(nil, "ZZMB 1RS")).to be_nil
      expect(described_class.build_from_components([], "ZZMB 1RS")).to be_nil
    end

    it "says why no address could be built", :aggregate_failures do
      expect(described_class.build_from_components_with_reason([], "ZZMB 1RS")).to eq([nil, :no_street])
      expect(described_class.build_from_components_with_reason(["1 High Street"], "")).to eq([nil, :no_postcode])
      expect(described_class.build_from_components_with_reason(["1 High Street"], "ZZMB 1RS").first).to be_persisted
      expect(described_class.build_from_components_with_reason(["1 High Street"], "ZZMB 1RS").last).to be_nil
    end

    describe "dropping parts that repeat a place name from the postcode lookup" do
      def street_lines_for(components, postcode = "ZZMB 1RS")
        address = described_class.build_from_components(components, postcode)
        [address.street_address, address.street_address2, address.street_address3]
      end

      it "drops the town the lookup gives as the city" do
        address = described_class.build_from_components(["Venue", "10 Street", "Millbrook"], "ZZMB 1RS")

        expect(address).to have_attributes(street_address: "Venue", street_address2: "10 Street", street_address3: nil, city: "Millbrook")
      end

      it "drops the country the lookup gives" do
        create(:neighbourhood, unit_code_value: "E05011368")

        expect(street_lines_for(["Venue", "10 Street", "England"], "M15 5DD")).to eq(["Venue", "10 Street", nil])
      end

      it "matches ignoring case and spacing" do
        expect(street_lines_for(["Venue", "10 Street", " greater   MILLBROOK "])).to eq(["Venue", "10 Street", nil])
      end

      it "moves the third line up when the second is dropped, and still ignores later parts" do
        expect(street_lines_for(["Venue", "normal island", "10 Street", "Riverside Road"])).to eq(["Venue", "10 Street", nil])
      end

      it "keeps a part that contains a place name but isn't one" do
        expect(street_lines_for(["Venue", "Millbrook Hall", "10 Street"])).to eq(["Venue", "Millbrook Hall", "10 Street"])
      end

      it "never drops the first part" do
        expect(street_lines_for(["Millbrook", "10 Street", "Normal Island"])).to eq(["Millbrook", "10 Street", nil])
      end

      it "keeps a region line, since London is both a region and the town people use" do
        expect(street_lines_for(["Venue", "10 Street", "Northvale"])).to eq(["Venue", "10 Street", "Northvale"])
      end

      it "leaves addresses built from street lines alone" do
        address = described_class.create!(street_address: "Venue", street_address2: "Millbrook", postcode: "ZZMB 1RS")

        expect(address.street_address2).to eq("Millbrook")
      end
    end
  end

  describe ".find_by_street_or_postcode scope" do
    let!(:address1) { create(:riverside_address, street_address: "Unique Street") }
    let!(:address2) { create(:oldtown_address) }

    it "finds by street address" do
      result = described_class.find_by_street_or_postcode("Unique Street", "NONEXIST")
      expect(result).to include(address1)
    end

    it "finds by postcode" do
      result = described_class.find_by_street_or_postcode("Nonexistent", address2.postcode)
      expect(result).to include(address2)
    end
  end
end
