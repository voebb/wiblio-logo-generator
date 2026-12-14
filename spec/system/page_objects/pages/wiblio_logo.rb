# frozen_string_literal: true

module PageObjects
  module Pages
    class WiblioLogo < PageObjects::Pages::Base
      def open_from_sidebar
        page.find('.sidebar-section-link[data-link-name="wiblio-logo"]').click
      end

      def has_free_name?
        page.has_field?("subtitle", readonly: false)
      end

      def show_free_entry
        page.find('[data-kind="community"]').click
      end

      def has_complete_sets?
        page.has_css?(".wiblio-logo-preset-card__bundle", count: 6)
      end

      def has_no_global_controls?
        page.has_css?(".wiblio-logo-generator__artwork") &&
          page.has_no_css?(
            '.wiblio-logo-generator__kinds, [name="subtitle"], .wiblio-logo-preset-card, [data-link-name="wiblio-logo"]',
          )
      end

      def has_embedded_star?
        svg = CGI.unescape(page.find(".wiblio-logo-generator__artwork")[:src].split(",", 2).last)
        geometry = Nokogiri.XML(SvgSprite.search("star")).at_css("path")["d"]
        svg.include?(geometry) && !svg.include?("<use")
      end

      def open_from_group(group)
        PageObjects::Pages::Group.new.visit(group)
        page.find(".wiblio-logo-community-link").click
      end

      def has_visible_group_link?
        link = page.find(".wiblio-logo-community-link")
        link.evaluate_script(<<~JS)
          (() => {
            const rect = this.getBoundingClientRect();
            return rect.left >= 0 && rect.right <= document.documentElement.clientWidth;
          })()
        JS
      end

      def has_visible_artwork?
        page.find(".wiblio-logo-generator__artwork").evaluate_script(<<~JS)
          (() => {
            const rect = this.getBoundingClientRect();
            const viewport = document.documentElement;
            return rect.top >= 0 && rect.bottom <= viewport.clientHeight &&
              rect.left >= 0 && rect.right <= viewport.clientWidth &&
              viewport.scrollWidth <= viewport.clientWidth;
          })()
        JS
      end

      def choose_next_palette
        page.find('input[name="mode"]:checked', visible: :all).send_keys(:right)
      end

      def has_inverted_preview?
        page.has_css?('.wiblio-logo-generator__preview[data-mode="dark"]') &&
          page.has_css?('input[name="mode"][value="dark"]:checked:focus-visible', visible: :all)
      end

      def create_invitation
        page.click_button(I18n.t("js.wiblio_logo.create_invitation"))
      end

      def revoke_invitation
        page.click_button(I18n.t("js.wiblio_logo.revoke_invitation"))
        PageObjects::Components::Dialog.new.click_yes
      end

      def renew_invitation
        page.click_button(I18n.t("js.wiblio_logo.renew_invitation"))
      end

      def invitation_url
        page.find(".wiblio-logo-generator__invitation a")[:href]
      end

      def show_print
        page.find('.wiblio-logo-generator__variant[data-output="print"]').click
      end

      def has_print_option?
        page.has_css?('.wiblio-logo-generator__variant[data-output="print"]')
      end

      def has_no_print_option?
        page.has_no_css?('.wiblio-logo-generator__variant[data-output="print"]')
      end
    end
  end
end
