# frozen_string_literal: true

require_relative '../neighbourhood_importer'
require_relative '../neighbourhood_remapper'

namespace :neighbourhoods do
  desc 'find or create all available neighbourhoods'
  task import: :environment do
    NeighbourhoodImporter.run
  end

  desc 'remap site/service area/user links from old-release neighbourhoods to the latest release (DRY_RUN=1 to preview)'
  task remap_associations: :environment do
    NeighbourhoodRemapper.run(dry_run: ENV['DRY_RUN'].present?)
  end

  desc 'print per-neighbourhood address/partner counts, orphan check and geocoding resolution — run before and after the Wheatland hierarchy migration and diff the output'
  task check: :environment do
    puts '== Hierarchy =='
    Neighbourhood.order(:level, :name).each do |n|
      puts "#{n.unit_code_value.ljust(10)} #{n.name.ljust(14)} level=#{n.level} unit=#{n.unit.to_s.ljust(8)} " \
           "ancestry=#{(n.ancestry.presence || '-').ljust(8)} partners_count=#{n.partners_count}"
    end

    puts '== Addresses / partners per neighbourhood =='
    Neighbourhood.order(:level, :name).each do |n|
      addresses = Address.where(neighbourhood_id: n.id).count
      partners = Partner.joins(:address).where(addresses: { neighbourhood_id: n.id }).distinct.count
      service_areas = ServiceArea.where(neighbourhood_id: n.id).count
      puts "#{n.unit_code_value.ljust(10)} addresses=#{addresses.to_s.ljust(4)} " \
           "partners_by_address=#{partners.to_s.ljust(3)} service_areas=#{service_areas}"
    end

    puts '== Totals =='
    puts "events=#{Event.count} service_areas=#{ServiceArea.count} " \
         "orphaned_addresses=#{Address.where(neighbourhood_id: nil).count} " \
         "partners_without_address=#{Partner.where(address_id: nil).count}"

    puts '== Geocoding resolution =='
    %w[14546 14485 14569 14580].each do |zip|
      hood = Neighbourhood.find_from_postcodesio_response(PostcodeLookup.call(zip))
      puts "#{zip} -> #{hood ? "#{hood.name} (#{hood.unit})" : 'UNMAPPED'}"
    end
  end
end
