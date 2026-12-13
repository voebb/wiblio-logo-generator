# frozen_string_literal: true

require "rqrcode"

module WiblioLogo
  class GeneratorController < ::ApplicationController
    requires_plugin PLUGIN_NAME
    requires_login
    skip_before_action :check_xhr, only: :index
    before_action :fetch_community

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
          data = { can_use_wiblio_logo: guardian.is_admin?, palettes: palettes }
          if @community
            data[:community] = serialize_data(@community, CommunitySerializer, root: false)
            if guardian.can_generate_wiblio_community_qr?(@community)
              invitation = CommunityInvitation.find_by(group: @community.group)
              if invitation
                data[:invite_url] = invitation.link
                data[:invite_expires_at] = invitation.invite&.expires_at
                data[:qr_modules] = RQRCode::QRCode.new(
                  invitation.link,
                ).modules if invitation.target_available?
              end
            end
          else
            data[:demo_url] = "https://example.org/wiblio-demo"
            data[:qr_modules] = RQRCode::QRCode.new(data[:demo_url]).modules
          end
          render json: data
        end
      end
    end

    private

    def fetch_community
      return unless params.key?(:community_id)
      raise Discourse::NotFound unless Discourse.plugins_by_name["wiblio"]&.enabled?

      @community =
        ZlbCommunity::CategoryCommunityGroup.includes(:category, :group).find_by(
          category_id: params[:community_id],
        )
      raise Discourse::NotFound unless @community
      guardian.ensure_can_use_wiblio_community_logo!(@community)
    end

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
