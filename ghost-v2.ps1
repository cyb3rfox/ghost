# GHOST v2.0 - Genuine Host Operations Security Tester
# Zero Footprint. Maximum Impact.
# Multi-Method Execution: WMI, PowerShell Remoting, WinRS
# Enhanced for orchestration and pivoting

[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)]
    [string]$TargetComputer,
    
    [Parameter(Mandatory=$true)]
    [string]$CommandFile,
    
    [Parameter(Mandatory=$false)]
    [PSCredential]$Credential,
    
    [Parameter(Mandatory=$false)]
    [ValidateSet("WMI", "PSRemoting", "WinRS", "Auto")]
    [string]$Method = "Auto",
    
    [Parameter(Mandatory=$false)]
    [string]$LogFile = "ghost-$(Get-Date -Format 'yyyyMMdd-HHmmss').log",
    
    [Parameter(Mandatory=$false)]
    [int]$DefaultTimeout = 30,
    
    [Parameter(Mandatory=$false)]
    [switch]$EnablePivoting,
    
    [Parameter(Mandatory=$false)]
    [string]$PivotCredential,
    
    [Parameter(Mandatory=$false)]
    [switch]$PassThru
)

# Initialize logging
function Write-Log {
    param(
        [string]$Message,
        [string]$Level = "INFO"
    )
    
    $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    $logMessage = "$timestamp [$Level] $Message"
    
    Add-Content -Path $LogFile -Value $logMessage
    
    if ($Level -eq "ERROR") {
        Write-Host $logMessage -ForegroundColor Red
    } elseif ($Level -eq "WARNING") {
        Write-Host $logMessage -ForegroundColor Yellow
    } elseif ($Level -eq "SUCCESS") {
        Write-Host $logMessage -ForegroundColor Green
    } elseif ($VerbosePreference -eq 'Continue') {
        Write-Host $logMessage
    }
}

# Test connectivity for different methods
function Test-ConnectionMethod {
    param(
        [string]$ComputerName,
        [PSCredential]$Cred,
        [string]$TestMethod
    )
    
    Write-Log "Testing $TestMethod connectivity to ${ComputerName}..."
    
    switch ($TestMethod) {
        "WMI" {
            try {
                $wmiParams = @{
                    ComputerName = $ComputerName
                    Class = "Win32_OperatingSystem"
                    ErrorAction = "Stop"
                }
                
                if ($Cred) {
                    $wmiParams.Credential = $Cred
                }
                
                $os = Get-WmiObject @wmiParams
                Write-Log "WMI connection successful - OS: $($os.Caption)" "SUCCESS"
                return $true
            }
            catch {
                Write-Log "WMI connection failed - Error: $_" "WARNING"
                return $false
            }
        }
        
        "PSRemoting" {
            try {
                $testParams = @{
                    ComputerName = $ComputerName
                    ErrorAction = "Stop"
                }
                
                if ($Cred) {
                    $testParams.Credential = $Cred
                }
                
                $result = Test-WSMan @testParams
                Write-Log "PowerShell Remoting connection successful" "SUCCESS"
                return $true
            }
            catch {
                Write-Log "PowerShell Remoting connection failed - Error: $_" "WARNING"
                return $false
            }
        }
        
        "WinRS" {
            try {
                $winrsCmd = "winrs -r:$ComputerName echo test"
                
                if ($Cred) {
                    $username = $Cred.UserName
                    $password = $Cred.GetNetworkCredential().Password
                    $winrsCmd = "winrs -r:$ComputerName -u:$username -p:$password echo test"
                }
                
                $result = Invoke-Expression $winrsCmd 2>&1
                
                if ($LASTEXITCODE -eq 0) {
                    Write-Log "WinRS connection successful" "SUCCESS"
                    return $true
                } else {
                    Write-Log "WinRS connection failed" "WARNING"
                    return $false
                }
            }
            catch {
                Write-Log "WinRS connection failed - Error: $_" "WARNING"
                return $false
            }
        }
    }
}

# Auto-detect best method
function Get-OptimalMethod {
    param(
        [string]$ComputerName,
        [PSCredential]$Cred
    )
    
    Write-Log "Auto-detecting optimal execution method..."
    
    # Try in order of preference: PSRemoting, WMI, WinRS
    $methods = @("PSRemoting", "WMI", "WinRS")
    
    foreach ($testMethod in $methods) {
        if (Test-ConnectionMethod -ComputerName $ComputerName -Cred $Cred -TestMethod $testMethod) {
            Write-Log "Selected method: $testMethod" "SUCCESS"
            return $testMethod
        }
    }
    
    Write-Log "No working execution method found" "ERROR"
    return $null
}

# Execute command via WMI
function Invoke-WMICommand {
    param(
        [string]$ComputerName,
        [string]$Command,
        [PSCredential]$Cred,
        [int]$Timeout = 30
    )
    
    try {
        $processParams = @{
            ComputerName = $ComputerName
            Class = "Win32_Process"
            Name = "Create"
            ArgumentList = $Command
            ErrorAction = "Stop"
        }
        
        if ($Cred) {
            $processParams.Credential = $Cred
        }
        
        Write-Log "Executing via WMI - $Command"
        $result = Invoke-WmiMethod @processParams
        
        if ($result.ReturnValue -eq 0) {
            Write-Log "WMI command executed successfully - PID $($result.ProcessId)" "SUCCESS"
            return @{
                Success = $true
                ProcessId = $result.ProcessId
                ReturnValue = $result.ReturnValue
                Method = "WMI"
            }
        } else {
            Write-Log "WMI command failed with return value - $($result.ReturnValue)" "WARNING"
            return @{
                Success = $false
                ReturnValue = $result.ReturnValue
                Method = "WMI"
            }
        }
    }
    catch {
        Write-Log "Failed to execute WMI command - $_" "ERROR"
        return @{
            Success = $false
            Error = $_.Exception.Message
            Method = "WMI"
        }
    }
}

# Execute command via PowerShell Remoting
function Invoke-PSRemotingCommand {
    param(
        [string]$ComputerName,
        [string]$Command,
        [PSCredential]$Cred,
        [int]$Timeout = 30
    )
    
    try {
        # For PowerShell commands, execute directly
        # For other commands, wrap in Invoke-Expression
        $scriptBlock = if ($Command -match "^powershell") {
            # Extract the PowerShell command
            $psCommand = $Command -replace "^powershell\.exe\s+(-\w+\s+)*", ""
            [scriptblock]::Create($psCommand)
        } else {
            [scriptblock]::Create("Invoke-Expression '$Command'")
        }
        
        $invokeParams = @{
            ComputerName = $ComputerName
            ScriptBlock = $scriptBlock
            ErrorAction = "Stop"
        }
        
        if ($Cred) {
            $invokeParams.Credential = $Cred
        }
        
        Write-Log "Executing via PSRemoting - $Command"
        $result = Invoke-Command @invokeParams
        
        Write-Log "PSRemoting command executed successfully" "SUCCESS"
        return @{
            Success = $true
            Output = $result
            Method = "PSRemoting"
        }
    }
    catch {
        Write-Log "Failed to execute PSRemoting command - $_" "ERROR"
        return @{
            Success = $false
            Error = $_.Exception.Message
            Method = "PSRemoting"
        }
    }
}

# Execute command via WinRS
function Invoke-WinRSCommand {
    param(
        [string]$ComputerName,
        [string]$Command,
        [PSCredential]$Cred,
        [int]$Timeout = 30
    )
    
    try {
        $winrsCmd = "winrs -r:$ComputerName"
        
        if ($Cred) {
            $username = $Cred.UserName
            $password = $Cred.GetNetworkCredential().Password
            $winrsCmd += " -u:$username -p:$password"
        }
        
        $winrsCmd += " $Command"
        
        Write-Log "Executing via WinRS - $Command"
        $result = Invoke-Expression $winrsCmd 2>&1
        
        if ($LASTEXITCODE -eq 0) {
            Write-Log "WinRS command executed successfully" "SUCCESS"
            return @{
                Success = $true
                Output = $result
                ExitCode = $LASTEXITCODE
                Method = "WinRS"
            }
        } else {
            Write-Log "WinRS command failed with exit code - $LASTEXITCODE" "WARNING"
            return @{
                Success = $false
                Output = $result
                ExitCode = $LASTEXITCODE
                Method = "WinRS"
            }
        }
    }
    catch {
        Write-Log "Failed to execute WinRS command - $_" "ERROR"
        return @{
            Success = $false
            Error = $_.Exception.Message
            Method = "WinRS"
        }
    }
}

# Unified command execution
function Invoke-RemoteCommand {
    param(
        [string]$ComputerName,
        [string]$Command,
        [PSCredential]$Cred,
        [string]$ExecutionMethod,
        [int]$Timeout = 30
    )
    
    switch ($ExecutionMethod) {
        "WMI" {
            return Invoke-WMICommand -ComputerName $ComputerName -Command $Command -Cred $Cred -Timeout $Timeout
        }
        "PSRemoting" {
            return Invoke-PSRemotingCommand -ComputerName $ComputerName -Command $Command -Cred $Cred -Timeout $Timeout
        }
        "WinRS" {
            return Invoke-WinRSCommand -ComputerName $ComputerName -Command $Command -Cred $Cred -Timeout $Timeout
        }
        default {
            Write-Log "Unknown execution method: $ExecutionMethod" "ERROR"
            return @{ Success = $false; Error = "Unknown method" }
        }
    }
}

# Parse control commands (extended for pivoting)
function Process-ControlCommand {
    param(
        [string]$Line,
        [string]$ExecutionMethod
    )
    
    if ($Line -match "^sleep\s+(\d+)$") {
        $milliseconds = [int]$Matches[1]
        Write-Log "Sleeping for $milliseconds milliseconds..."
        Start-Sleep -Milliseconds $milliseconds
        return $true
    }
    elseif ($Line -match "^wait\s+(\d+)$") {
        $seconds = [int]$Matches[1]
        Write-Log "Waiting for $seconds seconds..."
        Start-Sleep -Seconds $seconds
        return $true
    }
    elseif ($Line -match "^log\s+(.+)$") {
        Write-Log $Matches[1] "INFO"
        return $true
    }
    elseif ($Line -match "^checkpoint\s+(.+)$") {
        Write-Log "CHECKPOINT - $($Matches[1])" "SUCCESS"
        return $true
    }
    elseif ($Line -match "^upload\s+(.+?)\s+(.+)$") {
        $localFile = $Matches[1].Trim()
        $remotePath = $Matches[2].Trim()
        Invoke-FileUpload -LocalFile $localFile -RemotePath $remotePath -ComputerName $TargetComputer -Cred $Credential -Method $ExecutionMethod
        return $true
    }
    elseif ($Line -match "^download\s+(.+?)\s+(.+)$") {
        $remoteFile = $Matches[1].Trim()
        $localPath = $Matches[2].Trim()
        Invoke-FileDownload -RemoteFile $remoteFile -LocalPath $localPath -ComputerName $TargetComputer -Cred $Credential -Method $ExecutionMethod
        return $true
    }
    elseif ($Line -match "^pivot\s+(.+)$") {
        if ($EnablePivoting) {
            $pivotTarget = $Matches[1].Trim()
            Write-Log "PIVOT DISCOVERED - $pivotTarget" "SUCCESS"
            
            # Export pivot target for orchestrator
            if ($PassThru) {
                $global:DiscoveredPivots += $pivotTarget
            }
        }
        return $true
    }
    elseif ($Line -match "^lateral\s+(.+?)\s+(.+)$") {
        # Execute command on different target (lateral movement simulation)
        $lateralTarget = $Matches[1].Trim()
        $lateralCommand = $Matches[2].Trim()
        Write-Log "LATERAL MOVEMENT - Executing on $lateralTarget : $lateralCommand"
        
        # Execute via current host to lateral target
        $lateralCmd = if ($ExecutionMethod -eq "PSRemoting") {
            "Invoke-Command -ComputerName $lateralTarget -ScriptBlock { $lateralCommand }"
        } else {
            "wmic /node:$lateralTarget process call create '$lateralCommand'"
        }
        
        Invoke-RemoteCommand -ComputerName $TargetComputer -Command $lateralCmd -Cred $Credential -ExecutionMethod $ExecutionMethod
        return $true
    }
    
    return $false
}

# File transfer functions adapted for multiple methods
function Invoke-FileUpload {
    param(
        [string]$LocalFile,
        [string]$RemotePath,
        [string]$ComputerName,
        [PSCredential]$Cred,
        [string]$Method
    )
    
    try {
        Write-Log "Uploading file: $LocalFile to $RemotePath (Method: $Method)"
        
        if (-not (Test-Path $LocalFile)) {
            Write-Log "Local file not found: $LocalFile" "ERROR"
            return
        }
        
        switch ($Method) {
            "PSRemoting" {
                # Use PowerShell Remoting for file transfer
                $sessionParams = @{
                    ComputerName = $ComputerName
                    ErrorAction = "Stop"
                }
                if ($Cred) { $sessionParams.Credential = $Cred }
                
                $session = New-PSSession @sessionParams
                Copy-Item -Path $LocalFile -Destination $RemotePath -ToSession $session
                Remove-PSSession $session
                
                Write-Log "File uploaded successfully via PSRemoting" "SUCCESS"
            }
            
            default {
                # Use SMB/UNC for WMI and WinRS methods
                if ($RemotePath -notmatch '^\\\\') {
                    if ($RemotePath -match '^([A-Z]):\\(.+)$') {
                        $driveLetter = $Matches[1]
                        $path = $Matches[2]
                        $RemotePath = "\\$ComputerName\$driveLetter`$\$path"
                    }
                }
                
                if ($Cred) {
                    $netUse = "net use \\$ComputerName\IPC$ /user:$($Cred.UserName) $($Cred.GetNetworkCredential().Password)"
                    $null = Invoke-Expression $netUse 2>&1
                }
                
                Copy-Item -Path $LocalFile -Destination $RemotePath -Force
                Write-Log "File uploaded successfully via SMB" "SUCCESS"
                
                if ($Cred) {
                    $null = Invoke-Expression "net use \\$ComputerName\IPC$ /delete" 2>&1
                }
            }
        }
    }
    catch {
        Write-Log "Failed to upload file - $_" "ERROR"
    }
}

function Invoke-FileDownload {
    param(
        [string]$RemoteFile,
        [string]$LocalPath,
        [string]$ComputerName,
        [PSCredential]$Cred,
        [string]$Method
    )
    
    try {
        Write-Log "Downloading file: $RemoteFile to $LocalPath (Method: $Method)"
        
        switch ($Method) {
            "PSRemoting" {
                $sessionParams = @{
                    ComputerName = $ComputerName
                    ErrorAction = "Stop"
                }
                if ($Cred) { $sessionParams.Credential = $Cred }
                
                $session = New-PSSession @sessionParams
                Copy-Item -Path $RemoteFile -Destination $LocalPath -FromSession $session
                Remove-PSSession $session
                
                Write-Log "File downloaded successfully via PSRemoting" "SUCCESS"
            }
            
            default {
                if ($RemoteFile -notmatch '^\\\\') {
                    if ($RemoteFile -match '^([A-Z]):\\(.+)$') {
                        $driveLetter = $Matches[1]
                        $path = $Matches[2]
                        $RemoteFile = "\\$ComputerName\$driveLetter`$\$path"
                    }
                }
                
                if ($Cred) {
                    $netUse = "net use \\$ComputerName\IPC$ /user:$($Cred.UserName) $($Cred.GetNetworkCredential().Password)"
                    $null = Invoke-Expression $netUse 2>&1
                }
                
                Copy-Item -Path $RemoteFile -Destination $LocalPath -Force
                Write-Log "File downloaded successfully via SMB" "SUCCESS"
                
                if ($Cred) {
                    $null = Invoke-Expression "net use \\$ComputerName\IPC$ /delete" 2>&1
                }
            }
        }
    }
    catch {
        Write-Log "Failed to download file - $_" "ERROR"
    }
}

# Main execution
function Start-EDRTest {
    Write-Log "========================================" "INFO"
    Write-Log "EDR Testing Framework v2.0 Started" "INFO"
    Write-Log "Target - $TargetComputer" "INFO"
    Write-Log "Command File - $CommandFile" "INFO"
    Write-Log "Method - $Method" "INFO"
    Write-Log "========================================" "INFO"
    
    # Initialize pivot discovery array if PassThru is enabled
    if ($PassThru) {
        $global:DiscoveredPivots = @()
    }
    
    # Determine execution method
    $actualMethod = $Method
    if ($Method -eq "Auto") {
        $actualMethod = Get-OptimalMethod -ComputerName $TargetComputer -Cred $Credential
        if (-not $actualMethod) {
            Write-Log "Cannot proceed - No working execution method found" "ERROR"
            return @{
                Success = $false
                Error = "No working execution method"
            }
        }
    } else {
        # Verify specified method works
        if (-not (Test-ConnectionMethod -ComputerName $TargetComputer -Cred $Credential -TestMethod $Method)) {
            Write-Log "Cannot proceed - Specified method ($Method) not working" "ERROR"
            return @{
                Success = $false
                Error = "Specified method not working"
            }
        }
        $actualMethod = $Method
    }
    
    Write-Log "Using execution method: $actualMethod" "INFO"
    
    # Check if command file exists
    if (-not (Test-Path $CommandFile)) {
        Write-Log "Command file not found - $CommandFile" "ERROR"
        return @{
            Success = $false
            Error = "Command file not found"
        }
    }
    
    # Read and process commands
    $commands = Get-Content $CommandFile
    $totalCommands = $commands.Count
    $currentCommand = 0
    $successCount = 0
    $failCount = 0
    
    foreach ($line in $commands) {
        $currentCommand++
        
        # Skip empty lines and comments
        if ([string]::IsNullOrWhiteSpace($line) -or $line.StartsWith("#")) {
            continue
        }
        
        Write-Log "[$currentCommand/$totalCommands] Processing - $line" "INFO"
        
        # Check if it's a control command
        if (Process-ControlCommand -Line $line -ExecutionMethod $actualMethod) {
            continue
        }
        
        # Determine command type and format
        $finalCommand = ""
        
        if ($line -match "^powershell\s+(.+)$") {
            $psCommand = $Matches[1]
            
            if ($actualMethod -eq "PSRemoting") {
                # For PSRemoting, we'll execute the PowerShell directly
                $finalCommand = $psCommand
            } else {
                # For WMI and WinRS, encode the command
                $encodedCommand = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($psCommand))
                $finalCommand = "powershell.exe -NoProfile -EncodedCommand $encodedCommand"
            }
        }
        elseif ($line -match "^cmd\s+(.+)$") {
            $cmdCommand = $Matches[1]
            $finalCommand = "cmd.exe /c $cmdCommand"
        }
        else {
            # Default to cmd
            $finalCommand = "cmd.exe /c $line"
        }
        
        # Execute the command
        $result = Invoke-RemoteCommand -ComputerName $TargetComputer -Command $finalCommand -Cred $Credential -ExecutionMethod $actualMethod -Timeout $DefaultTimeout
        
        if ($result.Success) {
            $successCount++
        } else {
            $failCount++
        }
    }
    
    # Summary
    Write-Log "========================================" "INFO"
    Write-Log "Test Execution Complete" "INFO"
    Write-Log "Total Commands - $totalCommands" "INFO"
    Write-Log "Successful - $successCount" "SUCCESS"
    Write-Log "Failed - $failCount" "WARNING"
    Write-Log "Execution Method - $actualMethod" "INFO"
    Write-Log "Log File - $LogFile" "INFO"
    Write-Log "========================================" "INFO"
    
    # Return results for orchestration
    $results = @{
        Success = ($failCount -eq 0)
        Target = $TargetComputer
        Method = $actualMethod
        TotalCommands = $totalCommands
        SuccessCount = $successCount
        FailCount = $failCount
        LogFile = $LogFile
    }
    
    if ($PassThru -and $global:DiscoveredPivots) {
        $results.PivotTargets = $global:DiscoveredPivots
    }
    
    return $results
}

# Run the test
$testResults = Start-EDRTest

# Output results if PassThru is enabled
if ($PassThru) {
    return $testResults
}