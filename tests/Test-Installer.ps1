#requires -Version 7.2
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
if (!$IsWindows -or $env:GITHUB_ACTIONS -ne 'true' -or $env:RUNNER_ENVIRONMENT -ne 'github-hosted') {
    throw 'Only run on a disposable GitHub-hosted Windows runner.'
}
$root = Split-Path $PSScriptRoot
$name = 'AerakonX52Driver_Setup_v1.1.8.exe'
$exe = Join-Path $root "InstallerOutput\$name"
$sha = (Get-FileHash $exe -Algorithm SHA256).Hash
if ((Get-Content "$exe.sha256" -Raw).Trim() -ne "$sha  $name") { throw 'Checksum mismatch' }
$dir = Join-Path $env:RUNNER_TEMP 'X52 smoke test'
$reg = 'HKCU:\System\CurrentControlSet\Control\MediaProperties\PrivateProperties\Joystick\OEM\VID_1234&PID_BEAD'
if ((Test-Path $dir) -or (Test-Path $reg)) { throw 'Smoke test requires a clean runner' }

function Invoke-Setup([string]$Path, [string]$Options) {
    $proc = Start-Process -FilePath $Path -ArgumentList "/VERYSILENT /SUPPRESSMSGBOXES /NORESTART $Options" -Wait -PassThru
    if ($proc.ExitCode -ne 0) { throw "$Path failed ($($proc.ExitCode))" }
}
function Compare-Payload([string]$From, [string]$To) {
    if (!(Test-Path -LiteralPath $To -PathType Leaf)) { throw "Missing $To" }
    if ((Get-FileHash -LiteralPath $From).Hash -ne (Get-FileHash -LiteralPath $To).Hash) {
        throw "Payload mismatch at $To"
    }
}

New-Item $reg -Force | Out-Null
Set-ItemProperty $reg -Name 'OtherValue' -Value 'untouched'
foreach ($existing in @($false, $true)) {
    if ($existing) { Set-ItemProperty $reg -Name OEMName -Value 'Previous name' }
    $expectedName = if ($existing) { 'Previous name' } else { 'Ærakon X52 Virtual Joystick' }
    $lang = if ($existing) { 'spanish' } else { 'english' }
    $options = '/LANG=' + $lang + ' /DIR="' + $dir + '"'
    Invoke-Setup $exe $options
    try {
        if ((Get-ItemPropertyValue $reg OEMName) -cne $expectedName) { throw 'Unexpected vJoy name' }
        foreach ($kind in 'App','Console') {
            $source = Join-Path $root ".artifacts\publish\$kind"
            $target = if ($kind -eq 'App') { $dir } else { "$dir\Diagnostics" }
            foreach ($item in Get-ChildItem -LiteralPath $source -File -Recurse) {
                $rel = [IO.Path]::GetRelativePath($source, $item.FullName)
                Compare-Payload $item.FullName (Join-Path $target $rel)
            }
        }
        foreach ($item in 'INSTRUCTIONS.txt','LICENSE','THIRD-PARTY-NOTICES.txt') {
            Compare-Payload "$root\$item" "$dir\$item"
        }
        # The real app should never have been launched by /VERYSILENT.
        if (Test-Path "$dir\startup_log.txt") { throw 'Unexpected unattended launch' }
        Set-Content "$dir\profiles.json" '[]' -NoNewline
        Invoke-Setup $exe $options
        if ((Get-Content "$dir\profiles.json" -Raw) -ne '[]') { throw 'Reinstall changed user profile' }
    } finally {
        Invoke-Setup "$dir\unins000.exe" ''
    }
    if ((Test-Path "$dir\X52.CustomDriver.App.exe") -or (Test-Path "$dir\Diagnostics\X52.CustomDriver.Console.exe")) {
        throw 'Uninstall left binaries behind'
    }
    if ((Get-ItemPropertyValue $reg OtherValue) -cne 'untouched') { throw 'Unrelated vJoy value changed' }
    $after = (Get-Item $reg).GetValue('OEMName')
    if (($existing -and $after -cne 'Previous name') -or (!$existing -and $null -ne $after)) {
        throw 'Uninstall did not restore original vJoy name'
    }
    if ((Get-Content "$dir\profiles.json" -Raw) -ne '[]') { throw 'Uninstall removed user profile' }
    Remove-Item "$dir\profiles.json"
}
Write-Host 'PASS: installer payload, checksum, reinstall, profile, OEM name and uninstall'
