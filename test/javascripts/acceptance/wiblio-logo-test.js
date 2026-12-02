import { visit } from "@ember/test-helpers";
import { test } from "qunit";
import { acceptance } from "discourse/tests/helpers/qunit-helpers";
import { i18n } from "discourse-i18n";

acceptance("Wiblio logo workshop", function (needs) {
  needs.user();
  needs.pretender((server, helper) => {
    server.get("/wiblio-logo/data.json", () =>
      helper.response({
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
      })
    );
  });

  test("the generator is reachable at its own route", async function (assert) {
    await visit("/wiblio-logo");

    assert
      .dom(".wiblio-logo-generator h1")
      .hasText(
        i18n("wiblio_logo.title"),
        "the workshop renders at the plugin route"
      );
    assert
      .dom(".wiblio-logo-generator__header p, .wiblio-logo-generator__eyebrow")
      .doesNotExist("the header contains only the generator title");
    assert
      .dom('.nav-pills [data-kind="community"]')
      .hasText(
        i18n("wiblio_logo.kinds.community"),
        "the community workspace uses standard navigation pills"
      );
    assert
      .dom('[data-kind="community"]')
      .hasClass("active", "the initial workspace is active");
    assert
      .dom(".wiblio-logo-generator__artwork")
      .hasAttribute(
        "src",
        /^data:image\/svg\+xml/,
        "the route supplies the renderer model"
      );
    assert
      .dom(".wiblio-logo-generator__variant")
      .exists({ count: 2 }, "community drafts offer logo and print outputs");
    assert
      .dom('[data-kind="wiblio"]')
      .doesNotExist("regular users only see community logos");
  });
});
