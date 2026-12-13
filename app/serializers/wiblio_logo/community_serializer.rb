# frozen_string_literal: true

module WiblioLogo
  class CommunitySerializer < ApplicationSerializer
    attributes :id, :name, :can_generate_qr, :can_create_invitation

    def id
      object.category_id
    end

    def name
      object.category.name
    end

    def can_generate_qr
      scope.can_generate_wiblio_community_qr?(object)
    end

    def can_create_invitation
      can_generate_qr && scope.can_invite_to_forum?
    end
  end
end
