import Component from "@glimmer/component";
import { tracked } from "@glimmer/tracking";
import { concat, fn } from "@ember/helper";
import { on } from "@ember/modifier";
import { action } from "@ember/object";
import Form from "discourse/components/form";
import DButton from "discourse/ui-kit/d-button";
import dConcatClass from "discourse/ui-kit/helpers/d-concat-class";
import { i18n } from "discourse-i18n";
import {
  downloadPresetBundle,
  presetFilename,
  presetWidth,
} from "discourse/plugins/wiblio-logo-generator/discourse/lib/logo-bundle";
import { LOGO_PRESETS } from "discourse/plugins/wiblio-logo-generator/discourse/lib/logo-presets";
import {
  downloadLogo,
  renderLogo,
} from "discourse/plugins/wiblio-logo-generator/discourse/lib/logo-renderer";

export default class WiblioLogoPresetCard extends Component {
  @tracked exporting;
  @tracked error;

  get title() {
    return i18n(`wiblio_logo.presets.${this.args.presetId}`);
  }

  get assets() {
    return ["logo", "icon"].map((output) => ({
      output,
      url: renderLogo(this.options(output), this.args.model).url,
      selected: this.args.selection.output === output,
      label: i18n(`wiblio_logo.select_${output}`, { preset: this.title }),
    }));
  }

  get disabled() {
    return (
      Boolean(this.exporting) ||
      !["logo", "icon"].includes(this.args.selection.output)
    );
  }

  get bundling() {
    return this.exporting === "bundle";
  }

  get downloadTitle() {
    return i18n("wiblio_logo.download_preset", { preset: this.title });
  }

  options(output) {
    return {
      ...LOGO_PRESETS[this.args.presetId],
      preset: this.args.presetId,
      mode: this.args.selection.mode,
      output,
    };
  }

  @action
  selectOutput(output) {
    this.args.onSelect(output);
    this.error = undefined;
  }

  @action
  update(name, value, draft) {
    this.args.onChange({
      ...this.args.selection,
      mode: draft.mode,
      format: draft.format,
    });
    this.error = undefined;
  }

  @action
  async export(type) {
    if (this.exporting || (type === "single" && this.disabled)) {
      return;
    }
    this.exporting = type;
    this.error = undefined;
    const { output, mode, format } = this.args.selection;
    try {
      if (type === "bundle") {
        await downloadPresetBundle(this.args.presetId, this.args.model);
        return;
      }
      const rendered = renderLogo(this.options(output), this.args.model);
      await downloadLogo(rendered, {
        name: presetFilename(this.args.presetId, output, mode),
        format,
        width: presetWidth(output),
      });
    } catch {
      this.error = i18n("wiblio_logo.export_error");
    } finally {
      this.exporting = undefined;
    }
  }

  <template>
    <article
      class="wiblio-logo-preset-card"
      data-preset={{@presetId}}
      ...attributes
    >
      <h2 class="wiblio-logo-preset-card__title">{{this.title}}</h2>
      <div
        class="wiblio-logo-preset-card__assets"
        role="group"
        aria-label={{i18n "wiblio_logo.output"}}
      >
        {{#each this.assets as |asset|}}
          <button
            class="wiblio-logo-preset-card__asset"
            type="button"
            data-output={{asset.output}}
            data-mode={{@selection.mode}}
            aria-label={{asset.label}}
            aria-pressed={{if asset.selected "true" "false"}}
            {{on "click" (fn this.selectOutput asset.output)}}
          >
            <img src={{asset.url}} alt="" />
          </button>
        {{/each}}
      </div>

      <Form
        class="wiblio-logo-preset-card__form"
        @data={{@selection}}
        @onSet={{this.update}}
        as |form|
      >
        <form.Field
          id={{concat "wiblio-logo-" @presetId "-mode-field"}}
          @name="mode"
          @title={{i18n "wiblio_logo.mode"}}
          @showTitle={{false}}
          @type="select"
          as |field|
        >
          <field.Control
            @includeNone={{false}}
            aria-label={{i18n "wiblio_logo.mode"}}
            as |select|
          >
            <select.Option @value="light">{{i18n
                "wiblio_logo.modes.light"
              }}</select.Option>
            <select.Option @value="dark">{{i18n
                "wiblio_logo.modes.dark"
              }}</select.Option>
          </field.Control>
        </form.Field>
        <form.Field
          id={{concat "wiblio-logo-" @presetId "-format-field"}}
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
          class={{dConcatClass
            "wiblio-logo-preset-card__download"
            (if @selection.output "btn-primary")
          }}
          @icon="download"
          @translatedTitle={{this.downloadTitle}}
          aria-label={{this.downloadTitle}}
          @action={{fn this.export "single"}}
          @disabled={{this.disabled}}
        />
      </Form>
      <DButton
        class="btn-default wiblio-logo-preset-card__bundle"
        @action={{fn this.export "bundle"}}
        @disabled={{this.exporting}}
        @icon="download"
        @isLoading={{this.bundling}}
        @label="wiblio_logo.bundle"
        @translatedTitle={{i18n "wiblio_logo.bundle_hint" preset=this.title}}
        aria-label={{i18n "wiblio_logo.bundle_label" preset=this.title}}
      />
      {{#if this.error}}
        <p
          class="wiblio-logo-preset-card__error"
          role="alert"
        >{{this.error}}</p>
      {{/if}}
    </article>
  </template>
}
