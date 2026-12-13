# frozen_string_literal: true

module WiblioLogo
  class InvitationsController < ::ApplicationController
    requires_plugin PLUGIN_NAME
    requires_login except: [:show]

    skip_before_action :check_xhr, only: :show
    skip_before_action :redirect_to_login_if_required, only: :show
    skip_before_action :redirect_to_profile_if_required, only: :show

    before_action :fetch_community, only: %i[create destroy]

    def create
      guardian.ensure_can_invite_to_forum!
      RateLimiter.new(current_user, "wiblio-logo-invitations", 10, 1.minute).performed!

      existing = CommunityInvitation.find_by(group: @community.group)
      if existing&.target_available?
        render json: { invite_url: existing.link }, status: :ok
        return
      end

      RateLimiter.new(
        current_user,
        "invites-per-day",
        SiteSetting.max_invites_per_day,
        1.day,
      ).performed!
      invitation = CommunityInvitation.prepare!(group: @community.group, actor: current_user)
      render json: { invite_url: invitation.link }, status: :created
    end

    def destroy
      invitation = CommunityInvitation.find_by(group: @community.group)
      raise Discourse::NotFound unless invitation

      invitation.revoke!(actor: current_user)
      head :no_content
    end

    def show
      response.cache_control.replace(no_store: true)
      RateLimiter.new(nil, "wiblio-logo-join-#{request.remote_ip}", 100, 1.minute).performed!
      invitation = CommunityInvitation.find_by_token(params[:token])
      raise Discourse::NotFound unless invitation

      if invitation.target_available?
        redirect_to invitation.invite.link, allow_other_host: false
      else
        render plain: I18n.t("wiblio_logo.invitation_unavailable"), status: :gone
      end
    end

    private

    def fetch_community
      raise Discourse::NotFound unless Discourse.plugins_by_name["wiblio"]&.enabled?

      @community =
        ZlbCommunity::CategoryCommunityGroup.includes(:category, :group).find_by(
          category_id: params[:community_id],
        )
      raise Discourse::NotFound unless @community
      guardian.ensure_can_generate_wiblio_community_qr!(@community)
    end
  end
end
