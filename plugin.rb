# frozen_string_literal: true

# name: wiblio-logo-generator
# about: Preview and export Wiblio community logos.
# version: 0.1.0
# authors: Wiblio

# Developed by enstef.

register_asset "stylesheets/common/wiblio-logo.scss"

module ::WiblioLogo
  PLUGIN_NAME = "wiblio-logo-generator"
end

require_relative "lib/wiblio_logo/engine"

after_initialize do
  Discourse::Application.routes.append { mount WiblioLogo::Engine, at: "/wiblio-logo" }
end
