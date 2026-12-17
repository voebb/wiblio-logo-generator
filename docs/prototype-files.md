# Prototype files

Paths are relative to the logo plugin directory. The private Wiblio plugin
supplies the shared membership policy for community integrations.

| Path                                                                               | Purpose                                                                   |
| ---------------------------------------------------------------------------------- | ------------------------------------------------------------------------- |
| `plugin.rb`                                                                        | Plugin registration and stylesheet/engine loading                         |
| `lib/wiblio_logo/engine.rb`                                                        | Isolated Rails engine                                                     |
| `config/routes.rb`                                                                 | Workshop and invitation endpoints                                         |
| `app/controllers/wiblio_logo/generator_controller.rb`                              | Login protection, community context, capabilities, palettes and QR data   |
| `lib/wiblio_logo/community.rb`                                                     | Wiblio availability and registration lookup                               |
| `lib/wiblio_logo/community_binding.rb`                                             | Retire aliases on community removal or reassignment                       |
| `lib/wiblio_logo/invite_redemption.rb`                                             | Recheck copied native links when redeemed                                 |
| `spec/system/manage_community_invitation_spec.rb`                                  | Group page, creation, deactivation and renewal                            |
| `spec/system/page_objects/pages/wiblio_logo.rb`                                    | Browser interactions with the generator                                   |
| `lib/wiblio_logo/guardian_extension.rb`                                            | Community access and QR role checks                                       |
| `app/controllers/wiblio_logo/invitations_controller.rb`                            | Create/revoke aliases and resolve public scans                            |
| `app/models/wiblio_logo/community_invitation.rb`                                   | Encrypted alias token and native invite lifecycle                         |
| `app/serializers/wiblio_logo/community_serializer.rb`                              | Fixed community name and authorized capabilities                          |
| `db/migrate/20261210122223_create_wiblio_logo_community_invitations.rb`            | Alias storage with unique group and digest indexes                        |
| `assets/javascripts/discourse/controllers/wiblio-logo.js`                          | Community query parameter                                                 |
| `config/locales/server.de.yml`                                                     | German server strings                                                     |
| `config/locales/server.en.yml`                                                     | English server strings                                                    |
| `spec/requests/invitations_controller_spec.rb`                                     | Authorization, renewal, revocation and native redemption                  |
| `docs/community-invitations.md`                                                    | Integration architecture, deployment and change inventory                 |
| `about.json`                                                                       | Required Wiblio plugin for tests                                          |
| `assets/javascripts/discourse/wiblio-logo-route-map.js`                            | Ember route registration                                                  |
| `assets/javascripts/discourse/routes/wiblio-logo.js`                               | Load workshop data and page title                                         |
| `assets/javascripts/discourse/templates/wiblio-logo.gjs`                           | Route template                                                            |
| `assets/javascripts/discourse/connectors/group-details-after/wiblio-logo-link.gjs` | Generator link on community group pages                                   |
| `assets/javascripts/discourse/api-initializers/wiblio-logo-sidebar.js`             | General sidebar link outside the community context                        |
| `assets/javascripts/discourse/lib/discourse-icon.js`                               | Portable vector shapes from Discourse icons                               |
| `assets/javascripts/discourse/lib/logo-bundle.js`                                  | Preset filenames, image sizes, and complete client-side ZIP sets           |
| `assets/javascripts/discourse/components/wiblio-logo-generator.gjs`                | FormKit controls, previews, and download actions                          |
| `assets/javascripts/discourse/components/wiblio-logo-preset-card.gjs`              | Per-preset asset previews, variant/format controls, and downloads         |
| `assets/javascripts/discourse/lib/logo-renderer.js`                                | SVG geometry, text fitting, and PNG rasterization                         |
| `assets/javascripts/discourse/lib/logo-presets.js`                                 | Fixed preset subtitles, logo pictograms, and icon marks                   |
| `assets/javascripts/discourse/lib/brand-glyphs.js`                                 | Generated portable brand-letter outlines                                  |
| `assets/stylesheets/common/wiblio-logo.scss`                                       | Responsive, theme-aware workshop layout                                   |
| `config/locales/client.de.yml`                                                     | German interface strings                                                  |
| `config/locales/client.en.yml`                                                     | English interface strings                                                 |
| `scripts/build-glyphs.py`                                                          | Regenerate letter outlines from the existing theme font                   |
| `spec/requests/generator_controller_spec.rb`                                       | General and community access, palettes, and demo endpoint tests           |
| `test/javascripts/acceptance/wiblio-logo-test.js`                                  | Full workshop route test                                                  |
| `test/javascripts/integration/components/wiblio-logo-generator-test.gjs`           | Presets, name validation, output selection, and print controls            |
| `test/javascripts/unit/lib/logo-renderer-test.js`                                  | Text fitting, portable/safe SVG, QR colors, and PNG dimensions            |
| `README.md`                                                                        | Usage, layout/color decisions, prototype boundaries, and asset provenance |
| `docs/review-2026-11-13.md`                                                        | Security review, Wiblio-only cleanup, and community/invitation/icon plan  |
| `docs/prototype-files.md`                                                          | This source-file inventory                                                |
| `Gemfile` and `Gemfile.lock`                                                       | Pinned Ruby lint tools for frozen installs                                |
| `package.json`                                                                     | Plugin lint dependencies                                                  |
| `pnpm-lock.yaml`                                                                   | Locked lint dependency versions                                           |
| `.gitignore`                                                                       | Exclude installed dependencies and caches                                 |
| `.rubocop.yml`                                                                     | Discourse Ruby lint configuration                                         |
| `.streerc`                                                                         | Discourse Ruby formatting configuration                                   |
| `.prettierrc.cjs`                                                                  | Discourse JavaScript/template formatting configuration                    |
| `eslint.config.mjs`                                                                | Discourse JavaScript lint configuration                                   |
| `stylelint.config.mjs`                                                             | Discourse stylesheet lint configuration                                   |

Generated screenshots and example downloads are in
`tmp/wiblio-logo-prototype/` at the Discourse repository root. These are review
artifacts, not plugin source files. The QR example was decoded from its exported
PNG and resolves to `https://example.org/wiblio-demo`; an actual print/phone scan
has not been performed.
