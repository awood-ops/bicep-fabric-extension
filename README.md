# bicep-fabric-extension

[![Bicep](https://img.shields.io/badge/Bicep-local%20extension-0078D4?logo=microsoftazure&logoColor=white)](https://github.com/Azure/bicep/blob/main/docs/experimental/local-deploy-dotnet-quickstart.md)
[![.NET](https://img.shields.io/badge/.NET-10.0-512BD4?logo=dotnet&logoColor=white)](extension/FabricLocalExtension.csproj)
[![Version](https://img.shields.io/badge/version-0.2.0-brightgreen)](CHANGELOG.md)
[![Fabric tenant settings](https://img.shields.io/badge/tenant%20settings-187%20documented-0078D4)](docs/tenant-settings-guidance.md)

**Manage Microsoft Fabric as infrastructure-as-code.** Workspaces, domains, and all 187 tenant
settings, declared in Bicep and deployed with `bicep local-deploy`. No portal clicking, no
imperative REST scripts.

Fabric has no ARM resource provider for these objects. This repo closes that gap with a [Bicep local
extension](https://github.com/Azure/bicep/blob/main/docs/experimental/local-deploy-dotnet-quickstart.md):
a .NET process that Bicep spawns on your machine and talks to over the Bicep Extensibility Protocol,
which then calls the Fabric REST API directly.

```bicep
targetScope = 'local'
extension fabric

resource domain 'Domain' = {
  displayName: 'dev_domain_fabric'
  adminGroupIds: [ dataStewardsGroupId ]
}

resource ws 'Workspace' = {
  displayName: 'ws-dev-analytics'
  adminObjectId: myObjectId
  domainId: domain.id
}

resource setting 'TenantSetting' = {
  name: 'PublishToWeb'      // anonymous public report exposure
  enabled: false            // ...declared off, and stays off
}
```

> Written up in full on the blog: **[Bicep Local Extensions for Microsoft Fabric](https://awood.tech/bicep-local-extensions-for-microsoft-fabric/)**

> [!WARNING]
> `bicep local-deploy` is an **experimental** Bicep feature, and this is a lab-grade extension rather than a
> supported product. There's no state file, so a rerun isn't idempotent, and the tenant settings baseline
> changes tenant-wide behaviour. Try it against a dev tenant first and review every setting before pointing
> it at production.

---

## What's here

| Path | What it does |
| --- | --- |
| **`extension/`** | The local extension itself. .NET 10, `Azure.Bicep.Local.Extension`, with `Workspace`, `Domain`, and `TenantSetting` resource handlers |
| **`deploy/`** | The template declaring domains, nested domains, workspaces (assigned to domains), and tenant settings, all through the extension |
| **`identity/`** | Four Entra security groups (one per Fabric workspace role) plus a Key Vault, via the [Microsoft Graph Bicep extension](https://learn.microsoft.com/en-us/graph/templates/bicep/whats-new) |
| **`capacity/`** | Fabric F2 capacity via the [AVM module](https://github.com/Azure/bicep-registry-modules/tree/main/avm/res/fabric/capacity) |
| **`scripts/`** | `get-tenant-settings.ps1`, which dumps the tenant's live settings as a paste-ready `param tenantSettings = [...]` block, with `-Sanitise` for public output |
| **`docs/`** | [**Tenant settings guidance**](docs/tenant-settings-guidance.md). What all 187 settings do, a preferred posture for each, and why |

## Why bother

Fabric tenant settings are a genuine governance problem: **187 switches, 120 of them scopable to
security groups, defaulting to convenience over security**, and addressed by technical names the
portal never shows you. The portal's "Create workspaces" is the API's `CreateAppWorkspaces`.

Microsoft's [Well-Architected guidance](https://learn.microsoft.com/en-us/azure/well-architected/microsoft-fabric/security)
recommends tracking tenant settings through the admin APIs and comparing them against a baseline to
detect drift. That's exactly what this gives you: the baseline is a Bicep file, and drift is a diff.

## Versioning

[SemVer](https://semver.org/spec/v2.0.0.html), with changes recorded in [CHANGELOG.md](CHANGELOG.md)
per [Keep a Changelog](https://keepachangelog.com/en/1.1.0/). Pre-1.0, so breaking changes can land
in a minor bump, and the changelog flags them.

The version is declared once, as `<Version>` in `extension/FabricLocalExtension.csproj`, and read off
the assembly at startup rather than repeated as a literal. Cutting a release means bumping that,
moving the `Unreleased` changelog entries under the new heading, and tagging `vMAJOR.MINOR.PATCH` to
match.

## Architecture

Three deployment surfaces (ARM, Entra, the local extension process) feeding into one Fabric tenant, plus the one step (the app registration) that doesn't go through Bicep at all:

```mermaid
flowchart TD
    subgraph arm["Azure Resource Manager"]
        cap["capacity/main.bicep"] --> rg["Resource Group +<br/>Fabric F2 Capacity"]
    end

    subgraph entra["Entra ID"]
        cli["az ad app create<br/>az ad sp create<br/>(az CLI, not Bicep)"] --> sp["App registration +<br/>Service Principal"]
        sp --> id["identity/main.bicep"]
        id --> groups["4 RBAC groups +<br/>Key Vault"]
    end

    subgraph ext["Local extension"]
        build["dotnet publish +<br/>bicep publish-extension"] --> bin["bicep-ext-fabric<br/>(spawned by the CLI)"]
    end

    subgraph local["deploy/main.bicep (targetScope = 'local')"]
        dom["Domain"]
        ws["Workspace"]
        ts["TenantSetting"]
    end

    rg -. assigned to .-> ws
    groups -. role assignments .-> dom
    groups -. group scope .-> ts
    bin ==>|Bicep Extensibility Protocol| dom
    bin ==>|Bicep Extensibility Protocol| ws
    bin ==>|Bicep Extensibility Protocol| ts

    dom -->|REST| fabric[("api.fabric.microsoft.com")]
    ws -->|REST| fabric
    ts -->|REST| fabric
```

The double arrows are the whole point of this repo: `bicep local-deploy` doesn't hand `Domain`/`Workspace`/`TenantSetting` to Azure Resource Manager at all. It spawns `bicep-ext-fabric` as a real process on whatever machine ran the command, talks to it over the Bicep Extensibility Protocol, and that process makes the actual HTTPS calls to `api.fabric.microsoft.com` itself. Every other box in this diagram is a normal ARM or Graph resource; these three aren't, which is the gap this whole lab exists to close.

## Running it

Requires .NET 10 SDK and Bicep CLI 0.44.1+.

```bash
# One-time: app registration + service principal. Created here rather than in identity/main.bicep,
# which takes the resulting object ID as its spObjectId param. Everything else stays declarative.
az ad app create --display-name "bicep-fabric-local-ext-lab"
az ad sp create --id <appId-from-above>
az ad app credential reset --id <appId-from-above> --display-name "bicep-local-deploy-lab"

cd identity
bicep build main.bicep --outfile main.json   # sidesteps az CLI's own (newer, currently incompatible) embedded Bicep compiler
az deployment group create --resource-group <rg> --template-file main.json \
  --parameters labAdminObjectId=<your-object-id> spObjectId=<sp-object-id-from-above>

cd ../extension
dotnet publish --configuration release -r win-x64 .
bicep publish-extension --bin-win-x64 ./bin/release/net10.0/win-x64/publish/bicep-ext-fabric.exe --target ./bin/bicep-ext-fabric --force

cd ../deploy
$env:FABRIC_TENANT_ID = "..."
$env:FABRIC_CLIENT_ID = "..."       # the appId from above
$env:FABRIC_CLIENT_SECRET = "..."   # the password from credential reset
bicep local-deploy main.bicepparam
```

The service principal needs to be allow-listed against several Fabric tenant settings first: "Service principals can create workspaces..." and "Service principals can call Fabric public APIs" for `Workspace`, plus "Service principals can access read-only admin APIs" and "...admin APIs used for updates" for `Domain` and `TenantSetting` (the latter two have to be granted by a human/delegated token first, a service principal can't grant itself admin API access). See the blog post for the full setup, including gotchas around capacity-level Contributor permissions, a stale security group that silently blocked admin API access, and a few Bicep language quirks (self-referencing resource loops, a ternary over resource-array indices that doesn't behave the way the docs say it should, and the `.?` safe-dereference operator).

### Managing tenant settings

`deploy/main.bicep` takes a `tenantSettings` array, so any number of settings can be declared rather than the single one this started with. Each entry is `{ name, enabled, enabledSecurityGroups?, excludedSecurityGroups?, delegateToWorkspace? }`.

Two things make this fiddlier than it looks:

**The name is the API's technical name, not the portal's display title**, and they don't match. The portal's "Service principals can use Fabric APIs" is `ServicePrincipalAccessGlobalAPIs`. Guessing doesn't work. Dump the live list instead:

```powershell
cd scripts
./get-tenant-settings.ps1 -Filter '*ServicePrincipal*'          # browse
./get-tenant-settings.ps1 -AsBicepParam -EnabledOnly            # emit a paste-ready param block
```

That reads `GET /v1/admin/tenantsettings` as whoever's logged into `az login`, so run it as a Fabric Administrator. A scoped-down identity quietly returns a shorter list rather than failing.

For what each setting actually does and a defensible default for it, see
[**docs/tenant-settings-guidance.md**](docs/tenant-settings-guidance.md), covering all 187 settings with a
preferred posture and the reasoning, grounded in the Well-Architected security guidance and the
Microsoft cloud security benchmark baseline.

`deploy/tenant-settings.baseline.bicepparam` is a checked-in **recommended starting baseline**, aligned to the guidance above rather than capturing one tenant's current state. Regenerate it with:

```powershell
./get-tenant-settings.ps1 -AsBicepParam -Sanitise -Baseline ./baseline.json
```

`scripts/baseline.json` holds the posture for every setting, so the guidance is machine-readable and reviewable in a diff rather than living only in prose. Of the 187 settings it asserts 179, leaves 3 commented out as `DECIDE` where the answer needs information only you have, leaves 3 commented out as `DEPENDS ON` because their parent setting is off (Fabric rejects updates to them until it's on), and deliberately excludes the 2 tenant-wide networking ones (Private Link and the public access block). Group-scoped settings, and the few that need a value such as the outage notification group or help links, carry `<placeholder>` values so the deploy fails until you fill them in, which is preferable to silently enabling something tenant-wide.

If a setting appears in the tenant with no posture in the map, the script warns rather than guessing. That's the drift signal worth acting on, since it means a new switch nobody has decided on yet.

For a local working copy with real group IDs and current values, regenerate without `-Sanitise` or `-Baseline` into `main.local.bicepparam`, which is gitignored.

### Catching new settings automatically

Microsoft adds tenant settings continuously, so a baseline is only accurate on the day it's written. `.github/workflows/check-tenant-settings.yml` runs weekly (Mondays, 08:00 UTC) and on demand:

1. Reads the live tenant through the read-only admin API.
2. Compares it against `scripts/baseline.json`.
3. Regenerates `deploy/tenant-settings.baseline.bicepparam`.
4. Opens a PR if anything moved, with a summary table of the new settings, which group they're in, and whether they can be scoped to security groups. It never shows the tenant's own values, since the PR is public.

**It never assigns a posture to a new setting.** Posture is a judgement call, so new settings land in the generated file as commented-out `DECIDE` entries, which are inert on deploy. The PR is a prompt to classify them in `baseline.json` and write them up in the guidance, not something to merge blind.

Run the same check locally with `./scripts/check-tenant-settings-drift.ps1`. It exits 0 when clean and 1 when something changed.

#### One-time setup

The workflow authenticates with OIDC federation, so no client secret is stored anywhere. It runs as two jobs so that no single job holds both credentials: `check` can sign in to the tenant but has a read-only GitHub token, and `propose` can push the drift branch and open the PR but never talks to the tenant and runs only GitHub's own actions and the `gh` CLI.

**1. A dedicated, read-only identity.** No API permissions, no secret. The admin APIs reject a service principal that has admin-consent permissions for Power BI or Fabric, so leave **API permissions** empty.

```bash
appId=$(az ad app create --display-name fabric-tenant-settings-reader --sign-in-audience AzureADMyOrg --query appId -o tsv)
spId=$(az ad sp create --id "$appId" --query id -o tsv)

groupId=$(az ad group create --display-name "Fabric Read Admin API SPs" --mail-nickname fabric-read-admin-api-sps --query id -o tsv)
az ad group member add --group "$groupId" --member-id "$spId"
```

**2. Allow that group, and only that group, to use the read-only admin APIs.** In the Fabric admin portal: **Tenant settings > Admin API settings > Service principals can access read-only admin APIs**, enabled for *Specific security groups*. Or with the API, as a Fabric administrator (this replaces the setting's group list, so include any groups already on it):

```bash
az rest --method post --resource https://api.fabric.microsoft.com \
  --url https://api.fabric.microsoft.com/v1/admin/tenantsettings/AllowServicePrincipalsUseReadAdminAPIs/update \
  --body "{\"enabled\": true, \"enabledSecurityGroups\": [{\"graphId\": \"$groupId\", \"name\": \"Fabric Read Admin API SPs\"}]}"
```

It does **not** need *Service principals can access admin APIs used for updates*, since the workflow only reads.

**3. A GitHub environment that only `main` can use.** The federated credential trusts this environment rather than a branch, so a workflow on any other branch can't get a tenant token.

```bash
gh api -X PUT repos/{owner}/{repo}/environments/fabric-drift --input - <<'EOF'
{"deployment_branch_policy": {"protected_branches": false, "custom_branch_policies": true}}
EOF
gh api -X POST repos/{owner}/{repo}/environments/fabric-drift/deployment-branch-policies -f name=main -f type=branch
```

**4. The federated credential.** GitHub now issues OIDC tokens whose subject includes the owner's and repository's numeric IDs (`repo:<owner>@<ownerId>/<repo>@<repoId>:...`), not just their names, and Entra compares the subject exactly. A credential written with the plain `repo:<owner>/<repo>:...` form fails with `AADSTS700213: No matching federated identity record found`, and that error message shows the exact subject GitHub sent. Look the IDs up first:

```bash
ownerId=$(gh api repos/{owner}/{repo} --jq .owner.id)
repoId=$(gh api repos/{owner}/{repo} --jq .id)

az ad app federated-credential create --id "$appId" --parameters "{
  \"name\": \"github-tenant-settings-check\",
  \"issuer\": \"https://token.actions.githubusercontent.com\",
  \"subject\": \"repo:<owner>@$ownerId/<repo>@$repoId:environment:fabric-drift\",
  \"audiences\": [\"api://AzureADTokenExchange\"]
}"
```

**5. Repository variables, and permission to open the PR.** Neither ID is a secret with OIDC, so they're variables. The PR step needs **Settings > Actions > General > Allow GitHub Actions to create and approve pull requests**; the repo's default workflow token stays read-only, and only the `propose` job asks for write.

```bash
gh variable set FABRIC_READER_CLIENT_ID --body "$appId"
gh variable set FABRIC_TENANT_ID --body "$(az account show --query tenantId -o tsv)"
gh api -X PUT repos/{owner}/{repo}/actions/permissions/workflow -f default_workflow_permissions=read -F can_approve_pull_request_reviews=true
```

Then run it once by hand with `gh workflow run check-tenant-settings.yml` and check both jobs go green.

Running it from Azure DevOps instead? See [`docs/azure-devops.md`](docs/azure-devops.md) for the Azure Pipelines equivalent of each step.

A scoped-down identity returns a *shorter list* rather than an error, which would read as Microsoft having retired dozens of settings. The script guards against that by failing outright if fewer than 50 settings come back.

**The optional properties aren't valid on every setting.** `enabledSecurityGroups`/`excludedSecurityGroups` only apply where `canSpecifySecurityGroups` is true, and `delegateToWorkspace` only where the setting is delegatable; the update endpoint rejects them elsewhere. The extension builds its request body as a dictionary and omits anything left unset, so *omit the key entirely* rather than passing an empty array or `false`, because those are real values and get sent. `-AsBicepParam` already emits only the properties each setting supports.

Failures now surface the API's response body rather than a bare status code, since a 400 here almost always names the property it objected to.

### Running as yourself instead of the service principal

For local iteration, `extension/FabricAuth.cs` falls back to `AzureCliCredential` (from `Azure.Identity`) whenever `FABRIC_CLIENT_ID`/`FABRIC_CLIENT_SECRET`/`FABRIC_TENANT_ID` aren't set, reusing whatever's already logged in via `az login`. Skip the `$env:FABRIC_*` block above and just make sure you're logged in:

```bash
az login
cd deploy
bicep local-deploy main.bicepparam
```

This runs as your own identity rather than the SP, so none of the tenant-setting allow-listing above is needed if you're already a Fabric Administrator, useful for quickly iterating on the extension itself. It's not a substitute for testing the actual least-privilege SP story this lab is about, just a faster inner loop. The fallback is silent by design: an unset or typo'd `FABRIC_CLIENT_ID`/`SECRET`/`TENANT_ID` doesn't error, it just authenticates as whatever account is logged into the Azure CLI instead, which could be a surprise on a shared machine.

If you run this way with `adminObjectId` set to your own object ID (the natural setup, granting yourself workspace admin), the workspace creates fine but the explicit admin-role grant used to 409 since you're already Admin from creating it, and that exception aborted before domain assignment ever ran. Fixed in `WorkspaceHandler.cs`: a 409 on that specific call is now treated as already-satisfied rather than a failure. Tested end to end via this exact path before this note was written.

`bicep local-deploy` has no state file, so retrying a failed or partial deployment can create duplicate domains/workspaces rather than being idempotent. Fabric domains do reject a duplicate display name outright (`409 Conflict`); workspaces don't, so check what already exists before rerunning after a partial failure.

## Tests

`.github/workflows/validate.yml` runs on every PR and push to `main`, with no credentials:

- Builds the extension and compiles `deploy/main.bicep` and the baseline param file against it.
- Runs the Pester tests in `tests/`:
  - **`baseline.json`** rules: known postures, parents that exist and aren't nested, only the two
    tenant-wide networking settings excluded, every setting in the guidance, every parent in its
    dependency table.
  - **The generator** against a fixture tenant (`tests/fixtures`) with `az` and the Fabric API mocked:
    children of an on parent deploy with a `parent` key, children of an off or undecided one are
    commented out as `DEPENDS ON`, and `-Sanitise` keeps tenant state out.
  - **The checked-in param file** matches `baseline.json` (so an edit that wasn't regenerated fails),
    deploys children only after a parent that is on, and contains no group object IDs.
  - **The compiled template** splits tenant settings into two loops with children depending on the rest,
    and Bicep's reading of the param file matches the tests' own.

### Security tests

`tests/Security.Tests.ps1` runs with the rest, and `.github/workflows/security.yml` adds jobs that also run
weekly, so a new advisory fails the build without a code change:

- **Posture guardrails.** About 30 settings whose loosening is a security decision (`PublishToWeb`, guest
  and external sharing, anonymous app access, custom visual export, the admin APIs and so on) are pinned in
  the test as well as in `baseline.json`. Turning one on, or making an admin API setting tenant-wide, fails
  until the test is changed too, so the PR shows it as a deliberate decision. Also: every deployed on-scoped
  setting has a group, and nothing is delegated to workspace, capacity or domain admins.
- **No tenant data in the repo.** Every tracked file is checked for GUIDs (apart from built-in role IDs and
  placeholders), email addresses outside example domains, JWTs, private keys and client secrets.
- **The drift PR can't leak.** The drift check runs against a mocked tenant whose new setting is on, scoped
  to a named group, delegated and carries a property value; none of that may reach the PR summary or the
  regenerated param file, and the new setting must land as `DECIDE`. A truncated settings list must fail
  rather than propose removals.
- **Workflow trust boundaries.** Every workflow grants nothing by default, pins actions to a full SHA, never
  persists the checkout token and never uses `pull_request_target`. Only a job in the main-only
  `fabric-drift` environment may request an Entra token, and never alongside repository write access.
- **zizmor** `--pedantic` over the workflows (image pinned by digest, offline).
- **Vulnerable NuGet packages**, transitive ones included, fail the build.

Run them locally with `Invoke-Pester tests` (needs the `powershell-yaml` module). The compiled-template tests skip unless `BICEP_BUILD_DIR`
points at the `bicep build` and `bicep build-params` output, as the workflow sets up.

## Licence

[MIT](LICENSE)
