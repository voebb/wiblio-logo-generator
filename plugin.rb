# frozen_string_literal: true

# name: wiblio-logo-generator
# about: Preview and export Wiblio community logos.
# version: 0.1.0
# authors: Wiblio
# required_version: 2026.12.0-latest

# Developed by enstef.

register_asset "stylesheets/common/wiblio-logo.scss"

module ::WiblioLogo
  PLUGIN_NAME = "wiblio-logo-generator"
end

require_relative "lib/wiblio_logo/engine"
require_relative "lib/wiblio_logo/guardian_extension"
require_relative "lib/wiblio_logo/community"
require_relative "lib/wiblio_logo/community_binding"
require_relative "lib/wiblio_logo/invite_redemption"

after_initialize do
  reloadable_patch do
    Guardian.include(WiblioLogo::GuardianExtension)
    InviteRedeemer.prepend(WiblioLogo::InviteRedemption)
    if defined?(ZlbCommunity::CategoryCommunityGroup)
      ZlbCommunity::CategoryCommunityGroup.include(WiblioLogo::CommunityBinding)
    end
  end
  add_to_serializer(:group_show, :can_use_wiblio_community_logo) do
    community = object.category_community_group if WiblioLogo::Community.available?
    community.present? && scope.can_use_wiblio_community_logo?(community)
  end

  Discourse::Application.routes.append { mount WiblioLogo::Engine, at: "/wiblio-logo" }
end
