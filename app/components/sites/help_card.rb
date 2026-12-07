# frozen_string_literal: true

class Components::Sites::HelpCard < Components::Base
  # Copy lives under help_card.<variant>.* in config/locales/en.yml so a theme
  # can override it; only the structure is held here.
  VARIANTS = {
    computer_access: { description: true },
    free_wifi: { description: false },
    adding_events: { description: true }
  }.freeze

  COMPUTER_SVG = <<~SVG
    <svg aria-hidden="true" width="191px" height="150px" viewBox="0 0 191 150" version="1.1" xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink">
      <defs></defs>
      <g id="support/getting-online" stroke="none" stroke-width="1" fill="none" fill-rule="evenodd">
      <g id="Group-9">
      <rect id="Rectangle-4-Copy" fill="var(--color-rules)" x="0" y="0" width="191" height="150" rx="20"></rect>
      <path d="M37.0628589,101.22744 L158.936276,101.22744 L158.936276,35.5016658 L37.0628589,35.5016658 L37.0628589,101.22744 Z M159.951512,29 L36.0484876,29 C33.2719493,29 31,31.2590169 31,34.0197507 L31,106.810869 C31,109.571603 33.2719493,111.83062 36.0484876,111.83062 L80.7275599,111.83062 L80.7275599,124.644624 L73.2963384,124.644624 L73.2963384,130 L122.703662,130 L122.703662,124.644624 L115.27244,124.644624 L115.27244,111.83062 L159.951512,111.83062 C162.728051,111.83062 165,109.571603 165,106.810869 L165,34.0197507 C165,31.2590169 162.728051,29 159.951512,29 Z" id="Fill-6" fill="var(--color-foreground)"></path>
      <polygon id="Fill-8" fill="var(--color-foreground)" points="99.8620089 65.2864893 104 61.2885759 101.631327 59 98.0892064 62.4220136 96.3695444 60.761085 94 63.0504956 95.719662 64.7114241 97.7067689 66.6302556 98.0892064 67"></polygon>
      <path d="M97.9995647,75.9458779 C91.9631466,75.9458779 87.0688946,71.0504413 87.0688946,65.0095399 C87.0688946,58.9695023 91.9631466,54.0732019 97.9995647,54.0732019 C104.037724,54.0732019 108.931105,58.9695023 108.931105,65.0095399 C108.931105,71.0504413 104.037724,75.9458779 97.9995647,75.9458779 M97.9995647,47 C88.0595846,47 80,55.0631737 80,65.0095399 C80,80.7687512 97.9995647,93 97.9995647,93 C97.9995647,93 116,80.7687512 116,65.0095399 C116,55.0631737 107.940415,47 97.9995647,47" id="Fill-9" fill="var(--color-secondary)"></path>
      </g>
      </g>
    </svg>
  SVG

  WIFI_SVG = <<~SVG
    <svg aria-hidden="true" width="191px" height="150px" viewBox="0 0 191 150" version="1.1" xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink">
      <g stroke="none" stroke-width="1" fill="none" fill-rule="evenodd">
        <rect fill="var(--color-rules)" x="0" y="0" width="191" height="150" rx="20"></rect>
        <path d="M37.1,101.2h121.9V35.5H37.1V101.2z M160,29H36c-2.8,0-5,2.3-5,5v72.8c0,2.8,2.3,5,5,5h44.7v12.8 h-7.4v5.4h49.4v-5.4h-7.4v-12.8H160c2.8,0,5-2.3,5-5V34C165,31.3,162.7,29,160,29z" fill="var(--color-foreground)"></path>
        <path d="M98.2,45.5c10.6,0.1,19.4,3.7,26.7,11c1.5,1.5,1.9,3.3,0.9,4.5c-1,1.3-3,1.4-4.7,0.3c-0.5-0.3-1-0.7-1.4-1.1 C108,49.1,90.1,48.7,78,59.4c-1.2,1-2.5,1.7-4.1,1.6c-1.1-0.1-2-0.6-2.5-1.6c-0.5-1.1-0.2-2.1,0.5-3c0.3-0.4,0.6-0.7,1-1.1 C80.1,48.8,88.7,45.7,98.2,45.5z" fill="var(--color-secondary)"></path>
        <path d="M98.9,57.8c7.3,0.1,13.3,2.9,18.6,7.3c0.7,0.6,1.1,1.3,1.5,2.1c0.4,1,0.5,2.1-0.3,3c-0.8,0.9-1.9,1.1-3,0.8 c-1.2-0.3-2.2-1-3.1-1.8c-7.3-6.5-18-6.9-25.7-1.1c-0.7,0.5-1.3,1.1-2,1.7c-1,0.9-2.1,1.4-3.5,1.3c-1.8-0.1-2.8-1.6-2.3-3.4 c0.3-0.9,0.8-1.7,1.4-2.3C85.9,60.7,92,57.9,98.9,57.8z" fill="var(--color-secondary)"></path>
        <path d="M100.3,70.6c3.8,0.1,7.3,1.6,9.9,4.4c0.9,1,1.5,2,1.2,3.5c-0.5,1.8-2.6,2.7-4.1,1.3 c-4.7-4.4-11.2-4.4-16.2-0.2c-1.4,1.2-2.3,1.3-3.4,0.4c-1.1-0.9-1.4-2.4-0.6-3.8c0.4-0.7,1-1.3,1.6-1.9 C91.5,71.8,95.2,70.6,100.3,70.6z" fill="var(--color-secondary)"></path>
        <path d="M103.7,86.7c0,2.5-2,4.6-4.6,4.6c0,0,0,0,0,0c-2.6,0-4.6-2.1-4.6-4.7c0-2.7,2.1-4.7,4.7-4.7 C101.8,81.9,103.8,84,103.7,86.7z" fill="var(--color-secondary)"></path>
      </g>
    </svg>
  SVG

  CALENDAR_SVG = <<~SVG
    <svg aria-hidden="true" width="191px" height="150px" viewBox="0 0 191 150" version="1.1" xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink">
      <defs>
        <polygon id="path-1" points="0.142579412 0.582017647 38.5598735 0.582017647 38.5598735 39 0.142579412 39"></polygon>
      </defs>
      <g id="support/adding-events" stroke="none" stroke-width="1" fill="none" fill-rule="evenodd">
        <g id="Group-10">
          <rect id="Rectangle-4" fill="var(--color-rules)" x="0" y="0" width="191" height="150" rx="20"></rect>
          <path d="M94.2169231,94.5 L73.4996154,94.5 C70.7373077,94.5 68.5,92.2615385 68.5,89.5003846 L68.5,69.4996154 C68.5,66.7384615 70.7373077,64.5 73.4996154,64.5 L108.500385,64.5 C111.260385,64.5 113.5,66.7384615 113.5,69.4996154 L113.5,73.9719231 C114.766923,73.7584615 116.060385,73.6211538 117.388462,73.6211538 C118.619615,73.6211538 119.819615,73.7457692 121,73.9292308 L121,59.5003846 C121,54 116.5,49.5 110.999615,49.5 L110.999615,46.9996154 C110.999615,44.2384615 108.76,42 106,42 L103.499615,42 C100.737308,42 98.5,44.2384615 98.5,46.9996154 L98.5,49.5 L83.5,49.5 L83.5,46.9996154 C83.5,44.2384615 81.2603846,42 78.5003846,42 L76,42 C73.2376923,42 71.0003846,44.2384615 71.0003846,46.9996154 L71.0003846,49.5 C65.4976923,49.5 61,54 61,59.5003846 L61,91.9996154 C61,97.5 65.4976923,102 71.0003846,102 L94.6646154,102 C94.2988462,100.362692 94.0923077,98.6653846 94.0923077,96.9184615 C94.0923077,96.1015385 94.1361538,95.295 94.2169231,94.5" id="Fill-1" fill="var(--color-foreground)"></path>
          <g id="Group-5" transform="translate(98.000000, 77.000000)">
            <mask id="mask-2" fill="white">
              <use xlink:href="#path-1"></use>
            </mask>
            <g id="Clip-4"></g>
            <path d="M30.8218147,23.6149588 L23.1743735,23.6149588 L23.1743735,31.2624 L15.5269324,31.2624 L15.5269324,23.6149588 L7.88063824,23.6149588 L7.88063824,15.9675176 L15.5269324,15.9675176 L15.5269324,8.32122353 L23.1743735,8.32122353 L23.1743735,15.9675176 L30.8218147,15.9675176 L30.8218147,23.6149588 Z M19.3512265,0.582017647 C8.74207941,0.582017647 0.142579412,9.18266471 0.142579412,19.7918118 C0.142579412,30.3998118 8.74207941,39.0004588 19.3512265,39.0004588 C29.9592265,39.0004588 38.5598735,30.3998118 38.5598735,19.7918118 C38.5598735,9.18266471 29.9592265,0.582017647 19.3512265,0.582017647 Z" id="Fill-3" fill="var(--color-secondary)" mask="url(#mask-2)"></path>
          </g>
        </g>
      </g>
    </svg>
  SVG

  SVGS = {
    computer_access: COMPUTER_SVG,
    free_wifi: WIFI_SVG,
    adding_events: CALENDAR_SVG
  }.freeze

  prop :places, _Nilable(_Interface(:each)), default: nil
  prop :variant, Symbol
  prop :site, _Nilable(::Site), default: nil

  def view_template
    config = VARIANTS.fetch(@variant)
    return if @variant == :adding_events && !@site&.site_admin

    # The adding-events card is often the only card in the grid, so it spans
    # the row and centers itself instead of sitting in the first column
    card_classes = 'text-center mb-12'
    card_classes += ' w-full max-w-sm mx-auto' if @variant == :adding_events

    div(class: card_classes) do
      raw(safe(SVGS.fetch(@variant)))

      UI::RuledHeading(level: 3, caps: true, tone: :secondary, rule: :centered, size: :sm, spacing: :illustrated) { variant_t(:title) }
      p { variant_t(:description) } if config[:description]

      if @variant == :adding_events
        UI::Button(variant: :primary, size: :lg, href: "mailto:#{@site.site_admin.email}") { t('help_card.email_now') }
      elsif config[:link_url]
        UI::Button(variant: :primary, size: :lg, href: config[:link_url]) { variant_t(:link) }
      elsif @places
        render_places_list(variant_t(:empty_message))
      end
    end
  end

  private

  # @param name [Symbol] the copy slot to look up for this variant
  # @return [String]
  def variant_t(name)
    t("help_card.#{@variant}.#{name}")
  end

  def render_places_list(empty_message)
    if @places.any?
      ul(class: 'list-none p-0') do
        @places.each do |location|
          li { link_to(location.name, partner_path(location)) }
        end
      end
    else
      p { empty_message }
    end
  end
end
