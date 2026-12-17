import { SVG_NAMESPACE } from "discourse/lib/icon-library";

const GEOMETRY = new Map([
  ["g", []],
  ["path", ["d"]],
  ["rect", ["x", "y", "width", "height", "rx", "ry"]],
  ["circle", ["cx", "cy", "r"]],
  ["ellipse", ["cx", "cy", "rx", "ry"]],
  ["line", ["x1", "y1", "x2", "y2"]],
  ["polygon", ["points"]],
  ["polyline", ["points"]],
  ["use", []],
]);

function spriteSymbol(id) {
  return document
    .getElementById("svg-sprites")
    ?.querySelector('symbol[id="' + CSS.escape(id) + '"]');
}

// Rebuild only vector geometry. Never copy markup, URLs, scripts, or styles
// from the live sprite into a standalone download.
function copyShapes(source, destination, palette, depth = 0) {
  if (!source || depth > 8) {
    return false;
  }
  for (const shape of source.children) {
    const tag = shape.localName;
    const attributes = GEOMETRY.get(tag);
    if (!attributes) {
      continue;
    }
    const node = document.createElementNS(
      SVG_NAMESPACE,
      tag === "use" ? "g" : tag
    );
    for (const name of [
      ...attributes,
      "transform",
      "fill-rule",
      "stroke-width",
      "stroke-linecap",
      "stroke-linejoin",
    ]) {
      if (shape.hasAttribute(name)) {
        node.setAttribute(name, shape.getAttribute(name));
      }
    }
    for (const name of ["fill", "stroke"]) {
      const color = shape.getAttribute(name);
      if (color) {
        node.setAttribute(
          name,
          color === "none"
            ? "none"
            : color === "var(--secondary)"
              ? palette.primary
              : palette.secondary
        );
      }
    }
    if (tag === "use") {
      const href = shape.getAttribute("href");
      if (
        !href?.startsWith("#") ||
        !copyShapes(spriteSymbol(href.slice(1)), node, palette, depth + 1)
      ) {
        return false;
      }
    } else if (tag === "g" && !copyShapes(shape, node, palette, depth + 1)) {
      return false;
    }
    destination.appendChild(node);
  }
  return destination.childElementCount > 0;
}

export default function appendDiscourseIcon(parent, id, palette, x, y, size) {
  const symbol = spriteSymbol(id);
  const box = symbol?.viewBox?.baseVal;
  if (!box || box.width <= 0 || box.height <= 0) {
    return false;
  }
  const glyph = document.createElementNS(SVG_NAMESPACE, "svg");
  glyph.setAttribute("viewBox", symbol.getAttribute("viewBox"));
  glyph.setAttribute("x", x);
  glyph.setAttribute("y", y);
  glyph.setAttribute("width", size);
  glyph.setAttribute("height", size);
  glyph.setAttribute("fill", palette.secondary);
  if (!copyShapes(symbol, glyph, palette)) {
    return false;
  }
  parent.appendChild(glyph);
  return true;
}
