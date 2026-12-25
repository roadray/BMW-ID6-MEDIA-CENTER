# Builds dist/BMW-ID6-MEDIA-CENTER.exe with the C# compiler that is part of Windows. No downloads.
# The scripts inside the EXE are the files staged or committed in git (with the line endings of .gitattributes).
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot; $fw = "$env:windir\Microsoft.NET\Framework64\v4.0.30319"
$tmp = Join-Path ([IO.Path]::GetTempPath()) ("id6exe-" + [Guid]::NewGuid().ToString('N')); New-Item -ItemType Directory $tmp | Out-Null
try {
    Push-Location $root
    $tree = git write-tree; if ($LASTEXITCODE) { throw 'git write-tree failed' }
    git archive --format=zip -o "$tmp\payload.zip" $tree -- . ':(exclude)dist' ':(exclude)windows' ':(exclude)docs/mockups'
    if ($LASTEXITCODE) { throw 'git archive failed' }
    $version = (Get-Content VERSION -Raw).Trim()
    Set-Content "$tmp\Version.cs" -Encoding UTF8 -Value @"
[assembly: System.Reflection.AssemblyTitle("BMW ID6 MEDIA CENTER")]
[assembly: System.Reflection.AssemblyProduct("BMW ID6 MEDIA CENTER (unofficial)")]
[assembly: System.Reflection.AssemblyCopyright("PolyForm Noncommercial 1.0.0 - see NOTICE")]
[assembly: System.Reflection.AssemblyVersion("$version.0")]
"@
    New-Item -ItemType Directory -Force dist | Out-Null
    & "$fw\csc.exe" /nologo /target:winexe /platform:anycpu /optimize+ /warn:4 /codepage:65001 "/out:dist\BMW-ID6-MEDIA-CENTER.exe" `
        /win32manifest:windows\app.manifest /win32icon:windows\app.ico "/resource:$tmp\payload.zip,payload.zip" "/resource:windows\frames.png,frames.png" "/resource:windows\cockpit.png,cockpit.png" "/resource:windows\hud.png,hud.png" `
        /r:System.Windows.Forms.dll /r:System.Drawing.dll "/r:$fw\System.IO.Compression.dll" windows\Program.cs windows\VirtualCar.cs "$tmp\Version.cs"
    if ($LASTEXITCODE) { throw 'compile failed' }
    Get-Item dist\BMW-ID6-MEDIA-CENTER.exe | Select-Object Name, Length
} finally { Pop-Location; Remove-Item -Recurse -Force $tmp }
