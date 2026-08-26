$sourceDest = @{
    "C:\Users\dell\AppData\Local\Android" = "D:\AppDevelopment\Android"
    "C:\Users\dell\.android" = "D:\AppDevelopment\.android"
    "C:\Users\dell\.gradle" = "D:\AppDevelopment\.gradle"
    "C:\Users\dell\AppData\Local\Pub" = "D:\AppDevelopment\Pub"
}

# Wait! For .gemini, I will not include it here because doing it while Antigravity runs breaks it.
# Wait, actually I will include it but I'll instruct the user. Let's just exclude .gemini here so the script doesn't break the current session.

# Stop some common services/processes if running
Write-Host "Stopping any running Android emulators or adb servers..."
Stop-Process -Name "qemu-system-x86_64" -Force -ErrorAction SilentlyContinue
Stop-Process -Name "adb" -Force -ErrorAction SilentlyContinue

foreach ($src in $sourceDest.Keys) {
    $dst = $sourceDest[$src]
    
    if (Test-Path $src) {
        Write-Host "`nMigrating $src to $dst..."
        
        # Check if the source is already a junction
        $item = Get-Item $src -ErrorAction SilentlyContinue
        if ($item.LinkType -eq "Junction") {
            Write-Host "$src is already a junction. Skipping."
            continue
        }

        # Create destination parent directory if it doesn't exist
        $dstParent = Split-Path $dst -Parent
        if (-not (Test-Path $dstParent)) {
            New-Item -ItemType Directory -Path $dstParent -Force | Out-Null
        }

        # Use robocopy to move the directory safely without /COPYALL
        robocopy $src $dst /MOVE /E /R:2 /W:2
        
        if ($LASTEXITCODE -ge 8) {
            Write-Host "WARNING: robocopy encountered errors while moving $src. Some files may be locked. Exit code: $LASTEXITCODE"
        } else {
            # Since robocopy /MOVE deletes the source directory if successful, we can create the junction now
            if (Test-Path $src) {
                Write-Host "Removing leftover source directory (some files might have been locked)..."
                Remove-Item -Path $src -Recurse -Force -ErrorAction SilentlyContinue
            }
            
            Write-Host "Creating directory junction from $src to $dst"
            cmd /c mklink /J "$src" "$dst"
        }
    } else {
        Write-Host "Source $src does not exist. Skipping."
    }
}

Write-Host "`nMigration complete!"
