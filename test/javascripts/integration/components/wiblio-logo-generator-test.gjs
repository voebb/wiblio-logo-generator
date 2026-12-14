import { click, render, waitUntil } from "@ember/test-helpers";
import { module, test } from "qunit";
import sinon from "sinon";
import {
  addExtraSpriteSymbols,
  clearExtraSpriteSymbols,
} from "discourse/lib/svg-sprite-loader";
import { setupRenderingTest } from "discourse/tests/helpers/component-test";
import pretender, { response } from "discourse/tests/helpers/create-pretender";
import formKit from "discourse/tests/helpers/form-kit-helper";
import { i18n } from "discourse-i18n";
import WiblioLogoGenerator from "discourse/plugins/wiblio-logo-generator/discourse/components/wiblio-logo-generator";

module("Integration | Component | WiblioLogoGenerator", function (hooks) {
  setupRenderingTest(hooks);

  hooks.beforeEach(function () {
    addExtraSpriteSymbols([
      {
        id: "logo-test",
        symbol:
          '<symbol id="logo-test" viewBox="0 0 24 48"><path d="M1 1L12 40L23 1Z"/></symbol>',
      },
    ]);
    pretender.get("/svg-sprite/picker-search", (request) =>
      response(200, {
        icons:
          request.queryParams.only_available === "true"
            ? [{ id: "logo-test" }]
            : [],
        has_more: false,
      })
    );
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

  hooks.afterEach(clearExtraSpriteSymbols);

  test("community users can configure a logo without seeing Wiblio presets", async function (assert) {
    await render(
      <template><WiblioLogoGenerator @model={{this.model}} /></template>
    );
    assert
      .dom(".wiblio-logo-generator__controls")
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
    assert
      .dom('[name="subtitle"]')
      .isFocused("editing the name keeps keyboard focus");
    await formKit().field("icon").select("logo-test");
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
      .doesNotExist("registered names have no field");
    assert
      .dom(
        ".wiblio-logo-generator__variant, .wiblio-logo-generator__invitation"
      )
      .doesNotExist(
        "members see one logo without a redundant selector or invitation controls"
      );
    await formKit().field("mode").select("dark");
    await formKit(".wiblio-logo-generator__downloads")
      .field("format")
      .select("svg");
    assert.dom('[name="subtitle"]').doesNotExist();
    assert
      .dom(".wiblio-logo-generator__artwork")
      .hasAttribute("src", /Lesekreis/, "the artwork uses the community name");
    assert
      .dom(".wiblio-logo-generator__demo")
      .doesNotExist("community artwork has no demo notice");
  });

  test("shows only the current format's size and restores the logo width", async function (assert) {
    await render(
      <template><WiblioLogoGenerator @model={{this.model}} /></template>
    );
    const downloads = () => formKit(".wiblio-logo-generator__downloads");
    await downloads().field("pngWidth").select("512");
    assert
      .dom(".wiblio-logo-generator__download")
      .hasText(i18n("wiblio_logo.download"));
    assert.dom(".wiblio-logo-generator__export-hint").includesText("512 × 261");
    await downloads().field("format").select("svg");
    assert.dom('[name="pngWidth"]').doesNotExist();
    assert
      .dom(".wiblio-logo-generator__export-hint")
      .hasText(i18n("wiblio_logo.svg_hint"));
    await click('.wiblio-logo-generator__variant[data-output="print"]');
    assert.dom(".wiblio-logo-generator__export-hint").includesText("210 × 297");
    await downloads().field("format").select("png");
    assert.dom('[name="pngWidth"]').doesNotExist();
    assert
      .dom(".wiblio-logo-generator__export-hint")
      .includesText("2480 × 3508");
    await click('.wiblio-logo-generator__variant[data-output="logo"]');
    assert.dom('[name="pngWidth"]').hasValue("512");
  });

  test("pictogram options change the live artwork and short palette colors work", async function (assert) {
    this.model.palettes.dark.secondary = "#123";
    await render(
      <template><WiblioLogoGenerator @model={{this.model}} /></template>
    );
    assert.dom(".d-icon-grid-picker-trigger").exists();
    assert.dom('input[type="file"], .emoji-picker').doesNotExist();
    assert
      .dom(".wiblio-logo-generator__artwork")
      .hasAttribute("src", /-10%20392%20200/);
    await formKit().field("icon").select("logo-test");
    assert
      .dom(".wiblio-logo-generator__artwork")
      .hasAttribute("src", /-10%20508%20200/);
    assert
      .dom(".wiblio-logo-generator__artwork")
      .hasAttribute("src", /M1%201L12%2040L23%201Z/);
    await click(".d-icon-grid-picker__clear");
    assert
      .dom(".wiblio-logo-generator__artwork")
      .hasAttribute("src", /-10%20392%20200/);
    await formKit().field("mode").select("dark");
    assert
      .dom(".wiblio-logo-generator__preview")
      .hasStyle({ "background-color": "rgb(17, 34, 51)" });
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
    assert.dom('input[name="mode"][value="light"]').isChecked();
    assert.dom('input[name="mode"][value="dark"]').isNotChecked();
    await formKit().field("mode").select("dark");
    await formKit().field("subtitle").fillIn("Meine Community");
    await click('.wiblio-logo-generator__variant[data-output="print"]');
    assert.dom('[name="mode"]').doesNotExist("print has no color mode control");
    assert
      .dom('[name="printWidth"]')
      .doesNotExist("A4 has no variable print width");
    assert.dom('input[name="background"]').exists({ count: 4 });
    assert.dom('input[name="background"][value="tertiary"]').isChecked();
    for (const value of ["quaternary", "highlight", "transparent"]) {
      assert
        .dom('input[name="background"][value="' + value + '"]')
        .isNotChecked();
    }
    await formKit().field("background").select("transparent");
    assert
      .dom(".wiblio-logo-generator__preview")
      .hasAttribute("data-mode", "light", "print stays light");
    assert
      .dom(".wiblio-logo-generator__demo")
      .includesText(this.model.demo_url, "the QR destination is explicit");
    assert.form().field("subtitle").hasValue("Meine Community");
    await click('.wiblio-logo-generator__variant[data-output="logo"]');
    assert.dom('input[name="mode"][value="dark"]').isChecked();
    await click('.wiblio-logo-generator__variant[data-output="print"]');
    assert.dom('input[name="background"][value="transparent"]').isChecked();
  });

  test("even an admin sees only the registered community artwork when entering from members", async function (assert) {
    this.currentUser.set("admin", true);
    this.model.can_use_wiblio_logo = true;
    this.model.community = { id: 21, name: "Lesekreis", can_generate_qr: true };
    await render(
      <template><WiblioLogoGenerator @model={{this.model}} /></template>
    );
    assert
      .dom(
        ".wiblio-logo-generator__kinds, [name=subtitle], .wiblio-logo-preset-card"
      )
      .doesNotExist();
    await formKit().field("icon").select("logo-test");
    assert
      .dom(".wiblio-logo-generator__artwork")
      .hasAttribute("src", /Lesekreis/);
    assert
      .dom(".wiblio-logo-generator__artwork")
      .hasAttribute("src", /M1%201L12%2040L23%201Z/);
    await click('.wiblio-logo-generator__variant[data-output="print"]');
    assert.dom("[name=subtitle], .d-icon-grid-picker").doesNotExist();
  });

  test("a downloaded community SVG includes the chosen symbol without a sprite dependency", async function (assert) {
    this.model.community = {
      id: 21,
      name: "Lesekreis",
      can_generate_qr: false,
    };
    await render(
      <template><WiblioLogoGenerator @model={{this.model}} /></template>
    );
    await formKit().field("icon").select("logo-test");
    await formKit(".wiblio-logo-generator__downloads")
      .field("format")
      .select("svg");
    const urls = sinon.spy(URL, "createObjectURL");
    const download = sinon.stub(HTMLAnchorElement.prototype, "click");
    try {
      await click(".wiblio-logo-generator__download");
      assert.true(download.calledOnce);
      const svg = await urls.lastCall.args[0].text();
      assert.true(svg.includes("Lesekreis"));
      assert.true(svg.includes('viewBox="0 0 24 48"'));
      assert.true(svg.includes("M1 1L12 40L23 1Z"));
      assert.false(/<use|href=/.test(svg));
      assert.deepEqual(this.model.community, {
        id: 21,
        name: "Lesekreis",
        can_generate_qr: false,
      });
    } finally {
      urls.restore();
      download.restore();
    }
  });

  test("each preset offers a self-contained ZIP independently of the selected asset", async function (assert) {
    this.currentUser.set("admin", true);
    this.model.can_use_wiblio_logo = true;
    const createURL = sinon.spy(URL, "createObjectURL");
    const anchor = sinon.stub(HTMLAnchorElement.prototype, "click");
    try {
      await render(
        <template><WiblioLogoGenerator @model={{this.model}} /></template>
      );
      await click('[data-kind="wiblio"]');
      assert.dom(".wiblio-logo-preset-card__bundle").exists({ count: 6 });
      await click('[data-preset="office"] .wiblio-logo-preset-card__bundle');
      await waitUntil(() => anchor.calledOnce);
      assert.strictEqual(
        anchor.firstCall.thisValue.download,
        "wiblio-office.zip"
      );
      const blob = createURL.lastCall.args[0];
      assert.strictEqual(blob.type, "application/zip");
      const view = new DataView(await blob.arrayBuffer());
      const end = view.byteLength - 22;
      assert.strictEqual(view.getUint32(end, true), 0x06054b50);
      assert.strictEqual(view.getUint16(end + 10, true), 8);
      let offset = view.getUint32(end + 16, true);
      const names = [];
      for (let i = 0; i < 8; i++) {
        assert.strictEqual(view.getUint32(offset, true), 0x02014b50);
        const length = view.getUint16(offset + 28, true);
        names.push(await blob.slice(offset + 46, offset + 46 + length).text());
        offset +=
          46 +
          length +
          view.getUint16(offset + 30, true) +
          view.getUint16(offset + 32, true);
      }
      assert.deepEqual(
        names.sort(),
        ["icon", "logo"].flatMap((asset) =>
          ["dark", "light"].flatMap((mode) =>
            ["png", "svg"].map((ext) =>
              ["wiblio-office", asset, mode + "." + ext].join("-")
            )
          )
        )
      );
      assert
        .dom('[data-preset="default"] [data-output="logo"]')
        .hasAttribute("aria-pressed", "true");
    } finally {
      createURL.restore();
      anchor.restore();
    }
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
    await click('[data-kind="community"]');
    await formKit().field("subtitle").fillIn("Meine Community");
    await formKit().field("icon").select("logo-test");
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
    assert.dom('input[name="background"][value="transparent"]').isChecked();
    assert.strictEqual(
      formKit(".wiblio-logo-generator__downloads").field("format").value(),
      "svg",
      "the community format survives workspace switches"
    );
    await click('.wiblio-logo-generator__variant[data-output="logo"]');
    assert.dom(".d-icon-grid-picker").hasAttribute("data-value", "logo-test");
    assert.dom('input[name="mode"][value="dark"]').isChecked();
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

  test("a non-admin with the general sidebar can open all Wiblio presets", async function (assert) {
    this.model.can_use_wiblio_logo = true;
    await render(
      <template><WiblioLogoGenerator @model={{this.model}} /></template>
    );
    assert.dom(".wiblio-logo-preset-card__bundle").exists({ count: 6 });
    await click('[data-kind="community"]');
    assert.dom('input[name="subtitle"]').isEnabled();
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
      await click('[data-kind="community"]');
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

  test("registered community print files are exported without the demo prefix", async function (assert) {
    this.model.community = {
      id: 21,
      name: "Lesekreis",
      can_generate_qr: true,
      can_create_invitation: true,
    };
    this.model.invite_url = "https://example.org/wiblio-logo/join/example";
    delete this.model.demo_url;
    const filenames = [];
    const anchorStub = sinon
      .stub(HTMLAnchorElement.prototype, "click")
      .callsFake(function () {
        filenames.push(this.download);
      });
    try {
      await render(
        <template><WiblioLogoGenerator @model={{this.model}} /></template>
      );
      await click('.wiblio-logo-generator__variant[data-output="print"]');
      await formKit(".wiblio-logo-generator__downloads")
        .field("format")
        .select("svg");
      await click(".wiblio-logo-generator__download");
      assert.deepEqual(filenames, ["wiblio-print-light.svg"]);
    } finally {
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
