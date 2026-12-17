# frozen_string_literal: true

module WiblioLogo
  module GuardianExtension
    def can_use_wiblio_community_logo?(community)
      Community.available? &&
        (
          ZlbCommunity::CommunityAccess.can_read_directory?(self, community.group) ||
            ZlbCommunity::CommunityAccess.can_manage_category?(self, community.category)
        )
    end

    # This permission is restricted to QR invitations for one registered group.
    def can_create_wiblio_community_invitation?(community)
      can_generate_wiblio_community_qr?(community) && SiteSetting.max_invites_per_day.positive? &&
        Community.invitable?(community)
    end

    def can_generate_wiblio_community_qr?(community)
      Community.available? &&
        ZlbCommunity::CommunityAccess.can_manage_category?(self, community.category)
    end
  end
end
