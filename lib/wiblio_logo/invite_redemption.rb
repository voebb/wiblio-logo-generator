# frozen_string_literal: true

module WiblioLogo
  module InviteRedemption
    private

    # A user can revisit the native Discourse URL after scanning the printed code.
    def can_redeem_invite?
      return false unless super

      invitation = CommunityInvitation.find_by(invite_id: invite.id)
      !invitation || invitation.target_available?(invite)
    end
  end
end
