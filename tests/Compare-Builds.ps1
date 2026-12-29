#requires -Version 7.2
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
if ($env:RUNNER_ENVIRONMENT -ne 'github-hosted' -or $env:GITHUB_ACTIONS -ne 'true') {
    throw 'Only run on a disposable GitHub-hosted runner.'
}
$root = Split-Path $PSScriptRoot
$second = Join-Path $env:RUNNER_TEMP ('rebuild-' + [guid]::NewGuid().ToString('N'))
$evidence = "$root\InstallerOutput\evidence"
$asset = 'InstallerOutput\AerakonX52Driver_Setup_v1.1.8.exe'
function Get-PayloadManifest([string]$Base) {
    $baseDir = "$Base\.artifacts\publish"
    foreach ($item in Get-ChildItem -LiteralPath $baseDir -File -Recurse | Sort-Object FullName) {
        $path = [IO.Path]::GetRelativePath($baseDir, $item.FullName)
        "$((Get-FileHash -LiteralPath $item.FullName).Hash)  $path"
    }
}
& git -C $root worktree add --detach $second $env:GITHUB_SHA
if ($LASTEXITCODE -ne 0) { throw 'Cannot create second checkout' }
try {
    foreach ($lock in Get-ChildItem $evidence -Filter 'packages.lock.json' -Recurse) {
        $relative = [IO.Path]::GetRelativePath($evidence, $lock.FullName)
        Copy-Item $lock.FullName (Join-Path $second $relative) -Force
    }
    & "$second\build_installer.ps1"
    $a = @(Get-PayloadManifest $root)
    $b = @(Get-PayloadManifest $second)
    $a | Set-Content "$evidence\payload.sha256"
    if (!$a.Count -or (Compare-Object $a $b -CaseSensitive)) {
        throw 'Files published by dotnet differ across two clean builds'
    }
    $firstHash = (Get-FileHash "$root\$asset").Hash
    $secondHash = (Get-FileHash "$second\$asset").Hash
    @('payload=identical',"first=$firstHash","second=$secondHash") | Set-Content "$evidence\comparison.txt"
    if ($firstHash -ne $secondHash) {
        Write-Warning 'Installer bytes differ. Review container metadata before release. Only payload equality was verified.'
    } else {
        Write-Host 'PASS: byte-identical unsigned installers in two checkouts'
    }
} finally {
    & git -C $root worktree remove --force $second
    if ($LASTEXITCODE -ne 0) { throw 'Failed to remove temporary checkout' }
}
