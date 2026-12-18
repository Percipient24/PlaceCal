# frozen_string_literal: true

require 'vips'

module OgImage
  # Bump to invalidate cached cards when the design changes.
  VERSION = 7

  # Renders 1200x630 Open Graph share card PNGs with libvips.
  #
  # Layout system (issue #2077), rebranded to MyBackyardToday: an off-white
  # canvas with a colour-coded category pill, a Trocchi title, icon + text
  # detail rows and the MyBackyardToday logo as a bottom-right watermark.
  # Colours mirror the public site's tokens (app/tailwind/public/_theme.css).
  # Subclasses supply content via #label, #title, #rows etc.
  #
  # Site-backed cards also share an optional hero-image background layout
  # here, opted into through SiteHero.
  # rubocop:disable-next Metrics/ClassLength -- cohesive drawing helpers + hero layout
  class BaseCard
    WIDTH = 1200
    HEIGHT = 630

    # MyBackyardToday palette, mirroring the public site's tokens
    # (app/tailwind/public/_theme.css): PAPER is the page background
    # (--color-background), INK the copy colour (--color-foreground) and
    # ICON_MUTED the tertiary tone used for icons (--color-tertiary).
    PAPER = '#fefefa'
    INK = '#244b5a'
    ICON_MUTED = '#786551'

    # Category pill colours, again from the site's tokens.
    ACCENTS = {
      event: '#bfce88',       # --color-secondary (sage)
      partner: '#e66f67',     # --color-secondary-deep (salmon)
      partnership: '#74d4ec', # --color-home-blue
      site: '#f4cf33',        # --color-primary (yellow)
      page: '#f1e9da'         # --color-rules
    }.freeze

    PADDING_X = 90
    PADDING_TOP = 84
    PILL_HEIGHT = 44
    TITLE_MAX_WIDTH = 1000
    TITLE_MAX_HEIGHT = 240
    ROW_ICON_SIZE = 32
    ROW_ICON_GAP = 16
    ROW_GAP = 17
    META_MAX_WIDTH = WIDTH - (PADDING_X * 2) - ROW_ICON_SIZE - ROW_ICON_GAP

    # Hero-background layout (site-backed cards): the hero fills the canvas
    # behind a scrim with the identity in a rounded paper panel pinned left.
    PANEL_X = 64
    PANEL_Y = 64
    PANEL_WIDTH = 600
    PANEL_HEIGHT = HEIGHT - (PANEL_Y * 2)
    PANEL_PAD_X = 58
    PANEL_TEXT_WIDTH = PANEL_WIDTH - (PANEL_PAD_X * 2)

    ASSETS_DIR = Rails.root.join('app/assets/images/og')

    # Brand lockup, copied from the site header/footer (Components::Shared::Navigation
    # and Components::Shared::BrandLockup): the logo SVG — pin on the left, thin
    # "mybackyard.today" wordmark along the bottom — with the site (or directory)
    # name in the Black Han Sans display face set into the wordmark's empty
    # upper-right area, its baseline tucked just above the wordmark.
    #
    # All values are in the logo SVG's 512x128 viewBox units, derived from the
    # header's CSS geometry (logo 358x88 at -1.625em/-0.445em against a 40px
    # display-face line box; Black Han Sans ascent 790/1000 em with line-height:1
    # puts the baseline 0.79em below the line-box top).
    LOCKUP_VIEWBOX_WIDTH = 512.0
    LOCKUP_VIEWBOX_HEIGHT = 128.0
    LOCKUP_NAME_X = 93.0
    LOCKUP_BASELINE_Y = 71.85
    LOCKUP_FONT_SIZE = 58.18
    # Right edge the name may reach before the font shrinks to fit; keeps long
    # site names inside the logo canvas instead of overflowing the card.
    LOCKUP_NAME_MAX_RIGHT = 500.0
    DISPLAY_FACE = 'Black Han Sans'

    # Feather-style icons matching the event page detail set.
    ICON_PATHS = {
      clock: '<circle cx="12" cy="12" r="10"/><polyline points="12 6 12 12 16 14"/>',
      calendar: '<rect x="3" y="4" width="18" height="18" rx="2"/><line x1="16" y1="2" x2="16" y2="6"/>' \
                '<line x1="8" y1="2" x2="8" y2="6"/><line x1="3" y1="10" x2="21" y2="10"/>',
      map_pin: '<path d="M21 10c0 7-9 13-9 13s-9-6-9-13a9 9 0 0 1 18 0z"/><circle cx="12" cy="10" r="3"/>',
      users: '<path d="M17 21v-2a4 4 0 0 0-4-4H5a4 4 0 0 0-4 4v2"/><circle cx="9" cy="7" r="4"/>' \
             '<path d="M23 21v-2a4 4 0 0 0-3-3.87"/><path d="M16 3.13a4 4 0 0 1 0 7.75"/>',
      globe: '<circle cx="12" cy="12" r="10"/><line x1="2" y1="12" x2="22" y2="12"/>' \
             '<path d="M12 2a15.3 15.3 0 0 1 4 10 15.3 15.3 0 0 1-4 10 15.3 15.3 0 0 1-4-10 15.3 15.3 0 0 1 4-10z"/>',
      map: '<polygon points="1 6 1 22 8 18 16 22 23 18 23 2 16 6 8 2 1 6"/>' \
           '<line x1="8" y1="2" x2="8" y2="18"/><line x1="16" y1="6" x2="16" y2="22"/>'
    }.freeze

    def to_png
      render.write_to_buffer('.png')
    end

    # The name set in the lockup's display face, matching the header of the
    # host serving the card: the card's own subject site where it has one,
    # else the request's site (Current.site), else the directory's name.
    # Public so OgImagesController can fold it into the cache key — event and
    # partner cards are served on every host, so their lockup name varies per
    # host while the rest of their cache key does not.
    def lockup_name
      subject_site&.name || Current.site&.name || I18n.t('navigation.directory.home')
    end

    private

    # The site this card is about, where it has one. Site-backed subclasses
    # override; event, partner and brand cards fall through to the host.
    def subject_site
      nil
    end

    def render
      return render_with_hero if hero_path.present?

      canvas = background
      canvas = compose_content(canvas)
      compose_watermark(canvas)
    end

    # Full-bleed hero with a soft scrim for legibility and the identity
    # vertically centred in a rounded paper panel pinned left. Opted into by
    # site-backed subclasses that override #hero_path.
    def render_with_hero
      canvas = photo(hero_path, width: WIDTH, height: HEIGHT)
      canvas = composite(canvas, scrim, 0, 0)
      canvas = composite(canvas, panel, PANEL_X, PANEL_Y)

      pill_img = pill(label, accent, label_colour, size: 20, pad: 22, height: 40)
      title_img = text(title, size: 58, face: 'Trocchi', colour: INK, line_height: 1.03,
                              wrap_width: PANEL_TEXT_WIDTH, max_height: 220)
      row_imgs = rows.filter_map do |icon, value|
        next if value.blank?

        [icon_image(icon, size: 30),
         text(value, size: 26, face: 'Rawline SemiBold', colour: INK, max_width: PANEL_TEXT_WIDTH - 45)]
      end
      lockup = hero_lockup

      total = pill_img.height + 24 + title_img.height + 28 +
              (row_imgs.size * 45) - 15 + 34 + lockup.height
      x = PANEL_X + PANEL_PAD_X
      y = PANEL_Y + ((PANEL_HEIGHT - total) / 2)

      canvas = composite(canvas, pill_img, x, y)
      y += pill_img.height + 24
      canvas = composite(canvas, title_img, x, y)
      y += title_img.height + 28
      row_imgs.each do |icon_img, text_img|
        canvas = composite(canvas, icon_img, x, y)
        canvas = composite(canvas, text_img, x + 45, y + ((30 - text_img.height) / 2))
        y += 30 + 15
      end
      composite(canvas, lockup, x, y + 34 - 15)
    end

    # Path to a full-bleed hero image, or nil for the type-only layout.
    def hero_path
      nil
    end

    # Branding pinned to the bottom of the hero panel: the full lockup with
    # the site's name, as the site's own header shows it.
    def hero_lockup
      lockup(lockup_name, height: 32, opacity: 0.85)
    end

    # linear-gradient(105deg, rgba(43,36,31,.34) 0%, .10 42%, transparent 64%)
    # expressed as an SVG gradient: CSS 105deg gives the direction vector
    # (sin 105, -cos 105), drawn here through the canvas centre.
    def scrim
      svg(<<~SVG)
        <svg xmlns="http://www.w3.org/2000/svg" width="#{WIDTH}" height="#{HEIGHT}">
          <defs>
            <linearGradient id="scrim" gradientUnits="userSpaceOnUse"
                            x1="-39" y1="144" x2="1239" y2="486">
              <stop offset="0" stop-color="rgb(43,36,31)" stop-opacity="0.34"/>
              <stop offset="0.42" stop-color="rgb(43,36,31)" stop-opacity="0.10"/>
              <stop offset="0.64" stop-color="rgb(43,36,31)" stop-opacity="0"/>
            </linearGradient>
          </defs>
          <rect width="#{WIDTH}" height="#{HEIGHT}" fill="url(#scrim)"/>
        </svg>
      SVG
    end

    def panel
      svg(<<~SVG)
        <svg xmlns="http://www.w3.org/2000/svg" width="#{PANEL_WIDTH}" height="#{PANEL_HEIGHT}">
          <rect width="#{PANEL_WIDTH}" height="#{PANEL_HEIGHT}" rx="24" fill="#{PAPER}"/>
        </svg>
      SVG
    end

    def background
      colour = hex_to_rgb(PAPER)
      Vips::Image.black(WIDTH, HEIGHT, bands: 3).new_from_image(colour).copy(interpretation: :srgb)
                 .bandjoin(255)
    end

    def compose_content(canvas)
      y = PADDING_TOP

      pill_img = pill(label, accent, label_colour)
      canvas = composite(canvas, pill_img, PADDING_X, y)
      y += PILL_HEIGHT + 28

      title_img = title_text(title)
      canvas = composite(canvas, title_img, PADDING_X, y)
      y += title_img.height + 36

      rows.each do |icon, value|
        next if value.blank?

        icon_img = icon_image(icon)
        text_img = text(value, size: 28, face: 'Rawline SemiBold', colour: INK, max_width: META_MAX_WIDTH)
        canvas = composite(canvas, icon_img, PADDING_X, y)
        canvas = composite(canvas, text_img, PADDING_X + ROW_ICON_SIZE + ROW_ICON_GAP,
                           y + ((ROW_ICON_SIZE - text_img.height) / 2))
        y += ROW_ICON_SIZE + ROW_GAP
      end
      @content_bottom = y

      canvas
    end

    def compose_watermark(canvas)
      logo = lockup(lockup_name, height: 38, opacity: 0.82)
      composite(canvas, logo, WIDTH - 80 - logo.width, HEIGHT - 62 - logo.height)
    end

    def bare_domain(url)
      url.sub(%r{\Ahttps?://}, '').chomp('/')
    end

    # ==== Content supplied by subclasses ====

    def label
      raise NotImplementedError
    end

    def title
      raise NotImplementedError
    end

    # @return [Array<[Symbol, String]>] icon name / text pairs
    def rows
      []
    end

    def accent
      raise NotImplementedError
    end

    def label_colour
      INK
    end

    # ==== Drawing helpers ====

    # Category pill: extrabold uppercase with 2.5px tracking on a rounded bar.
    # rubocop:disable-next Metrics/ParameterLists -- keyword args mirroring CSS pill properties
    def pill(text_value, background, foreground, size: 22, pad: 24, height: PILL_HEIGHT)
      label_img = text(text_value.upcase, size:, face: 'Rawline ExtraBold', colour: foreground,
                                          letter_spacing: 2.5)
      width = label_img.width + (pad * 2)
      bar = svg(<<~SVG)
        <svg xmlns="http://www.w3.org/2000/svg" width="#{width}" height="#{height}">
          <rect width="#{width}" height="#{height}" rx="#{height / 2}" fill="#{background}"/>
        </svg>
      SVG
      composite(bar, label_img, pad, ((height - label_img.height) / 2.0).round)
    end

    # Load an uploaded photo as an opaque width x height tile with optional
    # rounded corners applied through an alpha mask.
    # - fit: :cover (default) crops to fill, for full-bleed photos.
    # - fit: :contain shrinks the whole image to fit on a paper tile, so
    #   wide logos stay intact instead of being cropped (matches the site).
    def photo(path, width:, height:, radius: nil, fit: :cover)
      img = fitted_photo(path, width:, height:, fit:)
      return img.bandjoin(255) unless radius

      mask = svg(<<~SVG)
        <svg xmlns="http://www.w3.org/2000/svg" width="#{width}" height="#{height}">
          <rect width="#{width}" height="#{height}" rx="#{radius}" fill="#fff"/>
        </svg>
      SVG
      img.bandjoin(mask[3])
    end

    # Returns an opaque 3-band sRGB image of exactly width x height.
    def fitted_photo(path, width:, height:, fit:)
      if fit == :contain
        img = Vips::Image.thumbnail(path, width, height:, size: :down)
        img = img.colourspace(:srgb) unless img.interpretation == :srgb
        img = img.flatten(background: hex_to_rgb(PAPER)) if img.has_alpha?
        left = ((width - img.width) / 2.0).round
        top = ((height - img.height) / 2.0).round
        img.embed(left, top, width, height, extend: :background, background: hex_to_rgb(PAPER))
      else
        img = Vips::Image.thumbnail(path, width, height:, crop: :centre)
        img = img.colourspace(:srgb) unless img.interpretation == :srgb
        img = img.flatten(background: hex_to_rgb(PAPER)) if img.has_alpha?
        img
      end
    end

    def title_text(value, size: 76, line_height: 1.04)
      text(value, size:, face: 'Trocchi', colour: INK,
                  wrap_width: TITLE_MAX_WIDTH, max_height: TITLE_MAX_HEIGHT, line_height:)
    end

    # Render text via pango. Returns an RGBA image in the given colour.
    # - wrap_width enables wrapping; with max_height vips shrinks the font to fit.
    # - max_width (no wrapping) truncates with an ellipsis instead.
    # rubocop:disable Metrics/ParameterLists -- keyword args mirroring CSS text properties
    def text(value, size:, face:, colour:, weight: nil, letter_spacing: nil,
             wrap_width: nil, max_height: nil, line_height: nil, max_width: nil, align: :low)
      value = value.to_s.strip
      mask = text_mask(value, size:, face:, weight:, letter_spacing:, line_height:, wrap_width:, align:)

      if max_height && mask.height > max_height
        mask = text_mask(value, size:, face:, weight:, letter_spacing:, line_height:, wrap_width:,
                                max_height:, align:, autofit: true)
      end

      if max_width && mask.width > max_width
        value = value.dup
        while value.length > 1 && mask.width > max_width
          value = value[0..-2].rstrip
          mask = text_mask("#{value}…", size:, face:, weight:, letter_spacing:, line_height:,
                                        wrap_width:, align:)
        end
      end

      mask.new_from_image(hex_to_rgb(colour)).copy(interpretation: :srgb).bandjoin(mask)
    end

    def text_mask(value, size:, face:, weight:, letter_spacing:, line_height:, wrap_width:, align:,
                  max_height: nil, autofit: false)
      attrs = %(face="#{face}")
      attrs << %( weight="#{weight}") if weight
      attrs << %( letter_spacing="#{(letter_spacing * 1024).round}") if letter_spacing
      attrs << %( line_height="#{line_height}") if line_height
      markup = "<span #{attrs}>#{ERB::Util.html_escape(value)}</span>"

      # Point sizes at 72dpi render 1pt == 1px. With autofit the dpi is left
      # for vips to choose: it picks the largest that fits width x height,
      # shrinking overlong titles to fit.
      options = { font: size.to_s, align: }
      options[:width] = wrap_width if wrap_width
      if autofit
        options[:height] = max_height
      else
        options[:dpi] = 72
      end
      Vips::Image.text(markup, **options)
    end
    # rubocop:enable Metrics/ParameterLists

    def icon_image(name, size: ROW_ICON_SIZE, colour: ICON_MUTED)
      svg(<<~SVG)
        <svg xmlns="http://www.w3.org/2000/svg" width="#{size}" height="#{size}" viewBox="0 0 24 24"
             fill="none" stroke="#{colour}" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">
          #{ICON_PATHS.fetch(name)}
        </svg>
      SVG
    end

    def svg(markup, scale: 1.0, opacity: nil)
      img = Vips::Image.new_from_buffer(markup, '', scale:)
      img = apply_opacity(img, opacity) if opacity
      img
    end

    def svg_asset(filename, height: nil, width: nil, opacity: nil)
      buffer = File.read(ASSETS_DIR.join(filename))
      probe = Vips::Image.new_from_buffer(buffer, '')
      scale = if height
                height.to_f / probe.height
              elsif width
                width.to_f / probe.width
              else
                1.0
              end
      img = Vips::Image.new_from_buffer(buffer, '', scale:)
      img = apply_opacity(img, opacity) if opacity
      img
    end

    def apply_opacity(img, opacity)
      img * [1.0, 1.0, 1.0, opacity]
    end

    # ==== Brand lockup ====

    # The header/footer lockup rendered as one image: the logo SVG with the
    # name in the display face set into its empty upper-right area. Rendered
    # as a single SVG so librsvg positions the text baseline natively.
    #
    # @param name [String] the lockup name (uppercased here, as the header's
    #   CSS text-transform does)
    # @param logo [String] logo asset filename — the currentColor light
    #   variant for dark card backgrounds (it takes the wrapper's color, set
    #   from name_colour), the regular one for paper
    # @param name_colour [String] hex colour for the name text
    # @param height [Integer] rendered height in px; the width follows the
    #   logo's 4:1 aspect
    # @param opacity [Float, nil] applied to the whole lockup
    def lockup(name, logo: 'logo-mbt.svg', name_colour: INK, height: 38, opacity: nil)
      svg = lockup_svg(name, logo, name_colour, fit_font_size(name))
      img = Vips::Image.new_from_buffer(svg, '', scale: height / LOCKUP_VIEWBOX_HEIGHT)
      img = apply_opacity(img, opacity) if opacity
      img
    end

    # Shrinks the display face until the name fits inside the logo canvas.
    # Measured on a probe with an opaque white ground and black text: the
    # name's colour on the card is irrelevant to its width, and an explicit
    # ground keeps find_trim's background detection unambiguous (it mattes
    # transparency onto white, which would hide near-white text).
    def fit_font_size(name)
      probe = Vips::Image.new_from_buffer(probe_svg(name), '')
      left, _top, width, = probe.find_trim(threshold: 10)
      return LOCKUP_FONT_SIZE if left + width <= LOCKUP_NAME_MAX_RIGHT

      LOCKUP_FONT_SIZE * (LOCKUP_NAME_MAX_RIGHT - left) / width
    end

    def lockup_svg(name, logo, name_colour, font_size)
      # Strip the asset's own <svg> wrapper (and XML prolog) and inline its
      # body, so the name shares the logo's viewBox coordinate system. The
      # wrapper's color attribute drives currentColor logos (the light
      # variant): logo and name then share one ink colour, exactly as the
      # dark site footer inherits its text colour for the whole lockup.
      body = File.read(ASSETS_DIR.join(logo)).sub(/\A.*?<svg[^>]*>/m, '').sub(%r{</svg>\s*\z}m, '')
      <<~SVG
        <svg xmlns="http://www.w3.org/2000/svg" width="#{LOCKUP_VIEWBOX_WIDTH}" height="#{LOCKUP_VIEWBOX_HEIGHT}"
             viewBox="0 0 #{LOCKUP_VIEWBOX_WIDTH} #{LOCKUP_VIEWBOX_HEIGHT}" color="#{name_colour}">
          #{body}
          #{name_text(name, name_colour, font_size)}
        </svg>
      SVG
    end

    # A wide canvas so an overlong name renders fully and can be measured.
    def probe_svg(name)
      <<~SVG
        <svg xmlns="http://www.w3.org/2000/svg" width="4096" height="#{LOCKUP_VIEWBOX_HEIGHT}">
          <rect width="4096" height="#{LOCKUP_VIEWBOX_HEIGHT}" fill="#ffffff"/>
          <text x="#{LOCKUP_NAME_X}" y="#{LOCKUP_BASELINE_Y}" font-family="#{DISPLAY_FACE}"
                font-size="#{LOCKUP_FONT_SIZE}" fill="#000000">#{ERB::Util.html_escape(name.to_s.upcase)}</text>
        </svg>
      SVG
    end

    def name_text(name, name_colour, font_size)
      %(<text x="#{LOCKUP_NAME_X}" y="#{LOCKUP_BASELINE_Y}" font-family="#{DISPLAY_FACE}" ) +
        %(font-size="#{font_size}" fill="#{name_colour}">#{ERB::Util.html_escape(name.to_s.upcase)}</text>)
    end

    def composite(base, overlay, left, top)
      base.composite2(overlay, :over, x: left.round, y: top.round)
    end

    def hex_to_rgb(hex)
      hex.delete('#').scan(/../).map { |c| c.to_i(16) }
    end

    def t(key, **)
      I18n.t(key, scope: 'og_image', **)
    end
  end
end
