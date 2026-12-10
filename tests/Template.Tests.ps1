# The compiled template and parameters, from `bicep build` and `bicep build-params` against the built
# extension. Needs BICEP_BUILD_DIR holding main.json and params.json, which the Validate workflow produces;
# skipped otherwise, so the other tests still run on a machine without .NET and Bicep.
BeforeDiscovery {
    $script:Skip = -not $env:BICEP_BUILD_DIR -or -not (Test-Path (Join-Path "$env:BICEP_BUILD_DIR" 'main.json'))
}

BeforeAll {
    . (Join-Path $PSScriptRoot 'helpers.ps1')
    if ($env:BICEP_BUILD_DIR -and (Test-Path (Join-Path $env:BICEP_BUILD_DIR 'main.json'))) {
        $script:Resources = (Get-Content (Join-Path $env:BICEP_BUILD_DIR 'main.json') -Raw | ConvertFrom-Json).resources
        $script:Settings = @((Get-Content (Join-Path $env:BICEP_BUILD_DIR 'params.json') -Raw | ConvertFrom-Json).parameters.tenantSettings.value)
        $text = Get-Content (Join-Path $PSScriptRoot '../deploy/tenant-settings.baseline.bicepparam') -Raw
        $script:Active = @(ConvertFrom-TenantSettingsParam $text | Where-Object { -not $_.Commented })
    }
}

Describe 'compiled main.bicep' -Skip:$Skip {
    It 'deploys tenant settings in two loops' {
        $Resources.tenantSetting.type | Should -Be 'TenantSetting'
        $Resources.dependentTenantSetting.type | Should -Be 'TenantSetting'
    }

    It 'splits the loops on parent' {
        $Resources.tenantSetting.copy.count | Should -Match "^\[length\(filter\(parameters\('tenantSettings'\), lambda\('t', empty\(coalesce\(tryGet\(lambdaVariables\('t'\), 'parent'\)"
        $Resources.dependentTenantSetting.copy.count | Should -Match "^\[length\(filter\(parameters\('tenantSettings'\), lambda\('t', not\(empty\(coalesce\(tryGet\(lambdaVariables\('t'\), 'parent'\)"
    }

    It 'makes children wait for every other setting, and not the other way round' {
        @($Resources.dependentTenantSetting.dependsOn) | Should -Contain 'tenantSetting'
        $Resources.tenantSetting.dependsOn | Should -BeNullOrEmpty
    }
}

Describe 'compiled tenant-settings.baseline.bicepparam' -Skip:$Skip {
    It 'compiles to the same settings the param file deploys' {
        # Cross-checks the text parser the other tests rely on against Bicep's own reading of the file.
        $Settings.name | Sort-Object | Should -Be ($Active.Name | Sort-Object)
    }

    It 'puts every parent of a deployed child in the first loop' {
        $first = @($Settings | Where-Object { -not $_.parent } | ForEach-Object name)
        $bad = $Settings | Where-Object parent | Where-Object { $_.parent -notin $first } | ForEach-Object name
        $bad | Should -BeNullOrEmpty
    }

    It 'leaves no child in the first loop' {
        # A child deployed alongside its parent would race it and hit DependentTenantSettingUpdateBlocked.
        $children = @($Active | Where-Object Parent | ForEach-Object Name)
        $bad = $Settings | Where-Object { -not $_.parent -and $_.name -in $children } | ForEach-Object name
        $bad | Should -BeNullOrEmpty
    }
}
