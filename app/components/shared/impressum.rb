# frozen_string_literal: true

# Footer small print. The wrapping footer owns the styling.
class Components::Shared::Impressum < Components::Base
  prop :logo, _Boolean, default: true
  # Partner sites print the registered company details as well.
  prop :company_details, _Boolean, default: false
  # On dark backgrounds, use the light (-light) logo variants instead of the
  # dark ones.
  prop :on_dark, _Boolean, default: false

  def view_template
    render_logo if @logo
    if @company_details
      render_company_details
    else
      UI::Cluster(gap: :sm, justify: :between, align: :stretch) do
        span { copyright }
        span(class: 'hidden') do
          plain t('colophon.build')
          whitespace
          UI::Link(href: AppVersion.url, tone: :muted) { AppVersion.label(fallback: 'main') }
        end
      end
    end
  end

  private

  def copyright
    "#{t('colophon.year', year: Time.zone.today.year)} #{t('colophon.copyright')}"
  end

  def render_company_details
    p(class: 'my-2') do
      plain copyright
      # br
      # plain t('colophon.company')
      # br
      # plain t('colophon.address')
    end
    p(class: 'my-2 hidden') do
      plain t('colophon.build')
      whitespace
      tag.tt { link_to(AppVersion.label(fallback: 'main'), AppVersion.url, class: UI::Link.css(tone: :inherit)) }
    end
  end

  # "Powered by" row: PlaceCal logo linking to placecal.org, a divider, then the
  # GfSC logo linking to gfsc.community.
  def render_logo
    UI::Cluster(gap: :sm, align: :center, class: 'mb-4 italic') do
      span(class: 'leading-none') { plain t('colophon.powered_by') }
      # inline-flex + items-center so the img centers in the link's box; an
      # inline img otherwise baseline-sits, leaving descender space below.
      # [color:inherit]: base styles links to --color-foreground; the inlined
      # currentColor logos must follow the surrounding text colour instead.
      link_to('https://placecal.org', aria_label: t('colophon.placecal_logo_alt'), class: 'inline-flex items-center [color:inherit]') do
        render_logo_image("home/icons/logo-#{@on_dark ? 'light' : 'dark'}.svg", t('colophon.placecal_logo_alt'))
      end
      span(aria_hidden: 'true', class: 'leading-none not-italic') { '|' }
      link_to('https://gfsc.community', aria_label: t('colophon.gfsc_logo_alt'), class: 'inline-flex items-center [color:inherit]') do
        render_logo_image("gfsc-logo-#{@on_dark ? 'light' : 'dark'}.svg", t('colophon.gfsc_logo_alt'))
      end
    end
  end

  # On dark backgrounds the -light variants use fill="currentColor", so they must
  # be inlined (an <img> SVG can't inherit the page's text colour); inline them.
  def render_logo_image(name, alt)
    if @on_dark
      # Strip ids: several of these inline on one page, and none reference them.
      raw safe(view_context.svg_image(name, alt_text: alt, css_class: 'h-6 w-auto').gsub(/\s+id="[^"]*"/, ''))
    else
      image_tag(name, class: 'h-6 w-auto', alt:)
    end
  end
end
