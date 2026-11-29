#define AppName "BMW ID6 MEDIA CENTER"
#define AppVersion "0.1.0"
[Setup]
AppId={{A4F3C79A-92E2-4DA2-9B65-0A1A8D2C6F11}
AppName={#AppName}
AppVersion={#AppVersion}
DefaultDirName={autopf}\BMW ID6 MEDIA CENTER
DefaultGroupName={#AppName}
OutputBaseFilename=BMW-ID6-MEDIA-CENTER-Setup
ArchitecturesInstallIn64BitMode=x64
PrivilegesRequired=lowest
Compression=lzma
SolidCompression=yes
[Files]
Source: "..\dist\BMW-ID6-MEDIA-CENTER\*"; DestDir: "{app}"; Flags: recursesubdirs ignoreversion
[Icons]
Name: "{group}\BMW ID6 MEDIA CENTER"; Filename: "{app}\BMW-ID6-MEDIA-CENTER.exe"
