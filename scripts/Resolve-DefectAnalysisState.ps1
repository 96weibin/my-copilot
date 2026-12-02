[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [ValidateSet('Git', 'Tfvc')]
    [string]$Kind,

    [Parameter(Mandatory = $true)]
    [string]$Scope,

    [string]$CollectionUrl,
    [string]$LegacyRoot,
    [string]$StateRoot = (Join-Path $HOME '.copilot\runtime-state\defect-analysis')
)

$ErrorActionPreference = 'Stop'

if ($Kind -eq 'Git') {
    if (-not [System.IO.Path]::IsPathRooted($Scope) -or -not (Test-Path -LiteralPath $Scope -PathType Container)) {
        throw 'Git scope must be the existing absolute repository root.'
    }
    try {
        $gitRoot = @(& git -C $Scope rev-parse --show-toplevel 2>&1)
    } catch {
        throw "Cannot resolve Git repository root for '$Scope': $($_.Exception.Message)"
    }
    if ($LASTEXITCODE -ne 0 -or $gitRoot.Count -ne 1) {
        throw "Cannot resolve Git repository root for '$Scope'."
    }
    $identity = 'git:' + [System.IO.Path]::GetFullPath([string]$gitRoot[0]).TrimEnd('\', '/').ToLowerInvariant()
} else {
    $normalizedScope = $Scope.Replace('\', '/').TrimEnd('/')
    if (-not $normalizedScope.StartsWith('$/') -or $normalizedScope.Length -le 2) {
        throw 'TFVC scope must be a non-root server path beginning with $/.'
    }
    $collection = $null
    if (-not [uri]::TryCreate($CollectionUrl, [System.UriKind]::Absolute, [ref]$collection) -or
        $collection.Scheme -notin @('http', 'https') -or $collection.UserInfo -or
        $collection.Query -or $collection.Fragment) {
        throw 'TFVC collection URL must be an absolute HTTP(S) URL without credentials, query, or fragment.'
    }
    $identity = 'tfvc:' + $collection.AbsoluteUri.TrimEnd('/').ToLowerInvariant() + ':' + $normalizedScope.ToLowerInvariant()
}

$sha = [System.Security.Cryptography.SHA256]::Create()
try {
    $bytes = [System.Text.Encoding]::UTF8.GetBytes($identity)
    $key = ([BitConverter]::ToString($sha.ComputeHash($bytes))).Replace('-', '').ToLowerInvariant()
} finally {
    $sha.Dispose()
}

function Assert-ValidRegistry([string]$Path) {
    try {
        $registry = Get-Content -LiteralPath $Path -Raw | ConvertFrom-Json -ErrorAction Stop
    } catch {
        throw "Cannot parse defect registry '$Path': $($_.Exception.Message)"
    }
    if ($null -eq $registry -or $registry.schemaVersion -ne 2 -or
        $null -eq $registry.scopes -or $null -eq $registry.defects -or
        $registry.scopes -isnot [pscustomobject] -or $registry.defects -isnot [pscustomobject]) {
        throw "Unsupported or invalid defect registry '$Path'; preserve it and ask the user before migrating."
    }
}

function Write-NewFile([string]$Path, [byte[]]$Bytes) {
    $stream = [System.IO.File]::Open($Path, [System.IO.FileMode]::CreateNew, [System.IO.FileAccess]::Write, [System.IO.FileShare]::None)
    try {
        $stream.Write($Bytes, 0, $Bytes.Length)
    } finally {
        $stream.Dispose()
    }
}

$directory = Join-Path $StateRoot $key
$target = Join-Path $directory 'defect-analysis-index.json'
$marker = Join-Path $directory 'legacy-source.sha256'
$legacy = if ($LegacyRoot) { Join-Path $LegacyRoot '.copilot\defect-analysis-index.json' } else { $null }

if ($LegacyRoot -and -not (Test-Path -LiteralPath $LegacyRoot -PathType Container)) {
    throw "Legacy root does not exist: $LegacyRoot"
}
if ($legacy -and (Test-Path -LiteralPath $legacy)) {
    Assert-ValidRegistry $legacy
}
if (Test-Path -LiteralPath $target) {
    Assert-ValidRegistry $target
} elseif (Test-Path -LiteralPath $marker) {
    throw "Migration marker exists without registry '$target'; ask the user before continuing."
}

[void](New-Item -ItemType Directory -Path $directory -Force)
if ($legacy -and (Test-Path -LiteralPath $legacy)) {
    $legacyHash = (Get-FileHash -LiteralPath $legacy -Algorithm SHA256).Hash
    if (Test-Path -LiteralPath $marker) {
        if ((Get-Content -LiteralPath $marker -Raw).Trim() -ne $legacyHash) {
            throw "Legacy registry changed after migration: '$legacy'. Ask the user before continuing."
        }
    } elseif (Test-Path -LiteralPath $target) {
        if ((Get-FileHash -LiteralPath $target -Algorithm SHA256).Hash -ne $legacyHash) {
            throw "Both legacy and global registries exist and differ. Ask the user before continuing."
        }
        Write-NewFile $marker ([System.Text.Encoding]::UTF8.GetBytes($legacyHash))
    } else {
        Write-NewFile $target ([System.IO.File]::ReadAllBytes($legacy))
        Write-NewFile $marker ([System.Text.Encoding]::UTF8.GetBytes($legacyHash))
    }
} elseif (-not (Test-Path -LiteralPath $target)) {
    $empty = '{"schemaVersion":2,"lastUpdated":"","generatedBy":[],"scopes":{},"defects":{}}'
    Write-NewFile $target ([System.Text.Encoding]::UTF8.GetBytes($empty))
}

Write-Output $target
