# Rules for scripts/baseline.json that the generator and main.bicep rely on.
BeforeAll {
    . (Join-Path $PSScriptRoot 'helpers.ps1')
    $raw = Get-Content (Join-Path $PSScriptRoot '../scripts/baseline.json') -Raw
    $map = $raw | ConvertFrom-Json
    $script:Entries = @{}
    foreach ($p in $map.PSObject.Properties | Where-Object Name -ne '$comment') { $script:Entries[$p.Name] = Get-PostureEntry $p.Value }
    $script:Guidance = Get-Content (Join-Path $PSScriptRoot '../docs/tenant-settings-guidance.md') -Raw
}

Describe 'baseline.json' {
    It 'gives every setting a known posture' {
        $bad = $Entries.Keys | Where-Object { $Entries[$_].Posture -notin 'on', 'off', 'on-scoped', 'decide', 'excluded' }
        $bad | Should -BeNullOrEmpty
    }

    It 'uses only posture, properties and parent in the object form' {
        $map = Get-Content (Join-Path $PSScriptRoot '../scripts/baseline.json') -Raw | ConvertFrom-Json
        $bad = foreach ($p in $map.PSObject.Properties | Where-Object { $_.Name -ne '$comment' -and $_.Value -isnot [string] }) {
            $p.Value.PSObject.Properties.Name | Where-Object { $_ -notin 'posture', 'properties', 'parent' } | ForEach-Object { "$($p.Name).$_" }
        }
        $bad | Should -BeNullOrEmpty
    }

    It 'names a parent that exists, is not the setting itself, and has no parent of its own' {
        # main.bicep applies one level of dependency: children wait for every non-child.
        $bad = foreach ($name in $Entries.Keys | Where-Object { $Entries[$_].Parent }) {
            $parent = $Entries[$name].Parent
            if (-not $Entries.ContainsKey($parent)) { "$name -> $parent (not in baseline)" }
            elseif ($parent -eq $name) { "$name -> itself" }
            elseif ($Entries[$parent].Parent) { "$name -> $parent (nested)" }
        }
        $bad | Should -BeNullOrEmpty
    }

    It 'leaves only the two tenant-wide networking settings excluded' {
        ($Entries.Keys | Where-Object { $Entries[$_].Posture -eq 'excluded' } | Sort-Object) |
            Should -Be @('AllowAccessOverPrivateLinks', 'BlockAccessFromPublicNetworks')
    }

    It 'documents every setting in the guidance' {
        $missing = $Entries.Keys | Where-Object { $Guidance -notmatch "``$_``" }
        $missing | Should -BeNullOrEmpty
    }

    It 'lists every parent link in the guidance''s dependency table' {
        $missing = $Entries.Keys | Where-Object { $Entries[$_].Parent } | Where-Object {
            $Guidance -notmatch "(?m)^\| ``$_`` \| ``$($Entries[$_].Parent)`` \|"
        }
        $missing | Should -BeNullOrEmpty
    }
}
