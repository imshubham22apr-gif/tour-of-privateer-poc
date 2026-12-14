param(
    [switch]$RunTourDemo,
    [switch]$RunUpstreamE2E,
    [switch]$RunUpstreamUnit,
    [string]$ContentDir = ""
)

$ErrorActionPreference = "Stop"
$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
if (-not $ContentDir) { $ContentDir = $ScriptDir }

function Test-PocContent {
    param([string]$RootDir)

    $HtmlFiles = Get-ChildItem $RootDir -Filter "*.html"
    if ($HtmlFiles.Count -lt 3) {
        Write-Error "Expected at least 3 HTML pages in $RootDir, found $($HtmlFiles.Count)."
        return $false
    }

    # Build a map of file -> set of id="..." anchors
    $AnchorsByFile = @{}
    foreach ($f in $HtmlFiles) {
        $content = Get-Content $f.FullName -Raw
        $ids = [System.Collections.Generic.HashSet[string]]::new()
        foreach ($m in [regex]::Matches($content, '\sid="([^"]+)"')) {
            [void]$ids.Add($m.Groups[1].Value)
        }
        $AnchorsByFile[$f.Name] = $ids
    }

    foreach ($f in $HtmlFiles) {
        $content = Get-Content $f.FullName -Raw
        if ($content -notmatch "<h1[\s>]") {
            Write-Error "Missing <h1> heading in $($f.Name)"
            return $false
        }

        foreach ($m in [regex]::Matches($content, 'href="([^"]+)"')) {
            $target = $m.Groups[1].Value
            if ($target -match "^https?://" -or $target -match "^mailto:") { continue }

            if ($target.StartsWith("#")) {
                $frag = $target.Substring(1)
                if (-not $AnchorsByFile[$f.Name].Contains($frag)) {
                    Write-Error "Broken same-page anchor '#$frag' in $($f.Name)"
                    return $false
                }
                continue
            }

            $parts = $target -split "#", 2
            $relPath = $parts[0]
            $fullPath = Join-Path $RootDir $relPath
            if (-not (Test-Path $fullPath)) {
                Write-Error "Broken local link '$target' in $($f.Name)"
                return $false
            }
            if ($parts.Count -eq 2 -and $parts[1]) {
                $targetFile = Split-Path -Leaf $fullPath
                if ($AnchorsByFile.ContainsKey($targetFile) -and -not $AnchorsByFile[$targetFile].Contains($parts[1])) {
                    Write-Error "Broken cross-page anchor '$target' in $($f.Name)"
                    return $false
                }
            }
        }
    }

    $PinnedPath = Join-Path $RootDir "pinned-sources.json"
    if (-not (Test-Path $PinnedPath)) {
        Write-Error "Missing pinned-sources.json"
        return $false
    }
    $null = Get-Content $PinnedPath -Raw | ConvertFrom-Json

    foreach ($sample in @("sample-catalog.yaml", "sample-config.yml", "sample-config-fail.yml")) {
        $p = Join-Path $RootDir $sample
        if (-not (Test-Path $p) -or (Get-Item $p).Length -eq 0) {
            Write-Error "Missing or empty sample file: $sample"
            return $false
        }
    }

    return $true
}

# Stage 1: POC Content Checks
Write-Output "=== Stage 1: POC Content Checks ==="
if (-not (Test-PocContent -RootDir $ContentDir)) {
    exit 1
}
Write-Output "PASS: Stage 1 POC content checks passed."

# Negative self-test against a broken fixture in temp
$BrokenDir = Join-Path ([System.IO.Path]::GetTempPath()) ("poc-broken-" + [Guid]::NewGuid().ToString("N").Substring(0,8))
try {
    New-Item -ItemType Directory -Force -Path $BrokenDir | Out-Null
    Copy-Item (Join-Path $ScriptDir "*.html") $BrokenDir
    Copy-Item (Join-Path $ScriptDir "pinned-sources.json") $BrokenDir
    Copy-Item (Join-Path $ScriptDir "sample-*.y*ml") $BrokenDir
    '<a href="missing-page.html">broken</a>' | Add-Content (Join-Path $BrokenDir "index.html")
    $oldEA = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    $caughtBroken = -not (Test-PocContent -RootDir $BrokenDir 2>$null)
    $ErrorActionPreference = $oldEA
    if (-not $caughtBroken) {
        Write-Error "Content checker failed to detect broken link in negative self-test."
        exit 1
    }
    Write-Output "PASS: Negative self-test detected broken fixture."
} finally {
    if (Test-Path $BrokenDir) { Remove-Item -Recurse -Force $BrokenDir -ErrorAction SilentlyContinue }
}

if (-not $RunTourDemo -and -not $RunUpstreamE2E -and -not $RunUpstreamUnit) {
    exit 0
}

$GoCmd = Get-Command go -ErrorAction SilentlyContinue
if (-not $GoCmd) {
    Write-Error "go binary not found on PATH; cannot run Go-dependent stages."
    exit 1
}

$Pinned = Get-Content (Join-Path $ScriptDir "pinned-sources.json") -Raw | ConvertFrom-Json
$CacheDir = Join-Path $ScriptDir ".cache"
New-Item -ItemType Directory -Force -Path $CacheDir | Out-Null

function Ensure-PinnedRepo {
    param([string]$Name, [string]$RepoUrl, [string]$Commit)
    $Dest = Join-Path $CacheDir $Name
    if (-not (Test-Path $Dest)) {
        git clone --quiet $RepoUrl $Dest
    }
    $head = git -C $Dest rev-parse HEAD 2>$null
    if ($head -ne $Commit) {
        git -C $Dest checkout --quiet $Commit
    }
    return $Dest
}

$PvtrDir = Ensure-PinnedRepo -Name "pvtr" -RepoUrl $Pinned.sources.pvtr.repository -Commit $Pinned.sources.pvtr.commit
$TplDir = Ensure-PinnedRepo -Name "plugin-generator-templates" -RepoUrl $Pinned.sources.'plugin-generator-templates'.repository -Commit $Pinned.sources.'plugin-generator-templates'.commit

if ($RunTourDemo) {
    Write-Output "=== Stage 2: Tour Demo ==="
    $BinDir = Join-Path $CacheDir "bin"
    New-Item -ItemType Directory -Force -Path $BinDir | Out-Null
    $PvtrExe = Join-Path $BinDir "pvtr.exe"

    Push-Location $PvtrDir
    & go build -o $PvtrExe .
    $buildExit = $LASTEXITCODE
    Pop-Location
    if ($buildExit -ne 0) { Write-Error "pvtr build failed ($buildExit)"; exit $buildExit }

    $GenDir = Join-Path $CacheDir "generated-plugin"
    if (Test-Path $GenDir) { Remove-Item -Recurse -Force $GenDir }
    & $PvtrExe generate-plugin -p (Join-Path $ScriptDir "sample-catalog.yaml") -n local-demo -g local --local-templates $TplDir -o $GenDir
    if ($LASTEXITCODE -ne 0) { Write-Error "generate-plugin failed ($LASTEXITCODE)"; exit $LASTEXITCODE }

    Push-Location $GenDir
    & go test -count=1 ./...
    $testExit = $LASTEXITCODE
    if ($testExit -eq 0) {
        & go build -o (Join-Path $BinDir "local-demo.exe") .
        $testExit = $LASTEXITCODE
    }
    Pop-Location
    if ($testExit -ne 0) { Write-Error "generated plugin test/build failed ($testExit)"; exit $testExit }

    & $PvtrExe install --local (Join-Path $BinDir "local-demo.exe")
    if ($LASTEXITCODE -ne 0) { Write-Error "install --local failed ($LASTEXITCODE)"; exit $LASTEXITCODE }

    $OutDir = Join-Path $CacheDir "output"
    & $PvtrExe run --config (Join-Path $ScriptDir "sample-config.yml") --write-directory $OutDir --output json
    if ($LASTEXITCODE -ne 0) { Write-Error "Expected exit 0 for passing config, got $LASTEXITCODE"; exit 1 }

    $ResultJson = Join-Path $OutDir "local-demo\local-demo.json"
    if (-not (Test-Path $ResultJson)) { Write-Error "Missing result file: $ResultJson"; exit 1 }
    $null = Get-Content $ResultJson -Raw | ConvertFrom-Json
    Write-Output "PASS: Stage 2 Tour Demo passed."
}

if ($RunUpstreamE2E) {
    Write-Output "=== Stage 3a: Upstream TestLocalPlugin E2E ==="
    $env:PVTR_E2E_TEMPLATES = $TplDir
    Push-Location $PvtrDir
    & go test -v -count=1 -run TestLocalPlugin ./test/e2e/...
    $e2eExit = $LASTEXITCODE
    Pop-Location
    if ($e2eExit -ne 0) {
        Write-Error "Upstream TestLocalPlugin failed with exit code $e2eExit."
        exit $e2eExit
    }
    Write-Output "PASS: Upstream TestLocalPlugin passed."
}

if ($RunUpstreamUnit) {
    Write-Output "=== Stage 3b: Upstream pvtr Unit Tests ==="
    Push-Location $PvtrDir
    & go test -count=1 ./cmd/...
    $unitExit = $LASTEXITCODE
    Pop-Location
    if ($unitExit -ne 0) {
        Write-Error "Upstream pvtr ./cmd/... failed with exit code $unitExit (note: TestDoctorCheckWriteDirectory/exists is a known Windows-specific failure if reported)."
        exit $unitExit
    }
    Write-Output "PASS: Upstream pvtr unit tests passed."
}
