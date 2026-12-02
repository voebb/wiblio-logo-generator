# frozen_string_literal: true

# name: wiblio-logo
# about: Preview and export Wiblio community logos.
# version: 0.1.0
# authors: Wiblio

register_asset "stylesheets/common/wiblio-logo.scss"

module ::WiblioLogo
  PLUGIN_NAME = "wiblio-logo"
end

require_relative "lib/wiblio_logo/engine"

after_initialize do
  Discourse::Application.routes.append { mount WiblioLogo::Engine, at: "/wiblio-logo" }
end
