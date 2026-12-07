# Wiblio logo generator

A visual Discourse plugin prototype at `/wiblio-logo` (login required). Restart the
development server after installing the plugin. No site setting is required.

The generator provides live SVG previews, SVG/PNG downloads, six fixed presets,
a community logo editor with four optional pictograms, preset icons, and a QR
print template.
All lettering is outlined, so exported assets need no installed font or external
resources. The interface is available in German and English.

See [the complete file inventory](docs/prototype-files.md) for every added source
file and its purpose.
The [prototype review and community integration plan](docs/review-2026-11-13.md)
records the security boundaries, Wiblio-only cleanup recommendations, stable
invitation-link design, and icon/emoji/upload integration.

## Layout and color decisions

- The top-level choice separates Community logos from Wiblio logos. Community
  logos are configurable and offer logo/QR-print output. Wiblio logos are visible
  only when the signed-in user is an administrator and the server returns
  `can_use_wiblio_logo: true`; moderators receive no such capability.
  Workspace navigation uses standard Discourse nav-pills labeled Wiblio and
  Community, without descriptions.
- The Wiblio workspace lists every preset as its own tile, with logo and icon
  previews side by side. Exactly one asset across the list is selected, initially
  the Default logo; only its tile can download. Each tile retains its own
  Default/Inverted variant and PNG/SVG format, including while inactive.
  The selection and tile preferences survive workspace switches. Presets cannot be customized
  and have no QR-print output. PNG widths are fixed at 2048 pixels for logos and
  512 pixels for icons. Community drafts also survive workspace switches.
- Controls, including inputs/selects, and preset tiles use the Wiblio `lg` radius; asset/preview surfaces
  use `md`, with Discourse token fallbacks. Selected surfaces follow the forum
  category buttons' selected background and hover-border tokens. Inverted asset
  buttons use a local dark color scheme, so those tokens resolve to the forum's
  dark selection colors even in a light interface. Unselected inverted assets
  use the dark palette's secondary background. Default asset buttons and previews
  use the light logo palette and a local light color scheme, so their backgrounds
  and selection colors stay light even in a globally dark interface.
- The main badge is fixed at 360 × 140 drawing units; an icon extends the shadow
  on its right. Only the conference camera includes an enclosing speech bubble;
  the other pictograms sit directly in the shadow. The separate preset icon
  output shows a single camera without a bubble for Conference, W for Default
  and Beta, D for Dev, S for Staging, and a pen for Office, on a circular surface
  background. Office also places the pen directly in the logo's extended shadow.
- Icon output is available only for the six fixed Wiblio presets. Community
  controls do not include a preset selector or icon output. Their community name
  and pictogram are independently configurable. A community name is required,
  including for print output; whitespace-only names cannot be exported. Both
  community outputs use a PNG/SVG dropdown and one download button, like the
  preset tiles. Format selection survives output and workspace switches.
- The nameplate stays on one line. Its width may grow to 150% of the logo's base
  width, including the icon extension and shadow. Text then shrinks from 44 to
  24 drawing units. Longer names and unsupported characters block that export.
  Nameplates wider than the main badge overhang it by 25% of the extra width on
  the left and 75% on the right. Shorter nameplates remain centered. Preset icons
  intentionally omit the nameplate.
- Default/Inverted assets use the installed `Wiblio Default` and `Wiblio Dark` palettes.
  Without those palettes, the plugin uses their current theme defaults. The
  controls follow Discourse CSS variables. Community logos have two explicit
  color modes, Default (the initial selection) and Inverted. Internal palette IDs
  remain `light` and `dark`. Print output has
  no color-mode control and always uses the light palette; switching to print
  and back preserves the chosen logo mode.
- Print backgrounds use `tertiary`, `quaternary`, or `highlight` from
  `Wiblio Default`, including when a neutral palette is active. The fourth option,
  Transparent, omits the outer background in SVG and preserves alpha in PNG;
  it appears white on white paper. The QR plate and quiet zone stay opaque white.
- QR codes retain black modules, a white background, and a four-module quiet zone.
  The connector below the QR plate stays centered and fits
  inside the nameplate's rounded corners, including for one-character names.
  Print output is A4 portrait (210 × 297 mm), with the artwork centered and roughly
  30 mm of space above and below it. The SVG carries physical A4 dimensions;
  the PNG is 2480 × 3508 pixels for 300 dpi. Choose A4 when printing a PNG;
  browsers encode their own DPI metadata.
  PNG rasterization maps the SVG to the exact integer pixel dimensions, avoiding
  transparent edge pixels from fractional physical-unit conversion.

## Prototype boundaries

The QR payload is **https://example.org/wiblio-demo**, visibly marked as a demo
both in the interface and on the printed artwork. This prototype neither creates
invitations nor changes group membership. It does not save configurations, replace
the site's current logo, or generate ICO/manifest bundles.

Next steps are server-authorized group-owner configuration, stable revocable
invitation URLs backed by Discourse invitations, and optional community-header
integration. QR invitation handling should remain separate from public logo
configuration.

## Checks

Run the request specs from the Discourse root with plugins enabled:

```sh
LOAD_PLUGINS=1 bin/rspec plugins/wiblio-logo-generator/spec/requests/generator_controller_spec.rb
bin/lint --fix plugins/wiblio-logo-generator
```

The browser tests are available at `/tests?target=wiblio-logo-generator` on a local
development server. They cover the workshop route, presets, name fitting and
validation, selected output, preset-only icons, explicit logo/icon color modes,
admin-only workspace visibility, independent drafts, per-tile preset exports,
transparent/fixed-light print output, icon composition, nameplate
alignment, centered print connectors, portable SVGs, QR colors, and PNG proportions.
Desktop and mobile preview screenshots and example
downloads are kept in `tmp/wiblio-logo-prototype/` for this prototype review.

## Vector assets

`brand-glyphs.js` is generated from the Wiblio theme's existing
`GT-Pressura-Standard-Black.woff2`. The font's existing license applies to derived
outlines; no new font license is granted by this prototype. Keep the theme font
available when regenerating the outlines:

```sh
python3 -m pip install 'fonttools[woff]'
python3 plugins/wiblio-logo-generator/scripts/build-glyphs.py
bin/lint --fix plugins/wiblio-logo-generator/assets/javascripts/discourse/lib/brand-glyphs.js
```

All SVGs are assembled through namespace-aware DOM APIs. Input is used as text
content or looked up in the bundled glyph map, never inserted as SVG markup.
