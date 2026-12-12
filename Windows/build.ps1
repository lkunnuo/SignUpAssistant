param([Parameter(Mandatory=$true)][string]$Out)
$ErrorActionPreference = 'Stop'
$Out = (New-Item -ItemType Directory -Path $Out).FullName
$stage = (New-Item -ItemType Directory -Path "$Out\SignUpAssistant").FullName
Push-Location $PSScriptRoot
try {
    & "$env:WINDIR\Microsoft.NET\Framework64\v4.0.30319\csc.exe" /nologo /target:winexe /optimize+ /platform:anycpu /win32icon:Cloud02A.ico /r:System.Security.dll /r:System.Web.Extensions.dll "/out:$stage\SignUpAssistant.exe" Assistant.cs
    if ($LASTEXITCODE) { throw 'Build failed' }
    Copy-Item practice.html,README.md,..\ATTRIBUTION.md -Destination $stage
    $name = 'SignUpAssistant-8.2.1-Windows.zip'
    Compress-Archive -Path $stage -DestinationPath "$Out\$name"
    $hash = (Get-FileHash "$Out\$name" -Algorithm SHA256).Hash.ToLowerInvariant()
    "$hash  $name" | Set-Content "$Out\SHA256SUMS.txt" -Encoding ASCII
} finally { Pop-Location }
