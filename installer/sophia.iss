; The shared installer registers .sofi using the existing Sophia ProgID.

#define SophiaType AppUserModelId + ".Sofi"
#define MatroskaType AppUserModelId + ".Matroskaaudio"
#define StropheType AppUserModelId + ".Strophe"
#define Capabilities "Software\Titania\" + AppName + "\Capabilities"
#define Former "MKA Desktop"
#define FormerExe "MkaDesktop.exe"

[InstallDelete]
Type: files; Name: "{userprograms}\{#Former}.lnk"
Type: files; Name: "{app}\{#FormerExe}"

Type: files; Name: "{userprograms}\Strophe.lnk"
Type: files; Name: "{app}\Strophe.exe"
Type: files; Name: "{app}\mka-desktop-cli.exe"
Type: files; Name: "{app}\canvas\MkaCanvas.exe"
Type: files; Name: "{app}\canvas\MkaCanvas.pck"

[Registry]
Root: HKA; Subkey: "Software\Classes\{#SophiaType}"; ValueType: string; ValueName: ""; ValueData: "Sophia album"
Root: HKA; Subkey: "Software\Classes\{#SophiaType}"; ValueType: string; ValueName: "FriendlyTypeName"; ValueData: "Sophia album"
Root: HKA; Subkey: "Software\Classes\.sofi"; ValueType: string; ValueName: ""; ValueData: "{#SophiaType}"; Flags: createvalueifdoesntexist uninsdeletekeyifempty

; Remove only this player's previous file associations. Windows and other players own their defaults.
Root: HKA; Subkey: "Software\Classes\.mka\OpenWithProgids"; ValueType: none; ValueName: "{#MatroskaType}"; Flags: deletevalue
Root: HKA; Subkey: "Software\Classes\.strophe\OpenWithProgids"; ValueType: none; ValueName: "{#StropheType}"; Flags: deletevalue
Root: HKA; Subkey: "Software\Classes\Applications\{#AppExe}\SupportedTypes"; ValueType: none; ValueName: ".mka"; Flags: deletevalue
Root: HKA; Subkey: "Software\Classes\Applications\{#AppExe}\SupportedTypes"; ValueType: none; ValueName: ".strophe"; Flags: deletevalue
Root: HKA; Subkey: "{#Capabilities}\FileAssociations"; ValueType: none; ValueName: ".mka"; Flags: deletevalue
Root: HKA; Subkey: "{#Capabilities}\FileAssociations"; ValueType: none; ValueName: ".strophe"; Flags: deletevalue
Root: HKA; Subkey: "Software\Classes\{#MatroskaType}"; ValueType: none; Flags: deletekey
Root: HKA; Subkey: "Software\Classes\{#StropheType}"; ValueType: none; Flags: deletekey
; The former name's entries. Its settings stay beside them.
Root: HKA; Subkey: "Software\Titania\{#Former}\Capabilities"; ValueType: none; Flags: deletekey
Root: HKA; Subkey: "Software\RegisteredApplications"; ValueType: none; ValueName: "{#Former}"; Flags: deletevalue
Root: HKA; Subkey: "Software\Classes\Applications\{#FormerExe}"; ValueType: none; Flags: deletekey
Root: HKA; Subkey: "Software\Titania\Strophe\Capabilities"; ValueType: none; Flags: deletekey
Root: HKA; Subkey: "Software\RegisteredApplications"; ValueType: none; ValueName: "Strophe"; Flags: deletevalue
Root: HKA; Subkey: "Software\Classes\Applications\Strophe.exe"; ValueType: none; Flags: deletekey

[Code]
// Preserve defaults belonging to other applications.
procedure RemoveDefault(Extension, ProgId: String);
var
  Key, Value: String;
begin
  Key := 'Software\Classes\' + Extension;
  if RegQueryStringValue(HKCU, Key, '', Value) and (Value = ProgId) then
    RegDeleteValue(HKCU, Key, '');
  RegDeleteKeyIfEmpty(HKCU, Key);
end;

procedure CurStepChanged(CurStep: TSetupStep);
begin
  if CurStep = ssPostInstall then
  begin
    RemoveDefault('.mka', '{#MatroskaType}');
    RemoveDefault('.strophe', '{#StropheType}');
  end;
end;

procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
begin
  if CurUninstallStep = usPostUninstall then
    RemoveDefault('.sofi', '{#SophiaType}');
end;
