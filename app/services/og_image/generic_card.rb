# frozen_string_literal: true

module OgImage
  # Default fallback for the directory: the MyBackyardToday brand card,
  # styled after the homepage hero — the ink field (--color-foreground)
  # carrying the light logo, a yellow rule (--color-primary) and the hero
  # headline in the page-background off-white.
  class GenericCard < BaseCard
    def to_png
      render.write_to_buffer('.png')
    end

    private

    def render
      canvas = Vips::Image.black(WIDTH, HEIGHT, bands: 3).new_from_image(hex_to_rgb(INK))
                          .copy(interpretation: :srgb).bandjoin(255)
      compose_brand(canvas)
    end

    def compose_brand(canvas)
      logo = lockup(lockup_name, logo: 'logo-mbt-light.svg', name_colour: PAPER, height: 140)
      rule = svg(<<~SVG)
        <svg xmlns="http://www.w3.org/2000/svg" width="120" height="8">
          <rect width="120" height="8" rx="4" fill="#{ACCENTS[:site]}"/>
        </svg>
      SVG
      statement = text(t('generic.statement'), size: 44, face: 'Trocchi', colour: PAPER,
                                               wrap_width: 760, line_height: 1.25, align: :centre)

      total_height = logo.height + 36 + rule.height + 36 + statement.height
      top = (HEIGHT - total_height) / 2
      canvas = composite(canvas, logo, (WIDTH - logo.width) / 2, top)
      canvas = composite(canvas, rule, (WIDTH - rule.width) / 2, top + logo.height + 36)
      composite(canvas, statement, (WIDTH - statement.width) / 2,
                top + logo.height + 36 + rule.height + 36)
    end
  end
end
