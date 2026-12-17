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
      # Both callbacks run before the actual UPDATE/DELETE. Lock the persisted
      # mapping first, keeping the pending changes on this instance intact.
      current = self.class.lock.find_by(id: id)
      return unless current

      invitation = CommunityInvitation.lock.find_by(group_id: current.group_id)
      return unless invitation

      invitation.invite&.invalidate!
      invitation.destroy!
    end
  end
end
