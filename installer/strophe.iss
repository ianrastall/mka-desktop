; Added to the shared Titania.iss by build.ps1: the .strophe file type, and what the app left behind under its former name.

#define StropheType AppUserModelId + ".Strophe"
#define Capabilities "Software\Titania\" + AppName + "\Capabilities"
#define Former "MKA Desktop"
#define FormerExe "MkaDesktop.exe"

[InstallDelete]
Type: files; Name: "{userprograms}\{#Former}.lnk"
Type: files; Name: "{app}\{#FormerExe}"

[Registry]
; The type is this app's own, so it is opened with it from the start. .mka is only offered: see Build-TitaniaInstaller.ps1.
Root: HKA; Subkey: "Software\Classes\{#StropheType}"; ValueType: string; ValueName: ""; ValueData: "Strophe"; Flags: uninsdeletekey
Root: HKA; Subkey: "Software\Classes\{#StropheType}"; ValueType: string; ValueName: "FriendlyTypeName"; ValueData: "Strophe"
Root: HKA; Subkey: "Software\Classes\{#StropheType}\DefaultIcon"; ValueType: string; ValueName: ""; ValueData: "{app}\{#AppExe},0"
Root: HKA; Subkey: "Software\Classes\{#StropheType}\shell\open\command"; ValueType: string; ValueName: ""; ValueData: """{app}\{#AppExe}"" ""%1"""
Root: HKA; Subkey: "Software\Classes\.strophe"; ValueType: string; ValueName: ""; ValueData: "{#StropheType}"; Flags: uninsdeletevalue uninsdeletekeyifempty
Root: HKA; Subkey: "Software\Classes\.strophe"; ValueType: string; ValueName: "PerceivedType"; ValueData: "audio"; Flags: uninsdeletevalue
Root: HKA; Subkey: "Software\Classes\.strophe\OpenWithProgids"; ValueType: string; ValueName: "{#StropheType}"; ValueData: ""; Flags: uninsdeletevalue uninsdeletekeyifempty
Root: HKA; Subkey: "Software\Classes\Applications\{#AppExe}\SupportedTypes"; ValueType: string; ValueName: ".strophe"; ValueData: ""
Root: HKA; Subkey: "{#Capabilities}\FileAssociations"; ValueType: string; ValueName: ".strophe"; ValueData: "{#StropheType}"
; The former name's entries. Its settings stay beside them.
Root: HKA; Subkey: "Software\Titania\{#Former}\Capabilities"; ValueType: none; Flags: deletekey
Root: HKA; Subkey: "Software\RegisteredApplications"; ValueType: none; ValueName: "{#Former}"; Flags: deletevalue
Root: HKA; Subkey: "Software\Classes\Applications\{#FormerExe}"; ValueType: none; Flags: deletekey
