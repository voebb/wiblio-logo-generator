# frozen_string_literal: true

RSpec.describe WiblioLogo::InvitationsController do
  fab!(:user)
  fab!(:community_group, :group)
  fab!(:category)
  fab!(:community) do
    ZlbCommunity::CategoryCommunityGroup.create!(group: community_group, category: category)
  end

  let(:path) { "/wiblio-logo/communities/#{category.id}/invitation.json" }

  before do
    Group.refresh_automatic_groups_for_user!(user)
    SiteSetting.zlb_community_enabled = true
    SiteSetting.invite_allowed_groups = Group::AUTO_GROUPS[:trust_level_0].to_s
  end

  describe "#create" do
    it "creates one community-owned invitation and reuses its stable link" do
      community_group.add_owner(user)
      other_group = Fabricate(:group)
      sign_in(user)

      expect do
        post path,
             params: {
               group_ids: [other_group.id],
               admin: true,
               redirect_to: "https://example.org",
             }
      end.to change(Invite, :count).by(1)
      expect(response.status).to eq(201)
      link = response.parsed_body.fetch("invite_url")
      invitation = WiblioLogo::CommunityInvitation.find_by!(group: community_group)
      expect(invitation.invite.group_ids).to eq([community_group.id])
      expect(invitation.invite).to have_attributes(
        admin: false,
        moderator: false,
        invited_by_id: Discourse.system_user.id,
      )
      expect(invitation.created_by).to eq(user)
      token = link.split("/").last
      expect(invitation.encrypted_token).not_to include(token)
      expect(invitation.token_digest).to eq(Digest::SHA256.hexdigest(token))

      expect { post path }.not_to change(Invite, :count)
      expect(response.status).to eq(200)
      expect(response.parsed_body.fetch("invite_url")).to eq(link)

      get "/wiblio-logo/data.json", params: { community_id: category.id }
      expect(response.parsed_body.fetch("invite_url")).to eq(link)
      expect(response.parsed_body.fetch("qr_modules")).to eq(RQRCode::QRCode.new(link).modules)
      expect(response.parsed_body).not_to have_key("demo_url")
    end

    it "allows a TL4 community member to create the invitation" do
      user.update!(trust_level: TrustLevel[4])
      community_group.add(user)
      sign_in(user)
      post path
      expect(response.status).to eq(201)
      expect(WiblioLogo::CommunityInvitation.find_by!(group: community_group).created_by).to eq(
        user,
      )
    end

    it "allows the community's category moderator to create the invitation" do
      SiteSetting.enable_category_group_moderation = true
      moderators = Fabricate(:group)
      moderators.add(user)
      CategoryModerationGroup.create!(category: category, group: moderators)
      sign_in(user)
      post path
      expect(response.status).to eq(201)
    end

    it "rejects an ordinary member and a TL4 outsider without creating invitations" do
      community_group.add(user)
      sign_in(user)
      expect { post path }.not_to change(Invite, :count)
      expect(response.status).to eq(403)
      community_group.remove(user)
      user.update!(trust_level: TrustLevel[4])
      expect { post path }.not_to change(Invite, :count)
      expect(response.status).to eq(403)
      expect(WiblioLogo::CommunityInvitation.where(group: community_group)).not_to exist
    end

    it "honors the site's general invitation permissions" do
      community_group.add_owner(user)
      SiteSetting.invite_allowed_groups = Group::AUTO_GROUPS[:admins].to_s
      sign_in(user)
      expect { post path }.not_to change(Invite, :count)
      expect(response.status).to eq(403)
    end

    it "charges the real creator's native daily invitation quota" do
      RateLimiter.enable
      SiteSetting.max_invites_per_day = 1
      community_group.add_owner(user)
      sign_in(user)
      post path
      expect(response.status).to eq(201)
      delete path
      expect(response.status).to eq(204)
      expect { post path }.not_to change(Invite, :count)
      expect(response.status).to eq(429)
    end
  end

  describe "#show" do
    fab!(:invitation) do
      WiblioLogo::CommunityInvitation.prepare!(group: community_group, actor: user)
    end

    it "redirects anonymously without writes or a cached permanent redirect" do
      SiteSetting.login_required = true
      expect { get URI(invitation.link).path }.not_to change(Invite, :count)
      expect(response.status).to eq(302)
      expect(response).to redirect_to(invitation.invite.link)
      expect(response.headers["Cache-Control"]).to eq("no-store")
    end

    it "renews an expired invitation behind the same link and invalidates the old target" do
      link = invitation.link
      old_invite = invitation.invite
      old_invite.update!(expires_at: 1.minute.ago)
      get URI(link).path
      expect(response.status).to eq(410)
      community_group.add_owner(user)
      sign_in(user)
      post path
      expect(response.status).to eq(201)
      expect(response.parsed_body.fetch("invite_url")).to eq(link)
      expect(old_invite.reload.invalidated_at).to be_present
      invitation.reload
      expect(invitation.invite_id).not_to eq(old_invite.id)
      get URI(link).path
      expect(response).to redirect_to(invitation.invite.link)
    end

    it "adds an existing user through native invite redemption without granting ownership" do
      newcomer = Fabricate(:user)
      sign_in(newcomer)
      get URI(invitation.link).path
      expect(response).to redirect_to(invitation.invite.link)
      put "/invites/show/#{invitation.invite.invite_key}.json",
          params: {
            id: invitation.invite.invite_key,
          }
      expect(response.status).to eq(200)
      expect(community_group.group_users.find_by!(user: newcomer).owner).to eq(false)
      expect(newcomer.reload.admin?).to eq(false)
      expect(newcomer.moderator?).to eq(false)
      expect(invitation.invite.reload.redemption_count).to eq(1)
    end

    it "refuses exhausted and retargeted native invitations" do
      invitation.invite.update!(redemption_count: invitation.invite.max_redemptions_allowed)
      get URI(invitation.link).path
      expect(response.status).to eq(410)
      invitation.invite.update!(redemption_count: 0)
      invitation.invite.invited_groups.create!(group: Fabricate(:group))
      get URI(invitation.link).path
      expect(response.status).to eq(410)
    end

    it "does not expose the link or QR to ordinary members" do
      community_group.add(user)
      sign_in(user)
      get "/wiblio-logo/data.json", params: { community_id: category.id }
      expect(response.status).to eq(200)
      expect(response.parsed_body).not_to have_key("invite_url")
      expect(response.parsed_body).not_to have_key("qr_modules")
    end

    it "rejects unknown tokens without creating anything" do
      expect do get "/wiblio-logo/join/#{SecureRandom.urlsafe_base64(24)}" end.not_to change(
        Invite,
        :count,
      )
      expect(response.status).to eq(404)
    end
  end

  describe "#destroy" do
    fab!(:invitation) do
      WiblioLogo::CommunityInvitation.prepare!(group: community_group, actor: user)
    end

    it "requires QR authority and invalidates both the alias and copied native invite" do
      community_group.add(user)
      sign_in(user)
      delete path
      expect(response.status).to eq(403)
      expect(invitation.reload.enabled).to eq(true)
      community_group.add_owner(user)
      delete path
      expect(response.status).to eq(204)
      expect(invitation.reload.enabled).to eq(false)
      expect(invitation.invite.reload.redeemable?).to eq(false)
      get URI(invitation.link).path
      expect(response.status).to eq(410)
    end
  end
end
