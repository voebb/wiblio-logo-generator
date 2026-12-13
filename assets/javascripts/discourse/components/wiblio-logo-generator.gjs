import Component from "@glimmer/component";
import { tracked } from "@glimmer/tracking";
import { fn } from "@ember/helper";
import { on } from "@ember/modifier";
import { action } from "@ember/object";
import { service } from "@ember/service";
import { trustHTML } from "@ember/template";
import Form from "discourse/components/form";
import { ajax } from "discourse/lib/ajax";
import { popupAjaxError } from "discourse/lib/ajax-error";
import DButton from "discourse/ui-kit/d-button";
import { i18n } from "discourse-i18n";
import WiblioLogoPresetCard from "discourse/plugins/wiblio-logo-generator/discourse/components/wiblio-logo-preset-card";
import { LOGO_PRESETS } from "discourse/plugins/wiblio-logo-generator/discourse/lib/logo-presets";
import {
  download,
  pngBlob,
  PRINT_PAGE,
  renderLogo,
} from "discourse/plugins/wiblio-logo-generator/discourse/lib/logo-renderer";

const INITIAL_DATA = {
  preset: "community",
  subtitle: "3D-Druckerei",
  icon: "none",
  mode: "light",
  background: "tertiary",
  pngWidth: "2048",
  format: "png",
};

export default class WiblioLogoGenerator extends Component {
  @service currentUser;
  @service dialog;
  @service router;

  @tracked kind = "community";
  @tracked communityData = { ...INITIAL_DATA };
  @tracked presetSelections = {};
  @tracked selectedPresetAsset = { presetId: "default", output: "logo" };
  @tracked communityOutput = "logo";
  @tracked exporting = false;
  @tracked exportError;
  @tracked managingInvitation = false;

  get canUseWiblio() {
    return Boolean(
      this.currentUser?.admin && this.args.model.can_use_wiblio_logo
    );
  }

  get isWiblio() {
    return this.canUseWiblio && this.kind === "wiblio";
  }

  get assetStyle() {
    const { light, dark } = this.args.model.palettes;
    return [light.primary, light.secondary, dark.primary, dark.secondary].every(
      (color) => /^#[0-9a-f]{6}$/i.test(color)
    )
      ? trustHTML(
          [
            `--wiblio-logo-default-background: ${light.secondary};`,
            `--wiblio-logo-default-foreground: ${light.primary};`,
            `--wiblio-logo-inverted-background: ${dark.secondary};`,
            `--wiblio-logo-inverted-foreground: ${dark.primary};`,
          ].join(" ")
        )
      : undefined;
  }

  get data() {
    return {
      ...this.communityData,
      preset: "community",
      subtitle: this.args.model.community?.name ?? this.communityData.subtitle,
    };
  }

  get nameLocked() {
    return Boolean(this.args.model.community);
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
    return this.args.model.invite_url
      ? "wiblio_logo.renew_invitation"
      : "wiblio_logo.create_invitation";
  }

  get output() {
    return this.outputs.includes(this.communityOutput)
      ? this.communityOutput
      : "logo";
  }

  get outputs() {
    return this.canGenerateQr && this.args.model.qr_modules
      ? ["logo", "print"]
      : ["logo"];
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

  get rendered() {
    return renderLogo(this.options, this.args.model);
  }

  get variants() {
    return this.outputs.map((output) => ({
      id: output,
      title: i18n(`wiblio_logo.outputs.${output}`),
      mode: output === "print" ? "light" : this.data.mode,
      url: renderLogo(
        { ...this.options, output, mode: this.data.mode },
        this.args.model
      ).url,
      selected: output === this.output,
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
    if (layout?.tooLong) {
      return i18n("wiblio_logo.too_long");
    }
  }

  get disabled() {
    return this.exporting || !this.data.subtitle?.trim() || Boolean(this.error);
  }

  get exportWidth() {
    return this.isPrint
      ? Math.round((PRINT_PAGE.widthMm / 25.4) * PRINT_PAGE.dpi)
      : Number(this.data.pngWidth);
  }

  get exportHeight() {
    return this.isPrint
      ? Math.round((PRINT_PAGE.heightMm / 25.4) * PRINT_PAGE.dpi)
      : undefined;
  }

  get exportDescription() {
    return this.isPrint
      ? i18n("wiblio_logo.print_export_hint", {
          width: this.exportWidth,
          height: this.exportHeight,
        })
      : i18n("wiblio_logo.export_hint", { pixels: this.exportWidth });
  }

  @action
  chooseKind(kind) {
    if (kind === "community" || (kind === "wiblio" && this.canUseWiblio)) {
      this.kind = kind;
      this.exportError = undefined;
    }
  }

  @action
  updateCommunity(name, value, draft) {
    this.communityData = {
      ...draft,
      subtitle: this.args.model.community?.name ?? draft.subtitle,
    };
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
    if (!this.outputs.includes(output)) {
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
      const rendered = renderLogo(options, this.args.model);
      const prefix = this.isPrint && this.isDemo ? "wiblio-demo" : "wiblio";
      let blob;
      if (format === "svg") {
        blob = new Blob([rendered.source], {
          type: "image/svg+xml;charset=utf-8",
        });
      } else {
        blob = await pngBlob(rendered, this.exportWidth, this.exportHeight);
      }
      download(blob, `${prefix}-${options.output}-${options.mode}.${format}`);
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
      ...attributes
    >
      <header class="wiblio-logo-generator__header">
        <h1>{{i18n "wiblio_logo.title"}}</h1>
      </header>

      <nav aria-label={{i18n "wiblio_logo.kind"}}>
        <ul class="nav nav-pills wiblio-logo-generator__kinds">
          {{#if this.canUseWiblio}}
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
          {{/if}}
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
          <div class="wiblio-logo-generator__controls">
            <h2>{{i18n "wiblio_logo.customize"}}</h2>
            <Form
              @data={{this.data}}
              @onSet={{this.updateCommunity}}
              @onDirtyCheck={{false}}
              @validateOn="change"
              as |form|
            >
              <form.Field
                @name="subtitle"
                @title={{i18n "wiblio_logo.subtitle"}}
                @validation="required:trim"
                @type="input"
                as |field|
              >
                <field.Control
                  autocomplete="off"
                  maxlength="200"
                  readonly={{this.nameLocked}}
                />
              </form.Field>
              {{#unless this.isPrint}}
                <form.Field
                  @name="icon"
                  @title={{i18n "wiblio_logo.icon"}}
                  @type="select"
                  as |field|
                >
                  <field.Control @includeNone={{false}} as |select|>
                    <select.Option @value="none">{{i18n
                        "wiblio_logo.icons.none"
                      }}</select.Option>
                    <select.Option @value="camera">{{i18n
                        "wiblio_logo.icons.camera"
                      }}</select.Option>
                    <select.Option @value="book">{{i18n
                        "wiblio_logo.icons.book"
                      }}</select.Option>
                    <select.Option @value="chat">{{i18n
                        "wiblio_logo.icons.chat"
                      }}</select.Option>
                    <select.Option @value="star">{{i18n
                        "wiblio_logo.icons.star"
                      }}</select.Option>
                  </field.Control>
                </form.Field>
              {{/unless}}

              {{#unless this.isPrint}}
                <form.Field
                  @name="mode"
                  @title={{i18n "wiblio_logo.mode"}}
                  @type="select"
                  as |field|
                >
                  <field.Control @includeNone={{false}} as |select|>
                    <select.Option @value="light">{{i18n
                        "wiblio_logo.modes.light"
                      }}</select.Option>
                    <select.Option @value="dark">{{i18n
                        "wiblio_logo.modes.dark"
                      }}</select.Option>
                  </field.Control>
                </form.Field>
              {{/unless}}

              {{#if this.isPrint}}
                <form.Field
                  @name="background"
                  @title={{i18n "wiblio_logo.background"}}
                  @type="select"
                  as |field|
                >
                  <field.Control @includeNone={{false}} as |select|>
                    <select.Option @value="tertiary">{{i18n
                        "wiblio_logo.backgrounds.tertiary"
                      }}</select.Option>
                    <select.Option @value="quaternary">{{i18n
                        "wiblio_logo.backgrounds.quaternary"
                      }}</select.Option>
                    <select.Option @value="highlight">{{i18n
                        "wiblio_logo.backgrounds.highlight"
                      }}</select.Option>
                    <select.Option @value="transparent">{{i18n
                        "wiblio_logo.backgrounds.transparent"
                      }}</select.Option>
                  </field.Control>
                </form.Field>
              {{else}}
                <form.Field
                  @name="pngWidth"
                  @title={{i18n "wiblio_logo.png_width"}}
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
            </Form>
          </div>

          <div class="wiblio-logo-generator__result">
            {{#if this.needsInvitation}}
              <div class="wiblio-logo-generator__invitation">
                <p>{{i18n "wiblio_logo.invitation_needed"}}</p>
                {{#if @model.community.can_create_invitation}}
                  <DButton
                    class="btn-primary wiblio-logo-generator__prepare-invitation"
                    @action={{this.prepareInvitation}}
                    @disabled={{this.managingInvitation}}
                    @label={{this.invitationButtonLabel}}
                  />
                {{else}}
                  <p>{{i18n "wiblio_logo.invitation_not_allowed"}}</p>
                {{/if}}
              </div>
            {{/if}}
            <div
              class="wiblio-logo-generator__variants"
              role="group"
              aria-label={{i18n "wiblio_logo.output"}}
            >
              {{#each this.variants as |variant|}}
                <button
                  type="button"
                  class="wiblio-logo-generator__variant"
                  data-output={{variant.id}}
                  data-mode={{variant.mode}}
                  aria-pressed={{if variant.selected "true" "false"}}
                  {{on "click" (fn this.chooseOutput variant.id)}}
                >
                  <img src={{variant.url}} alt="" />
                  <span>{{variant.title}}</span>
                </button>
              {{/each}}
            </div>

            <div
              class="wiblio-logo-generator__preview"
              data-output={{this.output}}
              data-mode={{this.options.mode}}
            >
              <img
                class="wiblio-logo-generator__artwork"
                src={{this.rendered.url}}
                alt={{i18n "wiblio_logo.preview_alt"}}
              />
            </div>

            {{#if this.error}}
              <div class="wiblio-logo-generator__status" aria-live="polite">
                <p
                  class="wiblio-logo-generator__error"
                  role="alert"
                >{{this.error}}</p>
              </div>
            {{/if}}

            {{#if this.isPrint}}
              {{#if this.isDemo}}
                <p class="wiblio-logo-generator__demo">{{i18n
                    "wiblio_logo.demo_notice"
                    url=@model.demo_url
                  }}</p>
              {{else}}
                <div class="wiblio-logo-generator__invitation">
                  <p>
                    <DButton
                      @display="link"
                      @href={{@model.invite_url}}
                      @translatedLabel={{@model.invite_url}}
                    />
                  </p>
                  <p>{{i18n "wiblio_logo.invitation_lifetime"}}</p>
                  <DButton
                    class="btn-default wiblio-logo-generator__revoke-invitation"
                    @action={{this.revokeInvitation}}
                    @disabled={{this.managingInvitation}}
                    @label="wiblio_logo.revoke_invitation"
                  />
                </div>
              {{/if}}
            {{/if}}

            <Form
              class="wiblio-logo-generator__downloads"
              @data={{this.data}}
              @onSet={{this.updateCommunity}}
              @onDirtyCheck={{false}}
              as |form|
            >
              <form.Field
                @name="format"
                @title={{i18n "wiblio_logo.file_format"}}
                @showTitle={{false}}
                @type="select"
                as |field|
              >
                <field.Control
                  @includeNone={{false}}
                  aria-label={{i18n "wiblio_logo.file_format"}}
                  as |select|
                >
                  <select.Option @value="png">PNG</select.Option>
                  <select.Option @value="svg">SVG</select.Option>
                </field.Control>
              </form.Field>
              <DButton
                @icon="download"
                @translatedTitle={{i18n "wiblio_logo.download"}}
                aria-label={{i18n "wiblio_logo.download"}}
                @action={{this.export}}
                @disabled={{this.disabled}}
                class="wiblio-logo-generator__download btn-primary"
              />
            </Form>
            <p
              class="wiblio-logo-generator__export-hint"
            >{{this.exportDescription}}</p>
            {{#if this.exportError}}<p
                role="alert"
              >{{this.exportError}}</p>{{/if}}
          </div>
        </div>
      {{/if}}
    </section>
  </template>
}
