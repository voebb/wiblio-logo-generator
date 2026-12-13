import { click, render, waitUntil } from "@ember/test-helpers";
import { module, test } from "qunit";
import sinon from "sinon";
import { setupRenderingTest } from "discourse/tests/helpers/component-test";
import formKit from "discourse/tests/helpers/form-kit-helper";
import { i18n } from "discourse-i18n";
import WiblioLogoGenerator from "discourse/plugins/wiblio-logo-generator/discourse/components/wiblio-logo-generator";

module("Integration | Component | WiblioLogoGenerator", function (hooks) {
  setupRenderingTest(hooks);

  hooks.beforeEach(function () {
    this.model = {
      can_use_wiblio_logo: false,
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
      demo_url: "https://example.org/wiblio-demo",
    };
  });

  test("community users can configure a logo without seeing Wiblio presets", async function (assert) {
    await render(
      <template><WiblioLogoGenerator @model={{this.model}} /></template>
    );
    assert
      .dom('[data-kind="community"]')
      .exists("the community workspace is available");
    assert
      .dom('[data-kind="wiblio"]')
      .doesNotExist("the Wiblio workspace is hidden");
    assert
      .dom('[name="preset"]')
      .doesNotExist("community logos have no preset selector");
    assert
      .dom('.wiblio-logo-generator__variant[data-output="icon"]')
      .doesNotExist("community drafts have no icon output");

    await formKit().field("subtitle").fillIn("W".repeat(80));
    assert
      .dom(".wiblio-logo-generator__error")
      .hasText(i18n("wiblio_logo.too_long"), "the name needs shortening");
    assert
      .dom(".wiblio-logo-generator__downloads button")
      .isDisabled("invalid artwork cannot be downloaded");
    await formKit().field("subtitle").fillIn("Bücherfreunde");
    await formKit().field("icon").select("book");
    assert
      .dom(".wiblio-logo-generator__error")
      .doesNotExist("a valid name clears the error");
    assert
      .dom(".wiblio-logo-generator__downloads button")
      .isEnabled("the community logo can be exported");
  });

  test("community context fixes the name and keeps QR controls hidden from ordinary members", async function (assert) {
    this.model.community = {
      id: 21,
      name: "Lesekreis",
      can_generate_qr: false,
    };
    delete this.model.qr_modules;
    delete this.model.demo_url;
    await render(
      <template><WiblioLogoGenerator @model={{this.model}} /></template>
    );

    assert
      .dom('[name="subtitle"]')
      .hasValue("Lesekreis", "the server supplies the community name");
    assert
      .dom('[name="subtitle"]')
      .hasAttribute("readonly", "", "members cannot edit the community name");
    assert
      .dom('.wiblio-logo-generator__variant[data-output="print"]')
      .doesNotExist("ordinary members do not see QR output");
    await formKit().field("mode").select("dark");
    await formKit(".wiblio-logo-generator__downloads")
      .field("format")
      .select("svg");
    assert
      .dom('[name="subtitle"]')
      .hasValue("Lesekreis", "other controls preserve the fixed name");
    assert
      .dom(".wiblio-logo-generator__artwork")
      .hasAttribute("src", /Lesekreis/, "the artwork uses the community name");
    assert
      .dom(".wiblio-logo-generator__demo")
      .doesNotExist("community artwork has no demo notice");
  });

  test("community names are required for both outputs and reject whitespace", async function (assert) {
    await render(
      <template><WiblioLogoGenerator @model={{this.model}} /></template>
    );
    assert
      .dom('[data-name="subtitle"] label')
      .hasText(
        i18n("wiblio_logo.subtitle"),
        "the field is labeled Community name without optional text"
      );
    assert
      .dom('[data-name="subtitle"] .form-kit__container-description')
      .doesNotExist("the explanatory hint is removed");
    for (const output of ["logo", "print"]) {
      await click(`.wiblio-logo-generator__variant[data-output="${output}"]`);
      for (const name of ["", "   "]) {
        await formKit().field("subtitle").fillIn(name);
        assert
          .dom(".wiblio-logo-generator__download")
          .isDisabled(
            `${output}: empty or whitespace-only names cannot export`
          );
        assert
          .dom('[name="subtitle"]')
          .hasAttribute(
            "aria-invalid",
            "true",
            "the required field exposes its error"
          );
      }
      await formKit().field("subtitle").fillIn("Meine Community");
      assert
        .dom(".wiblio-logo-generator__download")
        .isEnabled(`${output}: a community name enables export`);
    }
  });

  test("print offers transparency, stays light, and preserves the community logo mode", async function (assert) {
    await render(
      <template><WiblioLogoGenerator @model={{this.model}} /></template>
    );
    assert.deepEqual(
      formKit().field("mode").options(),
      ["light", "dark"],
      "logos have explicit color modes"
    );
    assert
      .dom('[name="mode"] option[value="light"]')
      .hasText(
        i18n("wiblio_logo.modes.light"),
        "the original palette is labeled Default"
      );
    assert
      .dom('[name="mode"] option[value="dark"]')
      .hasText(
        i18n("wiblio_logo.modes.dark"),
        "the alternative palette is labeled Inverted"
      );
    await formKit().field("mode").select("dark");
    await formKit().field("subtitle").fillIn("Meine Community");
    await click('.wiblio-logo-generator__variant[data-output="print"]');
    assert.dom('[name="mode"]').doesNotExist("print has no color mode control");
    assert
      .dom('[name="printWidth"]')
      .doesNotExist("A4 has no variable print width");
    assert.deepEqual(
      formKit().field("background").options(),
      ["tertiary", "quaternary", "highlight", "transparent"],
      "transparent is available without a duplicate white option"
    );
    await formKit().field("background").select("transparent");
    assert
      .dom(".wiblio-logo-generator__preview")
      .hasAttribute("data-mode", "light", "print stays light");
    assert
      .dom(".wiblio-logo-generator__demo")
      .includesText(this.model.demo_url, "the QR destination is explicit");
    assert.form().field("subtitle").hasValue("Meine Community");
    await click('.wiblio-logo-generator__variant[data-output="logo"]');
    assert.form().field("mode").hasValue("dark");
    await click('.wiblio-logo-generator__variant[data-output="print"]');
    assert.form().field("background").hasValue("transparent");
  });

  test("administrators see every preset as a tile with logo, icon, and export controls", async function (assert) {
    this.currentUser.set("admin", true);
    this.model.can_use_wiblio_logo = true;
    await render(
      <template><WiblioLogoGenerator @model={{this.model}} /></template>
    );
    await click('[data-kind="wiblio"]');
    assert
      .dom('.nav-pills [data-kind="wiblio"]')
      .hasText(
        "Wiblio",
        "the administrator workspace has a short navigation label"
      );
    assert
      .dom('[data-kind="wiblio"]')
      .hasClass("active", "the selected workspace is active");
    assert
      .dom('[data-kind="community"]')
      .doesNotHaveClass("active", "the other workspace is inactive");
    assert
      .dom(".wiblio-logo-preset-card")
      .exists({ count: 6 }, "all Wiblio presets are listed");
    assert
      .dom(".wiblio-logo-preset-card__asset")
      .exists({ count: 12 }, "every tile shows both assets");
    assert
      .dom(
        '[name="subtitle"], [name="icon"], [name="preset"], [name="pngWidth"]'
      )
      .doesNotExist("there is no global preset editor");
    assert
      .dom('.wiblio-logo-generator__variant[data-output="print"]')
      .doesNotExist("presets have no print output");
    assert
      .dom(".wiblio-logo-generator__demo")
      .doesNotExist("presets have no QR invitation");
    assert
      .dom('[data-preset="default"] [data-output="logo"]')
      .hasAttribute(
        "aria-pressed",
        "true",
        "Default starts with its logo selected"
      );
    assert
      .dom('[data-preset="default"] .wiblio-logo-preset-card__download')
      .isEnabled("the Default logo is ready to download");
    assert
      .dom('[data-preset="beta"] .wiblio-logo-preset-card__download')
      .isDisabled("another preset needs an asset selection");
    await click('[data-preset="beta"] [data-output="icon"]');
    assert
      .dom('[data-preset="beta"] [data-output="icon"]')
      .hasAttribute("aria-pressed", "true", "the Beta icon is selected");
    assert
      .dom('[data-preset="beta"] .wiblio-logo-preset-card__download')
      .isEnabled("the selection enables this tile's download");
    assert
      .dom('[data-preset="default"] [data-output="logo"]')
      .hasAttribute(
        "aria-pressed",
        "false",
        "the previous asset is deselected"
      );
    assert
      .dom('.wiblio-logo-preset-card__asset[aria-pressed="true"]')
      .exists({ count: 1 }, "the whole list has exactly one selected asset");
    assert
      .dom('[data-preset="default"] .wiblio-logo-preset-card__download')
      .isDisabled("the previous tile can no longer export");
  });

  test("preset tiles retain independent mode and format choices", async function (assert) {
    this.currentUser.set("admin", true);
    this.model.can_use_wiblio_logo = true;
    await render(
      <template><WiblioLogoGenerator @model={{this.model}} /></template>
    );
    await click('[data-kind="wiblio"]');
    await click('[data-preset="beta"] [data-output="icon"]');
    await formKit('[data-preset="beta"] form').field("mode").select("dark");
    assert
      .dom('[data-preset="beta"] [data-output="icon"]')
      .hasAttribute(
        "data-mode",
        "dark",
        "the preview surface tracks the inverted palette"
      );
    await formKit('[data-preset="beta"] form').field("format").select("svg");
    assert.strictEqual(
      formKit('[data-preset="default"] form').field("mode").value(),
      "light",
      "Default retains its original palette"
    );
    assert.strictEqual(
      formKit('[data-preset="default"] form').field("format").value(),
      "png",
      "Default retains PNG"
    );
    assert
      .dom('[data-preset="beta"] [data-output="icon"] img')
      .hasAttribute(
        "src",
        /%23f2f2f2/,
        "the Beta preview follows its own palette"
      );
    assert
      .dom('[data-preset="default"] [data-output="icon"] img')
      .hasAttribute("src", /%23ffffff/, "Default keeps its own palette");
    await formKit('[data-preset="default"] form').field("format").select("svg");
    assert
      .dom('[data-preset="beta"] [data-output="icon"]')
      .hasAttribute(
        "aria-pressed",
        "true",
        "changing another card's format preserves the global selection"
      );
    assert
      .dom('.wiblio-logo-preset-card__asset[aria-pressed="true"]')
      .exists({ count: 1 }, "changing controls never adds another selection");
    await click('[data-preset="office"] [data-output="logo"]');
    assert
      .dom('[data-preset="beta"] [data-output="icon"]')
      .hasAttribute(
        "aria-pressed",
        "false",
        "selecting a third preset clears Beta"
      );
    await click('[data-preset="beta"] [data-output="logo"]');
    assert.strictEqual(
      formKit('[data-preset="beta"] form').field("mode").value(),
      "dark",
      "reselecting a card preserves its palette"
    );
    assert.strictEqual(
      formKit('[data-preset="beta"] form').field("format").value(),
      "svg",
      "reselecting a card preserves its format"
    );
  });

  test("a preset tile exports the selected PNG asset at its fixed size", async function (assert) {
    this.currentUser.set("admin", true);
    this.model.can_use_wiblio_logo = true;
    const blobs = [];
    const filenames = [];
    const createURL = URL.createObjectURL.bind(URL);
    const urlStub = sinon.stub(URL, "createObjectURL").callsFake((blob) => {
      blobs.push(blob);
      return createURL(blob);
    });
    const anchorStub = sinon
      .stub(HTMLAnchorElement.prototype, "click")
      .callsFake(function () {
        filenames.push(this.download);
      });
    try {
      await render(
        <template><WiblioLogoGenerator @model={{this.model}} /></template>
      );
      await click('[data-kind="wiblio"]');
      await click('[data-preset="office"] [data-output="icon"]');
      await click('[data-preset="office"] .wiblio-logo-preset-card__download');
      await waitUntil(() => blobs.length === 1);
      assert.strictEqual(
        blobs[0].type,
        "image/png",
        "the default format is PNG"
      );
      const icon = await createImageBitmap(blobs[0]);
      assert.strictEqual(
        icon.width,
        512,
        "icon PNGs use the fixed 512 pixel width"
      );
      icon.close();
      await click('[data-preset="office"] [data-output="logo"]');
      await click('[data-preset="office"] .wiblio-logo-preset-card__download');
      await waitUntil(() => blobs.length === 2);
      const logo = await createImageBitmap(blobs[1]);
      assert.strictEqual(
        logo.width,
        2048,
        "logo PNGs use the fixed 2048 pixel width"
      );
      logo.close();
      assert.deepEqual(
        filenames,
        ["wiblio-office-icon-light.png", "wiblio-office-logo-light.png"],
        "filenames follow the tile's selected asset"
      );
    } finally {
      urlStub.restore();
      anchorStub.restore();
    }
  });

  test("switching workspaces retains independent community and preset drafts", async function (assert) {
    this.currentUser.set("admin", true);
    this.model.can_use_wiblio_logo = true;
    await render(
      <template><WiblioLogoGenerator @model={{this.model}} /></template>
    );
    await formKit().field("subtitle").fillIn("Meine Community");
    await formKit().field("icon").select("book");
    await formKit().field("mode").select("dark");
    await click('.wiblio-logo-generator__variant[data-output="print"]');
    await formKit().field("background").select("transparent");
    await formKit(".wiblio-logo-generator__downloads")
      .field("format")
      .select("svg");

    await click('[data-kind="wiblio"]');
    await click('[data-preset="staging"] [data-output="icon"]');
    await formKit('[data-preset="staging"] form').field("mode").select("dark");
    await formKit('[data-preset="staging"] form').field("format").select("svg");
    await click('[data-kind="community"]');
    assert.form().field("subtitle").hasValue("Meine Community");
    assert.form().field("background").hasValue("transparent");
    assert.strictEqual(
      formKit(".wiblio-logo-generator__downloads").field("format").value(),
      "svg",
      "the community format survives workspace switches"
    );
    await click('.wiblio-logo-generator__variant[data-output="logo"]');
    assert.form().field("icon").hasValue("book");
    assert.form().field("mode").hasValue("dark");
    await click('[data-kind="wiblio"]');
    assert.strictEqual(
      formKit('[data-preset="staging"] form').field("mode").value(),
      "dark",
      "the preset palette is retained"
    );
    assert.strictEqual(
      formKit('[data-preset="staging"] form').field("format").value(),
      "svg",
      "the preset format is retained"
    );
    assert
      .dom('[data-preset="staging"] [data-output="icon"]')
      .hasAttribute(
        "aria-pressed",
        "true",
        "the Wiblio output is also retained"
      );
  });

  test("moderators stay in the community workspace even with a stale capability flag", async function (assert) {
    this.currentUser.set("moderator", true);
    this.model.can_use_wiblio_logo = true;
    await render(
      <template><WiblioLogoGenerator @model={{this.model}} /></template>
    );
    assert
      .dom('[data-kind="wiblio"]')
      .doesNotExist("moderators do not see the administrator workspace");
    assert
      .dom('[name="preset"]')
      .doesNotExist("moderators do not see Wiblio presets");
  });

  test("the server capability is required even for an administrator", async function (assert) {
    this.currentUser.set("admin", true);
    await render(
      <template><WiblioLogoGenerator @model={{this.model}} /></template>
    );
    assert
      .dom('[data-kind="wiblio"]')
      .doesNotExist("the server can withhold the workspace");
  });

  test("download clicks use the community mode and the requested preset export variant", async function (assert) {
    this.currentUser.set("admin", true);
    this.model.can_use_wiblio_logo = true;
    const blobs = [];
    const filenames = [];
    const createURL = URL.createObjectURL.bind(URL);
    const urlStub = sinon.stub(URL, "createObjectURL").callsFake((blob) => {
      blobs.push(blob);
      return createURL(blob);
    });
    const anchorStub = sinon
      .stub(HTMLAnchorElement.prototype, "click")
      .callsFake(function () {
        filenames.push(this.download);
      });
    try {
      await render(
        <template><WiblioLogoGenerator @model={{this.model}} /></template>
      );
      await formKit().field("mode").select("dark");
      await formKit(".wiblio-logo-generator__downloads")
        .field("format")
        .select("svg");
      await click(".wiblio-logo-generator__download");
      assert.strictEqual(
        blobs.length,
        1,
        "a community SVG is generated by the click"
      );
      assert.true(
        (await blobs[0].text()).includes("#f2f2f2"),
        "the community export uses its selected dark palette"
      );
      await click('[data-kind="wiblio"]');
      await formKit('[data-preset="default"] form')
        .field("mode")
        .select("dark");
      await formKit('[data-preset="default"] form')
        .field("format")
        .select("svg");
      await click('[data-preset="default"] .wiblio-logo-preset-card__download');
      assert.strictEqual(
        blobs.length,
        2,
        "a preset SVG is generated by the click"
      );
      assert.true(
        (await blobs[1].text()).includes("#f2f2f2"),
        "the preset dark download uses the dark palette"
      );
      assert.deepEqual(
        filenames,
        ["wiblio-logo-dark.svg", "wiblio-default-logo-dark.svg"],
        "download filenames match the selected variants"
      );
    } finally {
      urlStub.restore();
      anchorStub.restore();
    }
  });

  test("community format dropdown exports A4 SVG and a 300 dpi PNG", async function (assert) {
    const blobs = [];
    const createURL = URL.createObjectURL.bind(URL);
    const urlStub = sinon.stub(URL, "createObjectURL").callsFake((blob) => {
      blobs.push(blob);
      return createURL(blob);
    });
    const anchorStub = sinon.stub(HTMLAnchorElement.prototype, "click");
    try {
      await render(
        <template><WiblioLogoGenerator @model={{this.model}} /></template>
      );
      assert.deepEqual(
        formKit(".wiblio-logo-generator__downloads").field("format").options(),
        ["png", "svg"],
        "community exports use the same formats as preset cards"
      );
      assert
        .dom(".wiblio-logo-generator__downloads button")
        .exists({ count: 1 }, "one button downloads the chosen format");
      await click('.wiblio-logo-generator__variant[data-output="print"]');
      await click(".wiblio-logo-generator__download");
      await waitUntil(() => blobs.length === 1);
      assert.strictEqual(
        blobs[0].type,
        "image/png",
        "PNG is the initial community format"
      );
      const bitmap = await createImageBitmap(blobs[0]);
      assert.strictEqual(
        bitmap.width,
        2480,
        "A4 PNG is 2480 pixels wide at 300 dpi"
      );
      assert.strictEqual(
        bitmap.height,
        3508,
        "A4 PNG is 3508 pixels high at 300 dpi"
      );
      bitmap.close();
      await formKit(".wiblio-logo-generator__downloads")
        .field("format")
        .select("svg");
      await click(".wiblio-logo-generator__download");
      await waitUntil(() => blobs.length === 2);
      const svg = new DOMParser().parseFromString(
        await blobs[1].text(),
        "image/svg+xml"
      ).documentElement;
      assert.strictEqual(
        svg.getAttribute("width"),
        "210mm",
        "SVG has physical A4 width"
      );
      assert.strictEqual(
        svg.getAttribute("height"),
        "297mm",
        "SVG has physical A4 height"
      );
      await click('.wiblio-logo-generator__variant[data-output="logo"]');
      assert.strictEqual(
        formKit(".wiblio-logo-generator__downloads").field("format").value(),
        "svg",
        "the format survives output switches"
      );
    } finally {
      urlStub.restore();
      anchorStub.restore();
    }
  });
});
