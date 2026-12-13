# frozen_string_literal: true

# name: wiblio-logo-generator
# about: Preview and export Wiblio community logos.
# version: 0.1.0
# authors: Wiblio
# required_version: 2026.12.0-latest

register_asset "stylesheets/common/wiblio-logo.scss"

module ::WiblioLogo
  PLUGIN_NAME = "wiblio-logo-generator"
end

require_relative "lib/wiblio_logo/engine"
require_relative "lib/wiblio_logo/guardian_extension"

after_initialize do
  reloadable_patch { Guardian.include(WiblioLogo::GuardianExtension) }
  Discourse::Application.routes.append { mount WiblioLogo::Engine, at: "/wiblio-logo" }
end
