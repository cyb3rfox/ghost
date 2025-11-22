# GHOST Orchestrator - Windows Safe Version
# No here-strings, no complex parsing

param(
    [string]$ConfigFile = "ghost-targets.json",
    [string]$ExecutionMethod = "Auto",
    [string]$CommandFile = "ghost-commands.txt",
    [PSCredential]$DefaultCredential,
    [string]$LogDirectory = ".\ghost-logs",
    [switch]$Parallel,
    [int]$ThrottleLimit = 5,
    [switch]$EnablePivoting,
    [switch]$StopOnError
)

# Create log directory
if (-not (Test-Path $LogDirectory)) {
    New-Item -Path $LogDirectory -ItemType Directory -Force | Out-Null
}

$script:OrchestratorLog = Join-Path $LogDirectory "orchestrator-$(Get-Date -Format 'yyyyMMdd-HHmmss').log"
$script:TestResults = @()

# Simple logging function
function Write-Log {
    param($Message, $Level = "INFO")
    $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    $logMessage = "$timestamp [$Level] $Message"
    Add-Content -Path $script:OrchestratorLog -Value $logMessage
    
    switch ($Level) {
        "ERROR" { Write-Host $logMessage -ForegroundColor Red }
        "WARNING" { Write-Host $logMessage -ForegroundColor Yellow }
        "SUCCESS" { Write-Host $logMessage -ForegroundColor Green }
        default { Write-Host $logMessage }
    }
}

# Banner
Write-Host ""
Write-Host "================================================================" -ForegroundColor Cyan
Write-Host "                 GHOST Orchestrator v2.0                       " -ForegroundColor Cyan
Write-Host "            Zero Footprint. Maximum Impact.                    " -ForegroundColor Cyan
Write-Host "================================================================" -ForegroundColor Cyan
Write-Host ""

Write-Log "Starting GHOST Orchestrator" "INFO"

# Load configuration
if (Test-Path $ConfigFile) {
    Write-Log "Loading configuration from $ConfigFile" "INFO"
    try {
        $config = Get-Content $ConfigFile -Raw | ConvertFrom-Json
    }
    catch {
        Write-Log "Failed to parse configuration file: $_" "ERROR"
        exit 1
    }
}
else {
    Write-Log "Configuration file not found: $ConfigFile" "WARNING"
    
    # Create sample config
    $sampleConfig = @{
        targets = @(
            @{
                hostname = "winterfell"
                group = "test"
                credential = "default"
                method = "auto"
                commandFile = "ghost-commands.txt"
            }
        )
        credentials = @{
            default = @{
                username = "north\eddard.stark"
                password = "FightP3aceAndHonor!"
            }
        }
        settings = @{
            parallel = $false
            enablePivoting = $false
        }
    }
    
    $sampleConfig | ConvertTo-Json -Depth 3 | Out-File -FilePath "ghost-targets-sample.json"
    Write-Log "Sample configuration created: ghost-targets-sample.json" "SUCCESS"
    Write-Log "Please configure and run again" "ERROR"
    exit 1
}

# Process credentials
$credentials = @{}
if ($DefaultCredential) {
    $credentials["default"] = $DefaultCredential
}
elseif ($config.credentials) {
    foreach ($credName in $config.credentials.PSObject.Properties.Name) {
        $credConfig = $config.credentials.$credName
        if ($credConfig.username -and $credConfig.password) {
            $securePassword = ConvertTo-SecureString $credConfig.password -AsPlainText -Force
            $credentials[$credName] = New-Object System.Management.Automation.PSCredential($credConfig.username, $securePassword)
        }
    }
}

# Process targets
Write-Log "Processing $($config.targets.Count) targets" "INFO"

foreach ($target in $config.targets) {
    Write-Host ""
    Write-Log "Processing target: $($target.hostname)" "INFO"
    
    # Get credential
    $targetCred = if ($target.credential -and $credentials[$target.credential]) { 
        $credentials[$target.credential] 
    } else { 
        $credentials["default"] 
    }
    
    if (-not $targetCred) {
        Write-Log "No credential available for $($target.hostname)" "WARNING"
        Write-Host "Enter credentials for $($target.hostname):" -ForegroundColor Yellow
        $targetCred = Get-Credential
    }
    
    # Determine command file
    $targetCommandFile = if ($target.commandFile) { $target.commandFile } else { $CommandFile }
    
    # Check if command file exists
    if (-not (Test-Path $targetCommandFile)) {
        # Try with edr-test prefix
        $altFile = $targetCommandFile.Replace("ghost-", "edr-test-")
        if (Test-Path $altFile) {
            $targetCommandFile = $altFile
            Write-Log "Using $altFile" "INFO"
        }
        else {
            Write-Log "Command file not found: $targetCommandFile" "ERROR"
            continue
        }
    }
    
    # Find execution script
    $execScript = $null
    $scriptSearchOrder = @(".\ghost-v2.ps1", ".\ghost.ps1", ".\edr-tester-v2.ps1", ".\edr-tester.ps1")
    
    foreach ($script in $scriptSearchOrder) {
        if (Test-Path $script) {
            $execScript = $script
            Write-Log "Using execution script: $script" "INFO"
            break
        }
    }
    
    if (-not $execScript) {
        Write-Log "No execution script found!" "ERROR"
        continue
    }
    
    # Determine method
    $targetMethod = if ($target.method -and $target.method -ne "auto") { $target.method } else { $ExecutionMethod }
    
    # Execute test
    try {
        Write-Log "Executing test on $($target.hostname)" "SUCCESS"
        
        $execParams = @{
            TargetComputer = $target.hostname
            CommandFile = $targetCommandFile
            Credential = $targetCred
        }
        
        # Add Method parameter if v2 script
        if ($execScript -match "v2") {
            $execParams.Method = $targetMethod
        }
        
        $result = & $execScript @execParams -Verbose
        
        $script:TestResults += @{
            Target = $target.hostname
            Success = $true
            Method = $targetMethod
            CommandFile = $targetCommandFile
        }
        
        Write-Log "Test completed for $($target.hostname)" "SUCCESS"
    }
    catch {
        Write-Log "Test failed for $($target.hostname): $_" "ERROR"
        
        $script:TestResults += @{
            Target = $target.hostname
            Success = $false
            Error = $_.ToString()
            Method = $targetMethod
            CommandFile = $targetCommandFile
        }
        
        if ($StopOnError) {
            Write-Log "Stopping due to error (StopOnError enabled)" "WARNING"
            break
        }
    }
}

# Summary
Write-Host ""
Write-Host "================================================================" -ForegroundColor Cyan
Write-Host "                    Orchestration Complete                     " -ForegroundColor Cyan
Write-Host "================================================================" -ForegroundColor Cyan
Write-Host ""

$successCount = ($script:TestResults | Where-Object { $_.Success }).Count
$failCount = ($script:TestResults | Where-Object { -not $_.Success }).Count

Write-Host "[Summary]" -ForegroundColor Yellow
Write-Host "  Total Targets: $($script:TestResults.Count)" -ForegroundColor White
Write-Host "  Successful: $successCount" -ForegroundColor Green
Write-Host "  Failed: $failCount" -ForegroundColor Red
Write-Host ""
Write-Host "[Logs]" -ForegroundColor Yellow
Write-Host "  Orchestrator Log: $script:OrchestratorLog" -ForegroundColor White
Write-Host "  Individual Logs: $LogDirectory" -ForegroundColor White
Write-Host ""

Write-Log "Orchestration completed - Success: $successCount, Failed: $failCount" "SUCCESS"

# Simple HTML report
$reportFile = "ghost-report-$(Get-Date -Format 'yyyyMMdd-HHmmss').html"
$reportContent = "<html><head><title>GHOST Report</title></head><body>"
$reportContent += "<h1>GHOST Operations Report</h1>"
$reportContent += "<p>Generated: $(Get-Date)</p>"
$reportContent += "<h2>Summary</h2>"
$reportContent += "<p>Total Targets: $($script:TestResults.Count)</p>"
$reportContent += "<p>Successful: $successCount</p>"
$reportContent += "<p>Failed: $failCount</p>"
$reportContent += "<h2>Details</h2><table border='1'>"
$reportContent += "<tr><th>Target</th><th>Status</th><th>Method</th><th>Command File</th></tr>"

foreach ($result in $script:TestResults) {
    $status = if ($result.Success) { "SUCCESS" } else { "FAILED" }
    $reportContent += "<tr><td>$($result.Target)</td><td>$status</td><td>$($result.Method)</td><td>$($result.CommandFile)</td></tr>"
}

$reportContent += "</table></body></html>"
$reportContent | Out-File -FilePath $reportFile

Write-Host "[+] HTML Report saved to: $reportFile" -ForegroundColor Green