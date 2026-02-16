# Kill Integration Engine
# Spust: .\kill-integration-engine.ps1
# Nebo z jineho adresare: C:\Workspace\rabbit-scripts\powershell\kill-integration-engine.ps1

Write-Host "========================================" -ForegroundColor Cyan
Write-Host "  Kill Integration Engine" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""

# Najdi vsechny node.exe procesy
$nodeProcesses = Get-WmiObject Win32_Process -Filter "name='node.exe'" | Select-Object ProcessId, CommandLine

if ($nodeProcesses.Count -eq 0) {
    Write-Host "[INFO] Zadne node.exe procesy nebezi" -ForegroundColor Yellow
    Write-Host ""
    exit 0
}

# Filtruj integration-engine procesy
$ieProcesses = $nodeProcesses | Where-Object {
    $_.CommandLine -like "*integration-engine*" -or
    $_.CommandLine -like "*dev-start*" -or
    $_.CommandLine -like "*ts-node-dev*"
}

if ($ieProcesses.Count -eq 0) {
    Write-Host "[INFO] Integration-engine NEBEZI" -ForegroundColor Yellow
    Write-Host ""
    Write-Host "Bezici node.exe procesy (celkem $($nodeProcesses.Count)):" -ForegroundColor Gray
    foreach ($proc in $nodeProcesses) {
        $cmdShort = $proc.CommandLine.Substring(0, [Math]::Min(100, $proc.CommandLine.Length))
        Write-Host "  PID $($proc.ProcessId): $cmdShort..." -ForegroundColor Gray
    }
    Write-Host ""
    exit 0
}

# Ukaz nalezene integration-engine procesy
Write-Host "[FOUND] Integration-engine procesy:" -ForegroundColor Green
Write-Host ""
foreach ($proc in $ieProcesses) {
    Write-Host "  PID: $($proc.ProcessId)" -ForegroundColor White
    $cmdShort = $proc.CommandLine.Substring(0, [Math]::Min(120, $proc.CommandLine.Length))
    Write-Host "  CMD: $cmdShort..." -ForegroundColor Gray
    Write-Host ""
}

# Zabij procesy
Write-Host "Zabijem $($ieProcesses.Count) proces(y)..." -ForegroundColor Yellow
foreach ($proc in $ieProcesses) {
    try {
        Stop-Process -Id $proc.ProcessId -Force
        Write-Host "[OK] Killed PID $($proc.ProcessId)" -ForegroundColor Green
    } catch {
        Write-Host "[ERROR] Failed to kill PID $($proc.ProcessId): $_" -ForegroundColor Red
    }
}

Write-Host ""
Write-Host "[✓] Done!" -ForegroundColor Green
Write-Host ""
