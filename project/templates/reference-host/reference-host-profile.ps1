# Install as <protected host>/reference-host-profile.ps1.
# The host owner supplies reference-host-config.json (absolute Git/Python
# executables, channel, approved policy digest), reference-host-policy.toml,
# admitted devflow-source/tools/reference_host_policy.py and optionally a
# reviewed verify.yml. No consumer or inherited environment selects them.
# This profile does not install, approve, or establish filesystem protection.
$ErrorActionPreference = "Stop"
$profileRoot = $PSScriptRoot
Assert-KntReferenceDirectory $profileRoot
$configPath = Assert-KntSafePath -Root $profileRoot -Candidate (Join-Path $profileRoot "reference-host-config.json") -Description "Trusted host configuration"
$policyPath = Assert-KntSafePath -Root $profileRoot -Candidate (Join-Path $profileRoot "reference-host-policy.toml") -Description "Trusted host policy"
$resolverPath = Assert-KntSafePath -Root $profileRoot -Candidate (Join-Path $profileRoot "devflow-source/tools/reference_host_policy.py") -Description "Trusted host resolver"
foreach ($path in @($configPath,$policyPath,$resolverPath)) {
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { throw "Trusted host material unavailable" }
}
$config = Get-Content -LiteralPath $configPath -Raw -Encoding UTF8 | ConvertFrom-Json -ErrorAction Stop
$keys = @("git_executable","python_executable","channel","policy_revision")
if ($null -eq $config -or $config -isnot [pscustomobject] -or @($config.PSObject.Properties.Name).Count -ne $keys.Count) {
    throw "Invalid trusted host configuration"
}
foreach ($key in $keys) {
    if ($config.PSObject.Properties.Name -cnotcontains $key -or $config.$key -isnot [string] -or [string]::IsNullOrWhiteSpace($config.$key)) {
        throw "Invalid trusted host configuration"
    }
}
if ($config.policy_revision -cnotmatch '^[0-9a-f]{64}$') { throw "Invalid trusted host policy revision" }
foreach ($exe in @($config.git_executable,$config.python_executable)) {
    if (-not [IO.Path]::IsPathRooted($exe) -or -not (Test-Path -LiteralPath $exe -PathType Leaf)) {
        throw "Trusted host executable unavailable"
    }
}
$python = $config.python_executable
$approvedDigest = $config.policy_revision
$approvedChannel = $config.channel
$resolve = {
    param($repository,$channel,$revision,$pin)
    if ($channel -cne $approvedChannel -or $revision -cne $approvedDigest) { throw "Trusted host identity mismatch" }
    $nativeArgs = @("-I","-B",$resolverPath,"--host-policy",$policyPath,"--approved-digest",$approvedDigest,
        "--repository",$repository,"--channel",$channel,"--policy-revision",$revision)
    if (-not [string]::IsNullOrEmpty($pin)) { $nativeArgs += @("--pin",$pin) }
    $previous = $ErrorActionPreference
    try {
        $ErrorActionPreference = "Continue"
        $global:LASTEXITCODE = $null
        $response = @(& $python @nativeArgs 2>$null)
        $code = $LASTEXITCODE
    } finally { $ErrorActionPreference = $previous }
    if ($null -eq $code -or $code -ne 0 -or $response.Count -ne 1) { throw "Trusted host resolution failed" }
    try { $decision = ([string]$response[0]) | ConvertFrom-Json -ErrorAction Stop }
    catch { throw "Invalid trusted host resolution response" }
    if ($null -eq $decision -or $decision.status -cne "RESOLVED" -or $decision.mode -cne "CURRENT") {
        throw "Trusted host resolution denied"
    }
    # The existing Base session independently checks exact identity/pin and
    # snapshot integrity; the profile does not implement another evaluator.
    return $decision
}.GetNewClosure()
$profile = @{
    GitExecutable=$config.git_executable; Channel=$approvedChannel
    PolicyRevision=$approvedDigest; ResolveApproved=$resolve
}
$verifyPath = Assert-KntSafePath -Root $profileRoot -Candidate (Join-Path $profileRoot "verify.yml") -Description "Trusted Verify material"
if (Test-Path -LiteralPath $verifyPath -PathType Leaf) {
    $profile.TrustedVerifyContent = [IO.File]::ReadAllText($verifyPath,[Text.Encoding]::UTF8)
}
return $profile
