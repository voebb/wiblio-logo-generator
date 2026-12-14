# frozen_string_literal: true

module WiblioLogo
  module Community
    def self.available?
      Discourse.plugins_by_name["wiblio"]&.enabled? && defined?(ZlbCommunity::CommunityAccess) &&
        ZlbCommunity::CommunityAccess.respond_to?(:can_read_directory?) &&
        ZlbCommunity::CommunityAccess.respond_to?(:can_manage_category?) &&
        ZlbCommunity::CommunityAccess.respond_to?(:dedicated_member_group?)
    end

    def self.find!(category_id)
      raise Discourse::NotFound unless available?

      ZlbCommunity::CategoryCommunityGroup.includes(:category, :group).find_by!(
        category_id: category_id,
      )
    end

    def self.invitable?(community)
      community.present? && available? &&
        ZlbCommunity::CommunityAccess.dedicated_member_group?(community.group, community.category)
    end
  end
end
