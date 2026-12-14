# frozen_string_literal: true

module WiblioLogo
  module CommunityBinding
    extend ActiveSupport::Concern

    included do
      before_destroy :retire_logo_invitation
      before_update :retire_logo_invitation,
                    if: -> { will_save_change_to_category_id? || will_save_change_to_group_id? }
    end

    private

    # A new community using this group must never inherit an old printed link.
    def retire_logo_invitation
      invitation = CommunityInvitation.lock.find_by(group_id: group_id_in_database)
      return unless invitation

      invitation.invite&.invalidate!
      invitation.destroy!
    end
  end
end
