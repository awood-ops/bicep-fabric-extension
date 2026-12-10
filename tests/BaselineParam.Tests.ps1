# The checked-in deploy/tenant-settings.baseline.bicepparam must match scripts/baseline.json. It's generated
# from the live tenant, so this catches a baseline.json edit that wasn't regenerated, and any tenant state
# that leaked into a public file.
BeforeAll {
    . (Join-Path $PSScriptRoot 'helpers.ps1')
    $map = Get-Content (Join-Path $PSScriptRoot '../scripts/baseline.json') -Raw | ConvertFrom-Json
    $script:Postures = @{}
    foreach ($p in $map.PSObject.Properties | Where-Object Name -ne '$comment') { $script:Postures[$p.Name] = Get-PostureEntry $p.Value }

    $script:Text = Get-Content (Join-Path $PSScriptRoot '../deploy/tenant-settings.baseline.bicepparam') -Raw
    $script:Param = @(ConvertFrom-TenantSettingsParam $Text)
    $script:ByName = @{}
    foreach ($e in $Param) { $script:ByName[$e.Name] = $e }
    $script:Active = @($Param | Where-Object { -not $_.Commented })
}

Describe 'tenant-settings.baseline.bicepparam' {
    It 'has one entry per setting' {
        $dupes = $Param | Group-Object Name | Where-Object Count -gt 1 | ForEach-Object Name
        $dupes | Should -BeNullOrEmpty
    }

    It 'has an entry for every setting in baseline.json except excluded ones, and nothing else' {
        $expected = $Postures.Keys | Where-Object { $Postures[$_].Posture -ne 'excluded' } | Sort-Object
        $Param.Name | Sort-Object | Should -Be $expected
    }

    It 'asserts the posture from baseline.json' {
        $bad = foreach ($e in $Active) {
            $want = switch ($Postures[$e.Name].Posture) { 'on' { 'true' } 'on-scoped' { 'true' } 'off' { 'false' } default { 'not deployed' } }
            if ($e.Enabled -ne $want) { "$($e.Name): $($e.Enabled), expected $want" }
        }
        $bad | Should -BeNullOrEmpty
    }

    It 'carries the parent from baseline.json on every entry' {
        $bad = $Param | Where-Object { "$($_.Parent)" -ne "$($Postures[$_.Name].Parent)" } | ForEach-Object Name
        $bad | Should -BeNullOrEmpty
    }

    It 'only deploys a child when its parent is deployed and on' {
        $bad = $Active | Where-Object Parent | Where-Object {
            $p = $ByName[$_.Parent]
            -not $p -or $p.Commented -or $p.Enabled -ne 'true'
        } | ForEach-Object Name
        $bad | Should -BeNullOrEmpty
    }

    It 'deploys every child whose parent is on' {
        $bad = $Param | Where-Object { $_.Parent -and $Postures[$_.Name].Posture -in 'on', 'off', 'on-scoped' -and $Postures[$_.Parent].Posture -in 'on', 'on-scoped' } |
            Where-Object Commented | ForEach-Object Name
        $bad | Should -BeNullOrEmpty
    }

    It 'comments out a child whose parent is not on, marked DEPENDS ON' {
        $bad = $Param | Where-Object { $_.Parent -and $Postures[$_.Name].Posture -ne 'decide' -and $Postures[$_.Parent].Posture -notin 'on', 'on-scoped' } |
            Where-Object { -not $_.Commented -or $_.Note -notmatch '^// DEPENDS ON' } | ForEach-Object Name
        $bad | Should -BeNullOrEmpty
    }

    It 'contains no group object IDs' {
        # Sanitised output carries placeholders only; a GUID here would publish the tenant's configuration.
        $Text | Should -Not -Match '[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}'
    }
}
