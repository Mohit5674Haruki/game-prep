$ErrorActionPreference = 'Stop'
$compiler = Join-Path $env:windir 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
$automation = Join-Path $env:windir 'Microsoft.NET\assembly\GAC_MSIL\System.Management.Automation\v4.0_3.0.0.0__31bf3856ad364e35\System.Management.Automation.dll'
foreach ($dependency in $compiler, $automation) {
    if (!(Test-Path -LiteralPath $dependency)) { throw "Missing Windows build dependency: $dependency" }
}

$outputDirectory = Join-Path $PSScriptRoot 'dist'
[void](New-Item -ItemType Directory -Path $outputDirectory -Force)
$output = Join-Path $outputDirectory 'Game Prep.exe'
$script = Join-Path $PSScriptRoot 'Game Prep.ps1'
$launcher = Join-Path $PSScriptRoot 'Launcher.cs'
& $compiler /nologo /target:winexe /platform:anycpu /optimize+ /reference:System.Windows.Forms.dll "/reference:$automation" "/resource:$script,GamePrep.ps1" "/out:$output" $launcher
if ($LASTEXITCODE -ne 0) { throw 'Game Prep failed to build.' }

$test = Start-Process -FilePath $output -ArgumentList '--self-test' -PassThru -Wait
if ($test.ExitCode -ne 0) { throw 'The executable failed its self-test.' }
Write-Output $output
