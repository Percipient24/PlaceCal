# frozen_string_literal: true

# The brand lockup: the mybackyard.today wordmark beside the site (or directory)
# name in the display face. Used in the footers; the header builds the same
# lockup inline around its heading.
class Components::Shared::BrandLockup < Components::Base
  theme_scope :brand_lockup,
              parts: {
                root: 'The lockup wrapping the logo and the name.',
                logo: 'The wordmark img.',
                name: 'The site or directory name in the display font.'
              },
              tokens: %i[--font-display --font-weight-regular --text-2xl --text-3xl --leading-none]

  prop :name, String
  # The wordmark lives in public/ so it can be swapped without an asset build.
  prop :logo_src, String, default: '/images/logo/mybackyard_today_logo.svg'
  # Inline the SVG instead of an <img> when the file uses fill="currentColor" and
  # should inherit the surrounding text colour (only /images/ paths allowed).
  prop :inline, _Boolean, default: false

  def view_template
    div(**part(:root, class: 'inline-flex items-center gap-3 text-2xl md:text-3xl relative mb-2')) do
      render_logo
      span(**part(:name, class: 'font-display font-regular leading-none whitespace-nowrap uppercase')) { @name }
    end
  end

  private

  def render_logo
    if @inline
      raise ArgumentError, 'inline logo must be under /images/' unless @logo_src.start_with?('/images/')

      # Strip ids: several of these inline on one page, and none reference them.
      svg = File.read(Rails.public_path.join(@logo_src.delete_prefix('/'))).gsub(/\s+id="[^"]*"/, '')
      # Decorative (the name beside it names the link), and keeps the part hooks.
      raw safe(svg.sub('<svg', %(<svg aria-hidden="true" data-scope="brand_lockup" data-part="logo" class="#{logo_class}")))
    else
      image_tag(@logo_src, alt: '', **part(:logo, class: logo_class))
    end
  end

  def logo_class
    # Same size tokens as the header lockup. max-w/h-none: preflight caps img at
    # 100% of its container, which would crush the wordmark.
    'absolute left-[-1.625em] max-[600px]:left-[-1.525em] top-[-0.445em] max-w-none max-h-none h-(--navigation-logo-height) w-(--navigation-logo-width)'
  end
end
