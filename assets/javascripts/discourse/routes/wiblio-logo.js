import { ajax } from "discourse/lib/ajax";
import DiscourseRoute from "discourse/routes/discourse";
import { i18n } from "discourse-i18n";

export default class WiblioLogoRoute extends DiscourseRoute {
  model() {
    return ajax("/wiblio-logo/data.json");
  }

  titleToken() {
    return i18n("wiblio_logo.title");
  }
}
