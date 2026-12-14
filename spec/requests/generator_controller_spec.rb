# frozen_string_literal: true

RSpec.describe WiblioLogo::GeneratorController do
  fab!(:user)

  describe "#index" do
    before do
      # Keep the fallback and installation examples independent of imported themes.
      ColorScheme
        .where(name: ["Wiblio Default", "Wiblio Dark"])
        .find_each { |scheme| scheme.update!(name: "Unrelated palette #{scheme.id}") }
    end

    it "requires authentication" do
      get "/wiblio-logo/data.json"

      expect(response.status).to eq(403)
    end

    it "returns a demo QR and default palettes without creating an invitation" do
      sign_in(user)

      expect { get "/wiblio-logo/data.json" }.not_to change(Invite, :count)

      expect(response.status).to eq(200)
      body = response.parsed_body
      expect(body["can_use_wiblio_logo"]).to eq(true)
      expect(body["demo_url"]).to eq("https://example.org/wiblio-demo")
      expect(body["qr_modules"]).to eq(RQRCode::QRCode.new(body["demo_url"]).modules)
      expect(body["palettes"]["light"]["tertiary"]).to eq("#3cd6db")
      expect(body["palettes"]["dark"]["secondary"]).to eq("#2c2c2c")
    end

    it "allows the Wiblio workshop for administrators" do
      sign_in(Fabricate(:admin))

      get "/wiblio-logo/data.json"

      expect(response.status).to eq(200)
      expect(response.parsed_body["can_use_wiblio_logo"]).to eq(true)
    end

    it "offers the Wiblio workshop to global moderators" do
      sign_in(Fabricate(:moderator))

      get "/wiblio-logo/data.json"

      expect(response.status).to eq(200)
      expect(response.parsed_body["can_use_wiblio_logo"]).to eq(true)
    end

    it "uses installed Wiblio palettes rather than a neutral palette" do
      scheme = Fabricate(:color_scheme, name: "Wiblio Default", color_scheme_colors: [])
      scheme.color_scheme_colors.create!(name: "tertiary", hex: "12abcd")
      dark = Fabricate(:color_scheme, name: "Wiblio Dark", color_scheme_colors: [])
      dark.color_scheme_colors.create!(name: "primary", hex: "dedede")
      sign_in(user)

      get "/wiblio-logo/data.json"

      expect(response.status).to eq(200)
      expect(response.parsed_body["palettes"]["light"]["tertiary"]).to eq("#12abcd")
      expect(response.parsed_body["palettes"]["dark"]["primary"]).to eq("#dedede")
    end

    context "without the community plugin", unless: defined?(ZlbCommunity) do
      it "keeps the community editor unavailable for ordinary categories" do
        sign_in(user)
        get "/wiblio-logo/data.json", params: { community_id: Fabricate(:category).id }

        expect(response.status).to eq(404)
      end

      it "does not create or revoke invitations for ordinary categories" do
        sign_in(Fabricate(:admin))
        path = "/wiblio-logo/communities/#{Fabricate(:category).id}/invitation.json"

        expect { post path }.not_to change(Invite, :count)
        expect(response.status).to eq(404)
        delete path
        expect(response.status).to eq(404)
      end
    end

    context "with a community", if: defined?(ZlbCommunity) do
      fab!(:community_group, :group)
      fab!(:community_category) { Fabricate(:category, name: "Lesekreis") }
      fab!(:community) do
        ZlbCommunity::CategoryCommunityGroup.create!(
          group: community_group,
          category: community_category,
        )
      end

      before { SiteSetting.zlb_community_enabled = true }

      it "limits accounts with a default community to the registered workshop" do
        community_group.add(user)
        sign_in(user)
        get "/wiblio-logo/data.json"
        expect(response.status).to eq(403)
        get "/wiblio-logo"
        expect(response.status).to eq(403)
        get "/wiblio-logo/data.json", params: { community_id: community_category.id }
        expect(response.status).to eq(200)
        expect(response.parsed_body["can_use_wiblio_logo"]).to eq(false)
        expect(response.parsed_body.dig("community", "name")).to eq("Lesekreis")
      end

      it "only offers the group-page entry point to users with logo access" do
        sign_in(user)
        get "/groups/#{community_group.name}.json"
        expect(response.status).to eq(200)
        expect(response.parsed_body.dig("group", "can_use_wiblio_community_logo")).to eq(false)
        community_group.add(user)
        get "/groups/#{community_group.name}.json"
        expect(response.parsed_body.dig("group", "can_use_wiblio_community_logo")).to eq(true)
        expect(response.parsed_body.dig("group", "community_category_id")).to eq(
          community_category.id,
        )
      end

      it "uses the private member directory and revokes delegated access when moderation ends" do
        SiteSetting.enable_category_group_moderation = true
        moderators = Fabricate(:group)
        community_group.update!(
          visibility_level: Group.visibility_levels[:members],
          members_visibility_level: Group.visibility_levels[:members],
        )
        community_category.custom_fields[ZlbCommunity::COMMUNITY_GROUP_ID] = community_group.id
        community_category.set_permissions(community_group.id => :full, moderators.id => :full)
        community_category.save!
        CategoryModerationGroup.create!(group: moderators, category: community_category)
        moderators.add(user)
        sign_in(user)
        get "/groups/#{community_group.name}.json"
        expect(response.status).to eq(200)
        expect(response.parsed_body.dig("group", "can_use_wiblio_community_logo")).to eq(true)
        get "/wiblio-logo/data.json", params: { community_id: community_category.id }
        expect(response.parsed_body.dig("community", "can_generate_qr")).to eq(true)

        moderators.remove(user)
        get "/groups/#{community_group.name}.json"
        expect(response.status).to eq(404)
        get "/wiblio-logo/data.json", params: { community_id: community_category.id }
        expect(response.status).to eq(403)
      end

      it "keeps the demo available when community management is disabled" do
        community_group.add(user)
        sign_in(user)
        SiteSetting.zlb_community_enabled = false
        get "/groups/#{community_group.name}.json"
        expect(response.parsed_body.dig("group", "can_use_wiblio_community_logo")).to eq(false)
        get "/wiblio-logo/data.json", params: { community_id: community_category.id }
        expect(response.status).to eq(404)
        get "/wiblio-logo/data.json"
        expect(response.status).to eq(200)
        expect(response.parsed_body).to have_key("demo_url")
      end

      it "returns the canonical community name to a member without QR privileges" do
        community_group.add(user)
        sign_in(user)

        expect do
          get "/wiblio-logo/data.json",
              params: {
                community_id: community_category.id,
                name: "Forged",
              }
        end.not_to change(Invite, :count)

        expect(response.status).to eq(200)
        expect(response.parsed_body.fetch("community")).to eq(
          "id" => community_category.id,
          "name" => community_category.name,
          "can_generate_qr" => false,
          "can_create_invitation" => false,
        )
        expect(response.parsed_body).not_to have_key("qr_modules")
        expect(response.parsed_body).not_to have_key("demo_url")
      end

      it "does not allow the community owner to generate QR codes" do
        community_group.add_owner(user)
        sign_in(user)
        get "/wiblio-logo/data.json", params: { community_id: community_category.id }
        expect(response.status).to eq(200)
        expect(response.parsed_body.dig("community", "can_generate_qr")).to eq(false)
      end

      it "allows a site admin to manage invitations without joining the group" do
        sign_in(Fabricate(:admin))
        get "/wiblio-logo/data.json", params: { community_id: community_category.id }
        expect(response.status).to eq(200)
        expect(response.parsed_body["can_use_wiblio_logo"]).to eq(false)
        expect(response.parsed_body.dig("community", "can_generate_qr")).to eq(true)
      end

      it "allows the community category moderator to generate QR codes" do
        SiteSetting.enable_category_group_moderation = true
        moderators = Fabricate(:group)
        moderators.add(user)
        CategoryModerationGroup.create!(category: community_category, group: moderators)
        sign_in(user)
        get "/wiblio-logo/data.json", params: { community_id: community_category.id }
        expect(response.status).to eq(200)
        expect(response.parsed_body.dig("community", "can_generate_qr")).to eq(true)
      end

      it "does not allow a TL4 member to generate QR codes" do
        user.update!(trust_level: TrustLevel[4])
        community_group.add(user)
        sign_in(user)
        get "/wiblio-logo/data.json", params: { community_id: community_category.id }
        expect(response.status).to eq(200)
        expect(response.parsed_body.dig("community", "can_generate_qr")).to eq(false)
      end

      it "refuses access to a TL4 user outside this community" do
        user.update!(trust_level: TrustLevel[4])
        sign_in(user)
        get "/wiblio-logo/data.json", params: { community_id: community_category.id }
        expect(response.status).to eq(403)
      end

      it "keeps global moderator status separate from community QR privileges" do
        moderator = Fabricate(:moderator, trust_level: TrustLevel[1])
        community_group.add(moderator)
        sign_in(moderator)
        get "/wiblio-logo/data.json", params: { community_id: community_category.id }
        expect(response.status).to eq(200)
        expect(response.parsed_body.dig("community", "can_generate_qr")).to eq(false)
      end

      it "checks category visibility even for a community member" do
        community_group.add(user)
        private_group = Fabricate(:group)
        community_category.set_permissions(private_group => :full)
        community_category.custom_fields[ZlbCommunity::COMMUNITY_GROUP_ID] = community_group.id
        community_category.save!
        sign_in(user)
        get "/wiblio-logo/data.json", params: { community_id: community_category.id }
        expect(response.status).to eq(403)
      end

      it "refuses categories that are not registered communities" do
        other_category = Fabricate(:category)
        sign_in(user)
        get "/wiblio-logo/data.json", params: { community_id: other_category.id }
        expect(response.status).to eq(404)
      end
    end
  end
end
