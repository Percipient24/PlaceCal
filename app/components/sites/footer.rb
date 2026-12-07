# frozen_string_literal: true

class Components::Sites::Footer < Components::Base
  theme_scope :footer,
              parts: { root: 'The site footer.' },
              tokens: %i[--color-background --color-foreground --color-primary --color-rules --color-rules-dark --color-tertiary-light
                         --font-weight-bold --font-weight-extra-bold --leading-normal --text-sm --text-detail --text-base --text-2xl --tracking-wide]

  include Phlex::Rails::Helpers::MailTo

  prop :site, _Nilable(::Site), :positional, default: nil
  # The derived site navigation (SiteNavigation), passed through by the layout.
  prop :navigation, _Nilable(_Array(_Any)), default: nil

  HEADING = 'allcaps text-sm leading-normal mt-0 mb-5'
  # Keeps each contact label on the same line as its value.
  NBSP = "\u00A0"
  HR = 'col-span-full w-full border-3 border-tertiary-light'

  def view_template
    footer(**part(:root, class: 'bg-foreground text-background text-detail leading-normal py-12 print:hidden')) do
      div(class: 'container-public') do
        # One column at every breakpoint, like the header's middle-breakpoint
        # layout: the lockup gets a full-width row, with the nav and enquiries
        # stacked below it.
        UI::Grid(cols: { base: 1 }) { render_footer_content }
      end
    end
  end

  private

  def render_footer_content
    render_logo
    hr(class: HR)
    render_nav
    render_site_enquiries if @site&.site_admin
    render_general_enquiries
    hr(class: HR)
    render_impressum
  end

  # The brand lockup (wordmark + site name) instead of the PlaceCal logo.
  def render_logo
    # ms reserves the wordmark's negative left offset, exactly as the header's
    # branding does, so the logo never stretches out of the container.
    div(class: 'col-span-full self-center ms-[1.775em] max-[600px]:ms-[2em]') do
      Shared::BrandLockup(name: @site&.name || t('navigation.directory.home'),
                          logo_src: '/images/logo/mybackyard_today_logo-light.svg', inline: true)
    end
  end

  def render_nav
    div(class: 'col-span-full text-base') do
      h2(class: HEADING, id: 'footer-nav-heading') { t('footer.site_navigation') }
      # Named, so a screen reader's landmark menu distinguishes this nav from
      # the header's rather than listing "navigation" twice.
      nav(role: 'navigation', aria_labelledby: 'footer-nav-heading') do
        ul(class: 'list-none ml-0 pl-0') do
          nav_links.each do |label, path|
            li(class: 'inline-block mr-2') { active_link_to(label, path, base_css_class: UI::Link.css(tone: :inherit)) }
          end
        end
      end
    end
  end

  # The footer shows the same derived site nav as the header (#3368 D6), so the
  # region param, the news link, the theme's pages and its nav_join rule all
  # follow from one place, plus the legal and log-in links the footer has
  # always carried. A theme that registers its own `privacy` page arrives with
  # the derived links, so the fixed privacy link is not added twice.
  #
  # Rendered without a derived nav (previews and component specs; the layout
  # always passes one) it falls back to the three links every site nav opens
  # with, so the footer is never empty.
  def nav_links
    links = Array(@navigation).presence&.dup || core_nav_links
    links << [t('navigation.site.accessibility'), accessibility_path]
    links << [t('navigation.site.privacy'), privacy_path] unless links.any? { |(_label, path)| path == privacy_path }
    links << [t('navigation.site.terms'), terms_of_use_path]
    links << [t('navigation.site.log_in'), new_user_session_path]
    links
  end

  def core_nav_links
    [
      [t('navigation.site.events'), events_path],
      [t('navigation.site.partners'), partners_path]
    ]
  end

  def render_site_enquiries
    div(class: 'col-span-full') do
      h2(class: HEADING) { t('footer.site_enquiries', site: @site.name) }
      p(class: 'my-2') { @site.site_admin.full_name }
      p(class: 'my-2') { render_site_contact_info }
    end
  end

  def render_site_contact_info
    if @site.site_admin.phone&.length&.positive?
      strong { t('footer.phone_label') }
      plain NBSP
      plain @site.site_admin.phone
      br
    end
    strong { t('footer.email_label') }
    plain NBSP
    UI::Link(href: "mailto:#{@site.site_admin.email}", tone: :inherit) { @site.site_admin.email }
  end

  def render_general_enquiries
    div(class: 'col-span-full') do
      h2(class: HEADING) { t('footer.general_enquiries') }
      p(class: 'my-2') { t('footer.get_in_touch') }
      p(class: 'my-2') do
        strong { t('footer.email_label') }
        whitespace
        email = @site&.contact_email.presence || ContactRequest::DEFAULT_RECIPIENT
        UI::Link(href: "mailto:#{email}", tone: :inherit) { email }
      end
    end
  end

  def render_impressum
    div(class: 'col-span-full mt-12 text-rules-dark', data_nosnippet: true) do
      Shared::Impressum(logo: true, company_details: true, on_dark: true)
    end
  end
end
