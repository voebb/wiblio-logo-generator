# frozen_string_literal: true

require "rqrcode"

module WiblioLogo
  class GeneratorController < ::ApplicationController
    requires_plugin PLUGIN_NAME
    requires_login
    skip_before_action :check_xhr, only: :index

    FALLBACK_PALETTES = {
      light: {
        primary: "000000",
        secondary: "ffffff",
        tertiary: "3cd6db",
        quaternary: "e69bae",
        highlight: "efcf71",
      },
      dark: {
        primary: "f2f2f2",
        secondary: "2c2c2c",
      },
    }.freeze

    def index
      respond_to do |format|
        format.html { render "default/empty" }
        format.json do
          render json: {
                   can_use_wiblio_logo: guardian.is_admin?,
                   palettes: palettes,
                   qr_modules: RQRCode::QRCode.new("https://example.org/wiblio-demo").modules,
                   demo_url: "https://example.org/wiblio-demo",
                 }
        end
      end
    end

    private

    def palettes
      schemes =
        ColorScheme
          .where(name: ["Wiblio Default", "Wiblio Dark"])
          .includes(:color_scheme_colors)
          .order(:id)
          .to_a

      { light: "Wiblio Default", dark: "Wiblio Dark" }.each_with_object(
        {},
      ) do |(mode, name), result|
        fallback = FALLBACK_PALETTES[:light].merge(FALLBACK_PALETTES[mode])
        scheme = schemes.find { |candidate| candidate.name == name }
        colors = (scheme&.color_scheme_colors || []).to_h { |color| [color.name.to_sym, color.hex] }
        result[mode] = fallback.merge(colors).transform_values { |hex| "##{hex}" }
      end
    end
  end
end
