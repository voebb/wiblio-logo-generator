import Component from "@glimmer/component";
import { cached, tracked } from "@glimmer/tracking";
import { fn } from "@ember/helper";
import { on } from "@ember/modifier";
import { action } from "@ember/object";
import didUpdate from "@ember/render-modifiers/modifiers/did-update";
import { service } from "@ember/service";
import { trustHTML } from "@ember/template";
import Form from "discourse/components/form";
import { ajax } from "discourse/lib/ajax";
import { popupAjaxError } from "discourse/lib/ajax-error";
import { isValidHex, normalizeHex } from "discourse/lib/color-transformations";
import DButton from "discourse/ui-kit/d-button";
import DCopyButton from "discourse/ui-kit/d-copy-button";
import { i18n } from "discourse-i18n";
import WiblioLogoPresetCard from "discourse/plugins/wiblio-logo-generator/discourse/components/wiblio-logo-preset-card";
import { LOGO_PRESETS } from "discourse/plugins/wiblio-logo-generator/discourse/lib/logo-presets";
import {
  downloadLogo,
  pngHeight,
  PRINT_PAGE,
  renderLogo,
} from "discourse/plugins/wiblio-logo-generator/discourse/lib/logo-renderer";

const INITIAL_DATA = {
  preset: "community",
  subtitle: "3D-Druckerei",
  icon: null,
  mode: "light",
  background: "tertiary",
  pngWidth: "2048",
  format: "png",
};

export default class WiblioLogoGenerator extends Component {
  @service dialog;
  @service router;

  @tracked kind = "wiblio";
  @tracked communityData = INITIAL_DATA;
  @tracked formData = this.data;
  @tracked presetSelections = {};
  @tracked selectedPresetAsset = { presetId: "default", output: "logo" };
  @tracked communityOutput = "logo";
  @tracked exporting = false;
  @tracked exportError;
  @tracked managingInvitation = false;

  get canUseWiblio() {
    return Boolean(this.isDemo && this.args.model.can_use_wiblio_logo);
  }

  get isWiblio() {
    return this.canUseWiblio && this.kind === "wiblio";
  }

  get assetStyle() {
    const { light, dark } = this.args.model.palettes;
    const colors = {
      "default-background": light.secondary,
      "default-foreground": light.primary,
      "inverted-background": dark.secondary,
      "inverted-foreground": dark.primary,
      tertiary: light.tertiary,
      quaternary: light.quaternary,
      highlight: light.highlight,
    };
    return trustHTML(
      Object.entries(colors)
        .filter(([, color]) => isValidHex(color))
        .map(([key, color]) => `--wiblio-logo-${key}: #${normalizeHex(color)};`)
        .join(" ")
    );
  }

  get colorChoices() {
    const keys = this.isPrint
      ? ["tertiary", "quaternary", "highlight", "transparent"]
      : ["light", "dark"];
    const group = this.isPrint ? "backgrounds" : "modes";
    return keys.map((id) => ({
      id,
      title: i18n(`wiblio_logo.${group}.${id}`),
    }));
  }

  get data() {
    return {
      ...this.communityData,
      preset: "community",
      subtitle: this.args.model.community?.name ?? this.communityData.subtitle,
    };
  }

  get canGenerateQr() {
    return (
      !this.args.model.community || this.args.model.community.can_generate_qr
    );
  }

  get isDemo() {
    return !this.args.model.community;
  }

  get needsInvitation() {
    return !this.isDemo && this.canGenerateQr && !this.args.model.qr_modules;
  }

  get invitationButtonLabel() {
    return this.args.model.has_invitation
      ? "wiblio_logo.renew_invitation"
      : "wiblio_logo.create_invitation";
  }

  get invitationExpiry() {
    return moment(this.args.model.invite_expires_at).format("LLL");
  }

  get hasPrint() {
    return this.canGenerateQr && Boolean(this.args.model.qr_modules);
  }

  get output() {
    return this.hasPrint ? this.communityOutput : "logo";
  }

  get options() {
    return {
      ...this.data,
      subtitle: this.data.subtitle || "",
      mode: this.isPrint ? "light" : this.data.mode,
      output: this.output,
      demoLabel: this.isDemo ? i18n("wiblio_logo.demo_footer") : "",
    };
  }

  @cached
  get rendered() {
    return renderLogo(this.options, this.args.model);
  }

  get variants() {
    return ["logo", "print"].map((id) => ({
      id,
      title: i18n(`wiblio_logo.outputs.${id}`),
      selected: id === this.output,
    }));
  }

  get isPrint() {
    return this.output === "print";
  }

  get presets() {
    return Object.keys(LOGO_PRESETS).map((id) => ({
      id,
      selection: {
        ...(this.presetSelections[id] || { mode: "light", format: "png" }),
        output:
          this.selectedPresetAsset.presetId === id
            ? this.selectedPresetAsset.output
            : null,
      },
    }));
  }

  get error() {
    const layout = this.rendered.layout;
    if (layout?.unsupported.length) {
      return i18n("wiblio_logo.unsupported", {
        characters: layout.unsupported.join(" "),
      });
    }
    if (layout?.missingIcon) {
      return i18n("wiblio_logo.missing_icon");
    }
    if (layout?.tooLong) {
      return i18n("wiblio_logo.too_long");
    }
  }

  get disabled() {
    return this.exporting || !this.data.subtitle?.trim() || Boolean(this.error);
  }

  get showPngWidth() {
    return !this.isPrint && this.data.format === "png";
  }

  get showDemoNotice() {
    return this.isPrint && this.isDemo;
  }

  get showInvitation() {
    return this.isPrint && !this.isDemo;
  }

  get exportWidth() {
    return this.isPrint
      ? Math.round((PRINT_PAGE.widthMm / 25.4) * PRINT_PAGE.dpi)
      : Number(this.data.pngWidth);
  }

  get exportHeight() {
    return this.isPrint
      ? Math.round((PRINT_PAGE.heightMm / 25.4) * PRINT_PAGE.dpi)
      : pngHeight(this.rendered, this.exportWidth);
  }

  get exportDescription() {
    if (this.data.format === "svg") {
      return i18n(
        this.isPrint ? "wiblio_logo.print_svg_hint" : "wiblio_logo.svg_hint"
      );
    }
    return i18n(
      this.isPrint ? "wiblio_logo.print_png_hint" : "wiblio_logo.png_hint",
      {
        width: this.exportWidth,
        height: this.exportHeight,
      }
    );
  }

  // FormKit remounts on a new @data object. Keep it stable while editing.
  @action
  resetFormData() {
    this.formData = this.data;
  }

  @action
  chooseKind(kind) {
    if (kind === "community" || (kind === "wiblio" && this.canUseWiblio)) {
      if (kind !== this.kind) {
        this.resetFormData();
      }
      this.kind = kind;
      this.exportError = undefined;
    }
  }

  @action
  updateCommunity(name, value) {
    this.communityData = { ...this.communityData, [name]: value };
    this.exportError = undefined;
  }

  @action
  updatePreset(id, selection) {
    const { mode, format } = selection;
    this.presetSelections = {
      ...this.presetSelections,
      [id]: { mode, format },
    };
  }

  @action
  selectPresetAsset(presetId, output) {
    this.selectedPresetAsset = { presetId, output };
  }

  @action
  chooseOutput(output) {
    if (!this.hasPrint) {
      return;
    }
    this.communityOutput = output;
    this.exportError = undefined;
  }

  @action
  async export() {
    if (this.disabled) {
      return;
    }
    this.exporting = true;
    this.exportError = undefined;
    const { format } = this.data;
    try {
      const options = this.options;
      const prefix = this.isPrint && this.isDemo ? "wiblio-demo" : "wiblio";
      await downloadLogo(this.rendered, {
        name: `${prefix}-${options.output}-${options.mode}`,
        format,
        width: this.exportWidth,
        height: this.exportHeight,
      });
    } catch {
      this.exportError = i18n("wiblio_logo.export_error");
    } finally {
      this.exporting = false;
    }
  }

  @action
  async prepareInvitation() {
    await this.#updateInvitation("POST");
    if (this.args.model.qr_modules) {
      this.communityOutput = "print";
    }
  }

  @action
  revokeInvitation() {
    this.dialog.yesNoConfirm({
      message: i18n("wiblio_logo.revoke_invitation_confirm"),
      didConfirm: () => this.#updateInvitation("DELETE"),
    });
  }

  async #updateInvitation(type) {
    if (
      !this.canGenerateQr ||
      !this.args.model.community ||
      this.managingInvitation
    ) {
      return;
    }
    this.managingInvitation = true;
    try {
      await ajax(
        `/wiblio-logo/communities/${this.args.model.community.id}/invitation.json`,
        { type }
      );
      await this.router.refresh();
    } catch (error) {
      popupAjaxError(error);
    } finally {
      this.managingInvitation = false;
    }
  }

  <template>
    <section
      class="wiblio-logo-generator"
      style={{this.assetStyle}}
      {{didUpdate this.resetFormData @model}}
      ...attributes
    >
      <header class="wiblio-logo-generator__header">
        <h1>{{i18n "wiblio_logo.title"}}</h1>
        {{#if this.canUseWiblio}}
          <nav aria-label={{i18n "wiblio_logo.kind"}}>
            <ul class="nav nav-pills wiblio-logo-generator__kinds">
              <li>
                <button
                  type="button"
                  class={{if this.isWiblio "active"}}
                  data-kind="wiblio"
                  aria-pressed={{if this.isWiblio "true" "false"}}
                  {{on "click" (fn this.chooseKind "wiblio")}}
                >
                  {{i18n "wiblio_logo.kinds.wiblio"}}
                </button>
              </li>
              <li>
                <button
                  type="button"
                  class={{unless this.isWiblio "active"}}
                  data-kind="community"
                  aria-pressed={{if this.isWiblio "false" "true"}}
                  {{on "click" (fn this.chooseKind "community")}}
                >
                  {{i18n "wiblio_logo.kinds.community"}}
                </button>
              </li>
            </ul>
          </nav>
        {{/if}}
      </header>

      {{#if this.isWiblio}}
        <ul class="wiblio-logo-generator__presets">
          {{#each this.presets key="id" as |preset|}}
            <li>
              <WiblioLogoPresetCard
                @presetId={{preset.id}}
                @selection={{preset.selection}}
                @model={{@model}}
                @onChange={{fn this.updatePreset preset.id}}
                @onSelect={{fn this.selectPresetAsset preset.id}}
              />
            </li>
          {{/each}}
        </ul>
      {{else}}
        <div class="wiblio-logo-generator__workspace">
          <div class="wiblio-logo-generator__stage">
            {{#if this.hasPrint}}
              <div
                class="wiblio-logo-generator__variants"
                role="group"
                aria-label={{i18n "wiblio_logo.output"}}
              >
                {{#each this.variants key="id" as |variant|}}
                  <button
                    type="button"
                    class="wiblio-logo-generator__variant"
                    data-output={{variant.id}}
                    aria-pressed={{if variant.selected "true" "false"}}
                    {{on "click" (fn this.chooseOutput variant.id)}}
                  >
                    {{variant.title}}
                  </button>
                {{/each}}
              </div>
            {{/if}}
            <div
              class="wiblio-logo-generator__preview"
              data-output={{this.output}}
              data-mode={{this.options.mode}}
            >
              <img
                class="wiblio-logo-generator__artwork"
                src={{this.rendered.url}}
                alt={{i18n
                  (if
                    this.isPrint
                    "wiblio_logo.print_alt"
                    "wiblio_logo.preview_alt"
                  )
                  name=this.data.subtitle
                }}
              />
            </div>
            {{#if this.showDemoNotice}}
              <p class="wiblio-logo-generator__demo">{{i18n
                  "wiblio_logo.demo_notice"
                  url=@model.demo_url
                }}</p>
            {{/if}}
          </div>

          <div class="wiblio-logo-generator__controls">
            <h2>{{i18n
                (if
                  this.isPrint
                  "wiblio_logo.outputs.print"
                  "wiblio_logo.customize"
                )
              }}</h2>
            <Form
              @data={{this.formData}}
              @onSet={{this.updateCommunity}}
              @onDirtyCheck={{false}}
              @validateOn="change"
              as |form|
            >
              {{#if this.isDemo}}
                <form.Field
                  @name="subtitle"
                  @title={{i18n "wiblio_logo.subtitle"}}
                  @validation="required:trim"
                  @type="input"
                  as |field|
                >
                  <field.Control autocomplete="off" maxlength="200" />
                </form.Field>
              {{/if}}
              {{#if this.error}}
                <p
                  class="wiblio-logo-generator__error"
                  role="alert"
                >{{this.error}}</p>
              {{/if}}
              {{#unless this.isPrint}}
                <form.Field
                  @name="icon"
                  @title={{i18n "wiblio_logo.icon"}}
                  @type="icon"
                  @showOptional={{false}}
                  as |field|
                >
                  <field.Control @allowClear={{true}} @onlyAvailable={{true}} />
                </form.Field>
              {{/unless}}
              <form.Field
                @name={{if this.isPrint "background" "mode"}}
                @title={{i18n
                  (if this.isPrint "wiblio_logo.background" "wiblio_logo.mode")
                }}
                @showTitle={{false}}
                @type="radio-group"
                as |field|
              >
                <field.Control
                  @title={{field.title}}
                  class="wiblio-logo-generator__colors"
                  as |group|
                >
                  {{#each this.colorChoices key="id" as |choice|}}
                    <group.Radio @value={{choice.id}}>
                      <span
                        class="wiblio-logo-generator__swatch"
                        data-color={{choice.id}}
                        aria-hidden="true"
                      ></span>
                      {{choice.title}}
                    </group.Radio>
                  {{/each}}
                </field.Control>
              </form.Field>
            </Form>
          </div>

          <div class="wiblio-logo-generator__export">
            <Form
              class="wiblio-logo-generator__downloads"
              @data={{this.formData}}
              @onSet={{this.updateCommunity}}
              @onDirtyCheck={{false}}
              as |form|
            >
              <form.Field
                @name="format"
                @title={{i18n "wiblio_logo.file_format"}}
                @showOptional={{false}}
                @type="select"
                as |field|
              >
                <field.Control @includeNone={{false}} as |select|>
                  <select.Option @value="png">PNG</select.Option>
                  <select.Option @value="svg">SVG</select.Option>
                </field.Control>
              </form.Field>
              {{#if this.showPngWidth}}
                <form.Field
                  @name="pngWidth"
                  @title={{i18n "wiblio_logo.png_width"}}
                  @showOptional={{false}}
                  @type="select"
                  as |field|
                >
                  <field.Control @includeNone={{false}} as |select|>
                    <select.Option @value="512">{{i18n
                        "wiblio_logo.png_sizes.small"
                      }}</select.Option>
                    <select.Option @value="2048">{{i18n
                        "wiblio_logo.png_sizes.medium"
                      }}</select.Option>
                    <select.Option @value="4096">{{i18n
                        "wiblio_logo.png_sizes.large"
                      }}</select.Option>
                  </field.Control>
                </form.Field>
              {{/if}}
              <DButton
                @icon="download"
                @label="wiblio_logo.download"
                @action={{this.export}}
                @disabled={{this.disabled}}
                @isLoading={{this.exporting}}
                class="wiblio-logo-generator__download btn-primary"
              />
            </Form>
            <p
              class="wiblio-logo-generator__export-hint"
            >{{this.exportDescription}}</p>
            {{#if this.exportError}}<p
                class="wiblio-logo-generator__error"
                role="alert"
              >{{this.exportError}}</p>{{/if}}
          </div>

          {{#if this.needsInvitation}}
            <section class="wiblio-logo-generator__invitation">
              <div>
                <h2>{{i18n "wiblio_logo.outputs.print"}}</h2>
                <p>{{i18n
                    (if
                      @model.community.can_create_invitation
                      "wiblio_logo.invitation_needed"
                      "wiblio_logo.invitation_not_allowed"
                    )
                  }}</p>
              </div>
              {{#if @model.community.can_create_invitation}}
                <DButton
                  class="btn-default wiblio-logo-generator__prepare-invitation"
                  @action={{this.prepareInvitation}}
                  @disabled={{this.managingInvitation}}
                  @label={{this.invitationButtonLabel}}
                />
              {{/if}}
            </section>
          {{else if this.showInvitation}}
            <section class="wiblio-logo-generator__invitation">
              <div>
                <h2>{{i18n "wiblio_logo.invitation"}}</h2>
                <DButton
                  @display="link"
                  @href={{@model.invite_url}}
                  @translatedLabel={{@model.invite_url}}
                />
                {{#if @model.invite_expires_at}}
                  <p><time datetime={{@model.invite_expires_at}}>{{i18n
                        "wiblio_logo.expires"
                        date=this.invitationExpiry
                      }}</time></p>
                {{/if}}
                <p>{{i18n "wiblio_logo.invitation_lifetime"}}</p>
              </div>
              <div class="wiblio-logo-generator__invite-actions">
                <DCopyButton
                  @value={{@model.invite_url}}
                  @copyClass="btn-default"
                  @translatedLabel={{i18n "wiblio_logo.copy"}}
                  @translatedLabelAfterCopy={{i18n "wiblio_logo.copied"}}
                />
                <DButton
                  class="btn-flat wiblio-logo-generator__revoke-invitation"
                  @action={{this.revokeInvitation}}
                  @disabled={{this.managingInvitation}}
                  @label="wiblio_logo.revoke_invitation"
                />
              </div>
            </section>
          {{/if}}
        </div>
      {{/if}}
    </section>
  </template>
}
