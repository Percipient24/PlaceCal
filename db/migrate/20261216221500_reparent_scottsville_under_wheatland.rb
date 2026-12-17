# frozen_string_literal: true

# Restructures the Monroe County (NY) hierarchy from flat towns to
#   Town of Wheatland (district, WHEATDN)
#     └── Scottsville (SCOTTSVL), Mumford (MUMFORD), Garbutt (GARBUTT) — wards
#
# The existing SCOTTSVL row is reparented IN PLACE: its id never changes, so
# every addresses.neighbourhood_id, service_areas, sites_neighbourhoods and
# neighbourhoods_users row keeps pointing at it. Nothing is deleted, so no
# partner loses its location. Geocoding keeps working because UsZipLookup
# emits the place code as admin_ward and find_from_postcodesio_response
# matches it — SCOTTSVL addresses now land on the ward row directly.
class ReparentScottsvilleUnderWheatland < ActiveRecord::Migration[8.1]
  COUNTY_CODE = '36055000' # Monroe County NY FIPS 36055, padded to 9
  WHEATLAND_CODE = 'WHEATDN'

  # code => place name; SCOTTSVL is the pre-existing row, reparented below
  VILLAGES = {
    'SCOTTSVL' => 'Scottsville',
    'MUMFORD' => 'Mumford',
    'GARBUTT' => 'Garbutt'
  }.freeze

  def up
    county = Neighbourhood.find_by(unit_code_value: COUNTY_CODE, unit: :county)
    raise 'Monroe County not found — run db:seed first' unless county

    wheatland = Neighbourhood.find_or_create_by!(unit_code_value: WHEATLAND_CODE) do |n|
      n.name = 'Wheatland'
      n.name_abbr = 'Wheatland'
      n.unit = :district
      n.unit_code_key = 'TOWN'
      n.unit_name = 'Town'
      n.release_date = Neighbourhood::LATEST_RELEASE_DATE
      n.parent = county
      n.level = 2
    end

    VILLAGES.each do |code, name|
      village = Neighbourhood.find_or_initialize_by(unit_code_value: code)
      village.assign_attributes(
        name:,
        name_abbr: name,
        unit: :ward,
        unit_code_key: 'VILLAGE',
        unit_name: 'Village',
        release_date: Neighbourhood::LATEST_RELEASE_DATE,
        level: 1,
        parent: wheatland
      )
      village.save!
    end

    Neighbourhood.refresh_partners_count!
  end

  def down
    county = Neighbourhood.find_by(unit_code_value: COUNTY_CODE, unit: :county)
    wheatland = Neighbourhood.find_by(unit_code_value: WHEATLAND_CODE)
    return unless county && wheatland

    # Scottsville back to a district under the county; still in place, id unchanged
    scottsville = Neighbourhood.find_by(unit_code_value: 'SCOTTSVL')
    scottsville&.update!(unit: :district, unit_code_key: 'TOWN', unit_name: 'Town', level: 2, parent: county)

    # Only remove the new rows when nothing references them
    %w[MUMFORD GARBUTT WHEATDN].each do |code|
      node = Neighbourhood.find_by(unit_code_value: code)
      next unless node

      raise "Cannot remove #{code}: still referenced by addresses or service areas" if node.addresses.exists? || node.service_areas.exists?

      node.destroy!
    end
  end
end
