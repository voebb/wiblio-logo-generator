# frozen_string_literal: true

RSpec.describe "Standalone logo workshop", unless: defined?(ZlbCommunity) do
  it "opens the presets and the free-text editor without the community plugin" do
    sign_in(Fabricate(:user))
    visit "/latest"
    workshop = PageObjects::Pages::WiblioLogo.new
    workshop.open_from_sidebar
    expect(workshop).to have_complete_sets
    workshop.show_free_entry
    expect(workshop).to have_free_name
  end
end

RSpec.describe "Community QR invitations", if: defined?(ZlbCommunity) do
  fab!(:user)
  fab!(:category)
  fab!(:group)
  fab!(:moderators, :group)
  let(:workshop) { PageObjects::Pages::WiblioLogo.new }

  before do
    SiteSetting.zlb_community_enabled = true
    SiteSetting.enable_category_group_moderation = true
    SiteSetting.invite_allowed_groups = Group::AUTO_GROUPS[:admins].to_s
    ZlbCommunity::CategoryCommunityGroup.create!(group:, category:)
    CategoryModerationGroup.create!(group: moderators, category:)
    moderators.add(user)
  end

  it "separates the general sidebar from the members entry even for admins" do
    sign_in(Fabricate(:admin))
    visit "/latest"
    workshop.open_from_sidebar
    expect(workshop).to have_complete_sets
    workshop.show_free_entry
    expect(workshop).to have_free_name
    workshop.open_from_group(group)
    expect(workshop).to have_visible_artwork
    expect(workshop).to have_no_global_controls
    visit "/latest"
    workshop.open_from_sidebar
    expect(workshop).to have_complete_sets
  end

  it "offers only the Discourse icon picker to members and keeps their name fixed" do
    group.add(user)
    sign_in(user)
    workshop.open_from_group(group)
    expect(workshop).to have_no_global_controls
    picker = PageObjects::Components::DIconGridPicker.new
    picker.expand.select_icon("star")
    expect(picker).to have_clear_button
    expect(picker).to have_selected_icon("star")
    expect(workshop).to have_embedded_star
    picker.clear
    expect(picker).to have_no_clear_button
    expect(picker).to have_no_selected_icon
  end

  it "keeps the generator within reach alongside admin actions on mobile", mobile: true do
    group.update!(name: "zc_c9a88b4dc3f11229a", full_name: "Lesekreis")
    sign_in(Fabricate(:admin))
    PageObjects::Pages::Group.new.visit(group)
    expect(workshop).to have_visible_group_link
  end

  it "keeps the artwork in view when creating an invitation on mobile", mobile: true do
    sign_in(user)
    workshop.open_from_group(group)
    expect(workshop).to have_visible_artwork
    workshop.create_invitation
    expect(workshop).to have_print_option
    expect(workshop).to have_visible_artwork
  end

  it "updates the preview when navigating the palette with arrow keys" do
    sign_in(user)
    workshop.open_from_group(group)
    workshop.choose_next_palette
    expect(workshop).to have_inverted_preview
  end

  it "lets the category moderator deactivate and restore a printed community link" do
    sign_in(user)
    workshop.open_from_group(group)
    expect(page).to have_current_path("/wiblio-logo?community_id=#{category.id}")
    workshop.create_invitation
    url = workshop.invitation_url
    expect(URI(url).path).to match(%r{\A/wiblio-logo/join/[A-Za-z0-9_-]{32}\z})
    page.refresh
    expect(workshop).to have_print_option
    workshop.show_print
    workshop.revoke_invitation
    expect(workshop).to have_no_print_option
    page.refresh
    workshop.renew_invitation
    expect(workshop.invitation_url).to eq(url)
  end
end
