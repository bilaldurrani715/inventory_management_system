#define MyAppName "Inventory Management System"
#define MyAppVersion "1.0.0"
#define MyAppPublisher "JabiruLabs"
#define MyAppURL "www.jabirulabs.com"
#define MyAppExeName "inventory_management_system.exe"

[Setup]
; NOTE: The value of AppId uniquely identifies this application. Do not use the same AppId value in installers for other applications.
AppId={{E90151D6-9F9E-4DAA-AEA1-1A4B14FBF2AC}
AppName={#MyAppName}
AppVersion={#MyAppVersion}
AppPublisher={#MyAppPublisher}
AppPublisherURL={#MyAppURL}
DefaultDirName={autopf}\{#MyAppName}
CloseApplications=yes
RestartApplications=yes
UninstallDisplayIcon={app}\{#MyAppExeName}
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
DisableProgramGroupPage=yes
; OutputDir=D:\RND projects\StudioProjects\inventory_management_system\installers\khanbaz
; OutputDir=D:\RND projects\StudioProjects\inventory_management_system\installers\sufyanAndBrothers
; OutputDir=D:\RND projects\StudioProjects\inventory_management_system\installers\najid
; OutputDir=D:\RND projects\StudioProjects\inventory_management_system\installers\greenfeild
; OutputDir=D:\RND projects\StudioProjects\inventory_management_system\installers\MasterAuto
; OutputDir=D:\RND projects\StudioProjects\inventory_management_system\installers\Ibrathim
OutputDir=D:\RND projects\StudioProjects\inventory_management_system\installers\RazaAndAhmad
; OutputDir=D:\RND projects\StudioProjects\inventory_management_system\installers\SalmanMobile
; OutputDir=D:\RND projects\StudioProjects\inventory_management_system\installers\internaltesting
; OutputBaseFilename=setupkhanbazV14
; OutputBaseFilename=setupsufyanV24
; OutputBaseFilename=setupnajidV2
; OutputBaseFilename=setupgreenfeildV4
; OutputBaseFilename=setupmasterV4
; OutputBaseFilename=setupIbrahimV1
OutputBaseFilename=RazaAndAhmadV6
; OutputBaseFilename=SalmanMobileV3
; OutputBaseFilename=internaltestingV1
SolidCompression=yes
WizardStyle=modern dynamic
SetupMutex=InventoryManagementSystemSetup

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked

[Files]
Source: "D:\RND projects\StudioProjects\inventory_management_system\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: recursesubdirs createallsubdirs ignoreversion
; 🛠️ THIS BUNDLES THE FIX:
Source: "VC_redist.x64.exe"; DestDir: "{tmp}"; Flags: deleteafterinstall

[Icons]
Name: "{autoprograms}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"
Name: "{autodesktop}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"; Tasks: desktopicon

[Run]
; 🛠️ THIS INSTALLS THE FIX AUTOMATICALLY:
Filename: "{tmp}\VC_redist.x64.exe"; Parameters: "/passive /norestart"; Check: VCRedistNeedsInstall; StatusMsg: "Installing Visual C++ Redistributable (Fixing missing DLLs)..."
Filename: "{app}\{#MyAppExeName}"; Description: "{cm:LaunchProgram,{#StringChange(MyAppName, '&', '&&')}}"; Flags: nowait postinstall skipifsilent

[Code]
function VCRedistNeedsInstall: Boolean;
var
  Version: Cardinal;
begin
  // Check for VC++ 2015-2022 (14.x) x64
  if RegQueryDWordValue(HKEY_LOCAL_MACHINE, 'SOFTWARE\Microsoft\VisualStudio\14.0\VC\Runtimes\x64', 'Installed', Version) then
  begin
    Result := (Version = 0);
  end
  else
  begin
    Result := True;
  end;
end;

[Registry]
; 🛠️ THIS REGISTERS THE DEEP LINK SO PASSWORD RESET WORKS ON ALL COMPUTERS
Root: HKCU; Subkey: "Software\Classes\io.supabase.inventory"; ValueType: string; ValueName: ""; ValueData: "URL:io.supabase.inventory"; Flags: uninsdeletekey
Root: HKCU; Subkey: "Software\Classes\io.supabase.inventory"; ValueType: string; ValueName: "URL Protocol"; ValueData: ""; Flags: uninsdeletekey
Root: HKCU; Subkey: "Software\Classes\io.supabase.inventory\DefaultIcon"; ValueType: string; ValueName: ""; ValueData: "{app}\{#MyAppExeName},0"; Flags: uninsdeletekey
Root: HKCU; Subkey: "Software\Classes\io.supabase.inventory\shell\open\command"; ValueType: string; ValueName: ""; ValueData: """{app}\{#MyAppExeName}"" ""%1"""; Flags: uninsdeletekey
