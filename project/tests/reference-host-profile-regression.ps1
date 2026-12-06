# Verify the actual profile/native-process boundary without a network or
# provisioning credentials. The real resolver has its own devflow tests.
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
. (Join-Path $root ".kinotch/scripts/path-containment.ps1")
. (Join-Path $root "project/src/reference-snapshot.ps1")
# In a real Git checkout the template's canonical blob must match the
# repository text attributes. A CRLF blob written through the Contents API
# otherwise makes a fresh checkout dirty, even though the cmd text is correct.
if ($env:GITHUB_ACTIONS -eq "true") {
    $gitForEol = (Get-Command git -CommandType Application | Select-Object -First 1).Source
    $entry = @(& $gitForEol -C $root ls-files --eol -- project/templates/reference/knt.cmd)
    if ($LASTEXITCODE -ne 0 -or $entry.Count -ne 1 -or
        $entry[0] -cnotmatch '\Ai/lf\s+w/crlf\s+attr/text eol=crlf\s+project/templates/reference/knt\.cmd\z') {
        throw "Reference cmd template must have an LF Git blob and CRLF checkout: $($entry -join '; ')"
    }
    Write-Host "[PASS] Reference cmd template canonical Git/checkout line endings"
}
$python = Get-Command python -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
if (-not $python) { $python = Get-Command python3 -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1 }
if (-not $python) {
    if ($env:GITHUB_ACTIONS -eq "true") { throw "Reference host profile CI requires Python" }
    Write-Host "[SKIP] Reference host profile: Python not installed (not required for ordinary Base use)"
    exit 0
}
$git = (Get-Command git -CommandType Application | Select-Object -First 1).Source
$temp = Join-Path ([IO.Path]::GetTempPath()) ("knt-profile-" + [guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Path (Join-Path $temp "devflow-source/tools") -Force | Out-Null
try {
    $profilePath = Join-Path $temp "reference-host-profile.ps1"
    Copy-Item -LiteralPath (Join-Path $root "project/templates/reference-host/reference-host-profile.ps1") -Destination $profilePath
    $configPath = Join-Path $temp "reference-host-config.json"
    $digest = "a" * 64
    $config = [ordered]@{git_executable=$git;python_executable=$python.Source;channel="fixture";policy_revision=$digest}
    function Write-ProfileConfig { [IO.File]::WriteAllText($configPath,($config | ConvertTo-Json -Compress),(New-Object System.Text.UTF8Encoding($false))) }
    function Assert-ProfileRejected([scriptblock]$action) {
        $rejected = $false
        try { & $action | Out-Null } catch { $rejected = $true }
        if (-not $rejected) { throw "Expected profile rejection" }
    }
    Write-ProfileConfig
    [IO.File]::WriteAllText((Join-Path $temp "reference-host-policy.toml"),"# fixture transport only")
    $stub = @'
import json, sys
from pathlib import Path
assert sys.flags.isolated and sys.dont_write_bytecode
args = dict(zip(sys.argv[1::2], sys.argv[2::2]))
assert set(args) in (
    {"--host-policy", "--approved-digest", "--repository", "--channel", "--policy-revision"},
    {"--host-policy", "--approved-digest", "--repository", "--channel", "--policy-revision", "--pin"},
)
assert Path(args["--host-policy"]) == Path(__file__).resolve().parents[2] / "reference-host-policy.toml"
assert args["--approved-digest"] == args["--policy-revision"] == "a" * 64
assert args["--channel"] == "fixture"
if args["--repository"] == "fixture/denied":
    print("fixture failure", file=sys.stderr)
    sys.exit(1)
if args["--repository"] == "fixture/bad":
    print('{"status":"BLOCKED","mode":"CURRENT"}')
    sys.exit(0)
assert args["--repository"] == "fixture/base"
assert args.get("--pin", "b" * 40) == "b" * 40
print(json.dumps({"status":"RESOLVED","repository":"fixture/base","repository_id":1,
                  "channel":"fixture","policy_revision":"a"*64,"commit":"b"*40,"mode":"CURRENT"}))
'@
    [IO.File]::WriteAllText((Join-Path $temp "devflow-source/tools/reference_host_policy.py"),$stub,(New-Object System.Text.UTF8Encoding($false)))
    $profile = & $profilePath
    if ($profile.Contains("TrustedVerifyContent")) { throw "Missing Verify should not disable ordinary host use" }
    $decision = & $profile.ResolveApproved "fixture/base" "fixture" $digest ""
    if ($decision.commit -cne ("b"*40)) { throw "Unpinned resolution mismatch" }
    $decision = & $profile.ResolveApproved "fixture/base" "fixture" $digest ("b"*40)
    if ($decision.mode -cne "CURRENT") { throw "Pinned resolution mismatch" }
    Assert-ProfileRejected { & $profile.ResolveApproved "fixture/base" "other" $digest "" }
    Assert-ProfileRejected { & $profile.ResolveApproved "fixture/base" "fixture" ("c"*64) "" }
    Assert-ProfileRejected { & $profile.ResolveApproved "fixture/denied" "fixture" $digest "" }
    Assert-ProfileRejected { & $profile.ResolveApproved "fixture/bad" "fixture" $digest "" }
    [IO.File]::WriteAllText((Join-Path $temp "verify.yml"),"# trusted Verify fixture")
    $withVerify = & $profilePath
    if ($withVerify.TrustedVerifyContent -cne "# trusted Verify fixture") { throw "Trusted Verify mismatch" }
    # Windows PS5.1 Get-Content -Raw carries PSPath/PSDrive metadata.
    # Exercise the actual ten-path producer and shallow wire serialization,
    # which must keep every value a string without any filesystem metadata.
    . (Join-Path $root "project/src/reference-router.ps1")
    $seedScratch = Join-Path $temp "seed-scratch"
    New-Item -ItemType Directory -Path $seedScratch | Out-Null
    $manifest = [IO.File]::ReadAllText((Join-Path $root ".kinotch/tests/fixtures/valid-minimal/project.json"),[Text.Encoding]::UTF8) | ConvertFrom-Json
    $manifest.paths.PSObject.Properties.Remove("source")
    $manifest.paths.PSObject.Properties.Remove("tests")
    $manifest.paths | Add-Member -NotePropertyName defaults -NotePropertyValue "defaults.json" -Force
    $manifestJson = $manifest | ConvertTo-Json -Depth 20
    $seed = Get-KntReferenceProjectSeed -SnapshotRoot $root -Commit ("b"*40) -Mode CURRENT -ScratchRoot $seedScratch -PowerShellExecutable (Get-Process -Id $PID).Path -ManifestJson $manifestJson -DefaultsJson '{"schema_version":1,"packs":{}}' -Specification "# Fixture" -TrustedVerifyContent $withVerify.TrustedVerifyContent
    $wire = (ConvertTo-Json -InputObject $seed.files -Depth 2 -Compress) | ConvertFrom-Json
    if (@($wire.PSObject.Properties).Count -ne 10) { throw "Seed wire path count mismatch" }
    foreach ($property in $wire.PSObject.Properties) {
        if ($property.Value -isnot [string] -or $property.Value -cne $seed.files[$property.Name]) { throw "Seed wire must contain plain strings: $($property.Name)" }
    }
    if (@(Get-ChildItem -LiteralPath $seedScratch -Force).Count -ne 0) { throw "Seed stage leaked" }
    $config["consumer_override"]="forbidden"
    Write-ProfileConfig
    Assert-ProfileRejected { & $profilePath }
    $config.Remove("consumer_override")
    $config.policy_revision="invalid"
    Write-ProfileConfig
    Assert-ProfileRejected { & $profilePath }
    $config.policy_revision=$digest
    Write-ProfileConfig
    Remove-Item -LiteralPath (Join-Path $temp "reference-host-policy.toml")
    Assert-ProfileRejected { & $profilePath }
    Write-Host "[PASS] Reference host profile: fixed resolver, protected material, native arguments, rejection, optional Verify"
} finally { Remove-Item -LiteralPath $temp -Recurse -Force }
