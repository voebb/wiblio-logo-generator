import { click, visit } from "@ember/test-helpers";
import { test } from "qunit";
import formKit from "discourse/tests/helpers/form-kit-helper";
import { acceptance } from "discourse/tests/helpers/qunit-helpers";
import { i18n } from "discourse-i18n";

acceptance("Wiblio logo workshop", function (needs) {
  needs.user();
  needs.pretender((server, helper) => {
    server.get("/wiblio-logo/data.json", () =>
      helper.response({
        can_use_wiblio_logo: true,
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
    assert.dom(".wiblio-logo-generator__kinds").exists();
    assert.dom(".wiblio-logo-preset-card__bundle").exists({ count: 6 });
    await click('[data-kind="community"]');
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
    assert.dom('[data-kind="wiblio"]').hasAttribute("aria-pressed", "false");
  });
});

acceptance("Wiblio community invitation", function (needs) {
  needs.user();
  let activeInvitation;
  let hasInvitation;
  const link = "https://example.org/wiblio-logo/join/community-token";
  needs.hooks.beforeEach(() => {
    activeInvitation = false;
    hasInvitation = false;
  });
  needs.pretender((server, helper) => {
    server.get("/wiblio-logo/data.json", (request) => {
      const authorized = request.queryParams.community_id === "21";
      return helper.response({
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
        community: {
          id: authorized ? 21 : 22,
          name: authorized ? "Lesekreis" : "Nachbarschaft",
          can_generate_qr: authorized,
          can_create_invitation: authorized,
        },
        has_invitation: authorized && hasInvitation,
        ...(authorized && activeInvitation
          ? {
              invite_url: link,
              invite_expires_at: "2030-07-14T12:00:00Z",
              qr_modules: [
                [true, false],
                [false, true],
              ],
            }
          : {}),
      });
    });
    server.post("/wiblio-logo/communities/21/invitation.json", () => {
      activeInvitation = true;
      hasInvitation = true;
      return helper.response(201, { invite_url: link });
    });
    server.delete("/wiblio-logo/communities/21/invitation.json", () => {
      activeInvitation = false;
      return helper.response(204);
    });
  });

  test("keeps the controls aligned with the artwork when changing communities", async function (assert) {
    await visit("/wiblio-logo?community_id=21");
    await formKit().field("mode").select("dark");
    await formKit(".wiblio-logo-generator__downloads")
      .field("format")
      .select("svg");
    await visit("/wiblio-logo?community_id=22");

    assert.dom('[name="subtitle"]').doesNotExist();
    assert
      .dom(".wiblio-logo-generator__artwork")
      .hasAttribute("src", /Nachbarschaft/);
    assert
      .dom(".wiblio-logo-generator__preview")
      .hasAttribute("data-mode", "dark");
    assert.dom('input[name="mode"][value="dark"]').isChecked();
    assert.dom('[name="format"]').hasValue("svg");
    assert.dom('[name="pngWidth"]').doesNotExist();
  });

  test("creates and revokes an invitation and refreshes the community context", async function (assert) {
    await visit("/wiblio-logo?community_id=21");
    assert
      .dom('[name="subtitle"]')
      .doesNotExist("the registered name needs no field");
    assert
      .dom(".wiblio-logo-generator__artwork")
      .hasAttribute("src", /Lesekreis/);
    assert
      .dom('.wiblio-logo-generator__variant[data-output="print"]')
      .doesNotExist("no invitation has been created yet");
    await click(".wiblio-logo-generator__prepare-invitation");
    assert
      .dom(".wiblio-logo-generator__preview")
      .hasAttribute(
        "data-output",
        "print",
        "creation refreshes the QR print output"
      );
    assert
      .dom(`.wiblio-logo-generator__invitation a[href="${link}"]`)
      .exists("the actual permanent link is shown");
    assert
      .dom(".wiblio-logo-generator__demo")
      .doesNotExist("real invitations carry no demo warning");
    assert
      .dom(".wiblio-logo-generator__invitation time")
      .hasAttribute("datetime", "2030-07-14T12:00:00Z");
    assert.dom(".wiblio-logo-generator__invitation .copy-button").isEnabled();
    await click(".wiblio-logo-generator__revoke-invitation");
    await click(".dialog-footer .btn-primary");
    assert
      .dom('.wiblio-logo-generator__variant[data-output="print"]')
      .doesNotExist("revocation hides the QR output");
    assert
      .dom(".wiblio-logo-generator__preview")
      .hasAttribute(
        "data-output",
        "logo",
        "a revoked invitation falls back to the logo"
      );
    assert
      .dom(".wiblio-logo-generator__prepare-invitation")
      .hasText(
        i18n("wiblio_logo.renew_invitation"),
        "renewal needs no inactive URL"
      );
    await click(".wiblio-logo-generator__prepare-invitation");
    assert
      .dom(".wiblio-logo-generator__invitation a")
      .hasAttribute("href", link, "renewal reuses the printed URL");
    await visit("/wiblio-logo?community_id=22");
    assert
      .dom(".wiblio-logo-generator__artwork")
      .hasAttribute("src", /Nachbarschaft/);
    assert
      .dom(".wiblio-logo-generator__prepare-invitation")
      .doesNotExist("ordinary members cannot create invitations");
    assert
      .dom('.wiblio-logo-generator__variant[data-output="print"]')
      .doesNotExist("another community cannot reuse the prior QR");
  });
});
