#define MyAppName "Ærakon x52 driver"
#define MyAppVersion "1.1.8"
#define MyAppPublisher "Ærakon"
#define MyAppURL "https://github.com/d2ndsky/x52-custom-driver"
#define MyAppExeName "X52.CustomDriver.App.exe"
#define BuildPath ".artifacts\publish\App"
#define ConsoleBuildPath ".artifacts\publish\Console"

[Setup]
AppId={{D3F7D5C2-4E8F-4B9A-9C7D-2E5F8A1B3C4D}}
AppName={#MyAppName}
AppVersion={#MyAppVersion}
AppPublisher={#MyAppPublisher}
AppPublisherURL={#MyAppURL}
AppSupportURL={#MyAppURL}/issues
AppUpdatesURL={#MyAppURL}/releases
DefaultDirName={autopf}\{#MyAppName}
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
ArchitecturesAllowed=x64os
VersionInfoVersion={#MyAppVersion}.0
OutputDir=InstallerOutput
OutputBaseFilename=AerakonX52Driver_Setup_v{#MyAppVersion}
Compression=lzma
SolidCompression=yes
WizardStyle=modern
SetupIconFile=X52.CustomDriver.App\app.ico
UninstallDisplayIcon={app}\app.ico
InfoBeforeFile=INSTRUCTIONS.txt

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"
Name: "spanish"; MessagesFile: "compiler:Languages\Spanish.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked

[Files]
; The staging step verifies both x64 DLLs and places the native DLL beside each EXE.
Source: "{#BuildPath}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs notimestamp
Source: "{#ConsoleBuildPath}\*"; DestDir: "{app}\Diagnostics"; Flags: ignoreversion recursesubdirs notimestamp
Source: "LICENSE"; DestDir: "{app}"; Flags: ignoreversion notimestamp
Source: "THIRD-PARTY-NOTICES.txt"; DestDir: "{app}"; Flags: ignoreversion notimestamp
Source: "INSTRUCTIONS.txt"; DestDir: "{app}"; Flags: ignoreversion notimestamp

[Icons]
Name: "{autoprograms}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"
Name: "{autodesktop}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"; Tasks: desktopicon

[Run]
Filename: "{app}\{#MyAppExeName}"; Description: "{cm:LaunchProgram,{#StringChange(MyAppName, '&', '&&')}}"; Flags: nowait postinstall skipifsilent

[Code]
const
  OEMKey = 'System\CurrentControlSet\Control\MediaProperties\PrivateProperties\Joystick\OEM\VID_1234&PID_BEAD';
  OwnerKey = 'Software\AerakonX52Driver';
  Brand = 'Ærakon X52 Virtual Joystick';

procedure CurStepChanged(CurStep: TSetupStep);
begin
  if CurStep = ssPostInstall then
    if not RegValueExists(HKCU, OEMKey, 'OEMName') then
      if RegWriteStringValue(HKCU, OEMKey, 'OEMName', Brand) then
        RegWriteDWordValue(HKCU, OwnerKey, 'CreatedOEMName', 1);
end;

procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
var
  Owned: Cardinal;
  CurrentName: String;
begin
  if CurUninstallStep = usUninstall then
    if RegQueryDWordValue(HKCU, OwnerKey, 'CreatedOEMName', Owned) then
    begin
      if (Owned = 1) and RegQueryStringValue(HKCU, OEMKey, 'OEMName', CurrentName) then
        if CurrentName = Brand then
          RegDeleteValue(HKCU, OEMKey, 'OEMName');
      RegDeleteValue(HKCU, OwnerKey, 'CreatedOEMName');
    end;
end;
