# frozen_string_literal: true

module OgImage
  # A listing or static page: the page's name, under its site's name or MyBackyardToday's.
  class PageCard < BaseCard
    include SiteHero

    def initialize(page_title, site: nil)
      super()
      @page_title = page_title
      @site = site
    end

    private

    attr_reader :site

    def subject_site
      site
    end

    def label
      site ? site.name : 'MyBackyardToday'
    end

    def title
      @page_title
    end

    def accent
      ACCENTS[:page]
    end

    def rows
      [[:globe, domain]]
    end

    def domain
      bare_domain(site ? site.canonical_url : ::Site::DIRECTORY_URL)
    end
  end
end
