# Changelog

All notable changes to this project are documented here.

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and versioning follows
[Semantic Versioning](https://semver.org/spec/v2.0.0.html). While this is pre-1.0, breaking changes
can land in a minor bump, and they're called out explicitly below.

The version here is the extension's own version, declared once in `extension/FabricLocalExtension.csproj`
and read back off the assembly at startup. Tags are `vMAJOR.MINOR.PATCH` and match it.

## [Unreleased]

### Added

- `docs/tenant-settings-guidance.md`, giving rationale and a preferred posture for all 169 tenant settings,
  grounded in the Fabric tenant settings index, the Well-Architected security guidance, and the
  Microsoft cloud security benchmark baseline for Fabric.
- `-Sanitise` switch on `scripts/get-tenant-settings.ps1`, keeping the tenant's own state out of output
  destined somewhere public: security group object IDs and names become placeholders, `DECIDE` entries
  show no current value, delegation flags assert `false`, and typed property values the baseline
  doesn't supply default to `false` or blank. The weekly drift summary likewise lists only Microsoft's
  metadata for new settings, not whether they're on in the tenant.
- `scripts/baseline.json`, a posture per setting, and a `-Baseline` switch that applies it so the
  generated param file asserts the recommended posture rather than capturing current state.
- `scripts/regenerate-baseline.ps1`, making regeneration one command rather than a remembered set of
  flags plus a hand-written header.
- `scripts/check-tenant-settings-drift.ps1` and a weekly
  `.github/workflows/check-tenant-settings.yml` that compares the live tenant against the posture map
  and opens a PR when settings appear or disappear. New settings are never assigned a posture
  automatically; they surface as commented-out `DECIDE` entries for a human to classify. Auth is OIDC
  federated so no secret is stored, and the script refuses to treat an implausibly short response as
  drift, since an under-permissioned identity returns a truncated list rather than an error.
- `parent` field in `scripts/baseline.json` for settings Fabric only lets you update while another is on
  (`DependentTenantSettingUpdateBlocked`). `main.bicep` deploys children in a second loop after every
  other setting, and the generator comments out a child whose parent the baseline leaves off, marked
  `DEPENDS ON`. Six links confirmed in a live deploy, two inferred.
- *Dependencies and prerequisites* section in the guidance, plus deployment notes from an end-to-end run:
  persona groups instead of a group per setting, a no-op first deploy for existing tenants, reading a
  plan for real changes, admin API propagation and group replacement.
- `.github/workflows/validate.yml` and Pester tests in `tests/`: builds the extension, compiles the
  template and baseline param file, and checks the posture map, the generator (against a mocked fixture
  tenant), the checked-in param file and the compiled template. No credentials.
- Security tests and `.github/workflows/security.yml`: posture guardrails for ~30 security-critical
  settings, no tenant data (GUIDs, emails, tokens) in tracked files, a drift summary that can't leak tenant
  values, workflow trust-boundary checks (SHA pins, default permissions, Entra tokens only in the main-only
  environment), zizmor, and a vulnerable-package check. The security jobs also run weekly.

### Changed

- `deploy/tenant-settings.all.bicepparam` becomes `deploy/tenant-settings.baseline.bicepparam` and
  now asserts the recommended posture instead of a snapshot. Of 189 settings it asserts 181, leaves
  3 commented out as `DECIDE`, and excludes the 5 Advanced networking ones, which need their own
  sequenced rollout rather than a bulk apply.
- README restructured to lead with what the repo does and why, a worked Bicep example, and a table of
  the layout rather than a bare list.
- Picked up two tenant settings Microsoft has added since the last capture, `LoopIntegration` (share
  Power BI visuals as Loop components, preview) and `OneLakeCatalogSubItemDiscovery` (index tables and
  columns in OneLake catalog and global search). `OneLakeCatalogSubItemDiscovery` is asserted `on`:
  Microsoft's own text says results are access-trimmed to items the user can already open, so it adds
  discovery with no new disclosure boundary. `LoopIntegration` was left `decide` (since asserted `on`, below): same live,
  permission-respecting model as the PowerPoint add-in, component stays in-tenant (OneDrive /
  SharePoint Embedded), but it's preview and can't be security-group scoped. Both get a row in
  `docs/tenant-settings-guidance.md`. The regenerated baseline also picks up a Microsoft-side title
  change on `EnableAOAI` and new group-scoping on `ExportVisualImageTenant`. Setting counts across the
  README and guidance move from 169 to 171.
- Picked up 22 more tenant settings Microsoft has added, taking the total from 171 to 189 (121 of them
  group-scopable). The ones with a security answer are asserted: `AllowAnonymousAccessForStaticHostedFabricApps`
  `off` (public-facing Fabric apps, which is **on** by default), `EnforceStrictCspForStaticHostedFabricApps`
  `on`, and `off` for `CMKForWorkspace_CrossTenantValidationBypass`, `EnableOpenAISubprocessor`,
  `AllowSendOpenAISubprocessorDataToOtherRegions`, `CatalystTenantAdminSwitch` and
  `FabricManagedIdentityTenantSetting`. The other 15 are new preview item types, Fabric Plan settings,
  `OracleSSO`, and two settings Learn doesn't document yet (`AllowMonitoringDataCollection`,
  `PolicySetTenantSwitch`), left `decide` at the time and classified in the entry below. Each gets a row in `docs/tenant-settings-guidance.md`.
- `AppBackendTenant`, `ArtifactDatabricksStoragePreview`, `ArtifactMirroredCatalogPreview` and
  `AutomaticallyUsePBIR` weren't returned by the tenant this capture ran against, which isn't the one
  the original baseline came from. Their postures stay in `scripts/baseline.json` until a retirement
  is confirmed, but they drop out of the generated param file, so the weekly drift check will keep
  listing them until that's settled.
- Worked through the `DECIDE` settings against the Well-Architected Framework, the Fabric adoption
  roadmap's implementation planning and the per-setting Learn pages, and asserted a posture for all but
  three. Feature settings with no security or lifecycle reason to change keep Microsoft's default.
  Settings that are legacy, preview, send data to a third party or widen an identity boundary go off:
  Gen1 dataflows, Datamarts (unsupported since November 2025), Bing and Esri maps, GitHub sync, gateway
  Entra SSO, per-user usage metrics and the newer preview item types. The PowerPoint add-in and the
  export formats that can't carry a sensitivity label are scoped to a group. Item and workspace
  recovery are asserted at 30 days.
- `scripts/baseline.json` postures can now be an object carrying property values, so settings whose
  recommendation includes a value (a retention period, the outage notification group, help links) are
  asserted rather than falling back to `DECIDE` when the capture tenant has nothing set. Placeholders
  fail the deploy until replaced, as the security group placeholders already do.
  `scripts/get-tenant-settings.ps1` reads these values when generating the param file.
- `docs/tenant-settings-guidance.md` states the principle behind the feature-setting postures (WAF's
  "disable features that are not required" balanced against the implementation planning warning about
  workarounds), narrows `Org choice` to settings that need information only you have, quotes the
  Microsoft source on each reclassified row, and adds the implementation planning, gateway SSO and
  retention articles to its sources.
- The baseline now asserts 181, leaves 3 as `DECIDE` (`AdminCustomDisclaimer`, which needs your own
  wording, and two settings Learn doesn't document yet), and excludes 5.
- The three workspace-level networking settings (`ConfigureWorkspaceLevelIPFirewallRules`,
  `WorkspaceBlockInboundAccess`, `WorkspaceBlockOutboundAccess`) move from excluded to `on`: they only
  let workspace admins add restrictions. Only Private Link and the public access block stay excluded.
- `EmailSubscriptionsToExternalUsers`, `AdminApisIncludeExpressions` and
  `PreppedForCopilotContentDiscovery` are no longer asserted, because their parents are off. The guidance
  now says the deploy identity needs read-only admin API access as well as write, that
  `EimInformationProtectionEdit` needs published Purview labels, and that the outage `EmailList` must be
  a mail-enabled security group.

### Security

- The tenant settings drift workflow is split into two jobs. `check` signs in to the tenant with a
  read-only GitHub token; `propose` pushes the drift branch and opens the PR, never talks to the tenant,
  and runs only GitHub's own actions and the `gh` CLI (replacing `peter-evans/create-pull-request`), so
  the write token never reaches a third-party action.
- The Entra federated credential now trusts a `fabric-drift` environment that only `main` can deploy to,
  rather than the `main` ref, and checkouts no longer persist the GitHub token.
- Dependabot waits 7 days before proposing a new release, so a compromised one is usually pulled
  upstream first. The workflow passes `zizmor --pedantic` with no findings.
- README one-time setup rewritten end to end: a dedicated identity with no API permissions, the
  allow-listed group, the environment, and the immutable-ID OIDC subject GitHub now issues
  (`repo:<owner>@<ownerId>/<repo>@<repoId>:...`), which the old plain-name example didn't match.
- Guidance (*Applying this*) now covers giving the drift check its own read-only identity, and warns
  that a deploy replaces `enabledSecurityGroups`, so `AllowServicePrincipalsUseReadAdminAPIs` must list
  the drift check's group or the deploy removes its access. Same warning as a comment in
  `deploy/main.bicepparam`.
- `docs/azure-devops.md`: notes and an Azure Pipelines YAML for running the drift check from Azure
  DevOps, mapping each GitHub safeguard to its Azure DevOps equivalent. Not yet run end to end.
- The drift workflow no longer fails when drift leaves no generated file to change (a retired setting
  still listed in `scripts/baseline.json`). It skips the PR and raises a warning pointing at
  `baseline.json` instead. Same change in the Azure DevOps YAML.

### Removed

- `AppBackendTenant`, `ArtifactDatabricksStoragePreview`, `ArtifactDBTItemTenantSwitch`,
  `ArtifactMirroredCatalogPreview`, `AutomaticallyUsePBIR` and
  `CMKForWorkspace_CrossTenantValidationBypass`, no longer returned by `GET /v1/admin/tenantsettings`
  as of 8 December 2026, are gone from `scripts/baseline.json` and the guidance. Counts updated to 187
  settings (120 group-scopable); the baseline asserts 179, leaves 3 as `DECIDE` and excludes 5.

### Breaking

- `CDSAManagement` (Gen1 dataflows) is now asserted `off`. Deploying the baseline stops existing Gen1
  dataflows being created or used, so inventory and migrate them to Dataflow Gen2 first.
- The baseline now fails to deploy until more placeholders are filled in: security groups for
  `StorytellingTenant`, `ExportToImage`, `ExportToMHTML`, `ExportToWord` and `ExportToXML`, the
  mail-enabled group for `EmailSecurityGroupsOnOutage`, and the four help URLs for
  `TenantSettingPublishGetHelpInfo`.
- `LyraDesktopTenantSwitch` (Power BI Desktop for Apps) is now scoped to a security group rather than
  left at Microsoft's tenant-wide default, so the deploy also needs a group for it. Fabric apps built
  on capacity consume interactive compute that can throttle everything else on that capacity, and the
  feature arrives with a routine Desktop update rather than a deliberate decision.

## [0.2.0] - 2026-07-31

### Added

- `tenantSettings` array param, so any number of tenant settings can be declared rather than the
  single one the template started with.
- `delegateToCapacity` and `delegateToDomain` on `TenantSetting`. The API exposes three independent
  delegation scopes and only `delegateToWorkspace` was modelled; a setting can support any
  combination of them.
- `properties` on `TenantSetting`, for the handful of settings carrying typed values beyond the
  on/off flag (e.g. `ConfigureFabricIdentityTenantLimit`, which holds an `Integer`).
- `excludedSecurityGroups` on `TenantSetting`, from the API contract. No setting in the tenant this
  was built against actually populates it.
- `scripts/get-tenant-settings.ps1`, which dumps the tenant's live settings, optionally as a
  paste-ready `param tenantSettings = [...]` block. `-Sanitise` replaces security group object IDs
  and names with placeholders for output destined somewhere public.
- `deploy/tenant-settings.all.bicepparam`, a sanitised capture of all 169 settings the reference
  tenant exposes, as a lookup for names and supported properties. (Superseded in Unreleased by
  `tenant-settings.baseline.bicepparam`.)

### Changed

- **Breaking.** `tenantSettingName` (string) is replaced by `tenantSettings` (array). Move the old
  scalar into a single-element array to migrate.
- **Breaking.** `spCreatorsGroupId` and `spCreatorsGroupName` params are removed. Group scoping now
  lives in each `tenantSettings` entry's `enabledSecurityGroups`, so it isn't split across two
  places.
- The tenant setting update body is now built as a dictionary, with unset optional properties
  omitted from the JSON rather than serialised as null. The API rejects group scoping on settings
  whose `canSpecifySecurityGroups` is false, and the delegation flags on settings that don't support
  them, so "not specified" has to mean absent. Passing an empty array or `false` is a real value and
  will be sent.
- Failed tenant setting updates now include the API's response body. A 400 here names the property
  it objected to, which `EnsureSuccessStatusCode()` was discarding.
- The extension version is declared once in the csproj and read off the assembly, instead of being a
  literal in `Program.cs`.

### Fixed

- The example params referenced a tenant setting named `CreateWorkspaces`, which doesn't exist. The
  real name is `CreateAppWorkspaces`. The portal shows "Create workspaces" while the API kept the
  legacy "App", which is the whole reason these need reading from the API rather than inferring.

## [0.1.0] - 2026-07-30

### Added

- Bicep local extension for Fabric (.NET, `Azure.Bicep.Local.Extension`) with `Workspace`, `Domain`,
  and `TenantSetting` resource handlers.
- Entra security groups, service principal, and Key Vault via the Microsoft Graph Bicep extension.
- Fabric F2 capacity via the AVM module.
- `deploy/` template covering domains, nested domains, workspaces assigned to domains, and a single
  tenant setting.
- `AzureCliCredential` fallback when the `FABRIC_CLIENT_ID`/`SECRET`/`TENANT_ID` env vars aren't set,
  for a faster local inner loop.
- Architecture diagram in the README.

### Fixed

- Workspace admin role grants tolerate a 409 when the role assignment already exists.

[Unreleased]: https://github.com/awood-ops/bicep-fabric-extension/compare/v0.2.0...HEAD
[0.2.0]: https://github.com/awood-ops/bicep-fabric-extension/compare/v0.1.0...v0.2.0
[0.1.0]: https://github.com/awood-ops/bicep-fabric-extension/releases/tag/v0.1.0
