# Wiblio Logo Generator

A Discourse plugin at `/wiblio-logo` (login required). Restart the
development server after installing the plugin. No generator-specific site setting is required.

Requires Discourse `2026.12.0-latest` or newer. Compatibility support starts with
this version; older Discourse releases are unsupported. Future `d-compat` branches
may preserve tested versions from this baseline onward.

## Opening the generator

The general sidebar links to the six Wiblio presets and a separate free-text
editor. This entry is available to signed-in accounts without a default
community, including site administrators and global moderators. The server
also checks access when opening the general route or requesting its data.

From a community member list, the link in `group-details-after` passes the
group's serialized `community_category_id` as `community_id`. Everyone
entering here, including administrators, sees only the registered community
editor. Its name comes from the category and appears directly in the artwork.
Ordinary groups do not show the link. See [community invitations](docs/community-invitations.md)
for permissions, the permanent QR link, and deployment requirements.

See [the complete file inventory](docs/prototype-files.md) for every added source
file and its purpose.
The [prototype review and community integration plan](docs/review-2026-11-13.md)
records the security boundaries, Wiblio-only cleanup recommendations, stable
invitation-link design, and icon/emoji/upload integration.

## Layout and color decisions

- The general generator opens on Wiblio. Switch to Custom logo to edit
  the name. Switching between these tabs preserves the draft and the selections
  on the six preset tiles. Both editors have German and English labels.
- Each preset tile shows logo and icon previews. Select either preview for a
  single download in the chosen mode and format. The Default logo starts
  selected. Every tile also has its own ZIP download, independent of selection.
  The archive contains eight files for that preset. Both logo and icon come in
  standard and inverted colors, each as SVG and PNG. PNG widths are 2048 pixels
  for logos and 512 pixels for icons. The browser builds the ZIP locally.
- In the free-text and community editors, the Discourse icon picker lists only
  symbols available in the forum's sprite. A symbol can be selected or cleared
  for the current logo. Downloads embed its vector geometry and the lettering
  outlines, so no font, external sprite or network connection is needed to
  display them. The choice never changes the community settings.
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
- Separate icon output is available only for the six fixed Wiblio presets.
  A non-blank name is required for custom logo and QR-print downloads.
  Both use a PNG/SVG dropdown and one labeled download button.
  The live preview sits beside the settings or above them on small screens.
  Keyboard-accessible radio groups show palette colors directly.
  A logo PNG has a width selector and shows its calculated pixel dimensions.
  SVGs are scalable and print templates stay A4. Format and width choices survive
  output and workspace switches. Only the selected artwork is rendered.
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

## Community invitations and remaining prototype features

Registered communities use a permanent, revocable URL hosted on this Discourse
instance. Site administrators and moderators assigned to the category can
manage and export the QR invitation. Members, including owners and TL4 users,
can export their named logo. This feature requires the Wiblio plugin with
its shared community management and member group checks.
A manager can create or renew this community's QR invitation within their
daily quota. General Discourse invitation permissions remain unchanged.
Managers can copy the link and check the invitation expiry in the print view.
A scan only redirects to a valid native
Discourse invitation. Expired or exhausted invites
are renewed explicitly in the generator while keeping the printed URL unchanged.
No external QR or link service is used.

The free-text editor provides a demonstration QR print
with **https://example.org/wiblio-demo**, visibly marked on screen and in print.
It creates no invitation. Drafts are temporary and do not replace the site logo.
The picker excludes emoji and user uploads.

## Checks

Run the request and system specs from the Discourse root with plugins enabled.

```sh
LOAD_PLUGINS=1 bin/rspec plugins/wiblio-logo-generator/spec
bin/lint --fix plugins/wiblio-logo-generator
```

Run the test database migrations before the request specs. Public CI runs
the standalone workshop, including the checks that community routes stay
unavailable. It does not need credentials for a private repository.

For the full integration suite, install the matching Wiblio plugin in
`plugins/wiblio`, run the test migrations again, then run the same command.
This exercises community membership, moderator permissions and QR invitations.
Run this suite together with the Wiblio specs before deploying community changes.

The browser tests are available at `/tests?target=wiblio-logo-generator` on a local
development server. They cover community query parameters, fixed names, invitation creation/revocation,
QR visibility, the workshop route, presets, name fitting and
validation, selected output, preset-only icons, explicit logo/icon color modes,
sidebar and member access, independent drafts, per-tile downloads and ZIPs,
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
