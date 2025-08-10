# === CONFIG ===
$extensions = @("*.exe", "*.dll", "*.tmp", "*.png", "*.jpg", "*.mp3", "*.mp4", "*.mov", "*.html", "*.lua")
$scanTargets = @(
    "$env:USERPROFILE\Downloads",
    "$env:USERPROFILE\Documents",
    "$env:WINDIR\SysWOW64",
    "$env:WINDIR\System32"
)
$docsPath = [Environment]::GetFolderPath("MyDocuments")
$outputFolder = Join-Path $docsPath "PCCheckFlags"
$logFile = Join-Path $outputFolder "FlaggedFiles_$(Get-Date -Format 'yyyyMMdd_HHmmss').txt"

# Create output folder if not exists
if (-not (Test-Path $outputFolder)) {
    New-Item -Path $outputFolder -ItemType Directory | Out-Null
}

$sigcheckPath = Join-Path (Get-Location) "sigcheck64.exe"

if (-not (Test-Path $sigcheckPath)) {
    Write-Error "sigcheck64.exe NOT FOUND in current directory! Please add it and rerun."
    exit
}

Write-Host "Using sigcheck64 at: $sigcheckPath"
Write-Host "Starting scan..."

function Scan-File {
    param([string]$filePath)

    $args = "-a -e -h -nobanner `"$filePath`""
    $procInfo = New-Object System.Diagnostics.ProcessStartInfo
    $procInfo.FileName = $sigcheckPath
    $procInfo.Arguments = $args
    $procInfo.UseShellExecute = $false
    $procInfo.RedirectStandardOutput = $true
    $procInfo.CreateNoWindow = $true

    $proc = New-Object System.Diagnostics.Process
    $proc.StartInfo = $procInfo
    $proc.Start() | Out-Null
    $output = $proc.StandardOutput.ReadToEnd()
    $proc.WaitForExit()

    # Extract flags in format [A], [G], [U], etc.
    $flags = ([regex]::Matches($output, '\[[A-Za-z0-9]+\]') | ForEach-Object { $_.Value }) -join " "

    if ($flags) {
        $line = "[FLAGGED] $filePath => Flags: $flags"
        Write-Host $line
        Add-Content -Path $logFile -Value $line
    }
    elseif ($output -match "Verified:\s+Unsigned") {
        $line = "[FLAGGED - UNSIGNED] $filePath"
        Write-Host $line
        Add-Content -Path $logFile -Value $line
    }
}

foreach ($target in $scanTargets) {
    if (Test-Path $target) {
        Write-Host "`nScanning: $target"
        Get-ChildItem -Path $target -Include $extensions -File -Recurse -ErrorAction SilentlyContinue | ForEach-Object {
            Scan-File $_.FullName
        }
    }
}

Write-Host "`nScanning other files on C:\ drive..."

Get-ChildItem -Path "C:\" -Include $extensions -File -Recurse -ErrorAction SilentlyContinue | Where-Object {
    $p = $_.FullName.ToLower()
    -not ($scanTargets | ForEach-Object { $p.StartsWith($_.ToLower()) })
} | ForEach-Object {
    Scan-File $_.FullName
}

Write-Host "`nScan complete. Results saved to: $logFile"
