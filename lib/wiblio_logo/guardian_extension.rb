# frozen_string_literal: true

module WiblioLogo
  module GuardianExtension
    def can_use_wiblio_community_logo?(community)
      authenticated? && can_see?(community.category) &&
        (
          user.in_any_groups?([community.group_id]) ||
            wiblio_community_category_moderator?(community)
        )
    end

    def can_generate_wiblio_community_qr?(community)
      return false unless can_use_wiblio_community_logo?(community)

      community.group.group_users.exists?(user_id: user.id, owner: true) ||
        wiblio_community_category_moderator?(community) ||
        (user.trust_level == TrustLevel[4] && user.in_any_groups?([community.group_id]))
    end

    private

    def wiblio_community_category_moderator?(community)
      SiteSetting.enable_category_group_moderation? &&
        CategoryModerationGroup.exists?(
          category_id: community.category_id,
          group_id: user.group_ids,
        )
    end
  end
end
