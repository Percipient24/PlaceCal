# frozen_string_literal: true

require 'yaml'

# Seeds the US neighbourhood hierarchy for this deployment (the towns of
# Wheatland, Webster and Rochester, NY — see config/geo/us_zips.yml):
#
#   United States (country, level 5)
#   └── New York (region, level 4)
#       └── Monroe County (county, level 3)
#           ├── Wheatland (district, level 2, unit_code_value = town code "WHEATDN")
#           │   ├── Scottsville (ward, level 1, "SCOTTSVL")
#           │   ├── Mumford (ward, level 1, "MUMFORD")
#           │   └── Garbutt (ward, level 1, "GARBUTT")
#           ├── Webster (district, level 2, "WEBSTER")
#           └── Rochester (district, level 2, "ROCHESTER")
#
# The TOWN is the primary geographic unit, not the ZIP: config/geo/us_zips.yml is
# keyed by town (each listing its own ZIPs and its villages' ZIPs), one
# district-level Neighbourhood is seeded per town and one ward-level row per
# village, keyed by the place code, and UsZipLookup puts the place code in the
# geocoder result's codes — so any of a place's ZIPs geocodes to its node.
# ZIPs need no Neighbourhood rows of their own; they are just address data
# (the Address's postcode).
module SeedScottsville
  TOWNS = YAML.load_file(Rails.root.join('config/geo/us_zips.yml')).fetch('towns').freeze

  COUNTRY_CODE = 'US000001'   # 9 chars, ISO-3166-style placeholder
  STATE_FIPS   = '36000000'   # New York state FIPS 36, padded to 9
  COUNTY_FIPS  = '36055000'   # Monroe County NY FIPS 36055, padded to 9

  def self.run # rubocop:disable Metrics/AbcSize, Metrics/MethodLength
    return if TOWNS.empty?

    $stdout.puts 'Neighbourhoods - US towns (config/geo/us_zips.yml)'

    country = Neighbourhood.find_or_create_by!(unit_code_value: COUNTRY_CODE) do |n|
      n.name = 'United States'
      n.name_abbr = 'US'
      n.unit = :country
      n.unit_code_key = 'ISO3166'
      n.unit_name = 'Country'
      n.release_date = Neighbourhood::LATEST_RELEASE_DATE
      n.level = 5
    end

    state = Neighbourhood.find_or_create_by!(unit_code_value: STATE_FIPS) do |n|
      n.name = 'New York'
      n.name_abbr = 'NY'
      n.unit = :region
      n.unit_code_key = 'FIPS'
      n.unit_name = 'State'
      n.release_date = Neighbourhood::LATEST_RELEASE_DATE
      n.parent = country
      n.level = 4
    end

    county = Neighbourhood.find_or_create_by!(unit_code_value: COUNTY_FIPS) do |n|
      n.name = 'Monroe County'
      n.name_abbr = 'Monroe'
      n.unit = :county
      n.unit_code_key = 'FIPS'
      n.unit_name = 'County'
      n.release_date = Neighbourhood::LATEST_RELEASE_DATE
      n.parent = state
      n.level = 3
    end
    $stdout.puts "  Country: #{country.name} > Region: #{state.name} > County: #{county.name}"

    # One district per town plus one ward per village; the place code is the
    # unit_code_value the geocoder's codes match against. ZIPs listed under a
    # place need no rows of their own.
    TOWNS.each do |town_code, town|
      district = Neighbourhood.find_or_create_by!(unit_code_value: town_code) do |n|
        n.name = town['place']
        n.name_abbr = town['place']
        n.unit = :district
        n.unit_code_key = 'TOWN'
        n.unit_name = 'Town'
        n.release_date = Neighbourhood::LATEST_RELEASE_DATE
        n.parent = Neighbourhood.find_by(name: town['county'], unit: :county) || county
        n.level = 2
      end
      raw_zips = town['zips'] || {}
      zips = raw_zips.is_a?(Array) ? raw_zips.join(', ') : raw_zips.keys.join(', ')
      $stdout.puts "  District (town): #{district.name} (#{town_code}) — ZIPs: #{zips}"

      (town['villages'] || {}).each do |village_code, village|
        ward = Neighbourhood.find_or_create_by!(unit_code_value: village_code) do |n|
          n.name = village['place']
          n.name_abbr = village['place']
          n.unit = :ward
          n.unit_code_key = 'VILLAGE'
          n.unit_name = 'Village'
          n.release_date = Neighbourhood::LATEST_RELEASE_DATE
          n.parent = district
          n.level = 1
        end
        village_zips = village['zips'] || {}
        village_zips = village_zips.is_a?(Array) ? village_zips.join(', ') : village_zips.keys.join(', ')
        $stdout.puts "    Ward (village): #{ward.name} (#{village_code}) — ZIPs: #{village_zips}"
      end
    end
  end
end

SeedScottsville.run
