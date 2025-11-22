# GHOST Orchestration Setup and Runner
# Helps configure and execute orchestrated GHOST operations

param(
    [Parameter(Mandatory=$false)]
    [ValidateSet("Setup", "Run", "Report", "Clean")]
    [string]$Mode = "Run",
    
    [Parameter(Mandatory=$false)]
    [string]$ConfigFile = "ghost-targets.json",
    
    [Parameter(Mandatory=$false)]
    [switch]$Interactive
)

$ErrorActionPreference = "Stop"

Write-Host @"
╔══════════════════════════════════════════╗
║      GHOST Orchestration Manager         ║
║      Zero Footprint. Maximum Impact.     ║
╚══════════════════════════════════════════╝
"@ -ForegroundColor Cyan

function Show-Menu {
    Write-Host "`n[Main Menu]" -ForegroundColor Yellow
    Write-Host "1. Setup - Create configuration files"
    Write-Host "2. Run - Execute orchestrated tests"
    Write-Host "3. Report - View test reports"
    Write-Host "4. Clean - Remove test artifacts"
    Write-Host "5. Exit"
    Write-Host ""
    
    $choice = Read-Host "Select option (1-5)"
    return $choice
}

function New-Configuration {
    Write-Host "`n[Configuration Setup]" -ForegroundColor Yellow
    
    $config = @{
        targets = @()
        credentials = @{}
        settings = @{
            parallel = $false
            throttleLimit = 5
            enablePivoting = $false
            stopOnError = $false
        }
    }
    
    # Add targets
    Write-Host "`nHow many targets do you want to test?" -ForegroundColor Cyan
    $targetCount = Read-Host "Number of targets"
    
    for ($i = 1; $i -le $targetCount; $i++) {
        Write-Host "`n[Target $i]" -ForegroundColor Yellow
        $hostname = Read-Host "Hostname or IP"
        $group = Read-Host "Group (e.g., servers, workstations)"
        
        Write-Host "Execution method options: WMI, PSRemoting, WinRS, Auto"
        $method = Read-Host "Method (default: Auto)"
        if (-not $method) { $method = "Auto" }
        
        Write-Host "Command file options:"
        Get-ChildItem -Filter "ghost-*.txt" | ForEach-Object { Write-Host "  - $($_.Name)" }
        $cmdFile = Read-Host "Command file (default: ghost-commands.txt)"
        if (-not $cmdFile) { $cmdFile = "ghost-commands.txt" }
        
        $config.targets += @{
            hostname = $hostname
            group = $group
            credential = "default"
            method = $method
            commandFile = $cmdFile
        }
    }
    
    # Add credentials
    Write-Host "`n[Credentials Setup]" -ForegroundColor Yellow
    $addCred = Read-Host "Add credential? (y/n)"
    
    if ($addCred -eq 'y') {
        $credName = "default"
        $username = Read-Host "Username (DOMAIN\User)"
        $password = Read-Host "Password" -AsSecureString
        $passwordText = [Runtime.InteropServices.Marshal]::PtrToStringAuto([Runtime.InteropServices.Marshal]::SecureStringToBSTR($password))
        
        $config.credentials[$credName] = @{
            username = $username
            password = $passwordText
        }
    }
    
    # Settings
    Write-Host "`n[Execution Settings]" -ForegroundColor Yellow
    $parallel = Read-Host "Run tests in parallel? (y/n)"
    $config.settings.parallel = ($parallel -eq 'y')
    
    $pivoting = Read-Host "Enable pivoting? (y/n)"
    $config.settings.enablePivoting = ($pivoting -eq 'y')
    
    # Save configuration
    $configJson = $config | ConvertTo-Json -Depth 3
    $configJson | Out-File -FilePath $ConfigFile -Encoding UTF8
    
    Write-Host "`n[+] Configuration saved to: $ConfigFile" -ForegroundColor Green
}

function Start-OrchestrationWrapper {
    Write-Host "`n[Starting Orchestration]" -ForegroundColor Yellow
    
    if (-not (Test-Path $ConfigFile)) {
        Write-Host "[!] Configuration file not found: $ConfigFile" -ForegroundColor Red
        Write-Host "[*] Run Setup first to create configuration" -ForegroundColor Yellow
        return
    }
    
    # Check for required scripts
    $requiredScripts = @("ghost-v2.ps1", "Invoke-GHOSTOrchestrator.ps1")
    $missingScripts = $requiredScripts | Where-Object { -not (Test-Path $_) }
    
    if ($missingScripts) {
        Write-Host "[!] Missing required scripts:" -ForegroundColor Red
        $missingScripts | ForEach-Object { Write-Host "    - $_" -ForegroundColor Red }
        return
    }
    
    # Display configuration summary
    $config = Get-Content $ConfigFile | ConvertFrom-Json
    Write-Host "`n[Configuration Summary]" -ForegroundColor Cyan
    Write-Host "Targets: $($config.targets.Count)"
    Write-Host "Groups: $(($config.targets | Group-Object -Property group).Count)"
    Write-Host "Parallel Execution: $($config.settings.parallel)"
    Write-Host "Pivoting Enabled: $($config.settings.enablePivoting)"
    
    Write-Host "`n[Target List]" -ForegroundColor Cyan
    $config.targets | ForEach-Object {
        Write-Host "  - $($_.hostname) [$($_.group)] via $($_.method)"
    }
    
    $confirm = Read-Host "`nProceed with testing? (yes/no)"
    if ($confirm -ne 'yes') {
        Write-Host "[*] Testing cancelled" -ForegroundColor Yellow
        return
    }
    
    # Execute orchestration
    Write-Host "`n[*] Starting orchestrated testing..." -ForegroundColor Green
    
    $orchestratorParams = @{
        ConfigFile = $ConfigFile
        EnablePivoting = $config.settings.enablePivoting
        Parallel = $config.settings.parallel
        StopOnError = $config.settings.stopOnError
    }
    
    if ($config.settings.throttleLimit) {
        $orchestratorParams.ThrottleLimit = $config.settings.throttleLimit
    }
    
    & .\Invoke-GHOSTOrchestrator.ps1 @orchestratorParams
}

function Show-Reports {
    Write-Host "`n[Available Reports]" -ForegroundColor Yellow
    
    $reports = Get-ChildItem -Filter "edr-test-report-*.html" | Sort-Object CreationTime -Descending
    
    if ($reports) {
        $reports | Select-Object Name, CreationTime, Length | Format-Table
        
        $latest = $reports | Select-Object -First 1
        Write-Host "`n[*] Latest report: $($latest.Name)" -ForegroundColor Cyan
        
        $open = Read-Host "Open latest report in browser? (y/n)"
        if ($open -eq 'y') {
            Start-Process $latest.FullName
        }
    } else {
        Write-Host "[!] No reports found" -ForegroundColor Red
    }
    
    # Show log files
    Write-Host "`n[Log Files]" -ForegroundColor Yellow
    $logs = Get-ChildItem -Path ".\logs" -Filter "*.log" -ErrorAction SilentlyContinue | Sort-Object CreationTime -Descending | Select-Object -First 10
    
    if ($logs) {
        $logs | Select-Object Name, CreationTime, Length | Format-Table
    } else {
        Write-Host "[!] No log files found" -ForegroundColor Red
    }
}

function Remove-TestArtifacts {
    Write-Host "`n[Cleanup]" -ForegroundColor Yellow
    
    Write-Host "This will remove:" -ForegroundColor Red
    Write-Host "  - Log files in .\logs"
    Write-Host "  - HTML reports (edr-test-report-*.html)"
    Write-Host "  - Downloaded files in .\downloads"
    
    $confirm = Read-Host "`nProceed with cleanup? (yes/no)"
    if ($confirm -ne 'yes') {
        Write-Host "[*] Cleanup cancelled" -ForegroundColor Yellow
        return
    }
    
    # Remove logs
    if (Test-Path ".\logs") {
        Remove-Item ".\logs\*" -Force -ErrorAction SilentlyContinue
        Write-Host "[+] Removed log files" -ForegroundColor Green
    }
    
    # Remove reports
    Remove-Item "edr-test-report-*.html" -Force -ErrorAction SilentlyContinue
    Write-Host "[+] Removed HTML reports" -ForegroundColor Green
    
    # Remove downloads
    if (Test-Path ".\downloads") {
        Remove-Item ".\downloads\*" -Force -ErrorAction SilentlyContinue
        Write-Host "[+] Removed downloaded files" -ForegroundColor Green
    }
    
    Write-Host "`n[+] Cleanup complete" -ForegroundColor Green
}

# Main execution
if ($Interactive) {
    do {
        $choice = Show-Menu
        
        switch ($choice) {
            "1" { New-Configuration }
            "2" { Start-OrchestrationWrapper }
            "3" { Show-Reports }
            "4" { Remove-TestArtifacts }
            "5" { 
                Write-Host "`n[*] Exiting..." -ForegroundColor Cyan
                exit 0
            }
            default {
                Write-Host "[!] Invalid option" -ForegroundColor Red
            }
        }
        
        if ($choice -ne "5") {
            Write-Host "`nPress any key to continue..."
            $null = $host.UI.RawUI.ReadKey("NoEcho,IncludeKeyDown")
        }
    } while ($choice -ne "5")
} else {
    # Non-interactive mode
    switch ($Mode) {
        "Setup" { New-Configuration }
        "Run" { Start-OrchestrationWrapper }
        "Report" { Show-Reports }
        "Clean" { Remove-TestArtifacts }
    }
}

Write-Host "`n[*] Done" -ForegroundColor Green