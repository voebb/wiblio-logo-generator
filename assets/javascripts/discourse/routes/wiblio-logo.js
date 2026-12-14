import { ajax } from "discourse/lib/ajax";
import DiscourseRoute from "discourse/routes/discourse";
import { i18n } from "discourse-i18n";

export default class WiblioLogoRoute extends DiscourseRoute {
  queryParams = { communityId: { refreshModel: true } };

  model({ communityId }) {
    return ajax("/wiblio-logo/data.json", {
      data: communityId ? { community_id: communityId } : {},
    });
  }

  titleToken() {
    return i18n("wiblio_logo.title");
  }
}
