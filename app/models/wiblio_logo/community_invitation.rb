# frozen_string_literal: true

module WiblioLogo
  class CommunityInvitation < ActiveRecord::Base
    self.table_name = "wiblio_logo_community_invitations"

    belongs_to :group
    belongs_to :invite, -> { with_deleted }, optional: true
    belongs_to :created_by, class_name: "User", optional: true
    belongs_to :updated_by, class_name: "User", optional: true

    validates :token_digest, :encrypted_token, presence: true

    before_validation :generate_token, on: :create

    def self.find_by_token(token)
      return unless token.is_a?(String) && token.match?(/\A[A-Za-z0-9_-]{32}\z/)

      find_by(token_digest: Digest::SHA256.hexdigest(token))
    end

    def self.prepare!(community:, actor:)
      group = community.group
      DistributedMutex.synchronize("wiblio-logo-invitation-#{group.id}") do
        transaction do
          registration =
            ZlbCommunity::CategoryCommunityGroup.lock.find_by!(
              category_id: community.category_id,
              group_id: group.id,
            )
          raise Discourse::InvalidAccess unless Community.invitable?(registration)
          invitation = find_or_initialize_by(group: group)
          unless invitation.target_available?
            invitation.invite&.invalidate!
            invitation.invite =
              Invite.generate(
                Discourse.system_user,
                group_ids: [group.id],
                skip_email: true,
                description: I18n.t("wiblio_logo.invitation_description"),
                max_redemptions_allowed: SiteSetting.invite_link_max_redemptions_limit_users,
              )
            invitation.created_by ||= actor
            invitation.updated_by = actor
            invitation.enabled = true
            invitation.save!
          end
          invitation
        end
      end
    end

    def self.token_encryptor
      key = Rails.application.key_generator.generate_key("wiblio-logo-community-invitations", 32)
      ActiveSupport::MessageEncryptor.new(key, cipher: "aes-256-gcm")
    end

    def link
      token = self.class.token_encryptor.decrypt_and_verify(encrypted_token)
      "#{Discourse.base_url}/wiblio-logo/join/#{token}"
    end

    def target_available?(target = invite)
      return false unless enabled && target&.redeemable? && Community.available?
      return false unless target.invited_by_id == Discourse::SYSTEM_USER_ID
      if target.admin? || target.moderator? || target.email.present? || target.domain.present?
        return false
      end
      return false if target.topics.exists? || target.groups.pluck(:id) != [group_id]

      Community.invitable?(group.category_community_group) &&
        target.invited_by.guardian.can_edit_group?(group)
    end

    def revoke!(actor:)
      DistributedMutex.synchronize("wiblio-logo-invitation-#{group_id}") do
        transaction do
          reload
          invite&.invalidate!
          update!(enabled: false, updated_by: actor)
        end
      end
    end

    private

    def generate_token
      token = SecureRandom.urlsafe_base64(24)
      self.token_digest = Digest::SHA256.hexdigest(token)
      self.encrypted_token = self.class.token_encryptor.encrypt_and_sign(token)
    end
  end
end

# == Schema Information
#
# Table name: wiblio_logo_community_invitations
#
#  id              :bigint           not null, primary key
#  enabled         :boolean          default(TRUE), not null
#  encrypted_token :text             not null
#  token_digest    :string           not null
#  created_at      :datetime         not null
#  updated_at      :datetime         not null
#  created_by_id   :integer
#  group_id        :integer          not null
#  invite_id       :integer
#  updated_by_id   :integer
#
# Indexes
#
#  index_wiblio_logo_community_invitations_on_created_by_id  (created_by_id)
#  index_wiblio_logo_community_invitations_on_group_id       (group_id) UNIQUE
#  index_wiblio_logo_community_invitations_on_invite_id      (invite_id)
#  index_wiblio_logo_community_invitations_on_token_digest   (token_digest) UNIQUE
#  index_wiblio_logo_community_invitations_on_updated_by_id  (updated_by_id)
#
# Foreign Keys
#
#  fk_rails_...  (created_by_id => users.id) ON DELETE => nullify
#  fk_rails_...  (group_id => groups.id) ON DELETE => cascade
#  fk_rails_...  (invite_id => invites.id) ON DELETE => nullify
#  fk_rails_...  (updated_by_id => users.id) ON DELETE => nullify
#
