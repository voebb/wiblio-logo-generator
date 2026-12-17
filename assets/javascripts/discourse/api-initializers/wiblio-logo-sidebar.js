import { apiInitializer } from "discourse/lib/api";
import { i18n } from "discourse-i18n";

const initializer = apiInitializer((api) => {
  const user = api.getCurrentUser();
  if (!user || user.default_community_category_id) {
    return;
  }
  const router = api.container.lookup("service:router");
  const community = api.container.lookup("service:community-category-service");

  api.addSidebarSection((BaseSection, BaseLink) => {
    class LogoLink extends BaseLink {
      name = "wiblio-logo";
      route = "wiblio-logo";
      query = { communityId: null };
      text = i18n("wiblio_logo.title");
      title = i18n("wiblio_logo.title");
      prefixType = "icon";
      prefixValue = "image";
    }

    return class extends BaseSection {
      name = "wiblio-logo";
      text = i18n("wiblio_logo.title");
      hideSectionHeader = true;
      links = [new LogoLink()];

      get displaySection() {
        const route = router.currentRoute;
        const inWorkshop =
          route?.name === "wiblio-logo" && route.attributes?.community;
        return !inWorkshop && !community?.communityCategoryId;
      }
    };
  });
});

// Discourse appends sidebar sections in initializer order.
export default { ...initializer, name: "wiblio-logo-sidebar" };
