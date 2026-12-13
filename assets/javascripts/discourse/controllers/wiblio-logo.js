import { tracked } from "@glimmer/tracking";
import Controller from "@ember/controller";

export default class WiblioLogoController extends Controller {
  @tracked communityId = null;

  queryParams = [{ communityId: "community_id" }];
}
