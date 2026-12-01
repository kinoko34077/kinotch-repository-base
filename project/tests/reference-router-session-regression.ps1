# B1/B2 integration: both revisions have a valid protected Base index.
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
. (Join-Path $root ".kinotch/scripts/update-base-index.ps1")
. (Join-Path $root "project/src/reference-snapshot.ps1")
. (Join-Path $root "project/src/reference-router.ps1")
. (Join-Path $root "project/src/reference-host.ps1")
$hostExe = (Get-Process -Id $PID).Path
$git = (Get-Command git -CommandType Application | Select-Object -First 1).Source
$temp = Join-Path ([IO.Path]::GetTempPath()) ("kr-" + [guid]::NewGuid().ToString("N"))
$source = Join-Path $temp "src"
$consumer = Join-Path $temp "consumer"
$cache = Join-Path $temp "cache"
$stages = Join-Path $temp "stages"
$template = Join-Path $temp "template"
New-Item -ItemType Directory -Path @($source,$consumer,$cache,$stages,$template) -Force | Out-Null
$saved = @{}
foreach ($v in @(Get-ChildItem Env: | Where-Object {$_.Name -like "GIT_*"})) {$saved[$v.Name]=$v.Value}
function Run-RouterFixtureGit([string]$repo,[string[]]$argv) {
    $lines = @(& $git -C $repo -c user.name=Fixture -c user.email=fixture@example.invalid -c "core.hooksPath=$template" -c core.autocrlf=false -c core.longpaths=true -c protocol.file.allow=always @argv)
    if ($LASTEXITCODE -ne 0) { throw "Fixture Git failed: $($argv[0])" }
    return $lines
}
function Commit-RouterFixture {
    Run-RouterFixtureGit $source @("add","-f",".") | Out-Null
    Run-RouterFixtureGit $source @("commit","--quiet","-m","fixture") | Out-Null
    return [string](Run-RouterFixtureGit $source @("rev-parse","HEAD"))
}
function Fingerprint-RouterConsumer {
    return (@(Get-ChildItem -LiteralPath $consumer -Force -Recurse | ForEach-Object {
        $rel = $_.FullName.Substring($consumer.Length + 1)
        if ($_.PSIsContainer) { "D $rel" }
        else { "F $rel $((Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash)" }
    } | Sort-Object) -join [Environment]::NewLine)
}
try {
    foreach ($key in $saved.Keys) { Remove-Item -LiteralPath ("Env:"+$key) }
    $env:GIT_CONFIG_NOSYSTEM="1"
    $env:GIT_CONFIG_GLOBAL=Join-Path $temp "empty-config"
    $env:GIT_TERMINAL_PROMPT="0"
    $env:GIT_NO_REPLACE_OBJECTS="1"
    Run-RouterFixtureGit $source @("init","--quiet","--template=$template") | Out-Null
    Copy-Item -LiteralPath (Join-Path $root ".kinotch") -Destination (Join-Path $source ".kinotch") -Recurse
    $index = Get-Content -LiteralPath (Join-Path $root ".kinotch/base-files.json") -Raw -Encoding UTF8 | ConvertFrom-Json
    foreach ($entry in @($index.files | Where-Object {$_.path -notlike ".kinotch/*"})) {
        $target = Join-Path $source $entry.path
        New-Item -ItemType Directory -Path (Split-Path -Parent $target) -Force | Out-Null
        Copy-Item -LiteralPath (Join-Path $root $entry.path) -Destination $target
    }
    New-Item -ItemType Directory -Path (Join-Path $source "project") | Out-Null
    Copy-Item -LiteralPath (Join-Path $root "project/project.json") -Destination (Join-Path $source "project/project.json")
    New-Item -ItemType Directory -Path (Join-Path $source "project/templates") | Out-Null
    Copy-Item -LiteralPath (Join-Path $root "project/templates/reference") -Destination (Join-Path $source "project/templates/reference") -Recurse
    Copy-Item -LiteralPath (Join-Path $root ".kinotch/tests/fixtures/valid-minimal") -Destination (Join-Path $consumer "project") -Recurse
    $manifestPath = Join-Path $consumer "project/project.json"
    $manifest = Get-Content -LiteralPath $manifestPath -Raw -Encoding UTF8 | ConvertFrom-Json
    $manifest.commands.setup = [pscustomobject]@{run="Write-Output 'consumer-setup-success'";cwd="."}
    $manifest.commands.test = [pscustomobject]@{run="Write-Output 'consumer-test-success'";cwd="."}
    $manifest.commands.build = [pscustomobject]@{run="Write-Output 'consumer-build-success'";cwd="."}
    $manifest.commands.smoke = [pscustomobject]@{exec="Write-Output";args=@("forward-start");cwd=".";forward_args=$true}
    [IO.File]::WriteAllText($manifestPath,($manifest | ConvertTo-Json -Depth 20),(New-Object System.Text.UTF8Encoding($false)))
    [IO.File]::WriteAllText((Join-Path $consumer "user-owned.txt"),"preserved")
    $before = Fingerprint-RouterConsumer
    # A is a synthetic older version with a stricter schema and matching index.
    $schemaPath = Join-Path $source ".kinotch/schemas/project.schema.json"
    $schema = Get-Content -LiteralPath $schemaPath -Raw -Encoding UTF8 | ConvertFrom-Json
    $schema.properties.project.properties.name.minLength = $manifest.project.name.Length + 1
    [IO.File]::WriteAllText($schemaPath,($schema | ConvertTo-Json -Depth 40),(New-Object System.Text.UTF8Encoding($false)))
    [IO.File]::WriteAllText((Join-Path $source ".kinotch/BASE_VERSION"),"0.0.1"+[Environment]::NewLine)
    $patchPath = Join-Path $source ".kinotch/maintenance-patches.json"
    $patch = Get-Content -LiteralPath $patchPath -Raw -Encoding UTF8 | ConvertFrom-Json
    $patch.authority_base_version = "0.0.1"
    [IO.File]::WriteAllText($patchPath,($patch | ConvertTo-Json -Depth 40),(New-Object System.Text.UTF8Encoding($false)))
    Update-BaseIndex -Root $source
    $commitA = Commit-RouterFixture
    foreach ($path in @("schemas/project.schema.json","BASE_VERSION","maintenance-patches.json","base-files.json","FILE_INVENTORY.txt")) {
        Copy-Item -LiteralPath (Join-Path $root (".kinotch/"+$path)) -Destination (Join-Path $source (".kinotch/"+$path)) -Force
    }
    $commitB = Commit-RouterFixture
    $decision = [pscustomobject]@{repository="fixture/base";channel="fixture";policy_revision="fixture";commit=$commitA;mode="CURRENT"}
    $calls = @{resolve=0}
    $session = @{
        Repository="fixture/base";Channel="fixture";PolicyRevision="fixture";CacheRoot=$cache;Source=$source
        StageRoot=$stages;EmptyTemplate=$template
        ResolveApproved={param($r,$c,$p,$pin) $calls.resolve++; $decision}
        InvokeGit={param($repo,$argv) Run-RouterFixtureGit $repo $argv}
    }
    $invoke = {param($useSnapshot) Invoke-KntReferenceSession @session -UseSnapshot $useSnapshot}
    $run = @{InvokeSession=$invoke;ConsumerRoot=$consumer;PowerShellExecutable=$hostExe}
    $first = Invoke-KntReferenceRouterSession @run -Command doctor
    if ($first.commit -cne $commitA -or $first.exit_code -ne 1 -or ($first.output -join " ") -notmatch "project\.name must have at least") { throw "A schema diagnostic not preserved" }
    $decision.commit=$commitB
    $second = Invoke-KntReferenceRouterSession @run -Command doctor
    if ($second.commit -cne $commitB -or $second.exit_code -ne 0 -or ($second.output -join " ") -notmatch '\[doctor\] OK') { throw "B normal use did not adopt updated revision" }
    $verify = Invoke-KntReferenceRouterSession @run -Command verify
    if ($verify.exit_code -ne 0 -or -not $verify.reused -or ($verify.output -join " ") -notmatch "consumer-test-success") { throw "Consumer command execution failed" }
    $forwarded = @("--marker","-RootOverride","elsewhere","-BaseOverride","another-place","argument with spaces")
    $smoke = Invoke-KntReferenceRouterSession @run -Command smoke -Arguments $forwarded
    if ($smoke.exit_code -ne 0 -or $smoke.commit -cne $commitB) { throw "Structured argument forwarding failed" }
    foreach ($value in $forwarded) {
        if ($smoke.output -cnotcontains $value) { throw "Forwarded argument changed or became a Router option: $value" }
    }
    $legacy = Invoke-KntReferenceRouterSession @run -Command test -Arguments @("unexpected")
    if ($legacy.exit_code -eq 0 -or ($legacy.output -join " ") -notmatch "cannot safely forward arguments") { throw "Legacy forwarding was not rejected" }
    # A verification sequence must resolve once, use the same commit for
    # all three steps and stop after the first failed step.
    $decision.commit=$commitA
    $badVerification = Invoke-KntReferenceVerificationSession @run
    if ($badVerification.commit -cne $commitA -or $badVerification.exit_code -ne 1 -or
        @($badVerification.steps).Count -ne 1 -or $badVerification.steps[0].command -cne "doctor" -or
        $calls.resolve -ne 6) { throw "Verification failed to stop after doctor" }
    $decision.commit=$commitB
    $goodVerification = Invoke-KntReferenceVerificationSession @run
    if ($goodVerification.exit_code -ne 0 -or $goodVerification.commit -cne $commitB -or
        @($goodVerification.steps).Count -ne 3 -or
        ($goodVerification.steps[1].output -join " ") -notmatch "consumer-setup-success" -or
        ($goodVerification.steps[2].output -join " ") -notmatch "consumer-test-success" -or
        $calls.resolve -ne 7) { throw "Verification sequence did not share one resolution" }
    foreach ($stepResult in $goodVerification.steps) {
        if ($stepResult.commit -cne $commitB -or $stepResult.mode -cne "CURRENT") { throw "Verification revision changed" }
    }
    # Central host entry using pre-retained fixture revisions, no public fetch.
    $trustedHostRoot = Join-Path $temp "host"
    $hostCache = Join-Path (Join-Path $trustedHostRoot "cache") "1380962239"
    New-Item -ItemType Directory -Path $hostCache -Force | Out-Null
    foreach ($sha in @($commitA,$commitB)) {
        Copy-Item -LiteralPath (Join-Path $cache $sha) -Destination (Join-Path $hostCache $sha) -Recurse
    }
    $hostDecision = [pscustomobject]@{repository="kinoko34077/kinotch-repository-base";repository_id=[long]1380962239;channel="fixture";policy_revision="fixture";commit=$commitB;mode="CURRENT"}
    $hostCalls = @{resolve=0}
    $hostInvocation = @{
        HostRoot=$trustedHostRoot; GitExecutable=$git; PowerShellExecutable=$hostExe
        ConsumerRoot=$consumer; Channel="fixture"; PolicyRevision="fixture"
        ResolveApproved={param($r,$c,$p,$pin) $hostCalls.resolve++; $hostDecision}
    }
    $hostVerified = Invoke-KntBaseHostCommand @hostInvocation -Verification
    if ($hostVerified.exit_code -ne 0 -or $hostVerified.repository_id -ne 1380962239 -or
        $hostVerified.commit -cne $commitB -or -not $hostVerified.reused -or $hostCalls.resolve -ne 1) { throw "Central host verification failed" }
    $hostDecision.mode="OFFLINE"
    $hostOffline = Invoke-KntBaseHostCommand @hostInvocation -Command doctor
    if ($hostOffline.exit_code -ne 0 -or $hostOffline.mode -cne "OFFLINE" -or $hostCalls.resolve -ne 2) { throw "Ordinary offline command failed" }
    $rejectedOfflineVerification=$false
    try { Invoke-KntBaseHostCommand @hostInvocation -Verification | Out-Null }
    catch { if ($_.Exception.Message -notmatch "requires CURRENT") { throw }; $rejectedOfflineVerification=$true }
    if (-not $rejectedOfflineVerification -or $hostCalls.resolve -ne 3 -or
        @(Get-ChildItem -LiteralPath $trustedHostRoot -Filter "session-*").Count -ne 0) { throw "Offline formal verification was not rejected or cleaned" }
    # Shared new-repository seed uses the same admitted snapshot as commands.
    # No Project command execution or local Base materialization.
    $seedManifest = Get-Content -LiteralPath (Join-Path $consumer "project/project.json") -Raw -Encoding UTF8 | ConvertFrom-Json
    # The ten-file seed intentionally contains no source or test directory.
    # Preserve explicit declarations, but only declare paths present in this
    # initial Git tree; empty directories cannot survive a Git checkout.
    $seedManifest.paths.PSObject.Properties.Remove("source")
    $seedManifest.paths.PSObject.Properties.Remove("tests")
    $seedManifest.paths | Add-Member -NotePropertyName defaults -NotePropertyValue "defaults.json" -Force
    $seedManifest.commands.setup = [pscustomobject]@{run="throw 'seed must not execute setup'";cwd="."}
    $seedJson = $seedManifest | ConvertTo-Json -Depth 20
    $seedDefaults = '{"schema_version":1,"packs":{}}'
    $seedScratch = Join-Path $temp "seed-scratch"
    New-Item -ItemType Directory -Path $seedScratch | Out-Null
    $seedArgs=@{InvokeSession=$invoke;ScratchRoot=$seedScratch;PowerShellExecutable=$hostExe;ManifestJson=$seedJson;DefaultsJson=$seedDefaults;Specification="# Explicit Project";TrustedVerifyContent="# fixture workflow only"}
    $decision.commit=$commitB; $decision.mode="CURRENT"
    $newSeed=Invoke-KntReferenceSeedSession @seedArgs
    if ($newSeed.commit -cne $commitB -or $newSeed.doctor_exit_code -ne 0 -or
        $newSeed.files.Count -ne 10 -or $newSeed.files["project/project.json"] -cne $seedJson -or
        $newSeed.files["project/defaults.json"] -cne $seedDefaults -or $newSeed.files["project/docs/SPEC.md"] -cne "# Explicit Project" -or
        $newSeed.files[".github/workflows/verify.yml"] -cne "# fixture workflow only" -or
        @($newSeed.files.Keys | Where-Object {$_ -like ".kinotch/*"}).Count -ne 0) {throw "Reference seed content or identity mismatch"}
    # The same protected host entry must also serve a new repository without
    # a consumer root. Do not recreate identity/resolution in Bootstrap.
    $hostSeedArgs = $hostInvocation.Clone()
    $hostSeedArgs.Remove("ConsumerRoot")
    $hostSeedArgs.ManifestJson=$seedJson
    $hostSeedArgs.DefaultsJson=$seedDefaults
    $hostSeedArgs.Specification="# Explicit Project"
    $hostSeedArgs.TrustedVerifyContent="# fixture workflow only"
    $hostDecision.mode="CURRENT"
    $hostSeed=Invoke-KntBaseHostCommand @hostSeedArgs -Seed
    if ($hostCalls.resolve -ne 4 -or $hostSeed.commit -cne $commitB -or
        $hostSeed.repository -cne "kinoko34077/kinotch-repository-base" -or
        $hostSeed.repository_id -ne 1380962239 -or $hostSeed.mode -cne "CURRENT" -or
        $hostSeed.doctor_exit_code -ne 0 -or $hostSeed.files.Count -ne $newSeed.files.Count) {
        throw "Common host seed identity or resolution count mismatch"
    }
    foreach ($path in $newSeed.files.Keys) {
        if ($hostSeed.files[$path] -cne $newSeed.files[$path]) { throw "Common host seed diverged: $path" }
    }
    $hostDecision.mode="OFFLINE"
    $hostSeedRejected=$false
    try { Invoke-KntBaseHostCommand @hostSeedArgs -Seed | Out-Null }
    catch { if ($_.Exception.Message -notmatch "CURRENT admission") { throw }; $hostSeedRejected=$true }
    if (-not $hostSeedRejected -or $hostCalls.resolve -ne 5) { throw "Common host seed accepted offline" }
    $hostDecision.mode="CURRENT"
    $badHostSeedArgs=$hostSeedArgs.Clone()
    $badHostSeedArgs.TrustedVerifyContent=" "
    $hostSeedRejected=$false
    try { Invoke-KntBaseHostCommand @badHostSeedArgs -Seed | Out-Null }
    catch { if ($_.Exception.Message -notmatch "Trusted Verify seed unavailable") { throw }; $hostSeedRejected=$true }
    if (-not $hostSeedRejected -or $hostCalls.resolve -ne 5 -or
        @(Get-ChildItem -LiteralPath $trustedHostRoot -Filter "seed-*").Count -ne 0 -or
        @(Get-ChildItem -LiteralPath $trustedHostRoot -Filter "session-*").Count -ne 0) {
        throw "Common host seed failed to reject missing Verify before resolution or leaked stage"
    }
    # A user-declared path absent from the persisted seed must fail closed.
    # Do not silently remove an explicit path or create temporary-only dirs.
    $seedManifest.paths | Add-Member -NotePropertyName source -NotePropertyValue "src/" -Force
    $missingPathArgs = $seedArgs.Clone()
    $missingPathArgs.ManifestJson = $seedManifest | ConvertTo-Json -Depth 20
    $seedRejected=$false
    try {Invoke-KntReferenceSeedSession @missingPathArgs | Out-Null}
    catch {if ($_.Exception.Message -notmatch "did not pass") {throw}; $seedRejected=$true}
    if (-not $seedRejected -or @(Get-ChildItem -LiteralPath $seedScratch -Force).Count -ne 0) {throw "Missing declared Project path was not rejected or cleaned"}
    $decision.commit=$commitA
    $seedRejected=$false
    try {Invoke-KntReferenceSeedSession @seedArgs | Out-Null}
    catch {if ($_.Exception.Message -notmatch "did not pass") {throw}; $seedRejected=$true}
    if (-not $seedRejected -or @(Get-ChildItem -LiteralPath $seedScratch -Force).Count -ne 0) {throw "Incompatible reference seed not rejected or cleaned"}
    $decision.mode="OFFLINE"; $decision.commit=$commitB
    $seedRejected=$false
    try {Invoke-KntReferenceSeedSession @seedArgs | Out-Null}
    catch {if ($_.Exception.Message -notmatch "CURRENT admission") {throw};$seedRejected=$true}
    if (-not $seedRejected -or @(Get-ChildItem -LiteralPath $seedScratch -Force).Count -ne 0) {throw "Offline seed not rejected or cleaned"}
    $decision.mode="CURRENT"
    Write-Host "[PASS] Reference new Project seed: ten fixed files, admitted doctor, explicit data, incompatible/offline rejection, no Project commands, cleanup"
    # Exercise the same fixed CLI entry a trusted installation will expose.
    # Copy only to this disposable host fixture, not to a consumer repo.
    $install = Join-Path $trustedHostRoot "base-source"
    New-Item -ItemType Directory -Path @((Join-Path $install "project"),(Join-Path $install ".kinotch/scripts")) -Force | Out-Null
    Copy-Item -LiteralPath (Join-Path $root "project/src") -Destination (Join-Path $install "project/src") -Recurse
    Copy-Item -LiteralPath (Join-Path $root ".kinotch/scripts/path-containment.ps1") -Destination (Join-Path $install ".kinotch/scripts/path-containment.ps1")
    $profile = Join-Path $trustedHostRoot "reference-host-profile.ps1"
    $decisionPath = Join-Path $trustedHostRoot "fixture-decision.json"
    $profileText = @'
$fixtureProfile = Get-Content -LiteralPath (Join-Path $PSScriptRoot "fixture-decision.json") -Raw -Encoding UTF8 | ConvertFrom-Json
$fixtureDecision = $fixtureProfile.decision
return @{GitExecutable=$fixtureProfile.git;Channel="fixture";PolicyRevision="fixture";ResolveApproved=({param($r,$c,$p,$pin) $fixtureDecision}.GetNewClosure());TrustedVerifyContent="# fixture workflow only"}
'@
    [IO.File]::WriteAllText($profile,$profileText,(New-Object System.Text.UTF8Encoding($false)))
    $cli = Join-Path $install "project/src/reference-cli.ps1"
    function Write-CliDecision([string]$sha,[string]$mode) {
        $hostDecision.commit=$sha; $hostDecision.mode=$mode
        [IO.File]::WriteAllText($decisionPath,(@{git=$git;decision=$hostDecision} | ConvertTo-Json -Depth 10),(New-Object System.Text.UTF8Encoding($false)))
    }
    function Run-ReferenceCli([string[]]$argv,[int]$expectedCode) {
        $previousPreference=$ErrorActionPreference
        try {
            $ErrorActionPreference="Continue"
            $cliOutput=@(& $hostExe -NoProfile -ExecutionPolicy Bypass -File $cli $consumer @argv 2>&1)
            $cliCode=$LASTEXITCODE
        } finally {$ErrorActionPreference=$previousPreference}
        if ($cliCode -ne $expectedCode) {throw "CLI exit mismatch: expected $expectedCode, got $cliCode : $($cliOutput -join ' ')"}
        return @($cliOutput | ForEach-Object {[string]$_})
    }
    Write-CliDecision $commitB "CURRENT"
    $cliResult=Run-ReferenceCli @("smoke","-RootOverride","ignored-root","argument with spaces") 0
    if ($cliResult -cnotcontains "-RootOverride" -or $cliResult -cnotcontains "ignored-root" -or $cliResult -cnotcontains "argument with spaces" -or
        ($cliResult -join " ") -notmatch "commit=$commitB mode=CURRENT exit=0") {throw "CLI did not preserve argument data and identity"}
    $cliResult=Run-ReferenceCli @("verification") 0
    if (($cliResult -join " ") -notmatch "step=verify exit=0") {throw "CLI verification did not complete"}
    # Machine-only seed transport uses the same protected profile and host.
    # The input cannot choose Verify, pin, resolver or path.
    function Encode-SeedText([string]$value) { [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($value)) }
    function Run-SeedCli($payload,[int]$expectedCode) {
        $previousPreference=$ErrorActionPreference
        $previousConsole=[Console]::OutputEncoding
        try {
            $ErrorActionPreference="Continue"
            [Console]::OutputEncoding=New-Object System.Text.UTF8Encoding($false)
            $cliOutput=@(($payload | ConvertTo-Json -Depth 5 -Compress) | & $hostExe -NoProfile -ExecutionPolicy Bypass -File $cli --seed 2>&1)
            $cliCode=$LASTEXITCODE
        } finally {
            $ErrorActionPreference=$previousPreference
            [Console]::OutputEncoding=$previousConsole
        }
        if ($cliCode -ne $expectedCode) {throw "Seed CLI exit mismatch: expected $expectedCode, got $cliCode"}
        if ($cliCode -eq 0) { return (($cliOutput -join "`n") | ConvertFrom-Json -ErrorAction Stop) }
    }
    $unicodeSpec="# " + [char]0x65e5 + [char]0x672c + "`r`n2026-12-01T00:00:00Z"
    $seedPacket=@{manifest_b64=(Encode-SeedText $seedJson);defaults_b64=(Encode-SeedText $seedDefaults);specification_b64=(Encode-SeedText $unicodeSpec)}
    $cliSeed=Run-SeedCli $seedPacket 0
    if ($cliSeed.commit -cne $commitB -or $cliSeed.mode -cne "CURRENT" -or $cliSeed.doctor_exit_code -ne 0 -or
        @($cliSeed.files.PSObject.Properties.Name).Count -ne 10 -or
        $cliSeed.files.'project/project.json' -cne $seedJson -or $cliSeed.files.'project/defaults.json' -cne $seedDefaults -or
        $cliSeed.files.'project/docs/SPEC.md' -cne $unicodeSpec -or
        $cliSeed.files.'.github/workflows/verify.yml' -cne "# fixture workflow only") { throw "Machine seed CLI data or host Verify mismatch" }
    $badPacket=$seedPacket.Clone(); $badPacket.verify_b64=(Encode-SeedText "untrusted")
    Run-SeedCli $badPacket 1 | Out-Null
    $badPacket=$seedPacket.Clone(); $badPacket.defaults_b64="not base64!"
    Run-SeedCli $badPacket 1 | Out-Null
    Write-CliDecision $commitA "CURRENT"
    $cliResult=Run-ReferenceCli @("doctor") 1
    if (($cliResult -join " ") -notmatch "commit=$commitA mode=CURRENT exit=1") {throw "CLI failure identity lost"}
    Write-CliDecision $commitB "OFFLINE"
    Run-ReferenceCli @("verification") 1 | Out-Null
    Run-ReferenceCli @("doctor") 0 | Out-Null
    Run-SeedCli $seedPacket 1 | Out-Null
    Write-CliDecision $commitB "CURRENT"
    [IO.File]::WriteAllText($profile,$profileText.Replace(';TrustedVerifyContent="# fixture workflow only"',''),(New-Object System.Text.UTF8Encoding($false)))
    Run-SeedCli $seedPacket 1 | Out-Null
    Remove-Item -LiteralPath $profile -Force
    Run-ReferenceCli @("doctor") 1 | Out-Null
    if (@(Get-ChildItem -LiteralPath $trustedHostRoot -Filter "session-*").Count -ne 0) {throw "CLI leaked session"}
    # Bootstrap and migration consume identical static templates. They are not
    # installed by this fixture and contain no independent loader or version pin.
    $entryTemplates=Join-Path $root "project/templates/reference"
    $localEntry=Get-Content -LiteralPath (Join-Path $entryTemplates "knt.cmd") -Raw
    if ($localEntry -notmatch 'KNT_REFERENCE_ENTRY' -or $localEntry -match 'https?://|git fetch|\.kinotch\\scripts') {throw "Local entry is not a thin host caller"}
    Write-Host "[PASS] Reference CLI: fixed host layout, data arguments, verification, native failure, offline boundary, missing profile, thin entry"
    Move-Item -LiteralPath $source -Destination (Join-Path $temp "offline")
    $decision.mode="OFFLINE"
    $decision.commit=$commitA
    $offline = Invoke-KntReferenceRouterSession @run -Command doctor
    if ($offline.mode -cne "OFFLINE" -or $offline.exit_code -ne 1 -or -not $offline.reused) { throw "Offline previous revision failed" }
    $rejected=$false
    try { Invoke-KntReferenceRouterSession @run -Command reference-path | Out-Null }
    catch { if ($_.Exception.Message -notmatch "outside the reference Router adapter scope") {throw};$rejected=$true }
    if (-not $rejected -or $calls.resolve -ne 12) { throw "Out-of-scope command resolved a revision" }
    if (@(Get-ChildItem -LiteralPath $stages -Force).Count -ne 0 -or (Fingerprint-RouterConsumer) -cne $before) { throw "Stage leak or consumer mutation" }
    Write-Host "[PASS] Reference verification session: one resolution, same SHA, ordered doctor/setup/verify, first failure, formal offline rejection, central host entry"
    Write-Host "[PASS] Reference Router session: protected A/B, exact revision and exit, verify, structured arguments, legacy rejection, cache reuse, offline, no consumer change"
}
finally {
    foreach ($v in @(Get-ChildItem Env: | Where-Object {$_.Name -like "GIT_*"})) {Remove-Item -LiteralPath ("Env:"+$v.Name)}
    foreach ($key in $saved.Keys) {Set-Item -LiteralPath ("Env:"+$key) -Value $saved[$key]}
    Remove-Item -LiteralPath $temp -Recurse -Force
}
