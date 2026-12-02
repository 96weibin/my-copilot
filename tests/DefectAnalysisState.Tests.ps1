$resolver = Join-Path (Split-Path -Parent $PSScriptRoot) 'scripts\Resolve-DefectAnalysisState.ps1'

Describe 'Defect analysis state resolver' {
    It 'isolates projects and creates a valid registry' {
        $a = Join-Path $TestDrive 'project-a'
        $b = Join-Path $TestDrive 'project-b'
        New-Item -ItemType Directory -Path $a, $b | Out-Null
        & git -C $a init --quiet
        & git -C $b init --quiet
        $nested = Join-Path $a 'nested'
        New-Item -ItemType Directory -Path $nested | Out-Null
        $state = Join-Path $TestDrive 'state'
        $pathA = & $resolver -Kind Git -Scope $a -StateRoot $state
        $pathB = & $resolver -Kind Git -Scope $b -StateRoot $state
        $pathA | Should Not Be $pathB
        (Get-Content -LiteralPath $pathA -Raw | ConvertFrom-Json).schemaVersion | Should Be 2
        (& $resolver -Kind Git -Scope $a -StateRoot $state) | Should Be $pathA
        (& $resolver -Kind Git -Scope $nested -StateRoot $state) | Should Be $pathA
    }

    It 'copies valid legacy state, preserves the source and allows global updates' {
        $root = Join-Path $TestDrive 'legacy-project'
        $oldDir = Join-Path $root '.copilot'
        New-Item -ItemType Directory -Path $oldDir -Force | Out-Null
        & git -C $root init --quiet
        $old = Join-Path $oldDir 'defect-analysis-index.json'
        $original = '{"schemaVersion":2,"lastUpdated":"","generatedBy":[],"scopes":{},"defects":{"42":{"id":42}}}'
        [System.IO.File]::WriteAllText($old, $original)
        $state = Join-Path $TestDrive 'migrated-state'
        $target = & $resolver -Kind Git -Scope $root -LegacyRoot $root -StateRoot $state
        (Get-Content -LiteralPath $target -Raw | ConvertFrom-Json).defects.'42'.id | Should Be 42
        [System.IO.File]::ReadAllText($old) | Should Be $original
        [System.IO.File]::WriteAllText($target, '{"schemaVersion":2,"scopes":{},"defects":{"43":{"id":43}}}')
        (& $resolver -Kind Git -Scope $root -LegacyRoot $root -StateRoot $state) | Should Be $target
        (Get-Content -LiteralPath $target -Raw | ConvertFrom-Json).defects.'43'.id | Should Be 43
        [System.IO.File]::WriteAllText($old, '{"schemaVersion":2,"scopes":{},"defects":{"44":{}}}')
        { & $resolver -Kind Git -Scope $root -LegacyRoot $root -StateRoot $state } | Should Throw 'Legacy registry changed'
        (Get-Content -LiteralPath $target -Raw | ConvertFrom-Json).defects.'43'.id | Should Be 43
    }

    It 'rejects conflicting and subsequently changed legacy files' {
        $root = Join-Path $TestDrive 'conflict-project'
        New-Item -ItemType Directory -Path (Join-Path $root '.copilot') -Force | Out-Null
        & git -C $root init --quiet
        $old = Join-Path $root '.copilot\defect-analysis-index.json'
        $state = Join-Path $TestDrive 'conflict-state'
        $target = & $resolver -Kind Git -Scope $root -StateRoot $state
        [System.IO.File]::WriteAllText($old, '{"schemaVersion":2,"scopes":{},"defects":{"42":{}}}')
        { & $resolver -Kind Git -Scope $root -LegacyRoot $root -StateRoot $state } | Should Throw 'registries exist and differ'
        @((Get-Content -LiteralPath $target -Raw | ConvertFrom-Json).defects.PSObject.Properties).Count | Should Be 0
    }

    It 'rejects malformed or unsupported legacy state without creating a registry' {
        $root = Join-Path $TestDrive 'bad-project'
        New-Item -ItemType Directory -Path (Join-Path $root '.copilot') -Force | Out-Null
        & git -C $root init --quiet
        $old = Join-Path $root '.copilot\defect-analysis-index.json'
        $state = Join-Path $TestDrive 'bad-state'
        [System.IO.File]::WriteAllText($old, '{invalid')
        { & $resolver -Kind Git -Scope $root -LegacyRoot $root -StateRoot $state } | Should Throw 'Cannot parse defect registry'
        Test-Path -LiteralPath $state | Should Be $false
        [System.IO.File]::WriteAllText($old, '{"schemaVersion":1,"scopes":{},"defects":{}}')
        { & $resolver -Kind Git -Scope $root -LegacyRoot $root -StateRoot $state } | Should Throw 'Unsupported or invalid defect registry'
        Test-Path -LiteralPath $state | Should Be $false
    }

    It 'uses a stable TFVC server scope and rejects invalid identities' {
        $state = Join-Path $TestDrive 'tfvc-state'
        $first = & $resolver -Kind Tfvc -Scope '$/Collection/Main/Planning' -CollectionUrl 'https://example.test/tfs/main' -StateRoot $state
        $second = & $resolver -Kind Tfvc -Scope '$/collection/main/planning/' -CollectionUrl 'https://example.test/tfs/main/' -StateRoot $state
        $first | Should Be $second
        $other = & $resolver -Kind Tfvc -Scope '$/Collection/Main/Planning' -CollectionUrl 'https://example.test/tfs/other' -StateRoot $state
        $first | Should Not Be $other
        { & $resolver -Kind Tfvc -Scope '$/' -CollectionUrl 'https://example.test/tfs/main' -StateRoot $state } | Should Throw 'TFVC scope must be'
        { & $resolver -Kind Tfvc -Scope '$/Project' -StateRoot $state } | Should Throw 'TFVC collection URL must be'
        { & $resolver -Kind Tfvc -Scope '$/Project' -CollectionUrl 'https://user:pass@example.test/tfs/main' -StateRoot $state } | Should Throw 'TFVC collection URL must be'
        { & $resolver -Kind Git -Scope 'relative' -StateRoot $state } | Should Throw 'Git scope must be'
        { & $resolver -Kind Git -Scope $TestDrive -StateRoot $state } | Should Throw 'Cannot resolve Git repository root'
    }
}
