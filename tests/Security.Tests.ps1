# Security tests. Three things a careless PR could break without any other test noticing:
#
#   1. The posture: a handful of settings whose loosening is a security decision, not a tidy-up. They're
#      listed here as well as in baseline.json, so loosening one takes a deliberate edit to this file too.
#   2. Tenant data staying out of this public repo: committed files, the drift PR summary, and the
#      generated param file.
#   3. The workflows' trust boundaries: who can get a tenant token, and what every job may do.
BeforeDiscovery {
    $script:MustBeOff = @(
        'PublishToWeb'                                    # anonymous public access to report data
        'ShareLinkToEntireOrg'                            # org-wide links defeat item-level least privilege
        'ExternalDatasetSharingTenant'                    # data leaves the tenant's control plane
        'ElevatedGuestsTenant'                            # guests browse what exists, not what they were given
        'AllowGuestLookup'                                # guests in people pickers, accidental sharing
        'EmailSubscriptionsToB2BUsers'                    # recurring delivery to external identities
        'EmailSubscriptionsToExternalUsers'               # delivery to ungoverned addresses
        'AllowCVToExportDataToFileTenant'                 # custom visuals bypass export controls
        'AllowCVAuthenticationTenant'                     # Entra tokens to third-party visual code
        'WebContentTilesTenant'                           # arbitrary web content on dashboards
        'InstallNonvalidatedTemplateApps'                 # unvalidated packages that create workspaces
        'ThirdPartyPrivateWorkloads'                      # unvalidated workloads with token access
        'EnableAnonymousDataAccessForFabricApps'          # unauthenticated queries over your data
        'AllowAnonymousAccessForStaticHostedFabricApps'   # public app frontends
        'GitIntegrationSensitivityLabelsTenantSwitch'     # labelled content into Git, labels don't follow
        'AllowNonEntraADAuthInEventStream'                # key-based auth on Eventstream endpoints
        'ODSPRefreshEnforcementTenantAllowAutomaticUpdate'  # unreviewed new data connections
        'UsageMetricsTrackUserLevelInfo'                  # viewers' identities to every content creator
        'AllowSendAOAIDataToOtherRegions'                 # AI data out of the compliance boundary
        'AllowStoreAOAIDataInOtherRegions'
        'AllowServicePrincipalsCreateAndUseProfiles'
    )
    $script:MustBeOn = @(
        'BlockResourceKeyAuthentication'                  # removes a shared-secret auth path
        'CertifiedCustomVisualsTenant'                    # visuals that can't call external services
        'BlockProtectedLabelSharingToEntireOrg'
        'EnforceStrictCspForStaticHostedFabricApps'
        'ASShareableCloudConnectionBindingSecurityModeTenant'
    )
    # Never on for the whole organisation. The admin API settings grant read or write over the entire tenant.
    $script:MustBeScoped = @(
        'AllowServicePrincipalsUseReadAdminAPIs'
        'AllowServicePrincipalsUseWriteAdminAPIs'
        'ServicePrincipalAccessGlobalAPIs'
        'ServicePrincipalAccessPermissionAPIs'
        'CreateAppWorkspaces'
        'ExportToCsv'
        'ExportToExcelSetting'
        'LiveConnection'
        'EnableAOAI'
    )
    $script:Workflows = Get-ChildItem (Join-Path $PSScriptRoot '../.github/workflows') -Filter *.yml |
        ForEach-Object { @{ Name = $_.Name; Path = $_.FullName } }
}

BeforeAll {
    . (Join-Path $PSScriptRoot 'helpers.ps1')
    $root = Resolve-Path (Join-Path $PSScriptRoot '..')
    $map = Get-Content (Join-Path $root 'scripts/baseline.json') -Raw | ConvertFrom-Json
    $script:Postures = @{}
    foreach ($p in $map.PSObject.Properties | Where-Object Name -ne '$comment') { $script:Postures[$p.Name] = Get-PostureEntry $p.Value }

    $script:ParamText = Get-Content (Join-Path $root 'deploy/tenant-settings.baseline.bicepparam') -Raw
    $script:ParamByName = @{}
    foreach ($e in ConvertFrom-TenantSettingsParam $ParamText) { $script:ParamByName[$e.Name] = $e }

    $script:Guid = '[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}'
}

Describe 'Posture guardrails' {
    It '<_> stays off' -ForEach $MustBeOff {
        $Postures[$_].Posture | Should -Be 'off' -Because 'loosening it is a security decision; change this test with it'
        $e = $ParamByName[$_]
        # Off, or not deployed because its parent is off (which Fabric treats as off).
        if (-not $e.Commented) { $e.Enabled | Should -Be 'false' }
        else { $e.Note | Should -Match '^// DEPENDS ON' }
    }

    It '<_> stays on' -ForEach $MustBeOn {
        $Postures[$_].Posture | Should -Be 'on'
    }

    It '<_> is never on for the whole organisation' -ForEach $MustBeScoped {
        $Postures[$_].Posture | Should -BeIn 'on-scoped', 'off'
    }

    It 'gives every deployed on-scoped setting a group, and no exclusions' {
        $bad = $ParamByName.Values | Where-Object { -not $_.Commented -and $Postures[$_.Name].Posture -eq 'on-scoped' } |
            Where-Object { $_.Body -notmatch 'enabledSecurityGroups: \[' -or $_.Body -match 'excludedSecurityGroups' } |
            ForEach-Object Name
        $bad | Should -BeNullOrEmpty
    }

    It 'delegates nothing to workspace, capacity or domain admins' {
        # Delegation lets those admins override the tenant setting, which should be a deliberate act per setting.
        $bad = $ParamByName.Values | Where-Object { -not $_.Commented -and $_.Body -match 'delegateTo\w+: true' } | ForEach-Object Name
        $bad | Should -BeNullOrEmpty
    }
}

Describe 'No tenant data in the repository' {
    BeforeAll {
        Push-Location (Join-Path $PSScriptRoot '..')
        $script:Files = @(git ls-files | Where-Object { $_ -notmatch '\.(png|jpe?g|gif|ico|pdf)$' -and (Test-Path $_ -PathType Leaf) })
        Pop-Location
        $script:RepoRoot = Join-Path $PSScriptRoot '..'
        # GUIDs that are public, not tenant data: Azure built-in role definitions, and obvious placeholders.
        $script:AllowedGuids = @(
            '4633458b-17de-408a-b874-0445c86b69e6'   # Key Vault Secrets User built-in role
        )
    }

    It 'contains no GUIDs other than built-in role IDs and placeholders' {
        $found = foreach ($f in $Files) {
            foreach ($m in [regex]::Matches((Get-Content (Join-Path $RepoRoot $f) -Raw), $Guid)) {
                $g = $m.Value.ToLowerInvariant()
                # Placeholders: mostly zeros (24 or more of 32 digits) or at most two distinct characters.
                # A real, randomly generated ID essentially never looks like either.
                $digits = $g -replace '-', ''
                $placeholder = ($digits -replace '[^0]', '').Length -ge 24 -or @($digits.ToCharArray() | Select-Object -Unique).Count -le 2
                if ($g -notin $AllowedGuids -and -not $placeholder) { "${f}: $g" }
            }
        }
        $found | Should -BeNullOrEmpty -Because 'object, tenant and app IDs are tenant data; use placeholders'
    }

    It 'contains no email addresses outside example domains' {
        $found = foreach ($f in $Files) {
            foreach ($m in [regex]::Matches((Get-Content (Join-Path $RepoRoot $f) -Raw), '[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)*\.[A-Za-z]{2,}')) {
                if ($m.Value -notmatch '@(example\.(com|org)|your-domain|users\.noreply\.github\.com|anthropic\.com)$') { "${f}: $($m.Value)" }
            }
        }
        $found | Should -BeNullOrEmpty
    }

    It 'contains no tokens or private keys' {
        $found = foreach ($f in $Files) {
            $text = Get-Content (Join-Path $RepoRoot $f) -Raw
            if ($text -match 'eyJ[A-Za-z0-9_-]{10,}\.eyJ[A-Za-z0-9_-]{10,}\.') { "${f}: JWT" }
            if ($text -match '-----BEGIN [A-Z ]*PRIVATE KEY-----') { "${f}: private key" }
            if ($text -match '(?i)client_?secret\s*[:=]\s*[''"][^''"<$]{8,}') { "${f}: client secret" }
        }
        $found | Should -BeNullOrEmpty
    }
}

Describe 'Drift check output' {
    BeforeAll {
        # Pester can only mock a command that exists.
        if (-not (Get-Command az -ErrorAction SilentlyContinue)) {
            function global:az { throw 'az stub: should have been mocked' }
            $script:RemoveAzStub = $true
        }
        $script:Work = Join-Path ([System.IO.Path]::GetTempPath()) ([guid]::NewGuid())
        New-Item -ItemType Directory $Work | Out-Null

        # A tenant with enough settings to pass the truncation guard, one of them new, on, scoped to a real-looking
        # group, delegated and carrying a property value: everything the public summary must not repeat.
        $secretGroup = [guid]::NewGuid().ToString()   # random, so no ID-shaped literal sits in the repo
        $settings = @(1..60 | ForEach-Object {
            [pscustomobject]@{ settingName = "Known$_"; title = "Known $_"; enabled = $true; canSpecifySecurityGroups = $false; tenantSettingGroup = 'Test' }
        })
        $settings += [pscustomobject]@{
            settingName = 'BrandNewSetting'; title = 'A brand new setting'; enabled = $true; canSpecifySecurityGroups = $true
            tenantSettingGroup = 'Test'; delegateToWorkspace = $true
            enabledSecurityGroups = @([pscustomobject]@{ graphId = $secretGroup; name = 'Finance Secret Squirrels' })
            properties = @([pscustomobject]@{ name = 'Url'; value = 'https://intranet.contoso.internal/private'; type = 'Url' })
        }
        $tenant = [pscustomobject]@{ tenantSettings = $settings }
        $tenant | ConvertTo-Json -Depth 10 | Set-Content (Join-Path $Work 'tenant.json')

        $baseline = [ordered]@{ '$comment' = @('fixture') }
        1..60 | ForEach-Object { $baseline["Known$_"] = 'on' }
        $baseline['RetiredSetting'] = 'off'
        $baseline | ConvertTo-Json | Set-Content (Join-Path $Work 'baseline.json')

        $script:Secrets = @($secretGroup, 'Finance Secret Squirrels', 'intranet.contoso.internal')

        function Invoke-DriftCheck {
            param([string]$TenantFile)
            Mock az { $global:LASTEXITCODE = 0; 'fake-token' }
            Mock Invoke-RestMethod ([scriptblock]::Create("Get-Content -Raw '$TenantFile' | ConvertFrom-Json"))
            Mock Write-Host {}
            & (Join-Path $PSScriptRoot '../scripts/check-tenant-settings-drift.ps1') `
                -BaselinePath (Join-Path $Work 'baseline.json') -ParamPath (Join-Path $Work 'out.bicepparam') `
                -SummaryPath (Join-Path $Work 'summary.md') 3>$null
        }
    }

    AfterAll {
        Remove-Item $Work -Recurse -Force -ErrorAction SilentlyContinue
        if ($script:RemoveAzStub) { Remove-Item function:global:az }
    }

    It 'reports new and retired settings in the PR summary' {
        Invoke-DriftCheck -TenantFile (Join-Path $Work 'tenant.json')
        $LASTEXITCODE | Should -Be 1
        $summary = Get-Content (Join-Path $Work 'summary.md') -Raw
        $summary | Should -Match 'BrandNewSetting'
        $summary | Should -Match 'RetiredSetting'
    }

    It 'keeps the tenant''s values, groups and properties out of the PR summary' {
        $summary = Get-Content (Join-Path $Work 'summary.md') -Raw
        foreach ($s in $Secrets) { $summary | Should -Not -Match ([regex]::Escape($s)) }
        $summary | Should -Not -Match '(?i)currently|enabled: true'
    }

    It 'keeps them out of the regenerated param file too, and never enables the new setting' {
        $param = Get-Content (Join-Path $Work 'out.bicepparam') -Raw
        foreach ($s in $Secrets) { $param | Should -Not -Match ([regex]::Escape($s)) }
        $new = ConvertFrom-TenantSettingsParam $param | Where-Object Name -eq 'BrandNewSetting'
        $new.Commented | Should -BeTrue
        $new.Note | Should -Match '^// DECIDE'
    }

    It 'refuses a truncated settings list rather than proposing to remove settings' {
        $short = [pscustomobject]@{ tenantSettings = @(1..10 | ForEach-Object { [pscustomobject]@{ settingName = "Known$_"; title = 'x'; enabled = $true } }) }
        $short | ConvertTo-Json -Depth 5 | Set-Content (Join-Path $Work 'short.json')
        { Invoke-DriftCheck -TenantFile (Join-Path $Work 'short.json') } | Should -Throw '*under-permissioned*'
    }
}

Describe 'Workflow <Name>' -ForEach $Workflows {
    BeforeAll {
        Import-Module powershell-yaml
        $script:Wf = Get-Content $Path -Raw | ConvertFrom-Yaml -Ordered
        $script:Jobs = @($Wf.jobs.GetEnumerator() | ForEach-Object { @{ Id = $_.Key; Def = $_.Value } })
        $script:Steps = @($Jobs | ForEach-Object { $_.Def.steps } | Where-Object { $_ })
    }

    It 'grants nothing by default' {
        $Wf.Contains('permissions') | Should -BeTrue
        @($Wf.permissions.Keys).Count | Should -Be 0
    }

    It 'pins every action to a full commit SHA' {
        $bad = $Steps | Where-Object { $_.uses -and $_.uses -notmatch '^\./' -and $_.uses -notmatch '@[0-9a-f]{40}$' } | ForEach-Object { $_.uses }
        $bad | Should -BeNullOrEmpty
    }

    It 'never leaves the checkout token on disk' {
        $bad = $Steps | Where-Object { $_.uses -like 'actions/checkout@*' -and "$($_.with.'persist-credentials')" -ne 'False' }
        $bad | Should -BeNullOrEmpty
    }

    It 'only lets a job get an Entra token inside the main-only fabric-drift environment' {
        # The federated credential trusts that environment's subject, and the environment only deploys from main.
        $bad = $Jobs | Where-Object { $_.Def.permissions -and $_.Def.permissions.'id-token' -eq 'write' -and $_.Def.environment -ne 'fabric-drift' } |
            ForEach-Object Id
        $bad | Should -BeNullOrEmpty
    }

    It 'never combines a tenant token with write access to the repository' {
        $bad = $Jobs | Where-Object {
            $p = $_.Def.permissions
            $p -and $p.'id-token' -eq 'write' -and @($p.Keys | Where-Object { $_ -ne 'id-token' -and $p[$_] -eq 'write' }).Count -gt 0
        } | ForEach-Object Id
        $bad | Should -BeNullOrEmpty
    }

    It 'never runs on pull_request_target' {
        $triggers = if ($Wf.on -is [string]) { @($Wf.on) } else { @($Wf.on.Keys) }
        $triggers | Should -Not -Contain 'pull_request_target'
    }
}
