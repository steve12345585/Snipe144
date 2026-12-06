; SnipeBrowser - Inno Setup 5.x installer for Windows XP / Server 2003 (x86).
; Experiment code tag: xp-mk2 (Supermium 144 tree).
;
; IMPORTANT: Compile with Inno Setup 5.6.1 (see scripts\setup-inno5-xp-mk2.ps1).
; Do NOT use Inno Setup 6.
;
; Build:
;   .\scripts\build-installer-x86-xp-mk2.ps1
;
; Layout after install:
;   {app}\Snipe.exe             Primary binary
;   {app}\144.0.x.x\            versioned runtime (SxS)
;   {app}\snipe-xp-mk2.cmd      Optional DEV launcher (not used by shortcuts)
;
; Install location / AppId match the shipping XP SKU ({pf}\Snipe) so updates
; replace in place instead of creating Snipe-XP-MK2 side-by-side.

#ifndef SnipeVersion
  #define SnipeVersion "144.0.7559.256"
#endif

#ifndef PayloadDir
  #define PayloadDir "C:\supermium\src\out\package\xp-mk2\Snipe"
#endif

#ifndef OutputDir
  #define OutputDir "C:\supermium\src\out\package"
#endif

#ifndef NameSuffix
  #define NameSuffix "xp-mk2"
#endif

#define AppName "Snipe"
#define AppPublisher "Snipe Group Limited"
#define AppURL "https://snipesearch.org/"
#define AppExe "Snipe.exe"
; Same AppId as installer\snipe-x86-xp.iss so Inno upgrades the existing install
#define AppId "{{A7E3C1D0-4F2B-4E91-9C8D-5NIPE00000001}}"

[Setup]
AppId={#AppId}
AppName={#AppName}
AppVersion={#SnipeVersion}
AppVerName={#AppName} {#SnipeVersion} (32-bit, XP)
AppPublisher={#AppPublisher}
AppPublisherURL={#AppURL}
AppSupportURL={#AppURL}
DefaultDirName={pf}\Snipe
DefaultGroupName={#AppName}
DisableProgramGroupPage=yes
UninstallDisplayIcon={app}\{#AppExe}
UninstallDisplayName={#AppName} {#SnipeVersion} (32-bit, XP)
SetupIconFile=..\branding\chromium\snipe.ico
Compression=lzma/max
SolidCompression=yes
PrivilegesRequired=admin
MinVersion=5.1.2600
OutputDir={#OutputDir}
#if NameSuffix == ""
OutputBaseFilename=SnipeBrowser-{#SnipeVersion}-win-x86-xp-mk2-setup
#else
OutputBaseFilename=SnipeBrowser-{#SnipeVersion}-win-x86-{#NameSuffix}-setup
#endif

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "Create a &desktop shortcut"; GroupDescription: "Additional shortcuts:"; Flags: unchecked

[Files]
Source: "{#PayloadDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{group}\{#AppName}"; Filename: "{app}\{#AppExe}"; WorkingDir: "{app}"; Comment: "SnipeBrowser for Windows XP"
Name: "{group}\Uninstall {#AppName}"; Filename: "{uninstallexe}"
Name: "{commondesktop}\{#AppName}"; Filename: "{app}\{#AppExe}"; WorkingDir: "{app}"; Tasks: desktopicon

[Run]
Filename: "{app}\{#AppExe}"; Description: "Launch {#AppName} now"; Flags: nowait postinstall skipifsilent

[Code]
function InitializeSetup(): Boolean;
var
  Version: TWindowsVersion;
begin
  GetWindowsVersionEx(Version);

  { XP / Server 2003: 5.1 or 5.2. Allow later OS with a warning (smoke hosts). }
  if Version.Major < 5 then
  begin
    MsgBox('This installer requires Windows XP or later.', mbError, MB_OK);
    Result := False;
    Exit;
  end;

  if (Version.Major > 5) or ((Version.Major = 5) and (Version.Minor > 2)) then
  begin
    if MsgBox('This is the Windows XP build of SnipeBrowser.' + #13#10 +
              'You appear to be on a newer Windows version.' + #13#10 + #13#10 +
              'Continue installing anyway?',
              mbConfirmation, MB_YESNO) = IDNO then
    begin
      Result := False;
      Exit;
    end;
  end;

  Result := True;
end;
