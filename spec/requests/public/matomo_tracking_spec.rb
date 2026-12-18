# frozen_string_literal: true

require "rails_helper"

# The Matomo tracker only renders in production, so these examples stub
# Rails.env.production? rather than booting a production environment.
RSpec.describe "Matomo tracking", type: :request do
  around do |example|
    keys = %w[MATOMO_URL MATOMO_SITE_ID MATOMO_TOKEN_AUTH]
    saved = ENV.to_h.slice(*keys)
    keys.each { |key| ENV.delete(key) }
    begin
      example.run
    ensure
      keys.each { |key| ENV.delete(key) }
      saved.each { |key, value| ENV[key] = value }
    end
  end

  before do
    allow(Rails.env).to receive(:production?).and_return(true)
  end

  describe "the JavaScript page-view tracker" do
    it "renders no tracker when Matomo is not configured" do
      get "http://lvh.me/"

      expect(response).to be_successful
      expect(response.body).not_to include("_paq")
      expect(response.body).not_to include("matomo.js")
    end

    it "renders no tracker when only MATOMO_URL is set" do
      ENV["MATOMO_URL"] = "https://stats.example.com"

      get "http://lvh.me/"

      expect(response).to be_successful
      expect(response.body).not_to include("_paq")
    end

    it "renders the cookieless tracker for the configured URL and site ID" do
      ENV["MATOMO_URL"] = "https://stats.example.com/" # trailing slash is normalized away
      ENV["MATOMO_SITE_ID"] = "7"

      get "http://lvh.me/"

      expect(response).to be_successful
      expect(response.body).to include("var u = \"https://stats.example.com/\";")
      expect(response.body).to include("_paq.push(['disableCookies']);")
      expect(response.body).to include("_paq.push(['setSiteId', '7']);")
      expect(response.body).to include("_paq.push(['setTrackerUrl', u + 'matomo.php']);")
      expect(response.body).to include("g.src = u + 'matomo.js'")
    end
  end

  describe "server-side iCal download tracking" do
    let(:partner) { create(:riverside_partner) }
    let!(:event) do
      create(:event, organiser: partner, address: partner.address,
                     dtstart: 1.day.from_now, dtend: 1.day.from_now + 1.hour)
    end
    let(:hits) { Queue.new }

    before do
      allow(Net::HTTP).to receive(:post_form) { |uri, params| hits << [uri.to_s, params] }
    end

    it "posts no hit when Matomo is not configured" do
      get events_url(host: "lvh.me", format: :ics)

      expect(response).to be_successful
      expect(hits).to be_empty
    end

    it "posts no hit when the token is missing" do
      ENV["MATOMO_URL"] = "https://stats.example.com"
      ENV["MATOMO_SITE_ID"] = "7"

      get events_url(host: "lvh.me", format: :ics)

      expect(response).to be_successful
      expect(hits).to be_empty
    end

    it "posts a hit to the configured Matomo when fully configured" do
      ENV["MATOMO_URL"] = "https://stats.example.com/"
      ENV["MATOMO_SITE_ID"] = "7"
      ENV["MATOMO_TOKEN_AUTH"] = "secret-token"

      get events_url(host: "lvh.me", format: :ics)

      expect(response).to be_successful
      uri, params = Timeout.timeout(5) { hits.pop }
      expect(uri).to eq("https://stats.example.com/matomo.php")
      expect(params).to include(idsite: "7", token_auth: "secret-token", rec: "1")
      expect(params[:download]).to end_with(".ics")
    end
  end
end
