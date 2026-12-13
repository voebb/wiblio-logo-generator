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

    def self.prepare!(group:, actor:)
      DistributedMutex.synchronize("wiblio-logo-invitation-#{group.id}") do
        transaction do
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

    def target_available?
      enabled && invite&.redeemable? && !invite.admin? && !invite.moderator? &&
        invite.email.blank? && invite.domain.blank? && invite.topics.empty? &&
        invite.groups.pluck(:id) == [group_id] && Discourse.plugins_by_name["wiblio"]&.enabled? &&
        ZlbCommunity::CategoryCommunityGroup.exists?(group_id: group_id) &&
        invite.invited_by&.guardian&.can_edit_group?(group)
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
