# frozen_string_literal: true

require "rqrcode"

module WiblioLogo
  class GeneratorController < ::ApplicationController
    requires_plugin PLUGIN_NAME
    requires_login
    skip_before_action :check_xhr, only: :index
    before_action :fetch_community

    DEMO_URL = "https://example.org/wiblio-demo"
    PALETTE_NAMES = { light: "Wiblio Default", dark: "Wiblio Dark" }.freeze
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
          data = { can_use_wiblio_logo: @community.nil?, palettes: palettes }
          if @community
            data[:community] = serialize_data(@community, CommunitySerializer, root: false)
            add_invitation_data(data) if guardian.can_generate_wiblio_community_qr?(@community)
          else
            data[:demo_url] = DEMO_URL
            data[:qr_modules] = RQRCode::QRCode.new(DEMO_URL).modules
          end
          render json: data
        end
      end
    end

    private

    def fetch_community
      unless params.key?(:community_id)
        if Community.available? && current_user.default_community_category.present?
          raise Discourse::InvalidAccess
        end
        return
      end

      @community = Community.find!(params[:community_id])
      guardian.ensure_can_use_wiblio_community_logo!(@community)
    end

    def add_invitation_data(data)
      response.cache_control.replace(no_store: true)
      invitation = CommunityInvitation.find_by(group_id: @community.group_id)
      return unless invitation

      data[:has_invitation] = true
      return unless invitation.target_available?

      data[:invite_url] = invitation.link
      data[:invite_expires_at] = invitation.invite.expires_at
      data[:qr_modules] = RQRCode::QRCode.new(data[:invite_url]).modules
    end

    def palettes
      schemes =
        ColorScheme.where(name: PALETTE_NAMES.values).includes(:color_scheme_colors).order(:id).to_a

      PALETTE_NAMES.each_with_object({}) do |(mode, name), result|
        fallback = FALLBACK_PALETTES[:light].merge(FALLBACK_PALETTES[mode])
        scheme = schemes.find { |candidate| candidate.name == name }
        colors = (scheme&.color_scheme_colors || []).to_h { |color| [color.name.to_sym, color.hex] }
        result[mode] = fallback.merge(colors).transform_values { |hex| "##{hex}" }
      end
    end
  end
end
