# Builds the shareable game: three .zip files in builds\ (Windows, Linux, macOS).
#
# How to run it: right-click this file > "Run with PowerShell", or in a
# terminal in the project folder:
#     powershell -ExecutionPolicy Bypass -File tools\build_release.ps1
#
# It needs Godot 4.8 and Godot's "export templates" (in Godot: Editor > Manage
# Export Templates > Download and Install; about 1.35 GB, only once).
# Add  -Only Windows  to build just one.

param(
    [string]$Godot = "$env:USERPROFILE\Godot\Godot_v4.8-stable_win64_console.exe",
    [string]$Only = ""
)

$project = Split-Path -Parent $PSScriptRoot
Set-Location $project
if (-not (Test-Path $Godot)) {
    Write-Host "Can't find Godot at $Godot. Add  -Godot C:\path\to\Godot...exe" -ForegroundColor Red
    exit 1
}
$line = Select-String -Path "project.godot" -Pattern '^config/version="(.+)"'
$version = $line.Matches[0].Groups[1].Value
Write-Host "Building Trash Tide v$version"

# Fresh icon and licenses, then make sure everything is imported.
& $Godot --headless --path . --script res://tools/make_icon.gd | Out-Null
& $Godot --headless --path . --script res://tools/make_licenses.gd | Out-Null
& $Godot --headless --path . --import | Out-Null

$targets = @(
    @{ Preset = "Windows"; Folder = "windows"; File = "TrashTide.exe" },
    @{ Preset = "Linux"; Folder = "linux"; File = "TrashTide.x86_64" },
    @{ Preset = "macOS"; Folder = "macos"; File = "TrashTide.zip" }
)
$failed = 0
foreach ($t in $targets) {
    if ($Only -ne "" -and $Only -ne $t.Preset) { continue }
    $folder = Join-Path "builds" $t.Folder
    New-Item -ItemType Directory -Force $folder | Out-Null
    $file = Join-Path $folder $t.File
    if (Test-Path $file) { Remove-Item $file }
    & $Godot --headless --path . --export-release $t.Preset $file | Out-Null
    if (-not (Test-Path $file)) {
        Write-Host "  $($t.Preset): FAILED (are the export templates installed?)" -ForegroundColor Red
        $failed++
        continue
    }
    $zip = "builds\TrashTide-v$version-$($t.Folder).zip"
    if ($t.Preset -eq "macOS") {
        Copy-Item $file $zip -Force
    } else {
        Copy-Item "LICENSES.txt" $folder -Force
        Copy-Item "docs\HOW_TO_PLAY.txt" $folder -Force
        Compress-Archive -Path "$folder\*" -DestinationPath $zip -Force
    }
    $mb = [math]::Round((Get-Item $zip).Length / 1MB)
    Write-Host "  $($t.Preset): $zip ($mb MB)" -ForegroundColor Green
}
exit $failed
