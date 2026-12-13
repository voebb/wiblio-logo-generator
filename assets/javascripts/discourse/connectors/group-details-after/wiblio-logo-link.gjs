import { concat } from "@ember/helper";
import getURL from "discourse/lib/get-url";
import DButton from "discourse/ui-kit/d-button";

export default <template>
  {{#if @outletArgs.model.community_category_id}}
    <DButton
      class="wiblio-logo-community-link"
      @display="link"
      @href={{getURL
        (concat
          "/wiblio-logo?community_id=" @outletArgs.model.community_category_id
        )
      }}
      @label="wiblio_logo.title"
    />
  {{/if}}
</template>
