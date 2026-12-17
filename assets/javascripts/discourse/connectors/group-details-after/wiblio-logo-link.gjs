import { concat } from "@ember/helper";
import getURL from "discourse/lib/get-url";
import DButton from "discourse/ui-kit/d-button";

export default <template>
  {{#if @outletArgs.model.can_use_wiblio_community_logo}}
    <DButton
      class="btn-default wiblio-logo-community-link"
      @icon="image"
      @href={{getURL
        (concat
          "/wiblio-logo?community_id=" @outletArgs.model.community_category_id
        )
      }}
      @label="wiblio_logo.title"
    />
  {{/if}}
</template>
