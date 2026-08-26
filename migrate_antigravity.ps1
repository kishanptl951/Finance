$src = "C:\Users\dell\.gemini"
$dst = "D:\AppDevelopment\.gemini"

if (Test-Path $src) {
    Write-Host "Migrating $src to $dst..."
    
    # Check if the source is already a junction
    $item = Get-Item $src -ErrorAction SilentlyContinue
    if ($item.LinkType -eq "Junction") {
        Write-Host "$src is already a junction. Skipping."
        exit
    }

    # Create destination parent directory if it doesn't exist
    $dstParent = Split-Path $dst -Parent
    if (-not (Test-Path $dstParent)) {
        New-Item -ItemType Directory -Path $dstParent -Force | Out-Null
    }

    # Use robocopy to move the directory safely
    robocopy $src $dst /MOVE /E /R:2 /W:2
    
    if ($LASTEXITCODE -ge 8) {
        Write-Host "WARNING: robocopy encountered errors while moving $src. Ensure your code editor (VS Code, Cursor, etc.) and the Antigravity extension are fully closed. Exit code: $LASTEXITCODE"
    } else {
        # Since robocopy /MOVE deletes the source directory if successful, we can create the junction now
        if (Test-Path $src) {
            Write-Host "Removing leftover source directory (some files might have been locked)..."
            Remove-Item -Path $src -Recurse -Force -ErrorAction SilentlyContinue
        }
        
        Write-Host "Creating directory junction from $src to $dst"
        cmd /c mklink /J "$src" "$dst"
        Write-Host "`nAntigravity migration complete! You can now restart your code editor."
    }
} else {
    Write-Host "Source $src does not exist. Skipping."
}
