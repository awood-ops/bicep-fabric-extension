# Running the drift check from Azure DevOps

The repo ships a GitHub Actions workflow (`.github/workflows/check-tenant-settings.yml`), which is the
tested path. These notes map it onto Azure Pipelines for teams whose repos and pipelines live in Azure
DevOps. The script, `scripts/check-tenant-settings-drift.ps1`, is the same either way: it exits 0 when
clean, 1 when something moved, and anything else when the check itself broke.

**Status: notes, not yet run end to end.** The Fabric and Entra parts are identical to the GitHub
setup and are tested; the pipeline YAML below is written against the documented task behaviour but has
not been run against a live organisation. Treat the first run as the test.

## What stays the same

Steps 1 and 2 of the README's *One-time setup* carry over unchanged: a dedicated app registration
with no API permissions and no secret, in its own group, and that group (only) allow-listed on
`AllowServicePrincipalsUseReadAdminAPIs`. You can reuse the same app registration for both platforms;
each platform just needs its own federated credential.

## What changes

| GitHub Actions | Azure Pipelines equivalent |
| --- | --- |
| `azure/login` with OIDC | An **Azure Resource Manager** service connection, *App registration (manual)*, credential *Workload identity federation*, used through `AzureCLI@2` |
| Federated subject `repo:<owner>@<id>/<repo>@<id>:environment:fabric-drift` | Whatever the service connection shows under **Issuer** and **Subject identifier**: copy both into a federated credential on the app (*Other issuer*, *Explicit subject identifier*). New connections use the Entra issuer; the old `vstoken.dev.azure.com` issuer retires on 1 July 2027 |
| `fabric-drift` environment that only `main` can use | On the service connection: **Approvals and checks > Branch control**, allowed branches `refs/heads/main`, with *Verify branch protection* ticked. Under **Security**, leave *Grant access permission to all pipelines* off and authorise this one pipeline |
| Per-job `permissions:` | Azure Pipelines has no per-job token scopes: `System.AccessToken` carries the build service identity's permissions in every job. It is only handed to a script when you map it in `env:`, so map it in the `propose` job and nowhere else |
| `contents: write` + `pull-requests: write` | Grant the project's build service identity **Contribute**, **Create branch** and **Contribute to pull requests** on this repository only, and leave **Bypass policies** denied |
| "Allow GitHub Actions to create and approve PRs" | Nothing to switch on. To stop the pipeline approving its own PR, give `main` a *Minimum number of reviewers* policy with *Prohibit the most recent pusher from approving their own changes* |
| Third-party actions pinned by SHA | Only Microsoft's built-in tasks (`AzureCLI@2`) and plain scripts are used. Built-in tasks can only be pinned to a major version, so avoid Marketplace tasks here |
| `zizmor` template-injection rule | Same risk: `$(var)` macros are pasted into script text before it runs. Pass values through `env:` instead |
| `GITHUB_TOKEN` stays read-only by default | Organisation/project settings: turn on *Limit job authorization scope to current project* and *Protect access to repositories in YAML pipelines* |

**The subscription quirk.** An Azure Resource Manager service connection must name a subscription
or management group, and `AzureCLI@2` selects that subscription after signing in. The Fabric admin
API needs no Azure RBAC at all, so the identity normally has none, which can make the task fail with
*subscription not found*. If that happens, give the identity **Reader on one empty resource group**
in the named subscription: enough for the subscription to be visible, and nothing worth reading.

## Pipeline

Save as `.azuredevops/check-tenant-settings.yml` (any path works) and create the pipeline from it.
Replace `fabric-tenant-settings-reader` with your service connection's name.

```yaml
trigger: none
pr: none

schedules:
  - cron: '0 8 * * 1'          # Mondays 08:00 UTC
    displayName: Weekly tenant settings drift check
    branches:
      include: [main]
    always: true               # run even when nothing was committed

variables:
  driftBranch: chore/tenant-settings-drift

jobs:
  # Talks to the tenant. System.AccessToken is never mapped here, so the task holding the Entra
  # token has no way to write to the repo.
  - job: check
    pool:
      vmImage: ubuntu-latest
    steps:
      - checkout: self
        persistCredentials: false

      - task: AzureCLI@2
        name: drift
        displayName: Check for tenant setting drift
        inputs:
          azureSubscription: fabric-tenant-settings-reader
          scriptType: pscore
          scriptLocation: inlineScript
          inlineScript: |
            ./scripts/check-tenant-settings-drift.ps1
            $code = $LASTEXITCODE
            Write-Host "##vso[task.setvariable variable=exitCode;isOutput=true]$code"
            # 0 clean, 1 drift; anything else means the check broke, so fail loudly.
            if ($code -notin 0, 1) { exit $code }
            exit 0

      # Drift with no file to change (a retired setting still in baseline.json) needs a hand edit,
      # so warn rather than open an empty PR.
      - pwsh: |
          git add -A
          git diff --cached --quiet
          if ($LASTEXITCODE -eq 0) {
            Write-Host "##vso[task.logissue type=warning]Drift found but no generated file changed. Update scripts/baseline.json by hand."
            Write-Host "##vso[task.setvariable variable=hasChanges;isOutput=true]false"
            exit 0
          }
          git diff --cached --binary > drift.patch
          New-Item -ItemType Directory drift | Out-Null
          Move-Item drift.patch, drift-summary.md drift/
          Write-Host "##vso[task.setvariable variable=hasChanges;isOutput=true]true"
        name: package
        displayName: Package changes
        condition: eq(variables['drift.exitCode'], '1')

      - publish: drift
        artifact: drift
        condition: eq(variables['package.hasChanges'], 'true')

  # Writes to the repo. Never talks to the tenant.
  - job: propose
    dependsOn: check
    condition: eq(dependencies.check.outputs['package.hasChanges'], 'true')
    pool:
      vmImage: ubuntu-latest
    steps:
      - checkout: self
        persistCredentials: false

      - download: current
        artifact: drift

      - bash: |
          set -euo pipefail
          patch="$PIPELINE_WORKSPACE/drift/drift.patch"
          summary="$PIPELINE_WORKSPACE/drift/drift-summary.md"

          git switch -c "$DRIFT_BRANCH"
          git apply --index "$patch"
          git -c user.name='Drift check' -c user.email='drift-check@invalid' \
            commit -m 'chore: regenerate tenant settings baseline'
          git -c http.extraheader="AUTHORIZATION: bearer $SYSTEM_ACCESSTOKEN" \
            push --force origin "$DRIFT_BRANCH"

          # Azure DevOps caps PR descriptions at 4,000 characters.
          body="$(head -c 3900 "$summary")"
          export AZURE_DEVOPS_EXT_PAT="$SYSTEM_ACCESSTOKEN"
          az devops configure --defaults organization="$ORG" project="$PROJECT"
          existing=$(az repos pr list --repository "$REPO" --source-branch "$DRIFT_BRANCH" \
            --status active --query '[0].pullRequestId' -o tsv)
          if [ -n "$existing" ]; then
            az repos pr update --id "$existing" --description "$body" -o none
          else
            az repos pr create --repository "$REPO" --source-branch "$DRIFT_BRANCH" \
              --target-branch main --title 'chore: Fabric tenant settings drift' \
              --description "$body" -o none
          fi
        displayName: Open or update the drift pull request
        env:
          SYSTEM_ACCESSTOKEN: $(System.AccessToken)   # mapped here only
          DRIFT_BRANCH: $(driftBranch)
          ORG: $(System.CollectionUri)
          PROJECT: $(System.TeamProject)
          REPO: $(Build.Repository.Name)
```

## First run

1. Create the service connection as a draft, copy its **Issuer** and **Subject identifier** into a
   federated credential on the app registration, then **Finish setup** and **Verify and save**.
2. Add the Branch control check and authorise only this pipeline.
3. Grant the build service identity the three repository permissions above.
4. Run the pipeline by hand from `main`. Expect `check` to go green and, on a tenant that has moved
   since the baseline, `propose` to open a PR whose description lists Microsoft metadata only.
5. Run it from any other branch and confirm the Branch control check rejects it before the job starts.

**If runs are slow, look at the queue first.** An organisation with a single parallel job runs `check`
and `propose`, and any other pipeline, one after another, so most of a slow run is usually time spent
waiting for an agent rather than Fabric API limits. Compare queue time with run time in the job logs
before tuning anything else.
