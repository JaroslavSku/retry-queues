# Show Integration Engine Status
# Spust: .\show-integration-engine.ps1
# Pouze ukaze jestli bezi, NEZABIJE

Write-Host "========================================" -ForegroundColor Cyan
Write-Host "  Integration Engine Status" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""

# Najdi vsechny node.exe procesy
$nodeProcesses = Get-WmiObject Win32_Process -Filter "name='node.exe'" | Select-Object ProcessId, CommandLine, CreationDate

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
    Write-Host "[STATUS] Integration-engine: " -NoNewline -ForegroundColor White
    Write-Host "NOT RUNNING" -ForegroundColor Red
    Write-Host ""
    Write-Host "Ostatni node.exe procesy (celkem $($nodeProcesses.Count)):" -ForegroundColor Gray
    foreach ($proc in $nodeProcesses) {
        $cmdShort = $proc.CommandLine.Substring(0, [Math]::Min(100, $proc.CommandLine.Length))
        Write-Host "  PID $($proc.ProcessId): $cmdShort..." -ForegroundColor DarkGray
    }
    Write-Host ""
    exit 0
}

# Ukaz integration-engine procesy
Write-Host "[STATUS] Integration-engine: " -NoNewline -ForegroundColor White
Write-Host "RUNNING ($($ieProcesses.Count) proces(y))" -ForegroundColor Green
Write-Host ""

foreach ($proc in $ieProcesses) {
    $startTime = [Management.ManagementDateTimeConverter]::ToDateTime($proc.CreationDate)
    $uptime = (Get-Date) - $startTime

    Write-Host "  PID:    " -NoNewline -ForegroundColor White
    Write-Host "$($proc.ProcessId)" -ForegroundColor Cyan

    Write-Host "  Uptime: " -NoNewline -ForegroundColor White
    Write-Host "$($uptime.Hours)h $($uptime.Minutes)m $($uptime.Seconds)s" -ForegroundColor Yellow

    Write-Host "  CMD:    " -NoNewline -ForegroundColor White
    $cmdShort = $proc.CommandLine.Substring(0, [Math]::Min(120, $proc.CommandLine.Length))
    Write-Host "$cmdShort..." -ForegroundColor Gray

    Write-Host ""
}

Write-Host "Pro zabiti pouzij: " -NoNewline -ForegroundColor White
Write-Host ".\kill-integration-engine.ps1" -ForegroundColor Cyan
Write-Host ""
