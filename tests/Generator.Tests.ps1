# get-tenant-settings.ps1 against a fixture tenant, with az and the Fabric API mocked: no tenant, no network.
BeforeAll {
    . (Join-Path $PSScriptRoot 'helpers.ps1')
    $script:Generator = Join-Path $PSScriptRoot '../scripts/get-tenant-settings.ps1'
    $script:FixtureBaseline = Join-Path $PSScriptRoot 'fixtures/baseline.json'
    $script:FixtureTenant = Join-Path $PSScriptRoot 'fixtures/tenant-settings.json'

    # Pester can only mock a command that exists, and az may not be installed where the tests run.
    if (-not (Get-Command az -ErrorAction SilentlyContinue)) {
        function global:az { throw 'az stub: should have been mocked' }
        $script:RemoveAzStub = $true
    }

    function Invoke-Generator {
        param([switch]$Sanitise)
        Mock az { $global:LASTEXITCODE = 0; 'fake-token' }
        # The mock body runs in the generator's scope, so the fixture path is baked in rather than referenced.
        Mock Invoke-RestMethod ([scriptblock]::Create("Get-Content -Raw '$script:FixtureTenant' | ConvertFrom-Json"))
        (& $script:Generator -AsBicepParam -Baseline $script:FixtureBaseline -Sanitise:$Sanitise 3>$null) -join "`n"
    }
}

AfterAll {
    if ($script:RemoveAzStub) { Remove-Item function:global:az }
}

Describe 'get-tenant-settings.ps1 -Baseline' {
    BeforeAll {
        $script:Text = Invoke-Generator -Sanitise
        $script:ByName = @{}
        foreach ($e in ConvertFrom-TenantSettingsParam $Text) { $script:ByName[$e.Name] = $e }
    }

    It 'emits every setting except excluded ones' {
        $ByName.Keys | Sort-Object | Should -Be @('AChildOfOn', 'ChildOfDecide', 'ChildOfOff', 'NewSetting', 'ParentOff',
            'Scoped', 'ScopedChild', 'Undecided', 'WithProperty', 'ZParentOn')
    }

    It 'deploys a child whose parent is on, with a parent key' {
        $e = $ByName['AChildOfOn']
        $e.Commented | Should -BeFalse
        $e.Parent | Should -Be 'ZParentOn'
        $e.Enabled | Should -Be 'false'
    }

    It 'finds the parent wherever it sorts' {
        # AChildOfOn sorts before ZParentOn, so the lookup can't rely on having seen the parent already.
        $ByName['ZParentOn'].Commented | Should -BeFalse
        $ByName['ZParentOn'].Parent | Should -BeNullOrEmpty
    }

    It 'comments out a child whose parent is off, and says why' {
        $e = $ByName['ChildOfOff']
        $e.Commented | Should -BeTrue
        $e.Note | Should -Match '^// DEPENDS ON ParentOff\b'
        $e.Parent | Should -Be 'ParentOff'
    }

    It 'comments out a child whose parent is undecided' {
        $ByName['ChildOfDecide'].Commented | Should -BeTrue
        $ByName['ChildOfDecide'].Note | Should -Match '^// DEPENDS ON Undecided\b'
    }

    It 'deploys a child whose parent is on-scoped' {
        $ByName['ScopedChild'].Commented | Should -BeFalse
        $ByName['ScopedChild'].Parent | Should -Be 'Scoped'
    }

    It 'treats a setting missing from the posture map as DECIDE' {
        $ByName['NewSetting'].Commented | Should -BeTrue
        $ByName['NewSetting'].Note | Should -Match '^// DECIDE'
    }

    It 'gives on-scoped settings a placeholder group' {
        $ByName['Scoped'].Body | Should -Match "graphId: '<security-group-object-id>'"
    }

    It 'takes property values from the posture map' {
        $ByName['WithProperty'].Body | Should -Match "value: '30'"
    }

    It 'keeps the tenant''s own state out when sanitised' {
        $Text | Should -Not -Match 'real-tenant-group-id|Real tenant group'
        $Text | Should -Not -Match 'Currently:'
        $ByName['ChildOfOff'].Body | Should -Match 'delegateToWorkspace: false'
    }
}
