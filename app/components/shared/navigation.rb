# frozen_string_literal: true

class Components::Shared::Navigation < Components::Base
  theme_scope :navigation,
              parts: {
                root: 'The site header: branding, menu toggle and menu. The variant says whether it is the directory\'s or a site\'s.',
                branding: 'The link home holding the site name and logo.',
                logo: 'The logo img, absolutely positioned beside the site name (an img for uploaded ones too).',
                toggle: 'The menu button below lg on the directory and md on a site.',
                toggle_label: 'The visible "Menu" beside the toggle\'s icon. On the directory, and on a site whose theme sets menu_label.',
                menu: 'The nav holding the menu\'s list of links.',
                item: 'One menu item, holding its link.',
                link: 'A menu link. The current page\'s carries aria-current.',
                cta: 'The menu item holding the theme\'s call-to-action button. Only when the theme sets nav_cta.'
              },
              variants: { root: %i[directory site] },
              tokens: %i[--color-background --color-foreground --color-home-background --color-primary --color-rules --color-secondary --color-tertiary
                         --font-weight-semibold --font-weight-bold --font-weight-extra-bold --text-base --text-xl --text-2xl --tracking-wide]

  # Each element's classes for the nationwide directory and for a site, appended to its shared base classes.
  CONTEXTS = {
    directory: {
      # The flash bar below takes over from the rule as the edge between header and page.
      # Extra headroom for the tall logo in the 600-900px range (py-6 split so the ranged pt wins)
      header: ['container-public pt-6 pb-6 min-[600px]:max-[900px]:pt-8 bg-background border-b border-rules [&:has(~main>[data-flash])]:border-b-0'],
      # ms reserves the logo's negative offset on the left (heading em at >=600px);
      # from 1388px the centered container's margin absorbs the bleed instead, so drop it there.
      branding: ['h-10 md:h-12', 'ms-[1.775em] min-[1388px]:ms-0 max-[600px]:ms-[2em]'],
      toggle: ['text-foreground', 'md:me-4', 'lg:hidden'],
      menu: [
        # Matches container-public's padding so the dropdown sits flush without overflowing.
        '-mx-3 md:-mx-5',
        'pt-4 gap-0.5  lg:row-start-1 lg:col-start-2 lg:col-span-1',
        'md:flex-row md:gap-8 md:pt-3 md:pb-4 md:mt-6',
        'md:max-lg:is-hidden:py-0 md:max-lg:is-hidden:mt-4.5 md:max-lg:bg-home-background',
        # invisible takes the collapsed menu's links out of the tab order.
        'max-lg:is-hidden:h-0 max-lg:is-hidden:invisible',
        'lg:justify-end lg:items-baseline lg:mx-0 lg:mt-1.5 lg:py-0'
      ],
      item: ['max-md:bg-home-background max-md:py-3'],
      link: [
        'text-foreground font-bold',
        'after:h-0.75 after:mt-0.5 after:transition-colors after:duration-300',
        'hover:after:bg-foreground'
      ],
      link_active: 'after:bg-foreground'
    },
    site: {
      header: ['mx-4 pt-4 min-[600px]:max-[900px]:pt-6', 'lg:mx-12 lg:py-6'],
      # No ms-0 at 1388px here: the site header only has lg:mx-12 (48px) of margin,
      # not enough to absorb the logo's ~49px bleed, so keep the reserved space.
      branding: ['h-12', 'ms-[1.775em] max-[600px]:ms-[2em]'],
      toggle: ['text-background', 'md:me-4', 'md:hidden'],
      menu: [
        # Matches the header's mx-4, so the open dropdown runs edge to edge without widening the page.
        '-mx-4 gap-1 mt-4',
        'max-md:pb-1 max-md:bg-tertiary max-md:is-hidden:h-0 max-md:is-hidden:pb-0',
        'max-md:is-hidden:invisible',
        'md:-mx-4',
        'md:max-lg:px-2 md:max-lg:bg-foreground',
        'lg:row-start-1 lg:col-start-2 lg:col-span-1 lg:gap-8 lg:m-0'
      ],
      item: [
        'py-4 duration-300 transition-none',
        'max-md:bg-foreground max-md:transition-colors max-md:hover:bg-tertiary',
        'md:max-lg:justify-evenly md:max-lg:grow'
      ],
      link: [
        'text-background font-extra-bold tracking-wide uppercase',
        'max-md:text-xl',
        'md:after:h-1 md:hover:after:bg-primary',
        'lg:text-foreground'
      ],
      link_active: 'md:after:bg-primary'
    }
  }.transform_values { |looks| looks.transform_values(&:freeze).freeze }.freeze

  prop :navigation, Array # Array of tuples of [name, URL]
  prop :site, _Nilable(::Site), default: nil
  # Passed down from the layout so the component stays a pure renderer.
  prop :region_tags, Array, default: -> { [] }
  prop :selected_region, _Nilable(::Tag), default: nil
  # Optional override for the nil-site CTA pill (defaults to "Join us" →
  # get-in-touch). The join marketing site swaps in "Book a demo".
  prop :cta_label, _Nilable(String), default: nil
  prop :cta_path, _Nilable(String), default: nil

  def view_template
    header(**part(:root, variant: @site.nil? ? :directory : :site,
                         class: ['grid grid-cols-main-auto items-center print:hidden', *look[:header]], data: { controller: 'mobile-menu' })) do
      render_branding
      render_toggle
      render_menu
    end
  end

  private

  def look
    CONTEXTS[@site.nil? ? :directory : :site]
  end

  def render_branding
    link_to(root_path, **part(:branding, class: [
                                'row-start-1 col-start-1 inline-flex items-center no-underline translate-y-[-0.4em] max-[600px]:translate-y-[0]',
                                # The logo hangs ~1.6em (heading font) left of the name; the
                                # link margin (look[:branding]) doesn't fully cover it at
                                # 600-900px, where the container padding is only 20px — add
                                # real left space there.
                                'min-[600px]:max-[900px]:ps-4',
                                *look[:branding]
                              ])) do
      render_site_name
    end
  end

  # Decorative: the heading wrapping it names the link. Always an <img>, never
  # inline markup, so an uploaded SVG can't run script or restyle the page.
  # Sits inside the heading so its absolute position resolves against the
  # name's box, not the whole nav.
  def render_logo
    logo_url = @site&.logo&.url.presence
    src = logo_url || '/images/logo/mybackyard_today_logo.svg'
    # Always absolute against the heading (see render_site_name). max-w/h-none:
    # Tailwind's preflight caps img at 100% of its container, which here is the
    # heading's text height — the logo must be free to exceed it.
    logo_class = 'absolute left-[-1.625em] max-[600px]:left-[-1.525em] top-[-0.445em] max-w-none max-h-none ' \
                 'h-(--navigation-logo-height) w-(--navigation-logo-width)'
    image_tag(src, alt: '', **part(:logo, class: logo_class))
  end

  def render_site_name
    name = @site.nil? ? 'Home' : @site.name
    # relative: the logo img is absolutely positioned against this heading's
    # box, so the name stays in the normal flow and drives the anchor.
    # Always an h2: every page supplies its own h1 in its hero, so the branding
    # is a label, not the page title. font-regular (not font-normal — that
    # utility isn't a theme key here): h2's base style is bold, but the display
    # face (Black Han Sans) is single-weight 400, so bold would only be
    # browser-synthesized.
    heading_class = 'relative font-display font-regular text-2xl md:text-3xl ' \
                    'leading-none text-foreground whitespace-nowrap uppercase'
    h2(class: heading_class) do
      plain(name)
      render_logo
    end
    return unless @site

    # Blank in core, so most sites announce just their name; a theme may
    # give itself a strapline through theme_overrides.
    strapline = t('navigation.site.strapline')
    p(class: 'sr-only') { strapline } if strapline.present?
  end

  def render_menu
    nav(**part(:menu, id: 'site-menu', class: menu_nav_classes, aria_label: t('navigation.primary'),
                      data: { mobile_menu_target: 'menu' })) do
      ul(class: 'contents') do
        @navigation.each do |link_text, link_path|
          li(**part(:item, class: menu_li_classes)) do
            active_link_to(link_text, link_path, **part(:link, data: { turbolinks: false }), base_css_class: menu_link_classes, active_css_class: menu_active_classes)
          end
        end
        render_join_button if @site.nil?
        render_region_filter if show_region_filter?
        render_theme_cta if theme_cta
      end
    end
  end

  # Theme region control (#3368): a theme may opt in with `nav_region_filter
  # true`, and even then it only actually shows once the site has something
  # to filter by, same as the region filter rendered above a listing.
  def show_region_filter?
    Current.theme.nav_region_filter? && @region_tags.size >= 2
  end

  def render_region_filter
    li do
      Sites::RegionFilter(tags: @region_tags, selected: @selected_region, embedded: true)
    end
  end

  # Theme call-to-action (#3368 D1): a theme may register `nav_cta`, for
  # example a Donate link; core renders it as the last nav item.
  def theme_cta
    return @theme_cta if defined?(@theme_cta)

    @theme_cta = Current.theme.nav_cta
  end

  def render_theme_cta
    options = {}
    # A CTA off to another site (a donation platform, say) opens in a new tab;
    # one pointing at a page of this site must not.
    if external_url?(theme_cta[:url])
      options[:target] = '_blank'
      options[:rel] = 'noopener'
    end

    li(**part(:cta, class: 'text-center max-md:py-3')) do
      UI::Button(variant: :light, href: theme_cta[:url], **options) { t(theme_cta[:label_key]) }
    end
  end

  # @param url [String]
  # @return [Boolean] whether the URL names a host other than this request's
  def external_url?(url)
    host = Addressable::URI.parse(url.to_s).host
    host.present? && host != request.host
  rescue Addressable::URI::InvalidURIError
    false
  end

  # Stays on get-in-touch until the join site's copy is agreed.
  def render_join_button
    li(class: 'text-center max-md:py-3') do
      UI::Button(variant: :secondary_flat, href: @cta_path || get_in_touch_path) { @cta_label || t('navigation.directory.join') }
    end
  end

  def menu_li_classes
    ['text-center', *look[:item]]
  end

  def menu_link_classes
    ['text-base no-underline', 'after:block after:mx-auto after:w-10', *look[:link]].join(' ')
  end

  def menu_active_classes
    look[:link_active]
  end

  def menu_nav_classes
    [
      'row-start-2 col-start-1 col-span-2 flex flex-col justify-evenly is-hidden',
      'h-auto overflow-clip transition-[display,height,margin-top,padding-block] duration-300',
      'md:flex-row',
      *look[:menu]
    ]
  end

  # The directory always labels its menu toggle; a site does so only when its
  # theme opts in with `menu_label true` (#3368 D1).
  def show_menu_label?
    @site.nil? || Current.theme.menu_label?
  end

  def render_toggle
    button(**part(:toggle, type: 'button', class: ['row-start-1 col-start-2 flex gap-2 ms-auto me-1.5 items-center', *look[:toggle]],
                           aria_label: t('navigation.menu'),
                           aria_expanded: 'false', aria_controls: 'site-menu',
                           data: { mobile_menu_target: 'toggle', action: 'click->mobile-menu#toggle', turbo: 'false' })) do
      # The accessible name is always there; the visible label beside the icon
      # is what a theme opts into.
      span(**part(:toggle_label, class: 'text-base font-semibold')) { t('navigation.menu') } if show_menu_label?
      raw(view_context.icon(:misc_menu, size: nil, css_class: 'size-8 fill-secondary'))
    end
  end
end
