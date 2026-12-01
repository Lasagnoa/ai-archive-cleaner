param([switch]$InstallDependencies)
$ErrorActionPreference = "Stop"

$ProjectRoot = [System.IO.Path]::GetFullPath((Split-Path -Parent $MyInvocation.MyCommand.Path))
Set-Location -LiteralPath $ProjectRoot

$OutputDirectory = Join-Path $ProjectRoot "dist"
if ((Split-Path -Leaf $ProjectRoot) -eq "Development") {
    $OutputDirectory = Join-Path (Split-Path -Parent $ProjectRoot) "Release"
}

if (-not (Test-Path -LiteralPath ".venv/Scripts/python.exe")) {
    py -3.13 -m venv .venv
    if ($LASTEXITCODE -ne 0) { throw "venv creation failed" }
    $InstallDependencies = $true
}

$Python = Join-Path $ProjectRoot ".venv\Scripts\python.exe"

if ($InstallDependencies) {
    & $Python -m pip install -r requirements-build.txt
    if ($LASTEXITCODE -ne 0) { throw "Build dependency installation failed" }
}
& $Python -B -m unittest -q test_cleanup
if ($LASTEXITCODE -ne 0) { throw "Tests failed; build cancelled" }

# These intermediate paths are cleaned at the end of this build.
foreach ($Intermediate in @("build", "AIArchiveCleaner.spec")) {
    if (Test-Path -LiteralPath (Join-Path $ProjectRoot $Intermediate)) {
        throw "Existing build input preserved: $Intermediate. Use a clean checkout or rename it first."
    }
}
$PyInstallerArgs = @(
    "--noconfirm",
    "--clean",
    "--onedir",
    "--contents-directory", "AIArchiveCleaner",
    "--copy-metadata", "psutil",
    "--windowed",
    "--distpath", (Join-Path $ProjectRoot "build\package"),
    "--name", "AIArchiveCleaner", "--version-file", "version_info.txt"
)

if (Test-Path "favicon.ico") {
    $PyInstallerArgs += @("--icon", "favicon.ico", "--add-data", "favicon.ico;.")
}
$License = Join-Path (Split-Path -Parent $ProjectRoot) "LICENSE"
if (Test-Path -LiteralPath $License -PathType Leaf) {
    $PyInstallerArgs += @("--add-data", "$License;licenses")
}

$PyInstallerArgs += "app.py"
$PreviousPyInstallerCache = $env:PYINSTALLER_CONFIG_DIR
try {
    $env:PYINSTALLER_CONFIG_DIR = Join-Path $ProjectRoot "build\pyinstaller-cache"
    & $Python -B -m PyInstaller @PyInstallerArgs
    if ($LASTEXITCODE -ne 0) { throw "PyInstaller failed" }
} finally {
    $env:PYINSTALLER_CONFIG_DIR = $PreviousPyInstallerCache
}
$Staged = (Resolve-Path -LiteralPath (Join-Path $ProjectRoot "build\package\AIArchiveCleaner")).Path
$Names = @("AIArchiveCleaner.exe", "AIArchiveCleaner")
if (Test-Path -LiteralPath $OutputDirectory) {
    $Output = Get-Item -LiteralPath $OutputDirectory -Force
    if (-not $Output.PSIsContainer -or ($Output.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
        throw "Invalid release directory: $OutputDirectory"
    }
} else {
    New-Item -ItemType Directory -Path $OutputDirectory | Out-Null
}

$Previous = Join-Path $ProjectRoot "build\previous-release"
New-Item -ItemType Directory -Path $Previous | Out-Null
$BackedUp = @()
$Published = @()
foreach ($Name in $Names) {
    $From = Join-Path $Staged $Name
    $To = Join-Path $OutputDirectory $Name
    if (-not (Test-Path -LiteralPath $From)) { throw "Build output missing: $From" }
    $Existing = Get-Item -LiteralPath $To -Force -ErrorAction SilentlyContinue
    if ($null -eq $Existing) { continue }
    if (($Existing.Attributes -band [IO.FileAttributes]::ReparsePoint) -or $Existing.PSIsContainer -ne ($Name -eq "AIArchiveCleaner")) {
        throw "Unexpected release item: $To"
    }
    if ($Existing.PSIsContainer) {
        foreach ($Item in Get-ChildItem -LiteralPath $To -Recurse -Force) {
            $Relative = $Item.FullName.Substring($To.Length + 1)
            $Packaged = Join-Path $From $Relative
            $Kind = if ($Item.PSIsContainer) { "Container" } else { "Leaf" }
            if (($Item.Attributes -band [IO.FileAttributes]::ReparsePoint) -or
                    -not (Test-Path -LiteralPath $Packaged -PathType $Kind)) {
                throw "Existing file preserved: $($Item.FullName)"
            }
        }
    }
}
try {
    foreach ($Name in $Names) {
        $To = Join-Path $OutputDirectory $Name
        if (Test-Path -LiteralPath $To) {
            Move-Item -LiteralPath $To -Destination $Previous
            $BackedUp += $Name
        }
    }
    foreach ($Name in $Names) {
        Move-Item -LiteralPath (Join-Path $Staged $Name) -Destination $OutputDirectory
        $Published += $Name
    }
} catch {
    foreach ($Name in $Published) {
        Move-Item -LiteralPath (Join-Path $OutputDirectory $Name) -Destination $Staged
    }
    foreach ($Name in $BackedUp) {
        Move-Item -LiteralPath (Join-Path $Previous $Name) -Destination $OutputDirectory
    }
    throw
}

foreach ($RelativeOutput in @("build", "AIArchiveCleaner.spec")) {
    $CleanupTarget = [System.IO.Path]::GetFullPath((Join-Path $ProjectRoot $RelativeOutput))
    if (-not $CleanupTarget.StartsWith($ProjectRoot + [System.IO.Path]::DirectorySeparatorChar, [System.StringComparison]::OrdinalIgnoreCase)) {
        throw "Invalid build cleanup path"
    }
    if (Test-Path -LiteralPath $CleanupTarget) {
        $CleanupItem = Get-Item -LiteralPath $CleanupTarget -Force
        if ($CleanupItem.Attributes -band [System.IO.FileAttributes]::ReparsePoint) { throw "Refusing linked build output" }
        Remove-Item -LiteralPath $CleanupTarget -Recurse -Force
    }
}

Write-Host "Built: $(Join-Path $OutputDirectory 'AIArchiveCleaner.exe')"
