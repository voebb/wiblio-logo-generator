# Community logo editor implementation plan

**Goal** — Put the live artwork in reach and make the output and download settings explicit.

**Architecture** — Keep the existing renderer and authorization. Bind the community fields to native FormKit radios, render the selected artwork once and lay out the preview, settings, download and invitation with CSS grid.

**Tech stack** — Discourse 2026.12, Glimmer, FormKit, SCSS, QUnit and RSpec.

**Spec** — [Community editor design](../specs/2026-12-14-community-editor-design.md)

## Global constraints

German and English labels, immutable registered names, separate demo and live QR, unchanged A4 and permission rules. No new dependencies.

## Review focus

- Single-output members need no extra selector.
- SVG has no PNG width. Switching back retains the width.
- An inverted logo stays inverted after leaving the always-light print view.
- Short hex palettes must produce usable swatches.
- A narrow viewport must show the artwork without horizontal scrolling.

### Task 1: Community editor

- [ ] Extend test/javascripts/integration/components/wiblio-logo-generator-test.gjs and test/javascripts/acceptance/wiblio-logo-test.js. Check that the selected radio is checked, that SVG hides pngWidth and that switching back restores 512. Check no variant when print is unavailable.
- [ ] Run bin/qunit --standalone --target wiblio-logo-generator and verify those new assertions fail on the original renderer UI.
- [ ] Share the existing icon paths from assets/javascripts/discourse/lib/logo-renderer.js with assets/javascripts/discourse/components/wiblio-logo-generator.gjs. Bind radio choices to the existing draft. Reuse the selected rendering for validation and download. Show format-specific output and a dedicated invitation block. Update config/locales/client.de.yml and client.en.yml.
- [ ] Arrange assets/stylesheets/common/wiblio-logo.scss preview first on mobile and beside controls on desktop. Check keyboard focus, palette contrast, member, moderator and demo layouts at 390 and 1400 pixels in light and dark.
- [ ] Update README.md. Run bin/lint --fix on the edited sources, repeat QUnit with Wiblio and run bin/rspec plugins/wiblio-logo-generator/spec in the isolated test system. Expect zero failures.
- [ ] Commit the checked files locally. Pin only this plugin and verify the Dev build, unchanged core and migrations before activation. Check asset delivery, role access and invitation counts afterward.
