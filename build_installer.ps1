#requires -Version 7.2
[CmdletBinding()]
param()
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
if (!$IsWindows -or [Runtime.InteropServices.RuntimeInformation]::OSArchitecture -ne 'X64') {
    throw 'Windows x64 is required.'
}

function Invoke-DotNet {
    & dotnet @args
    if ($LASTEXITCODE -ne 0) { throw "dotnet $args failed ($LASTEXITCODE)" }
}
function Assert-File([string]$Path) {
    if (!(Test-Path -LiteralPath $Path -PathType Leaf) -or (Get-Item -LiteralPath $Path).Length -eq 0) {
        throw "Missing or empty file $Path"
    }
}
function Assert-X64([string]$Path) {
    Assert-File $Path
    $reader = [IO.BinaryReader]::new([IO.File]::OpenRead($Path))
    try {
        $reader.BaseStream.Position = 0x3c
        $reader.BaseStream.Position = $reader.ReadInt32()
        if ($reader.ReadUInt32() -ne 0x4550 -or $reader.ReadUInt16() -ne 0x8664) {
            throw "Expected an AMD64 PE file at $Path"
        }
    } finally { $reader.Dispose() }
}
function Install-Compiler([string]$Folder) {
    $url = 'https://github.com/jrsoftware/issrc/releases/download/is-6_7_4/innosetup-6.7.4.exe'
    $expected = 'a549929319f9120716677c685535ca4671e4b937b5fdc87e2585f32d8eb30e8c'
    $setup = Join-Path $Folder 'inno.exe'
    Invoke-WebRequest -Uri $url -OutFile $setup
    if ((Get-FileHash $setup -Algorithm SHA256).Hash -ne $expected) { throw 'Inno Setup SHA-256 mismatch' }
    $options = '/CURRENTUSER /PORTABLE=1 /VERYSILENT /SUPPRESSMSGBOXES /NORESTART /NOICONS /DIR="' + $Folder + '\compiler"'
    $proc = Start-Process -FilePath $setup -ArgumentList $options -PassThru -Wait
    if ($proc.ExitCode -ne 0) { throw "Inno Setup installation failed ($($proc.ExitCode))" }
    $compiler = Join-Path $Folder 'compiler\ISCC.exe'
    Assert-File $compiler
    return $compiler
}

Push-Location $PSScriptRoot
$previousPackages = $env:NUGET_PACKAGES
try {
    $sdk = (Get-Content global.json -Raw | ConvertFrom-Json).sdk.version
    if ((dotnet --version) -ne $sdk -or $LASTEXITCODE -ne 0) { throw "Install .NET SDK $sdk" }
    $version = ([xml](Get-Content Directory.Build.props -Raw)).Project.PropertyGroup.Version
    if (!(Select-String -Path setup.iss -SimpleMatch ('#define MyAppVersion "' + $version + '"') -Quiet)) {
        throw 'Installer and project versions disagree'
    }
    $name = "AerakonX52Driver_Setup_v$version.exe"
    $stage = Join-Path $PSScriptRoot '.artifacts'
    $out = Join-Path $PSScriptRoot 'InstallerOutput'
    $exe = Join-Path $out $name
    # Clean only our own generated directories and named outputs.
    foreach ($item in @("$stage\publish", "$out\evidence", $exe, "$exe.sha256")) {
        if (Test-Path -LiteralPath $item) { Remove-Item -LiteralPath $item -Force -Recurse }
    }
    $evidence = "$out\evidence"
    New-Item -ItemType Directory -Force -Path $out, $evidence | Out-Null
    $env:NUGET_PACKAGES = Join-Path $stage 'packages'
    $test = 'tests/DriverChecks/DriverChecks.csproj'
    $projects = @('X52.CustomDriver.Core','X52.CustomDriver.App','X52.CustomDriver.Console','tests/DriverChecks')
    $locks = @($projects | ForEach-Object { "$_/packages.lock.json" })
    $present = @($locks | Where-Object { Test-Path -LiteralPath $_ })
    $common = @('-r','win-x64','-p:ContinuousIntegrationBuild=true','-p:SelfContained=false','-p:DebugType=None','-p:DebugSymbols=false')
    $restore = @('restore',$test,'-p:Configuration=Release','--configfile','NuGet.Config','--force','--use-lock-file') + $common
    if ($present.Count -eq 0) {
        Write-Host 'Bootstrap NuGet locks from exact package versions. Review and retain all four locks.'
        Invoke-DotNet @restore
    } elseif ($present.Count -ne $locks.Count) {
        throw 'Incomplete NuGet lock set'
    }
    Invoke-DotNet @restore --locked-mode
    foreach ($file in $locks) {
        Assert-File $file
        $dst = Join-Path $evidence $file
        New-Item -ItemType Directory -Force -Path (Split-Path $dst) | Out-Null
        Copy-Item -LiteralPath $file -Destination $dst
    }
    Invoke-DotNet build $test -c Release --no-restore --no-incremental @common
    Invoke-DotNet 'tests/DriverChecks/bin/Release/net10.0-windows/win-x64/DriverChecks.dll'

    foreach ($kind in 'App','Console') {
        $project = "X52.CustomDriver.$kind"
        $dir = "$stage\publish\$kind"
        Invoke-DotNet publish "$project/$project.csproj" --no-restore -c Release @common -o $dir '-p:PublishSingleFile=false'
        foreach ($file in @("$project.dll","$project.deps.json","$project.runtimeconfig.json",
                'X52.CustomDriver.Core.dll','HidLibrary.dll','CoreDX.vJoy.Wrapper.dll',
                'x64\vJoyInterface.dll','x64\vJoyInterfaceWrap.dll')) {
            Assert-File "$dir\$file"
        }
        Assert-X64 "$dir\$project.exe"
        Assert-X64 "$dir\x64\vJoyInterface.dll"
        Copy-Item "$dir\x64\vJoyInterface.dll" "$dir\vJoyInterface.dll" -Force
        if ($kind -eq 'App') { Assert-File "$dir\app.ico" }
        $actual = [Reflection.AssemblyName]::GetAssemblyName("$dir\$project.dll").Version.ToString(3)
        if ($actual -ne $version) { throw "$project has version $actual" }
        if (Get-ChildItem $dir -Recurse -File -Include *.pdb,profiles.json,settings.json,*log*.txt) {
            throw "Unexpected debug or personal data in $dir"
        }
    }
    $tools = Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString())
    New-Item -ItemType Directory -Path $tools | Out-Null
    try {
        $iscc = Install-Compiler $tools
        & $iscc 'setup.iss'
        if ($LASTEXITCODE -ne 0) { throw "ISCC failed ($LASTEXITCODE)" }
    } finally { Remove-Item -LiteralPath $tools -Recurse -Force }
    Assert-File $exe
    $hash = (Get-FileHash -LiteralPath $exe -Algorithm SHA256).Hash.ToLowerInvariant()
    Set-Content -LiteralPath "$exe.sha256" -Value "$hash  $name" -Encoding ascii
    $revision = $env:GITHUB_SHA
    if (!$revision) { $revision = 'local' }
    @("source=$revision","version=$version","sdk=$sdk",'inno=6.7.4','rid=win-x64',
        "runner=$env:ImageVersion","sha256=$hash") | Set-Content "$evidence\build.txt"
    Write-Host "Built $exe ($hash)"
} finally {
    $env:NUGET_PACKAGES = $previousPackages
    Pop-Location
}
