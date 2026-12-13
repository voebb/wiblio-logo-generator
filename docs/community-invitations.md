# Community logo and invitation integration

The group-page connector links to `/wiblio-logo?community_id=<category_id>`.
Only a registered `ZlbCommunity::CategoryCommunityGroup` resolves. Both the HTML
entry and the JSON request check category visibility and community membership;
moderation-group members assigned to that community category can also enter.
The canonical label is the root category's name. It is read-only in this context,
including after changing export settings or switching between communities.

## Authorization

The plugin's Guardian methods enforce these permissions on every request:

| Role in the selected community                                     | Logo and fixed name | QR data, creation, renewal and revocation |
| ------------------------------------------------------------------ | ------------------- | ----------------------------------------- |
| Ordinary group member                                              | Yes                 | No                                        |
| Group owner                                                        | Yes                 | Yes                                       |
| Moderator assigned to its category                                 | Yes                 | Yes                                       |
| TL4 group member                                                   | Yes                 | Yes                                       |
| TL4 outside the community                                          | No                  | No                                        |
| Global administrator/moderator without a qualifying community role | No                  | No                                        |

Category visibility is required throughout. Category moderation also requires
`enable_category_group_moderation`. Creating/renewing invites requires the site's
`invite_allowed_groups` permission and a positive `max_invites_per_day`. The actual
actor is charged against the native `invites-per-day` quota. Existing invitation
export and revocation do not depend on permission to create new invitations.
Other community members receive neither the invitation URL nor its QR matrix.
The generic generator without community context keeps its clearly marked demo QR.

## Permanent link lifecycle

1. An authorized user explicitly creates the community invitation with a POST.
   Simply opening the generator makes no invitation or membership changes.
2. The database stores one alias per community group with a random 192-bit token,
   its SHA-256 lookup digest, and its authenticated encrypted representation.
   Encryption uses the application's key generator with a plugin-specific salt.
   The encrypted token allows later authorized QR exports of the same URL.
3. The alias `/wiblio-logo/join/<token>` points to a native Discourse invitation
   with exactly this group, no topic/email/domain restrictions, and no staff role.
   Native expiry and `invite_link_max_redemptions_limit_users` remain in force.
4. Anonymous scans receive a temporary 302 redirect and `Cache-Control: no-store`.
   The GET performs no writes. Missing tokens return 404; disabled, expired,
   exhausted, deleted, or retargeted invitations return 410. Disabling Wiblio
   or unregistering the community also stops the redirect.
5. An authorized user renews an unavailable invitation in the generator. The old
   native invite is invalidated and replaced; the printed alias remains identical.
   The link is permanent, but renewal is manual: there is no scan-triggered or
   background renewal and an unavailable invitation cannot be redeemed.
6. Deactivation requires confirmation and a DELETE. Both the alias and its native
   invite stop working. Explicit renewal reactivates the alias, including old prints.

The native invite is issued by `Discourse.system_user`: core redemption requires
its issuer to be able to edit the target group, which community TL4 and category
moderators normally cannot do. The plugin checks their narrower community role
before creating the single-group invite and stores `created_by` and `updated_by`
for the real actors. This does not broaden core group-edit permissions. Redemption
continues through the native invitation flow and the Wiblio welcome integration.

The URL is a bearer invitation: anyone who receives it can redeem it subject to
native Discourse rules. No invitation key, group list, target URL, or role is
accepted from the browser. Community visibility/authority and native invite scope
are checked server-side. Creation and scans are rate limited. A distributed mutex,
transaction, and unique group index serialize creation/renewal/revocation.

## Deployment and compatibility

Restart the application and run normal plugin migrations before using this feature.
The migration adds only `wiblio_logo_community_invitations`. Keep the database and
application secrets together in backups; changing the encryption key makes stored
alias tokens unreadable. A domain or base-path change also requires planning for
existing printed absolute URLs.

The registered-community integration requires the installed, enabled `wiblio`
plugin. Its test dependency is listed in `about.json`. No external service, Core
change, or Wiblio community-plugin change is required. The minimum supported
Discourse version is `2026.12.0-latest`, declared in `plugin.rb`. Compatibility
branches may preserve tested versions from this baseline onward; older Discourse
releases are unsupported. This change has not been deployed to the VM.

## Validation

Validated locally against the checked-out Discourse `2026.12.0-latest`:
26 request specs (including native invitation redemption), 31 browser tests,
plugin Ruby/JavaScript/stylesheet lint, and migration rollback/reapplication in
the test database. No real community invitations or VM deployment were created.
A physical paper/phone scan remains untested.

## Changed files for this integration

All paths below are relative to `plugins/wiblio-logo-generator/`:

- `plugin.rb`: load the Guardian extension.
- `about.json`: declare the Wiblio plugin test dependency.
- `lib/wiblio_logo/guardian_extension.rb`: community and QR role policies.
- `app/controllers/wiblio_logo/generator_controller.rb`: registered community context and authorized QR data.
- `app/controllers/wiblio_logo/invitations_controller.rb`: create, revoke and resolve permanent links.
- `app/models/wiblio_logo/community_invitation.rb`: alias storage, native invite lifecycle and locking.
- `app/serializers/wiblio_logo/community_serializer.rb`: canonical name and capabilities.
- `db/migrate/20261210122223_create_wiblio_logo_community_invitations.rb`: persistent aliases and actor references.
- `config/routes.rb`: invitation endpoints.
- `config/locales/client.de.yml` and `config/locales/client.en.yml`: translated invitation controls.
- `config/locales/server.de.yml` and `config/locales/server.en.yml`: translated invitation description and unavailable response.
- `assets/javascripts/discourse/connectors/group-details-after/wiblio-logo-link.gjs`: community generator link and context parameter.
- `assets/javascripts/discourse/controllers/wiblio-logo.js`: community query parameter.
- `assets/javascripts/discourse/routes/wiblio-logo.js`: reload data when the community changes.
- `assets/javascripts/discourse/components/wiblio-logo-generator.gjs`: fixed name, role-aware outputs and invitation actions.
- `assets/stylesheets/common/wiblio-logo.scss`: allow the invitation URL to wrap on narrow screens.
- `spec/requests/generator_controller_spec.rb`: registered name, membership and QR capability checks.
- `spec/requests/invitations_controller_spec.rb`: invite lifecycle, quotas, native redemption and authorization.
- `test/javascripts/acceptance/wiblio-logo-test.js`: community navigation and invitation creation/revocation.
- `test/javascripts/integration/components/wiblio-logo-generator-test.gjs`: fixed name and ordinary member controls.
- `README.md`: current usage and prototype boundaries.
- `docs/prototype-files.md`: extended source inventory.
- `docs/community-invitations.md`: this architecture and operation reference.
