; The Windows installer (Inno Setup), for the current user only: needs no administrator.
;   iscc /DVersion=1.0.6 windows\installer.iss      after "flutter build windows --release"
[Setup]
; Never change this id: it is how a newer version finds the old one.
AppId={{6E0B2B0C-5C0B-4E0D-9C43-7A5D3B1F2C61}
AppName=Takto
AppVersion={#Version}
AppPublisher=Dominik Strebel
AppPublisherURL=https://github.com/pick2510/Takto
DefaultDirName={autopf}\Takto
DisableProgramGroupPage=yes
DisableDirPage=yes
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
SetupIconFile=runner\resources\app_icon.ico
UninstallDisplayIcon={app}\takto.exe
OutputDir=..\build
OutputBaseFilename=Takto-{#Version}-windows-x64-setup
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
CloseApplications=yes

[Languages]
Name: "en"; MessagesFile: "compiler:Default.isl"
Name: "de"; MessagesFile: "compiler:Languages\German.isl"
Name: "fr"; MessagesFile: "compiler:Languages\French.isl"
Name: "it"; MessagesFile: "compiler:Languages\Italian.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; Flags: unchecked

[InstallDelete]
; Files of the old version that the new one no longer has.
Type: filesandordirs; Name: "{app}\data"
Type: files; Name: "{app}\*.dll"

[Files]
Source: "..\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: recursesubdirs ignoreversion

[Icons]
Name: "{autoprograms}\Takto"; Filename: "{app}\takto.exe"
Name: "{autodesktop}\Takto"; Filename: "{app}\takto.exe"; Tasks: desktopicon

[Run]
Filename: "{app}\takto.exe"; Description: "{cm:LaunchProgram,Takto}"; Flags: nowait postinstall skipifsilent
