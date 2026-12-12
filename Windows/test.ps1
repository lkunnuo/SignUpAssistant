param([Parameter(Mandatory=$true)][string]$Exe)
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.Windows.Forms
$exePath=(Resolve-Path $Exe).Path
function Assert-Result($ok, $reason) {
    if (!$ok) { throw $reason }
    Write-Output "PASS $reason"
}
$icon=[Drawing.Icon]::ExtractAssociatedIcon($exePath)
$src=New-Object Drawing.Icon((Join-Path $PSScriptRoot 'Cloud02A.ico'),$icon.Size)
$a=$icon.ToBitmap()
$b=$src.ToBitmap()
for ($y=0;$y -lt $a.Height;$y++){
    for ($x=0;$x -lt $a.Width;$x++){
        if ($a.GetPixel($x,$y).ToArgb() -ne $b.GetPixel($x,$y).ToArgb()) { throw 'Icon mismatch' }
    }
}
Assert-Result ($a.Width -ge 16) "Shell icon pixels $($a.Width)"


$temp = Join-Path ([IO.Path]::GetTempPath()) ([Guid]::NewGuid().ToString())
New-Item -ItemType Directory -Path $temp | Out-Null
$test = Join-Path $temp "Tests.exe"
& "$env:WINDIR\Microsoft.NET\Framework64\v4.0.30319\csc.exe" /nologo "/r:$exePath" "/out:$test" "$PSScriptRoot\Tests.cs"
if ($LASTEXITCODE) { throw "Test build failed" }
Copy-Item $exePath $temp
& $test $exePath
if ($LASTEXITCODE) { throw "Tests failed" }
