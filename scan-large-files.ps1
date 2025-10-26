# scan-large-files.ps1
param(
    [string]$WorkspaceRoot = "C:\Users\Yon\Downloads\elevate-health"
)

Write-Host "Scanning $WorkspaceRoot for large files..."
try {
    $files = Get-ChildItem -Path $WorkspaceRoot -Recurse -File -ErrorAction Continue | 
        Where-Object { $_ -ne $null } |
        Sort-Object Length -Descending |
        Select-Object -First 50

    if ($files.Count -eq 0) {
        Write-Host "No files found in the workspace."
        exit
    }

    Write-Host "`nTop 50 largest files:"
    $files | ForEach-Object {
        $mb = [math]::Round($_.Length / 1MB, 2)
        Write-Host ("{0,10:N2} MB  {1}" -f $mb, $_.FullName)
    }

    $tenMB = 10 * 1024 * 1024
    $fiftyMB = 50 * 1024 * 1024
    $hundredMB = 100 * 1024 * 1024

    Write-Host "`nFile counts by size:"
    Write-Host "Files >10MB:  " ($files | Where-Object { $_.Length -gt $tenMB }).Count
    Write-Host "Files >50MB:  " ($files | Where-Object { $_.Length -gt $fiftyMB }).Count
    Write-Host "Files >100MB: " ($files | Where-Object { $_.Length -gt $hundredMB }).Count
} catch {
    Write-Host "Error occurred while scanning: $_"
}