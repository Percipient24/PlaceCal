# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Admin layout", type: :request do
  let(:root_user) { create(:root_user) }
  let(:document) { Nokogiri::HTML(response.body) }

  before do
    sign_in root_user
    get "http://#{admin_host}/partners"
  end

  it "starts with a skip link to the main content" do
    first_focusable = document.at_css("body a[href], body button, body input, body select, body textarea, body [tabindex]:not([tabindex='-1'])")

    expect(first_focusable["href"]).to eq("#main-content")
    expect(first_focusable.text).to eq(I18n.t("navigation.skip_to_content"))
  end

  it "lets the main element take focus" do
    expect(document.at_css("main#main-content")["tabindex"]).to eq("-1")
  end

  it "has a menu button that controls the sidebar" do
    toggle = document.at_css("header button[aria-controls='admin-sidebar']")

    expect(toggle["aria-expanded"]).to eq("false")
    expect(toggle.text.strip).to eq(I18n.t("admin.topbar.menu"))
    expect(document.at_css("nav#admin-sidebar")["aria-label"]).to eq(I18n.t("admin.leftbar.label"))
  end

  it "marks the current page in the sidebar" do
    current = document.css("#admin-sidebar a[aria-current='page']")

    expect(current.map { |link| link.text.strip }).to eq([Partner.model_name.human(count: 2)])
  end

  it "gives the sidebar sections h2 headings and no nested navigation" do
    expect(document.css("#admin-sidebar h2").map(&:text)).to include(I18n.t("admin.leftbar.content_types"))
    expect(document.css("#admin-sidebar h6, #admin-sidebar nav")).to be_empty
  end

  describe "topbar role label" do
    def topbar_label_for(user)
      sign_in user
      get "http://#{admin_host}/partners"
      Nokogiri::HTML(response.body).at_css("header a[href='#{admin_root_path}'] span:last-child").text.strip
    end

    it "shows Root Admin for a root user" do
      expect(topbar_label_for(root_user)).to eq("Root Admin")
    end

    it "shows National Admin for a national admin" do
      user = create(:user, role: "national_admin")
      expect(topbar_label_for(user)).to eq("National Admin")
    end

    it "shows Editor for an editor" do
      expect(topbar_label_for(create(:editor_user))).to eq("Editor")
    end

    it "shows Partnership Admin for a citizen with a partnership" do
      user = create(:partnership_admin)
      expect(topbar_label_for(user)).to eq("Partnership Admin")
    end

    it "shows Partner Admin for a citizen with a partner but no partnership" do
      user = create(:partner_admin)
      expect(topbar_label_for(user)).to eq("Partner Admin")
    end

    it "shows Admin for a citizen with no associations" do
      expect(topbar_label_for(create(:citizen_user))).to eq("Admin")
    end
  end
end
