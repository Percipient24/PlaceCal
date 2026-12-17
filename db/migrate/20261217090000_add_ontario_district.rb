# frozen_string_literal: true

# Adds the Town of Ontario, NY (ZIP 14519) as a district-level Neighbourhood
# under Monroe County, matching the ONTARIO entry in config/geo/us_zips.yml.
# Pure insert — no existing rows are touched, so no addresses, partners or
# service areas are affected. Idempotent: safe to re-run.
class AddOntarioDistrict < ActiveRecord::Migration[8.1]
  COUNTY_CODE = '36055000' # Monroe County NY FIPS 36055, padded to 9
  ONTARIO_CODE = 'ONTARIO' # 7 chars, within the 5..9 unit_code_value validation

  def up
    county = Neighbourhood.find_by(unit_code_value: COUNTY_CODE, unit: :county)
    raise 'Monroe County not found — run db:seed first' unless county

    Neighbourhood.find_or_create_by!(unit_code_value: ONTARIO_CODE) do |n|
      n.name = 'Ontario'
      n.name_abbr = 'Ontario'
      n.unit = :district
      n.unit_code_key = 'TOWN'
      n.unit_name = 'Town'
      n.release_date = Neighbourhood::LATEST_RELEASE_DATE
      n.parent = county
      n.level = 2
    end
  end

  def down
    ontario = Neighbourhood.find_by(unit_code_value: ONTARIO_CODE)
    return unless ontario
    raise 'Cannot remove ONTARIO: still referenced by addresses or service areas' if ontario.addresses.exists? || ontario.service_areas.exists?

    ontario.destroy!
  end
end
