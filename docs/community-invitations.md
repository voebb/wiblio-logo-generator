# Community logo and invitation integration

Open a registered community's group page and choose the logo generator. The
group serializer supplies the entry point only to users with logo access.
Both the HTML entry and the JSON endpoint check the selected community again.
The root category's name stays fixed during editing and export.

## Who can use it

| Role in this community                        | Named logo | Manage and export QR |
| --------------------------------------------- | ---------- | -------------------- |
| Member, including a group owner or TL4 member | Yes        | No                   |
| Moderator assigned to this category           | Yes        | Yes                  |
| Site administrator                            | Yes        | Yes                  |
| Other users, including an unrelated moderator | No         | No                   |

A user with multiple roles can use the permissions of their authorized role.
Category visibility is required. Wiblio's community management policy checks
silencing, the category moderation setting and the actual assignment.
A site administrator can manage invitations without joining the group.
Group ownership, TL4 and global moderator status alone do not confer QR rights.

Creating or renewing a community QR invitation consumes the actor's daily
quota. A zero limit disables creation and renewal. The community permission
applies only to the assigned group, even when general forum invitations are
restricted. It grants no additional rights on the native invitation endpoints.
A manager can still deactivate or export an existing invitation at the limit. The server
withholds inactive links and QR matrices. Ordinary members never receive
either one. Opening the generator without a community ID shows the demo.

The server checks the current account and its category assignment again
after waiting for the group and invitation locks. Losing moderation while
a request waits prevents both issuing and revoking a link. The existing
printed link remains bound to the original group.

## What happens to a printed link

1. An authorized manager explicitly creates the invitation. Opening the page
   or scanning the code creates no invitation. The server chooses the group.
2. One alias per group holds a random 192-bit token. The database stores a
   SHA-256 lookup digest and an authenticated encrypted copy for re-export.
3. Scans receive a temporary redirect with caching disabled. The native
   invitation is issued by the Discourse system account, which can add members
   to the group. The alias records the human creator and last editor.
4. Discourse enforces expiration and usage limits. An unknown alias returns
   HTTP 404. A deactivated, expired, exhausted or unsafe target returns HTTP 410.
   To resume use, renew the invitation manually. The printed address stays the
   same and the previous native invitation is invalidated.
5. Deactivation invalidates both the printed address and a copied native URL.
   Renewing later makes all existing printouts usable again. Removing or
   reassigning the community mapping permanently retires the old alias.

Anyone holding the address can attempt to join. Share printed codes only
with the intended audience. Both redirect and native redemption check the
single group, the issuer, the absence of staff roles, topic, email and domain
restrictions, and the current Wiblio membership policy. The group must be
manual and grant neither moderation nor a higher trust level. Category
permissions must stay within the root category and its direct children.
Wiblio checks local and platform-wide membership blocks during redemption.

## Deployment and updates

This integration is tested in an isolated VM. It needs Discourse
`2026.12.0-latest` and the matching Wiblio plugin with
the shared `CommunityAccess` checks for the member directory, category
management and dedicated member groups.
Without those APIs the community endpoints are unavailable. The demo remains
independent. The private test dependency in `about.json` requires separate
CI access before publication. Keep the VM's SSH key private.

Run the plugin migration to create `wiblio_logo_community_invitations`.
Keep the application secret and database together in backups. Changing the
secret prevents recovery of stored addresses. Plan redirects before changing
the domain or base path. Revoke active invitations before uninstalling the
logo plugin, since Discourse stores its own native invitations.

The native redemption guard extends the private Discourse method
`InviteRedeemer#can_redeem_invite?`. Verify this integration on each core
upgrade. The compatibility workflow starts at the 2026.12 stable release.

## Verification

Run the request and browser system specs in the test environment with both
plugins loaded. The tests cover the group page, role changes, revocation,
renewal, membership blocks, reassignment, copied URLs and ordinary Discourse
invitations. Run the QUnit suite to check the UI and SVG and PNG exports.

```sh
LOAD_PLUGINS=1 RAILS_ENV=test bin/rspec plugins/wiblio-logo-generator/spec
bin/qunit --standalone --target wiblio-logo-generator --parallel 1
```

See the [source inventory](prototype-files.md) for implementation files.
