import brand from "discourse/plugins/wiblio-logo-generator/discourse/lib/brand-glyphs";
import appendDiscourseIcon from "discourse/plugins/wiblio-logo-generator/discourse/lib/discourse-icon";
import { LOGO_PRESETS } from "discourse/plugins/wiblio-logo-generator/discourse/lib/logo-presets";

const NS = "http://www.w3.org/2000/svg";
const BODY_WIDTH = 360;
const BODY_HEIGHT = 140;
const LABEL_SIZE = 44;
const MIN_LABEL_SIZE = 24;
const LABEL_PADDING = 18;

export const PRINT_PAGE = { widthMm: 210, heightMm: 297, dpi: 300 };

const ICONS = {
  camera: [
    "M7 10h10v12H7a2 2 0 0 1-2-2v-8a2 2 0 0 1 2-2Z",
    "m18 13 8-4v14l-8-4Z",
  ],
  pen: [
    "M5 21 21 5l6 6L11 27l-8 2Z",
    "M23 3a3 3 0 0 1 4 0l2 2a3 3 0 0 1 0 4l-1 1-6-6Z",
  ],
};

function element(name, attributes = {}, parent) {
  const node = document.createElementNS(NS, name);
  for (const [key, value] of Object.entries(attributes)) {
    node.setAttribute(key, String(value));
  }
  parent?.appendChild(node);
  return node;
}

function textMetrics(text) {
  let advance = 0;
  let top = 0;
  let bottom = 0;
  const unsupported = [];
  for (const character of text) {
    const glyph = brand.glyphs[character];
    if (!glyph) {
      unsupported.push(character);
      continue;
    }
    advance += glyph.advance;
    if (glyph.bounds) {
      bottom = Math.min(bottom, glyph.bounds[1]);
      top = Math.max(top, glyph.bounds[3]);
    }
  }
  return { advance, top, bottom, unsupported: [...new Set(unsupported)] };
}

export function labelLayout(value, baseWidth) {
  const text = value.trim().normalize("NFC").toUpperCase();
  const metrics = textMetrics(text);
  const maxWidth = baseWidth * 1.5;
  const available = maxWidth - LABEL_PADDING * 2;
  const fittedSize = metrics.advance
    ? (available * brand.units) / metrics.advance
    : LABEL_SIZE;
  const fontSize = Math.max(MIN_LABEL_SIZE, Math.min(LABEL_SIZE, fittedSize));
  const width = (metrics.advance * fontSize) / brand.units;
  return {
    text,
    fontSize,
    width: Math.min(maxWidth, width + LABEL_PADDING * 2),
    maxWidth,
    unsupported: metrics.unsupported,
    tooLong: width > available + 0.01,
    valid: !metrics.unsupported.length && width <= available + 0.01,
  };
}

function outlinedText(parent, text, x, centerY, size, fill) {
  const metrics = textMetrics(text);
  const scale = size / brand.units;
  const baseline = centerY + ((metrics.top + metrics.bottom) * scale) / 2;
  const group = element(
    "g",
    {
      fill,
      transform: `translate(${x} ${baseline}) scale(${scale} ${-scale})`,
    },
    parent
  );
  let advance = 0;
  for (const character of text) {
    const glyph = brand.glyphs[character];
    if (!glyph) {
      continue;
    }
    if (glyph.path) {
      element(
        "path",
        { d: glyph.path, transform: `translate(${advance} 0)` },
        group
      );
    }
    advance += glyph.advance;
  }
}

function wordmark(parent, x, y, width, height, fill) {
  const metrics = textMetrics("wiblio");
  const size = Math.min(
    (width * brand.units) / metrics.advance,
    (height * brand.units) / (metrics.top - metrics.bottom)
  );
  const textWidth = (metrics.advance * size) / brand.units;
  outlinedText(
    parent,
    "wiblio",
    x + (width - textWidth) / 2,
    y + height / 2,
    size,
    fill
  );
}

function logoIcon(parent, icon, x, y, size, palette) {
  const group = element(
    "g",
    {
      transform: `translate(${x} ${y}) scale(${size / (icon === "camera" ? 80 : 32)})`,
    },
    parent
  );
  let pictogram = group;
  if (icon === "camera") {
    element(
      "path",
      {
        d: "M12 5h56a9 9 0 0 1 9 9v42a9 9 0 0 1-9 9H27L3 79V14a9 9 0 0 1 9-9Z",
        fill: palette.secondary,
      },
      group
    );
    pictogram = element(
      "g",
      { transform: "translate(21 18) scale(1.25)", fill: palette.primary },
      group
    );
  } else {
    group.setAttribute("fill", palette.secondary);
  }
  for (const path of ICONS[icon]) {
    element("path", { d: path }, pictogram);
  }
}

function badge(parent, x, y, palette) {
  element(
    "rect",
    {
      x: x + 12,
      y: y + 12,
      width: BODY_WIDTH,
      height: BODY_HEIGHT,
      rx: 47,
      fill: palette.primary,
    },
    parent
  );
  element(
    "rect",
    {
      x,
      y,
      width: BODY_WIDTH,
      height: BODY_HEIGHT,
      rx: 47,
      fill: palette.secondary,
      stroke: palette.primary,
      "stroke-width": 4,
    },
    parent
  );
  wordmark(
    parent,
    x + 22,
    y + 22,
    BODY_WIDTH - 44,
    BODY_HEIGHT - 44,
    palette.primary
  );
}

function nameplate(parent, layout, centerX, y, palette, height = 56) {
  if (!layout.text || !layout.valid) {
    return;
  }
  const x = centerX - layout.width / 2;
  element(
    "rect",
    { x, y, width: layout.width, height, rx: 12, fill: palette.primary },
    parent
  );
  const textWidth =
    (textMetrics(layout.text).advance * layout.fontSize) / brand.units;
  outlinedText(
    parent,
    layout.text,
    centerX - textWidth / 2,
    y + height / 2,
    layout.fontSize,
    palette.secondary
  );
}

function logo(svg, options, palette) {
  const hasIcon = options.icon && options.icon !== "none";
  const baseWidth = hasIcon ? 488 : 372;
  const layout = labelLayout(options.subtitle, baseWidth);
  const labelLeft =
    layout.text && layout.valid
      ? layout.width <= BODY_WIDTH
        ? (BODY_WIDTH - layout.width) / 2
        : -(layout.width - BODY_WIDTH) / 4
      : 0;
  const left = Math.min(-2, labelLeft);
  const right = Math.max(
    baseWidth + 2,
    layout.text && layout.valid ? labelLeft + layout.width : 0
  );
  svg.setAttribute(
    "viewBox",
    `${left - 8} -10 ${right - left + 16} ${layout.text && layout.valid ? 200 : 174}`
  );
  if (hasIcon) {
    element(
      "rect",
      { x: 60, y: 12, width: 428, height: 140, rx: 47, fill: palette.primary },
      svg
    );
    if (options.preset === "community") {
      layout.missingIcon = !appendDiscourseIcon(
        svg,
        options.icon,
        palette,
        389,
        41,
        74
      );
    } else {
      logoIcon(svg, options.icon, 389, 41, 74, palette);
    }
  }
  badge(svg, 0, 0, palette);
  nameplate(svg, layout, labelLeft + layout.width / 2, 124, palette);
  return layout;
}

function presetIcon(svg, preset, palette) {
  svg.setAttribute("viewBox", "0 0 128 128");
  element("circle", { cx: 66, cy: 68, r: 57, fill: palette.primary }, svg);
  element(
    "circle",
    {
      cx: 61,
      cy: 61,
      r: 57,
      fill: palette.secondary,
      stroke: palette.primary,
      "stroke-width": 3,
    },
    svg
  );
  if (!ICONS[preset.mark]) {
    const metrics = textMetrics(preset.mark);
    const size = 100;
    outlinedText(
      svg,
      preset.mark,
      61 - (metrics.advance * size) / brand.units / 2,
      60,
      size,
      palette.primary
    );
  } else {
    const pictogram = element(
      "g",
      {
        transform:
          preset.mark === "camera"
            ? "translate(9 6) scale(3.375)"
            : "translate(23 22) scale(2.375)",
        fill: palette.primary,
      },
      svg
    );
    for (const path of ICONS[preset.mark]) {
      element("path", { d: path }, pictogram);
    }
  }
}

function print(svg, options, palette, model) {
  const pageHeight = (600 * PRINT_PAGE.heightMm) / PRINT_PAGE.widthMm;
  svg.setAttribute("viewBox", `0 0 600 ${pageHeight}`);
  if (options.background !== "transparent") {
    element(
      "rect",
      {
        width: 600,
        height: pageHeight,
        fill: model.palettes.light[options.background],
      },
      svg
    );
  }
  const artwork = element(
    "g",
    { transform: `translate(0 ${(pageHeight - 680) / 2})` },
    svg
  );
  element(
    "rect",
    { x: 88, y: 80, width: 460, height: 460, rx: 65, fill: palette.primary },
    artwork
  );
  element(
    "rect",
    {
      x: 70,
      y: 60,
      width: 460,
      height: 460,
      rx: 65,
      fill: palette.secondary,
      stroke: palette.primary,
      "stroke-width": 5,
    },
    artwork
  );

  const modules = model.qr_modules;
  const gridSize = modules.length + 8;
  const qr = element(
    "g",
    { transform: `translate(108 98) scale(${384 / gridSize})` },
    artwork
  );
  element("rect", { width: gridSize, height: gridSize, fill: "#ffffff" }, qr);
  let path = "";
  modules.forEach((row, y) => {
    row.forEach((dark, x) => {
      if (dark) {
        path += `M${x + 4} ${y + 4}h1v1h-1Z`;
      }
    });
  });
  element(
    "path",
    { d: path, fill: "#000000", "shape-rendering": "crispEdges" },
    qr
  );

  const topBadge = element(
    "g",
    { transform: "translate(125 5) scale(.5)" },
    artwork
  );
  badge(topBadge, 0, 0, palette);
  const layout = labelLayout(options.subtitle, 372);
  if (layout.text && layout.valid) {
    const connectorWidth = Math.min(120, layout.width - 24);
    const connectorLeft = 300 - connectorWidth / 2;
    const connectorRight = 300 + connectorWidth / 2;
    const curve = connectorWidth * 0.45;
    element(
      "path",
      {
        d: `M${connectorLeft} 540C${connectorLeft + curve} 540 ${connectorLeft + curve} 588 ${connectorLeft} 588H${connectorRight}C${connectorRight - curve} 588 ${connectorRight - curve} 540 ${connectorRight} 540Z`,
        fill: palette.primary,
      },
      artwork
    );
    nameplate(artwork, layout, 300, 588, palette, 64);
  }
  const footerSize = 12;
  const footerWidth =
    (textMetrics(options.demoLabel).advance * footerSize) / brand.units;
  outlinedText(
    artwork,
    options.demoLabel,
    300 - footerWidth / 2,
    670,
    footerSize,
    palette.primary
  );
  return layout;
}

export function renderLogo(options, model) {
  const preset = Object.hasOwn(LOGO_PRESETS, options.preset)
    ? LOGO_PRESETS[options.preset]
    : null;
  if (options.output === "icon" && !preset) {
    throw new Error("Icon output requires a preset");
  }
  const palette =
    model.palettes[options.output === "print" ? "light" : options.mode];
  const svg = element("svg", { xmlns: NS, role: "img" });
  const title = element("title", {}, svg);
  const subtitle =
    options.output === "icon" ? preset.subtitle : options.subtitle;
  title.textContent = subtitle ? `wiblio – ${subtitle}` : "wiblio";
  let layout;
  if (options.output === "print") {
    layout = print(svg, options, palette, model);
  } else if (options.output === "icon") {
    presetIcon(svg, preset, palette);
  } else {
    layout = logo(svg, options, palette);
  }
  const [, , width, height] = svg
    .getAttribute("viewBox")
    .split(" ")
    .map(Number);
  svg.setAttribute(
    "width",
    options.output === "print" ? `${PRINT_PAGE.widthMm}mm` : width
  );
  svg.setAttribute(
    "height",
    options.output === "print" ? `${PRINT_PAGE.heightMm}mm` : height
  );
  const source = new XMLSerializer().serializeToString(svg);
  return {
    source,
    width,
    height,
    layout,
    url: `data:image/svg+xml;charset=utf-8,${encodeURIComponent(source)}`,
  };
}

export function pngHeight(rendered, width) {
  return Math.round((width * rendered.height) / rendered.width);
}

export async function pngBlob(
  rendered,
  width,
  height = pngHeight(rendered, width)
) {
  const svg = new DOMParser().parseFromString(
    rendered.source,
    "image/svg+xml"
  ).documentElement;
  svg.setAttribute("width", width);
  svg.setAttribute("height", height);
  // Integer pixel dimensions can differ slightly from the physical page ratio.
  svg.setAttribute("preserveAspectRatio", "none");
  const image = new Image();
  image.src = `data:image/svg+xml;charset=utf-8,${encodeURIComponent(new XMLSerializer().serializeToString(svg))}`;
  await image.decode();
  const canvas = document.createElement("canvas");
  canvas.width = width;
  canvas.height = height;
  canvas.getContext("2d").drawImage(image, 0, 0, canvas.width, canvas.height);
  return new Promise((resolve, reject) => {
    canvas.toBlob(
      (blob) => (blob ? resolve(blob) : reject(new Error("PNG export failed"))),
      "image/png"
    );
  });
}

export function logoBlob(rendered, format, width, height) {
  return format === "svg"
    ? new Blob([rendered.source], { type: "image/svg+xml;charset=utf-8" })
    : pngBlob(rendered, width, height);
}

export async function downloadLogo(rendered, { name, format, width, height }) {
  const blob = await logoBlob(rendered, format, width, height);
  downloadBlob(blob, `${name}.${format}`);
}

export function downloadBlob(blob, filename) {
  const url = URL.createObjectURL(blob);
  const anchor = document.createElement("a");
  anchor.href = url;
  anchor.download = filename;
  try {
    anchor.click();
  } finally {
    setTimeout(() => URL.revokeObjectURL(url), 1000);
  }
}
