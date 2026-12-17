# frozen_string_literal: true

RSpec.describe WiblioLogo::InvitationsController, if: defined?(ZlbCommunity) do
  fab!(:user)
  fab!(:admin)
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

  def assign_moderation(actor = user, target = category)
    SiteSetting.enable_category_group_moderation = true
    moderators = Fabricate(:group)
    moderators.add(actor)
    CategoryModerationGroup.create!(category: target, group: moderators)
  end

  def withdraw_moderation_on_lock
    allow(DistributedMutex).to receive(:synchronize).and_call_original
    allow(DistributedMutex).to receive(:synchronize).with(
      "wiblio-logo-invitation-#{community_group.id}",
    ).and_wrap_original do |original, *args, &block|
      original.call(*args) do
        category.moderating_groups.sole.remove(User.find(user.id))
        block.call
      end
    end
  end

  def redeem(invite)
    put "/invites/show/#{invite.invite_key}.json", params: { id: invite.invite_key }
  end

  describe "#create" do
    it "creates one community-owned invitation and reuses its stable link" do
      assign_moderation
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
      expect(response.headers["Cache-Control"]).to include("no-store")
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
      expect(response.headers["Cache-Control"]).to include("no-store")
      expect(response.parsed_body.fetch("qr_modules")).to eq(RQRCode::QRCode.new(link).modules)
      expect(response.parsed_body).not_to have_key("demo_url")
    end

    it "rechecks the actor after waiting for the group before creating an invitation" do
      assign_moderation
      sign_in(user)
      withdraw_moderation_on_lock
      expect { post path }.not_to change(Invite, :count)
      expect(response.status).to eq(403)
      expect(WiblioLogo::CommunityInvitation.where(group: community_group)).to be_empty
    end

    it "allows an administrator without membership to create an invitation" do
      Group.refresh_automatic_groups_for_user!(admin)
      sign_in(admin)
      post path
      expect(response.status).to eq(201)
      expect(WiblioLogo::CommunityInvitation.find_by!(group: community_group).created_by).to eq(
        admin,
      )
    end

    it "refuses an owner with TL4 who moderates a different category" do
      user.update!(trust_level: TrustLevel[4])
      community_group.add_owner(user)
      assign_moderation(user, Fabricate(:category))
      sign_in(user)
      expect { post path }.not_to change(Invite, :count)
      expect(response.status).to eq(403)
    end

    it "refuses a silenced manager" do
      assign_moderation
      user.update!(silenced_till: 1.day.from_now)
      sign_in(user)
      expect { post path }.not_to change(Invite, :count)
      expect(response.status).to eq(403)
    end

    it "refuses a group that would grant privileges outside this community" do
      assign_moderation
      CategoryModerationGroup.create!(category: Fabricate(:category), group: community_group)
      sign_in(user)
      expect { post path }.not_to change(Invite, :count)
      expect(response.status).to eq(403)
      get "/wiblio-logo/data.json", params: { community_id: category.id }
      expect(response.parsed_body.dig("community", "can_create_invitation")).to eq(false)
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

    it "lets the assigned moderator create and renew only the community QR without general invitation rights" do
      SiteSetting.invite_allowed_groups = Group::AUTO_GROUPS[:admins].to_s
      assign_moderation
      sign_in(user)
      expect(community_group.group_users.exists?(user: user, owner: true)).to eq(true)
      get "/wiblio-logo/data.json", params: { community_id: category.id }
      expect(response.parsed_body.dig("community", "can_create_invitation")).to eq(true)
      post path
      expect(response.status).to eq(201)
      url = response.parsed_body.fetch("invite_url")
      delete path
      expect(response.status).to eq(204)
      post path
      expect(response.status).to eq(201)
      expect(response.parsed_body.fetch("invite_url")).to eq(url)
      expect { post "/invites.json", params: { group_ids: [community_group.id] } }.not_to change(
        Invite,
        :count,
      )
      expect(response.status).to eq(403)
    end

    it "does not create new invitations with a zero daily limit" do
      assign_moderation
      SiteSetting.max_invites_per_day = 0
      sign_in(user)
      get "/wiblio-logo/data.json", params: { community_id: category.id }
      expect(response.parsed_body.dig("community", "can_create_invitation")).to eq(false)
      expect { post path }.not_to change(Invite, :count)
      expect(response.status).to eq(403)
    end

    it "charges the real creator's native daily invitation quota" do
      RateLimiter.enable
      SiteSetting.invite_allowed_groups = Group::AUTO_GROUPS[:admins].to_s
      SiteSetting.max_invites_per_day = 1
      assign_moderation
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
    let!(:invitation) do
      WiblioLogo::CommunityInvitation.prepare!(community: community, actor: admin)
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
      assign_moderation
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
      redeem(invitation.invite)
      expect(response.status).to eq(200)
      expect(community_group.group_users.find_by!(user: newcomer).owner).to eq(false)
      expect(newcomer.reload.admin?).to eq(false)
      expect(newcomer.moderator?).to eq(false)
      expect(invitation.invite.reload.redemption_count).to eq(1)
    end

    it "rejects a copied native URL when the group subsequently grants trust" do
      native = invitation.invite
      community_group.update!(grant_trust_level: 2)
      get URI(invitation.link).path
      expect(response.status).to eq(410)
      sign_in(Fabricate(:user))
      expect { redeem(native) }.not_to change { community_group.group_users.count }
      expect(response.status).to eq(404)
      expect(native.reload.redemption_count).to eq(0)
    end

    it "blocks the alias and copied URL if Wiblio is switched off" do
      SiteSetting.zlb_community_enabled = false
      get URI(invitation.link).path
      expect(response.status).to eq(410)
      sign_in(Fabricate(:user))
      expect { redeem(invitation.invite) }.not_to change { community_group.group_users.count }
      expect(response.status).to eq(404)
    end

    it "retires the current group's invitation even if the mapping was loaded before a group change" do
      stale = ZlbCommunity::CategoryCommunityGroup.find(community.id)
      community.update!(group: Fabricate(:group))
      current = WiblioLogo::CommunityInvitation.prepare!(community: community, actor: admin)
      native = current.invite
      replacement = Fabricate(:category)
      stale.update!(category: replacement)
      expect(community.reload.category_id).to eq(replacement.id)
      expect(native.reload.redeemable?).to eq(false)
      expect(WiblioLogo::CommunityInvitation.exists?(id: current.id)).to eq(false)
    end

    it "retires printed links when a community group moves to a different category" do
      link = invitation.link
      native = invitation.invite
      community.update!(category: Fabricate(:category))
      get URI(link).path
      expect(response.status).to eq(404)
      expect(native.reload.redeemable?).to eq(false)
    end

    it "invalidates the copied invitation on removal of the community mapping" do
      native = invitation.invite
      community.destroy!
      expect(native.reload.redeemable?).to eq(false)
    end

    it "never transfers a printed link to a replacement group" do
      original = invitation.link
      native = invitation.invite
      community.update!(group: Fabricate(:group))
      get URI(original).path
      expect(response.status).to eq(404)
      expect(native.reload.redeemable?).to eq(false)
      assign_moderation
      sign_in(user)
      post path
      expect(response.status).to eq(201)
      expect(response.parsed_body.fetch("invite_url")).not_to eq(original)
    end

    it "does not serve revoked tokens to the generator and renews with the same alias" do
      link = invitation.link
      assign_moderation
      sign_in(user)
      delete path
      expect(response.status).to eq(204)
      get "/wiblio-logo/data.json", params: { community_id: category.id }
      expect(response.parsed_body).not_to have_key("invite_url")
      expect(response.parsed_body).not_to have_key("qr_modules")
      expect(response.parsed_body["has_invitation"]).to eq(true)
      post path
      expect(response.status).to eq(201)
      expect(response.parsed_body.fetch("invite_url")).to eq(link)
    end

    it "keeps unrelated Discourse invitations usable" do
      group = Fabricate(:group)
      native = Invite.generate(admin, group_ids: [group.id], skip_email: true)
      newcomer = Fabricate(:user)
      sign_in(newcomer)
      redeem(native)
      expect(response.status).to eq(200)
      expect(group.group_users.exists?(user: newcomer)).to eq(true)
    end

    %w[ban block_all].each do |operation|
      it "honors #{operation} on native redemption without consuming a use" do
        newcomer = Fabricate(:user)
        community_group.add(newcomer) if operation == "ban"
        sign_in(admin)
        post "/zlb-community/c/#{category.id}/management/membership.json",
             params: {
               operation: operation,
               username: newcomer.username,
               reason: "Test",
             },
             as: :json
        expect(response.status).to eq(200)
        sign_in(newcomer)
        redeem(invitation.invite)
        expect(response.status).to eq(403)
        expect(community_group.group_users.exists?(user: newcomer)).to eq(false)
        expect(invitation.invite.reload.redemption_count).to eq(0)
      end
    end

    it "removes QR data and write access as soon as moderation ends" do
      role = assign_moderation
      community_group.add_owner(user)
      sign_in(user)
      get "/wiblio-logo/data.json", params: { community_id: category.id }
      expect(response.parsed_body).to have_key("qr_modules")
      role.destroy!
      get "/wiblio-logo/data.json", params: { community_id: category.id }
      expect(response.parsed_body).not_to have_key("invite_url")
      expect(response.parsed_body).not_to have_key("qr_modules")
      delete path
      expect(response.status).to eq(403)
      post path
      expect(response.status).to eq(403)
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
    it "keeps an active invitation if the actor loses moderation while waiting" do
      assign_moderation
      invitation = WiblioLogo::CommunityInvitation.prepare!(community:, actor: admin)
      sign_in(user)
      withdraw_moderation_on_lock
      delete path
      expect(response.status).to eq(403)
      expect(invitation.reload).to be_enabled
      expect(invitation).to be_target_available
    end

    let!(:invitation) do
      WiblioLogo::CommunityInvitation.prepare!(community: community, actor: admin)
    end

    it "requires QR authority and invalidates both the alias and copied native invite" do
      community_group.add(user)
      sign_in(user)
      delete path
      expect(response.status).to eq(403)
      expect(invitation.reload.enabled).to eq(true)
      assign_moderation
      delete path
      expect(response.status).to eq(204)
      expect(invitation.reload.enabled).to eq(false)
      expect(invitation.invite.reload.redeemable?).to eq(false)
      sign_in(Fabricate(:user))
      expect { redeem(invitation.invite) }.not_to change { community_group.group_users.count }
      expect(response.status).to eq(404)
      get URI(invitation.link).path
      expect(response.status).to eq(410)
    end
  end
end
