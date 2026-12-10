# Shared by the tests: reads a generated tenant settings param file back into objects, one per entry, so
# tests can assert on structure rather than on exact text.
function ConvertFrom-TenantSettingsParam {
    param([Parameter(Mandatory)] [string]$Text)

    # An entry is a `{ ... }` at two spaces of indent, commented out (`// `) or not, optionally preceded by a
    # DECIDE or DEPENDS ON note. Nested group and property objects sit deeper, so they never end an entry.
    $entry = [regex]'(?m)(?<note>^  // (?:DECIDE|DEPENDS ON)[^\n]*\n)?^  (?<c>// )?\{\n(?<body>(?:^  (?:// )?  .*\n)*?)^  (?:// )?\}'
    foreach ($m in $entry.Matches(($Text -replace "`r`n", "`n"))) {
        $body = $m.Groups['body'].Value
        $field = {
            param($Key)
            if ($body -match "(?m)^  (?:// )?  ${Key}: '?([^'\n]*)'?$") { $Matches[1] }
        }
        [pscustomobject]@{
            Name      = & $field 'name'
            Parent    = & $field 'parent'
            Enabled   = & $field 'enabled'
            Commented = $m.Groups['c'].Success
            Note      = $m.Groups['note'].Value.Trim()
            Body      = $body
        }
    }
}

# Normalises a posture map entry (a string, or an object with posture/properties/parent).
function Get-PostureEntry {
    param($Value)
    if ($Value -is [string]) { return [pscustomobject]@{ Posture = $Value; Parent = $null; Properties = $null } }
    [pscustomobject]@{ Posture = $Value.posture; Parent = $Value.parent; Properties = $Value.properties }
}
