; SnipeBrowser - Inno Setup 5.x installer for ReactOS (x86).
; STANDARD setup.exe — ReactOS 0.4.x and newer (recommended: 0.4.16).
; Field: 0.4.16 x86 solid; 0.4.5 shaky-but-usable. Do not recommend older.
;
; For ancient ReactOS (~0.2 / mid-2000s) that fails the 5.2 check, compile
; with -DNameSuffix=reactos-React-0.2 and MinVersionOverride=5.0 using
; snipe-x86-reactos-legacy-0.2.iss (unsupported / "you're on your own").
;
; UA marker in the browser remains ReactOS/0.3 (product string), which is
; unrelated to this installer MinVersion gate.
;
; IMPORTANT: Compile with Inno Setup 5.6.1.
; Do NOT use Inno Setup 6.
;
; PE binaries must be linked /SUBSYSTEM:WINDOWS,5.02
; (see ReactOS\SUBSYSTEM.md and apply-reactos-subsystem-5.02.ps1).

#ifndef SnipeVersion
  #define SnipeVersion "144.0.7559.256"
#endif

#ifndef PayloadDir
  #define PayloadDir "C:\supermium\src\out\package\reactos\Snipe"
#endif

#ifndef OutputDir
  #define OutputDir "C:\supermium\src\out\package"
#endif

#ifndef NameSuffix
  #define NameSuffix "reactos"
#endif

#define AppName "Snipe"
#define AppPublisher "Snipe Group Limited"
#define AppURL "https://snipesearch.org/"
#define AppExe "Snipe.exe"
; Separate AppId from XP/2003 so ReactOS installs do not clobber XP SKUs
#define AppId "{{A7E3C1D0-4F2B-4E91-9C8D-5NIPE00REACTOS}}"

[Setup]
AppId={#AppId}
AppName={#AppName}
AppVersion={#SnipeVersion}
AppVerName={#AppName} {#SnipeVersion} (32-bit, ReactOS)
AppPublisher={#AppPublisher}
AppPublisherURL={#AppURL}
AppSupportURL={#AppURL}
DefaultDirName={pf}\Snipe
DefaultGroupName={#AppName}
DisableProgramGroupPage=yes
UninstallDisplayIcon={app}\{#AppExe}
UninstallDisplayName={#AppName} {#SnipeVersion} (32-bit, ReactOS)
SetupIconFile=..\..\branding\chromium\snipe.ico
Compression=lzma/max
SolidCompression=yes
PrivilegesRequired=admin
; NT 5.2 floor — ReactOS 0.4.x+ (standard setup.exe). Legacy 0.2 guests need
; the separate *-setup-React-0.2.exe build (MinVersion 5.0), not this one.
MinVersion=5.2.3790
OutputDir={#OutputDir}
OutputBaseFilename=SnipeBrowser-{#SnipeVersion}-win-x86-{#NameSuffix}-setup

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "Create a &desktop shortcut"; GroupDescription: "Additional shortcuts:"; Flags: unchecked

[Files]
Source: "{#PayloadDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{group}\{#AppName}"; Filename: "{app}\{#AppExe}"; WorkingDir: "{app}"; Comment: "SnipeBrowser for ReactOS 0.4+"
Name: "{group}\Uninstall {#AppName}"; Filename: "{uninstallexe}"
Name: "{commondesktop}\{#AppName}"; Filename: "{app}\{#AppExe}"; WorkingDir: "{app}"; Tasks: desktopicon

[Run]
Filename: "{app}\{#AppExe}"; Description: "Launch {#AppName}"; Flags: nowait postinstall skipifsilent
