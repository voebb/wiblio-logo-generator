import { module, test } from "qunit";
import brand from "discourse/plugins/wiblio-logo-generator/discourse/lib/brand-glyphs";
import {
  labelLayout,
  pngBlob,
  renderLogo,
} from "discourse/plugins/wiblio-logo-generator/discourse/lib/logo-renderer";

const MODEL = {
  palettes: {
    light: {
      primary: "#000000",
      secondary: "#ffffff",
      tertiary: "#3cd6db",
      quaternary: "#e69bae",
      highlight: "#efcf71",
    },
    dark: { primary: "#f2f2f2", secondary: "#2c2c2c" },
  },
  qr_modules: [
    [true, false],
    [false, true],
  ],
};
const OPTIONS = {
  preset: "conference",
  subtitle: "Konferenz",
  icon: "camera",
  output: "logo",
  mode: "light",
  background: "tertiary",
  demoLabel: "DEMO",
};

module("Unit | Lib | wiblio-logo-renderer", function () {
  test("long names shrink and stay within 150 percent of the base width", function (assert) {
    const layout = labelLayout("W".repeat(20), 372);

    assert.true(layout.valid, "the long name fits");
    assert.true(
      layout.fontSize < 44,
      "the text shrinks below its original size"
    );
    assert.true(layout.fontSize >= 24, "the text retains the minimum size");
    assert.true(
      layout.width <= 372 * 1.5,
      "the nameplate respects the width limit"
    );
    assert.strictEqual(layout.text.length, 20, "the full name is retained");
  });

  test("names that exceed the minimum font size are rejected without truncation", function (assert) {
    const name = "W".repeat(80);
    const layout = labelLayout(name, 372);

    assert.false(layout.valid, "the name is rejected");
    assert.true(layout.tooLong, "the length issue is reported");
    assert.strictEqual(layout.text, name, "the name is not silently truncated");
  });

  test("wide nameplates overhang the badge one quarter to the left and three quarters to the right", function (assert) {
    for (const icon of ["none", "camera"]) {
      const rendered = renderLogo(
        { ...OPTIONS, icon, subtitle: "W".repeat(20) },
        MODEL
      );
      const svg = new DOMParser().parseFromString(
        rendered.source,
        "image/svg+xml"
      );
      const plate = [...svg.querySelectorAll("rect")].at(-1);
      const x = Number(plate.getAttribute("x"));
      const width = Number(plate.getAttribute("width"));
      const overflow = width - 360;

      assert.true(overflow > 0, "the nameplate extends beyond the main badge");
      assert.strictEqual(
        -x,
        overflow / 4,
        "one quarter of the extra width extends to the left"
      );
      assert.true(
        Math.abs(x + width - 360 - (overflow * 3) / 4) < 0.001,
        "three quarters extend to the right"
      );
    }
  });

  test("only the conference camera has an additional framing speech bubble", function (assert) {
    for (const icon of ["camera", "book", "chat", "star"]) {
      const rendered = renderLogo({ ...OPTIONS, icon }, MODEL);
      const svg = new DOMParser().parseFromString(
        rendered.source,
        "image/svg+xml"
      );
      const drawing = svg.querySelector("svg > g");

      assert.strictEqual(
        drawing.querySelectorAll("path").length,
        icon === "camera" ? 3 : 1,
        `${icon} has only its own intended shapes`
      );
    }
  });

  test("the conference icon shows only a camera on the light surface", function (assert) {
    for (const mode of ["light", "dark"]) {
      const rendered = renderLogo({ ...OPTIONS, output: "icon", mode }, MODEL);
      const svg = new DOMParser().parseFromString(
        rendered.source,
        "image/svg+xml"
      );
      const palette = MODEL.palettes[mode];

      assert.strictEqual(
        svg.querySelectorAll("circle")[1].getAttribute("fill"),
        palette.secondary,
        "the circular background follows the logo surface"
      );
      assert.strictEqual(
        svg.querySelector("svg > g").getAttribute("fill"),
        palette.primary,
        "the camera uses the foreground color"
      );
      assert.strictEqual(
        svg.querySelectorAll("path").length,
        2,
        "only the camera body and lens are drawn, with no speech bubble"
      );
    }
  });

  test("Default and Beta use W while Dev and Staging use their respective letters", function (assert) {
    for (const [preset, letter] of Object.entries({
      default: "w",
      beta: "w",
      dev: "D",
      staging: "S",
    })) {
      const rendered = renderLogo(
        { ...OPTIONS, preset, output: "icon" },
        MODEL
      );
      const svg = new DOMParser().parseFromString(
        rendered.source,
        "image/svg+xml"
      );
      assert.strictEqual(
        svg.querySelector("path").getAttribute("d"),
        brand.glyphs[letter].path,
        `${preset} renders its fixed brand letter`
      );
    }
  });

  test("Office uses the same pen in its logo and preset icon without a speech bubble", function (assert) {
    const logo = renderLogo(
      { ...OPTIONS, preset: "office", subtitle: "Office", icon: "pen" },
      MODEL
    );
    const icon = renderLogo(
      { ...OPTIONS, preset: "office", output: "icon" },
      MODEL
    );
    const logoSvg = new DOMParser().parseFromString(
      logo.source,
      "image/svg+xml"
    );
    const iconSvg = new DOMParser().parseFromString(
      icon.source,
      "image/svg+xml"
    );
    const logoPaths = [
      ...logoSvg.querySelectorAll("svg > g:first-of-type path"),
    ].map((path) => path.getAttribute("d"));
    const iconPaths = [...iconSvg.querySelectorAll("path")].map((path) =>
      path.getAttribute("d")
    );

    assert.strictEqual(
      iconPaths.length,
      2,
      "the pen body and cap are rendered without a framing bubble"
    );
    assert.deepEqual(
      iconPaths,
      logoPaths,
      "both outputs share the pen artwork"
    );
    assert.strictEqual(
      iconSvg.querySelector("title").textContent,
      "wiblio – Office",
      "the icon belongs to Office"
    );
  });

  test("community drafts cannot render an icon output", function (assert) {
    assert.throws(
      () =>
        renderLogo({ ...OPTIONS, preset: "community", output: "icon" }, MODEL),
      /requires a preset/,
      "icon export requires a predefined preset"
    );
  });

  test("preset icon artwork ignores custom logo names and illustrations", function (assert) {
    const fixed = renderLogo({ ...OPTIONS, output: "icon" }, MODEL);
    const customized = renderLogo(
      { ...OPTIONS, output: "icon", subtitle: "Meine Community", icon: "book" },
      MODEL
    );
    assert.strictEqual(
      customized.source,
      fixed.source,
      "the exported preset icon stays fixed"
    );
  });

  test("the print connector stays centered and inside even a short nameplate", function (assert) {
    for (const subtitle of [
      ".",
      "A",
      "3D-Druckerei",
      "Superlangercommunityname",
    ]) {
      const rendered = renderLogo(
        { ...OPTIONS, output: "print", subtitle },
        MODEL
      );
      const svg = new DOMParser().parseFromString(
        rendered.source,
        "image/svg+xml"
      ).documentElement;
      document.body.appendChild(svg);
      try {
        const connector = svg.querySelector(":scope > g > path").getBBox();
        const plate = [...svg.querySelectorAll("rect")].at(-1).getBBox();

        assert.true(
          Math.abs(connector.x + connector.width / 2 - 300) < 0.001,
          "the connector is horizontally centered"
        );
        assert.true(
          connector.x >= plate.x + 12 - 0.001,
          "the connector clears the left rounded corner"
        );
        assert.true(
          connector.x + connector.width <= plate.x + plate.width - 12 + 0.001,
          "the connector clears the right rounded corner"
        );
      } finally {
        svg.remove();
      }
    }
  });

  test("print exports use an A4 page with clear space above and below the artwork", function (assert) {
    const rendered = renderLogo({ ...OPTIONS, output: "print" }, MODEL);
    const svg = new DOMParser().parseFromString(
      rendered.source,
      "image/svg+xml"
    ).documentElement;
    document.body.appendChild(svg);
    try {
      assert.strictEqual(
        svg.getAttribute("width"),
        "210mm",
        "the physical width is A4"
      );
      assert.strictEqual(
        svg.getAttribute("height"),
        "297mm",
        "the physical height is A4"
      );
      assert.true(
        Math.abs(rendered.height / rendered.width - 297 / 210) < 0.00001,
        "the page viewBox has A4 proportions"
      );
      const artwork = svg.querySelector(":scope > g");
      const bounds = artwork.getBBox();
      const offset = artwork.transform.baseVal.getItem(0).matrix.f;
      const topMargin = ((bounds.y + offset) / rendered.width) * 210;
      const bottomMargin =
        ((rendered.height - bounds.y - offset - bounds.height) /
          rendered.width) *
        210;
      assert.true(topMargin >= 25, "there is at least 25 mm above the artwork");
      assert.true(
        bottomMargin >= 25,
        "there is at least 25 mm below the artwork"
      );
    } finally {
      svg.remove();
    }
  });

  test("unsupported characters are reported and normalized accents remain supported", function (assert) {
    assert.true(
      labelLayout("Bu\u0308cher & Spaß", 372).valid,
      "decomposed accents and German characters fit"
    );
    assert.deepEqual(
      labelLayout("Gruppe 🚀", 372).unsupported,
      ["🚀"],
      "unsupported glyphs are identified"
    );
  });

  test("SVG exports contain portable outlines and keep user input out of markup", function (assert) {
    const name = '<script>alert("x")</script>';
    const rendered = renderLogo({ ...OPTIONS, subtitle: name }, MODEL);
    const svg = new DOMParser().parseFromString(
      rendered.source,
      "image/svg+xml"
    );

    assert.strictEqual(
      svg.querySelector("title").textContent,
      `wiblio – ${name}`,
      "the title preserves escaped user text"
    );
    assert.strictEqual(
      svg.querySelectorAll("script, text, image, use, style").length,
      0,
      "the artwork has no executable content or external font dependencies"
    );
    assert.true(
      svg.querySelectorAll("path").length > 6,
      "the wordmark and icon contain vector paths"
    );
  });

  test("print backgrounds use the default palette and artwork stays light regardless of logo mode", function (assert) {
    const rendered = renderLogo(
      { ...OPTIONS, output: "print", mode: "dark", background: "quaternary" },
      MODEL
    );
    const svg = new DOMParser().parseFromString(
      rendered.source,
      "image/svg+xml"
    );
    const qr = svg.querySelector('path[shape-rendering="crispEdges"]');
    assert.strictEqual(
      rendered.source,
      renderLogo(
        {
          ...OPTIONS,
          output: "print",
          mode: "light",
          background: "quaternary",
        },
        MODEL
      ).source,
      "the print artwork is independent of the logo color mode"
    );

    assert.strictEqual(
      svg.querySelector("rect").getAttribute("fill"),
      "#e69bae",
      "the background comes from Wiblio Default"
    );
    assert.strictEqual(
      qr.getAttribute("fill"),
      "#000000",
      "QR modules remain black"
    );
    assert.strictEqual(
      qr.previousElementSibling.getAttribute("fill"),
      "#ffffff",
      "the QR background remains white"
    );
    assert.true(
      qr.getAttribute("d").startsWith("M4 4"),
      "the QR code begins after a four-module quiet zone"
    );
  });

  test("PNG export rasterizes the same SVG at the requested width", async function (assert) {
    const rendered = renderLogo(OPTIONS, MODEL);
    const blob = await pngBlob(rendered, 1024);
    const bitmap = await createImageBitmap(blob);

    assert.strictEqual(blob.type, "image/png", "the download is a PNG");
    assert.strictEqual(bitmap.width, 1024, "the requested width is respected");
    assert.strictEqual(
      bitmap.height,
      Math.round((1024 * rendered.height) / rendered.width),
      "the proportions match the SVG"
    );
    bitmap.close();
  });

  test("transparent print exports keep an alpha background and an opaque QR surface", async function (assert) {
    const rendered = renderLogo(
      { ...OPTIONS, output: "print", background: "transparent" },
      MODEL
    );
    const svg = new DOMParser().parseFromString(
      rendered.source,
      "image/svg+xml"
    );
    assert.strictEqual(
      svg.querySelector("svg > rect"),
      null,
      "the SVG omits the outer background"
    );

    const blob = await pngBlob(rendered, 600);
    const bitmap = await createImageBitmap(blob);
    const canvas = document.createElement("canvas");
    canvas.width = bitmap.width;
    canvas.height = bitmap.height;
    const context = canvas.getContext("2d");
    context.drawImage(bitmap, 0, 0);
    assert.deepEqual(
      [...context.getImageData(0, 0, 1, 1).data],
      [0, 0, 0, 0],
      "PNG corners are transparent"
    );
    assert.deepEqual(
      [...context.getImageData(100, 335, 1, 1).data],
      [255, 255, 255, 255],
      "the QR plate remains opaque white"
    );
    bitmap.close();
  });

  test("colored A4 PNG backgrounds reach every page corner at 300 dpi", async function (assert) {
    const rendered = renderLogo({ ...OPTIONS, output: "print" }, MODEL);
    const bitmap = await createImageBitmap(await pngBlob(rendered, 2480, 3508));
    const canvas = document.createElement("canvas");
    canvas.width = bitmap.width;
    canvas.height = bitmap.height;
    const context = canvas.getContext("2d");
    context.drawImage(bitmap, 0, 0);
    for (const [x, y] of [
      [0, 0],
      [2479, 0],
      [0, 3507],
      [2479, 3507],
    ]) {
      assert.deepEqual(
        [...context.getImageData(x, y, 1, 1).data],
        [60, 214, 219, 255],
        "the background remains opaque at every page corner"
      );
    }
    bitmap.close();
  });
});
