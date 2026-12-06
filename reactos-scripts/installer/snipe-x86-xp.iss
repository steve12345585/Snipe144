; SnipeBrowser - Inno Setup 5.x installer for Windows XP / Server 2003 (x86).
;
; LEGACY Chromium/OCA path. Prefer XP-MK2 (Supermium 144):
;   installer\snipe-x86-xp-mk2.iss
;   .\scripts\build-installer-x86-xp-mk2.ps1
;   code tag: xp-mk2
;
; IMPORTANT: The setup.exe produced by Inno Setup 6 CANNOT run on XP/Vista.
; Compile this script with Inno Setup 5.6.1 (see scripts\setup-inno5.ps1).
;
; Build:
;   .\scripts\build-installer-x86-xp.ps1
;
; Layout after install:
;   {app}\Snipe.exe          launcher
;   {app}\140.0.x.x\           versioned runtime (SxS)
;   {app}\snipe-xp.cmd         Start Menu target (XP flags + bundled ocadll PATH)
;   {app}\ocadll\              optional bundled One-Core-API DLLs (no system OCA needed)

#ifndef SnipeVersion
  #define SnipeVersion "140.0.7339.127"
#endif

#ifndef PayloadDir
  #define PayloadDir "..\..\..\chromium\src\out\package\x86\Snipe"
#endif

#ifndef OutputDir
  #define OutputDir "..\..\..\chromium\src\out\package"
#endif

#ifndef NameSuffix
  #define NameSuffix ""
#endif

#ifndef OcaDllDir
  #define OcaDllDir ""
#endif

#define AppName "Snipe"
#define AppPublisher "Snipe Group Limited"
#define AppURL "https://snipesearch.org/"
#define AppExe "Snipe.exe"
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
OutputDir={#OutputDir}
#if NameSuffix == ""
OutputBaseFilename=SnipeBrowser-{#SnipeVersion}-win-x86-xp-setup
#else
OutputBaseFilename=SnipeBrowser-{#SnipeVersion}-win-x86-{#NameSuffix}-xp-setup
#endif

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "Create a &desktop shortcut"; GroupDescription: "Additional shortcuts:"; Flags: unchecked

[Files]
; Browser payload (same tree as Win7+ x86 SKU + snipe-xp.cmd added by package script)
Source: "{#PayloadDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs
#if OcaDllDir != ""
Source: "{#OcaDllDir}\*"; DestDir: "{app}\ocadll"; Flags: ignoreversion recursesubdirs createallsubdirs
#endif

[Icons]
Name: "{group}\{#AppName}"; Filename: "{app}\snipe-xp.cmd"; IconFilename: "{app}\{#AppExe}"; Comment: "SnipeBrowser for Windows XP"
Name: "{group}\Uninstall {#AppName}"; Filename: "{uninstallexe}"
Name: "{commondesktop}\{#AppName}"; Filename: "{app}\snipe-xp.cmd"; IconFilename: "{app}\{#AppExe}"; Tasks: desktopicon

[Run]
Filename: "{app}\snipe-xp.cmd"; Description: "Launch {#AppName} now"; Flags: nowait postinstall skipifsilent runminimized

[Code]
function InitializeSetup(): Boolean;
var
  Version: TWindowsVersion;
begin
  GetWindowsVersionEx(Version);

  if (Version.Major < 5) or
     ((Version.Major = 5) and (Version.Minor = 1) and (Version.ServicePackMajor < 3)) or
     ((Version.Major = 5) and (Version.Minor = 2) and (Version.ServicePackMajor < 2)) then
  begin
    MsgBox('This installer requires Windows XP SP3 or Windows Server 2003 SP2.' + #13#10 +
           'For Windows 7 and later, use the standard SnipeBrowser installer.',
           mbError, MB_OK);
    Result := False;
    Exit;
  end;

  Result := True;
end;
