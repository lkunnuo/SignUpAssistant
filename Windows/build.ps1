param([Parameter(Mandatory=$true)][string]$Out,[string]$Cache)
$ErrorActionPreference = 'Stop'
$Out = (New-Item -ItemType Directory -Path $Out).FullName
if (!$Cache) { $Cache = Join-Path $Out 'packages' }
$Cache = (New-Item -ItemType Directory -Path $Cache -Force).FullName
$stage = (New-Item -ItemType Directory -Path "$Out\SignUpAssistant").FullName
Push-Location $PSScriptRoot
try {
    foreach($entry in Get-Content packages.lock) {
        $pair,$hash=$entry.Split(' ')
        $key,$version=$pair.Split('/')
        $zip="$Cache\$key.$version.zip"
        if (!(Test-Path $zip)) {
            Invoke-WebRequest "https://api.nuget.org/v3-flatcontainer/$pair/$key.$version.nupkg" -OutFile $zip
        }
        if ((Get-FileHash $zip).Hash -ne $hash) { throw "Hash mismatch: $key" }
        $dest="$Out\unpacked\$key"
        Expand-Archive $zip $dest
        $target=if ($key -in 'mailkit','mimekit.core') {'net48'} else {'net462'}
        Copy-Item "$dest\lib\$target\$key.dll" -Destination $stage
        if ($key -eq 'system.formats.asn1') { Copy-Item "$dest\THIRD-PARTY-NOTICES.TXT" $stage }
    }
    $refs=Get-ChildItem "$stage\*.dll" | ForEach-Object {"/r:$($_.FullName)"}
    & "$env:WINDIR\Microsoft.NET\Framework64\v4.0.30319\csc.exe" /nologo /target:winexe /optimize+ /platform:anycpu /win32icon:Cloud02A.ico /r:System.Security.dll /r:System.Web.Extensions.dll @refs "/out:$stage\SignUpAssistant.exe" Assistant.cs Gmail.cs
    if ($LASTEXITCODE) { throw 'Build failed' }
    Copy-Item practice.html,README.md,..\ATTRIBUTION.md,Dependencies.txt,packages.lock -Destination $stage
    $name = 'SignUpAssistant-8.2.2-Windows.zip'
    Compress-Archive -Path $stage -DestinationPath "$Out\$name"
    $hash = (Get-FileHash "$Out\$name" -Algorithm SHA256).Hash.ToLowerInvariant()
    "$hash  $name" | Set-Content "$Out\SHA256SUMS.txt" -Encoding ASCII
} finally { Pop-Location }
