# Prototype files

All source changes are additions under `plugins/wiblio-logo-generator/`, an independent
local Git repository. No existing theme, community-plugin, or core source file
was changed. Paths below are relative to that plugin directory.

| Path                                                                     | Purpose                                                                   |
| ------------------------------------------------------------------------ | ------------------------------------------------------------------------- |
| `plugin.rb`                                                              | Plugin registration and stylesheet/engine loading                         |
| `lib/wiblio_logo/engine.rb`                                              | Isolated Rails engine                                                     |
| `config/routes.rb`                                                       | Workshop HTML and demo-data endpoints                                     |
| `app/controllers/wiblio_logo/generator_controller.rb`                    | Login protection, admin capability, installed palettes, demo QR matrix    |
| `assets/javascripts/discourse/wiblio-logo-route-map.js`                  | Ember route registration                                                  |
| `assets/javascripts/discourse/routes/wiblio-logo.js`                     | Load workshop data and page title                                         |
| `assets/javascripts/discourse/templates/wiblio-logo.gjs`                 | Route template                                                            |
| `assets/javascripts/discourse/components/wiblio-logo-generator.gjs`      | FormKit controls, previews, and download actions                          |
| `assets/javascripts/discourse/components/wiblio-logo-preset-card.gjs`    | Per-preset asset previews, variant/format controls, and downloads         |
| `assets/javascripts/discourse/lib/logo-renderer.js`                      | SVG geometry, text fitting, and PNG rasterization                         |
| `assets/javascripts/discourse/lib/logo-presets.js`                       | Fixed preset subtitles, logo pictograms, and icon marks                   |
| `assets/javascripts/discourse/lib/brand-glyphs.js`                       | Generated portable brand-letter outlines                                  |
| `assets/stylesheets/common/wiblio-logo.scss`                             | Responsive, theme-aware workshop layout                                   |
| `config/locales/client.de.yml`                                           | German interface strings                                                  |
| `config/locales/client.en.yml`                                           | English interface strings                                                 |
| `scripts/build-glyphs.py`                                                | Regenerate letter outlines from the existing theme font                   |
| `spec/requests/generator_controller_spec.rb`                             | Authentication, admin capability, palettes, and demo endpoint tests       |
| `test/javascripts/acceptance/wiblio-logo-test.js`                        | Full workshop route test                                                  |
| `test/javascripts/integration/components/wiblio-logo-generator-test.gjs` | Presets, name validation, output selection, and print controls            |
| `test/javascripts/unit/lib/logo-renderer-test.js`                        | Text fitting, portable/safe SVG, QR colors, and PNG dimensions            |
| `README.md`                                                              | Usage, layout/color decisions, prototype boundaries, and asset provenance |
| `docs/review-2026-11-13.md`                                              | Security review, Wiblio-only cleanup, and community/invitation/icon plan  |
| `docs/prototype-files.md`                                                | This source-file inventory                                                |
| `package.json`                                                           | Plugin lint dependencies                                                  |
| `pnpm-lock.yaml`                                                         | Locked lint dependency versions                                           |
| `.gitignore`                                                             | Exclude installed dependencies and caches                                 |
| `.rubocop.yml`                                                           | Discourse Ruby lint configuration                                         |
| `.streerc`                                                               | Discourse Ruby formatting configuration                                   |
| `.prettierrc.cjs`                                                        | Discourse JavaScript/template formatting configuration                    |
| `eslint.config.mjs`                                                      | Discourse JavaScript lint configuration                                   |
| `stylelint.config.mjs`                                                   | Discourse stylesheet lint configuration                                   |

Generated screenshots and example downloads are in
`tmp/wiblio-logo-prototype/` at the Discourse repository root. These are review
artifacts, not plugin source files. The QR example was decoded from its exported
PNG and resolves to `https://example.org/wiblio-demo`; an actual print/phone scan
has not been performed.
