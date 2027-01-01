; Keep the old ProgID working for existing .strophe associations.

#define SophiaType AppUserModelId + ".Sofi"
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
; Offer both extensions. Preserve existing defaults, including third-party players.
Root: HKA; Subkey: "Software\Classes\{#SophiaType}"; ValueType: string; ValueName: ""; ValueData: "Sophia album"; Flags: uninsdeletekey
Root: HKA; Subkey: "Software\Classes\{#SophiaType}"; ValueType: string; ValueName: "FriendlyTypeName"; ValueData: "Sophia album"
Root: HKA; Subkey: "Software\Classes\{#SophiaType}\DefaultIcon"; ValueType: string; ValueName: ""; ValueData: "{app}\{#AppExe},0"
Root: HKA; Subkey: "Software\Classes\{#SophiaType}\shell\open\command"; ValueType: string; ValueName: ""; ValueData: """{app}\{#AppExe}"" ""%1"""
Root: HKA; Subkey: "Software\Classes\.sofi"; ValueType: string; ValueName: ""; ValueData: "{#SophiaType}"; Flags: createvalueifdoesntexist uninsdeletekeyifempty
Root: HKA; Subkey: "Software\Classes\.sofi\OpenWithProgids"; ValueType: string; ValueName: "{#SophiaType}"; ValueData: ""; Flags: uninsdeletevalue uninsdeletekeyifempty
Root: HKA; Subkey: "Software\Classes\Applications\{#AppExe}\SupportedTypes"; ValueType: string; ValueName: ".sofi"; ValueData: ""
Root: HKA; Subkey: "{#Capabilities}\FileAssociations"; ValueType: string; ValueName: ".sofi"; ValueData: "{#SophiaType}"
Root: HKA; Subkey: "Software\Classes\{#StropheType}"; ValueType: string; ValueName: ""; ValueData: "Strophe"; Flags: uninsdeletekey
Root: HKA; Subkey: "Software\Classes\{#StropheType}"; ValueType: string; ValueName: "FriendlyTypeName"; ValueData: "Strophe"
Root: HKA; Subkey: "Software\Classes\{#StropheType}\DefaultIcon"; ValueType: string; ValueName: ""; ValueData: "{app}\{#AppExe},0"
Root: HKA; Subkey: "Software\Classes\{#StropheType}\shell\open\command"; ValueType: string; ValueName: ""; ValueData: """{app}\{#AppExe}"" ""%1"""
Root: HKA; Subkey: "Software\Classes\.strophe"; ValueType: string; ValueName: ""; ValueData: "{#StropheType}"; Flags: createvalueifdoesntexist uninsdeletekeyifempty
Root: HKA; Subkey: "Software\Classes\.strophe\OpenWithProgids"; ValueType: string; ValueName: "{#StropheType}"; ValueData: ""; Flags: uninsdeletevalue uninsdeletekeyifempty
Root: HKA; Subkey: "Software\Classes\Applications\{#AppExe}\SupportedTypes"; ValueType: string; ValueName: ".strophe"; ValueData: ""
Root: HKA; Subkey: "{#Capabilities}\FileAssociations"; ValueType: string; ValueName: ".strophe"; ValueData: "{#StropheType}"
; The former name's entries. Its settings stay beside them.
Root: HKA; Subkey: "Software\Titania\{#Former}\Capabilities"; ValueType: none; Flags: deletekey
Root: HKA; Subkey: "Software\RegisteredApplications"; ValueType: none; ValueName: "{#Former}"; Flags: deletevalue
Root: HKA; Subkey: "Software\Classes\Applications\{#FormerExe}"; ValueType: none; Flags: deletekey
Root: HKA; Subkey: "Software\Titania\Strophe\Capabilities"; ValueType: none; Flags: deletekey
Root: HKA; Subkey: "Software\RegisteredApplications"; ValueType: none; ValueName: "Strophe"; Flags: deletevalue
Root: HKA; Subkey: "Software\Classes\Applications\Strophe.exe"; ValueType: none; Flags: deletekey

[Code]
// Only remove values still pointing to this installer on uninstall.
procedure RemoveDefault(Extension, ProgId: String);
var
  Key, Value: String;
begin
  Key := 'Software\Classes\' + Extension;
  if RegQueryStringValue(HKCU, Key, '', Value) and (Value = ProgId) then
    RegDeleteValue(HKCU, Key, '');
  RegDeleteKeyIfEmpty(HKCU, Key);
end;

procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
begin
  if CurUninstallStep = usPostUninstall then
  begin
    RemoveDefault('.sofi', '{#SophiaType}');
    RemoveDefault('.strophe', '{#StropheType}');
  end;
end;
