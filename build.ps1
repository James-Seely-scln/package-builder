# build.ps1
# Interactive Windows PowerShell script for selecting, checking out, and building sources
# Fully metadata-driven, handles numeric tag sorting, builds inside container to avoid hangs

$portsDir = Join-Path $PSScriptRoot "PORTS"
$srcDir   = Join-Path $PSScriptRoot "src"
$buildDir = Join-Path $PSScriptRoot "build" # Renamed to avoid confusion with the container's /build

# Step 1: Show available ports
$ports = Get-ChildItem -Path $portsDir -Directory | Select-Object -ExpandProperty Name
if ($ports.Count -eq 0) {
    Write-Error "No ports found in the PORTS directory."
    exit 1
}
Write-Host "Available ports to build:"
for ($i=0; $i -lt $ports.Count; $i++) {
    Write-Host "[$i] $($ports[$i])"
}

# Step 2: User selects a port
$portIndex = Read-Host "Enter the number of the port you want to build"
if (-not ($portIndex -match "^\d+$") -or [int]$portIndex -ge $ports.Count -or [int]$portIndex -lt 0) {
    Write-Error "Invalid selection. Please enter a number from the list."
    exit 1
}
$portIndex = [int]$portIndex
$selectedPort = $ports[$portIndex]
Write-Host "Selected port: $selectedPort"

# Step 3: Load metadata.json for selected port
try {
    # --- FIX START ---
    # Correctly join the path components by nesting the Join-Path calls.
    $portPath = Join-Path $portsDir $selectedPort
    $metadataFile = Join-Path $portPath "metadata.json"
    # --- FIX END ---

    if (-not (Test-Path $metadataFile)) {
        throw "Metadata file not found for $selectedPort. Expected: $metadataFile"
    }
    $metadata = Get-Content $metadataFile | ConvertFrom-Json
} catch {
    Write-Error "Failed to load metadata for $selectedPort. $_"
    exit 1
}

$repoUrl = $metadata.repo
Write-Host "Repository URL: $repoUrl"

# --- FIX START ---
# Apply the same fix for the APTBUILD script path.
$aptBuildFile = Join-Path $portPath $metadata.aptbuild
# --- FIX END ---

if (-not (Test-Path $aptBuildFile)) {
    Write-Error "APTBUILD script not found at $aptBuildFile"
    exit 1
}
Write-Host "APTBUILD script: $aptBuildFile"

# Step 4: Prepare source directory
git config --global core.autocrlf false
$targetDir = Join-Path $srcDir $selectedPort
if (-not (Test-Path $targetDir)) {
    Write-Host "Cloning $repoUrl into $targetDir..."
    git clone $repoUrl $targetDir
} else {
    Write-Host "Updating existing repo in $targetDir..."
    # A safer way to clean the repo
    Push-Location $targetDir
    git fetch --all --tags --prune
    git reset --hard
    git clean -fdx
    Pop-Location
}

# Step 5: Fetch all tags and sort numerically
$tags = git -C $targetDir tag | Sort-Object { try { [version]($_ -replace '[^\d.]','' -replace '^\.|\.$') } catch { } } -Descending
if ($tags.Count -eq 0) {
    Write-Error "No tags found in repo!"
    exit 1
}

Write-Host "Available versions:"
for ($i=0; $i -lt $tags.Count; $i++) {
    Write-Host "[$i] $($tags[$i])"
}

# Step 6: User selects version
$tagIndex = Read-Host "Enter the number of the version you want to build"
if (-not ($tagIndex -match "^\d+$") -or [int]$tagIndex -ge $tags.Count -or [int]$tagIndex -lt 0) {
    Write-Error "Invalid selection. Please enter a number from the list."
    exit 1
}
$tagIndex = [int]$tagIndex
$selectedTag = $tags[$tagIndex]
Write-Host "Checking out version: $selectedTag"
git -C $targetDir checkout $selectedTag

# Step 7: Set environment variable for Docker Compose to find the correct APTBUILD script
$env:APTBUILD_TARGET = $selectedPort

# Step 8: Ensure output folder exists on the host
if (-not (Test-Path $buildDir)) {
    New-Item -ItemType Directory -Path $buildDir | Out-Null
}

# Step 9: Start Docker Compose
Write-Host "Starting Docker build for $selectedPort version $selectedTag..."
docker compose up --build --abort-on-container-exit

# Step 10: The APTBUILD script now handles copying the file to the shared /build volume.
# No extra copy step is needed here.
Write-Host "Build completed. .deb files are in the .\build directory."