# Example: EDR File Transfer Testing Usage
# Demonstrates how to use the file transfer capabilities

# Prerequisites:
# 1. Generate test files first
.\New-TestFiles.ps1 -OutputPath ".\test-files" -IncludeSensitive

# 2. Set target and credentials
$target = "192.168.1.100"  # or "WORKSTATION01"
$cred = Get-Credential -Message "Enter credentials for $target"

Write-Host "================================" -ForegroundColor Cyan
Write-Host " File Transfer Testing Examples" -ForegroundColor Cyan
Write-Host "================================" -ForegroundColor Cyan

# Example 1: Basic file upload and download
Write-Host "`n[Example 1] Basic Upload/Download" -ForegroundColor Yellow
Write-Host "Uploading local file to remote system..."
Write-Host "Command: upload test-files\test-upload.txt C:\Temp\uploaded.txt"

# Example 2: Using the main script with file transfer commands
Write-Host "`n[Example 2] Running file transfer test suite" -ForegroundColor Yellow
.\edr-tester.ps1 -TargetComputer $target `
                 -CommandFile edr-test-filetransfer.txt `
                 -Credential $cred `
                 -Verbose

# Example 3: Custom file transfer test
Write-Host "`n[Example 3] Custom file transfer commands" -ForegroundColor Yellow

# Create a custom command file
$customCommands = @"
# Custom File Transfer Test
checkpoint Custom_Transfer_Start

# Upload sensitive-looking file
log Uploading sensitive test file
upload test-files\passwords.txt C:\Temp\test-passwords.txt
sleep 3000

# Create staging directory
mkdir C:\Temp\Staging
sleep 1000

# Copy to staging
copy C:\Temp\test-passwords.txt C:\Temp\Staging\staged.txt
sleep 2000

# Compress staged files
powershell Compress-Archive -Path C:\Temp\Staging -DestinationPath C:\Temp\exfil.zip
sleep 3000

# Download compressed file
download C:\Temp\exfil.zip downloads\exfiltrated.zip
sleep 2000

# Cleanup
delete C:\Temp\test-passwords.txt
delete C:\Temp\exfil.zip
cmd rmdir /s /q C:\Temp\Staging

checkpoint Custom_Transfer_Complete
"@

$customCommands | Out-File -FilePath "custom-transfer-test.txt" -Encoding UTF8

# Run custom test
.\edr-tester.ps1 -TargetComputer $target `
                 -CommandFile custom-transfer-test.txt `
                 -Credential $cred `
                 -Verbose

# Example 4: Testing with UNC paths directly
Write-Host "`n[Example 4] Direct UNC path operations" -ForegroundColor Yellow

$uncCommands = @"
# UNC Path File Operations
checkpoint UNC_Operations_Start

# Upload using full UNC path
upload test-files\test-data.csv \\$target\C$\Temp\unc-test.csv
sleep 2000

# Download using UNC path
download \\$target\C$\Windows\win.ini downloads\remote-win.ini
sleep 2000

# List remote directory via UNC
cmd dir \\$target\C$\Temp
sleep 2000

checkpoint UNC_Operations_Complete
"@

$uncCommands | Out-File -FilePath "unc-test.txt" -Encoding UTF8

# Example 5: Advanced exfiltration simulation
Write-Host "`n[Example 5] Advanced exfiltration pattern" -ForegroundColor Yellow
Write-Host "This simulates a multi-stage exfiltration:"
Write-Host "1. Discovery -> 2. Collection -> 3. Staging -> 4. Compression -> 5. Exfiltration"

.\edr-tester.ps1 -TargetComputer $target `
                 -CommandFile edr-test-filetransfer-advanced.txt `
                 -Credential $cred

# Example 6: Testing DLP detection
Write-Host "`n[Example 6] DLP Detection Testing" -ForegroundColor Yellow

$dlpCommands = @"
# DLP Detection Test Patterns
checkpoint DLP_Test_Start

# Upload files with sensitive extensions
upload test-files\sensitive-data.xlsx C:\Temp\financial.xlsx
sleep 2000
upload test-files\credentials.json C:\Temp\api-keys.json
sleep 2000
upload test-files\id_rsa C:\Temp\private-key.pem
sleep 2000

# Attempt to download sensitive system files
download C:\Windows\System32\config\SYSTEM downloads\system-hive.dat
sleep 3000
download C:\Windows\System32\config\SAM downloads\sam-hive.dat
sleep 3000

# Test large file transfer (DLP size triggers)
upload test-files\large-1mb.txt C:\Temp\large-transfer.dat
sleep 5000
download C:\Temp\large-transfer.dat downloads\large-exfil.dat
sleep 5000

# Cleanup
delete C:\Temp\financial.xlsx
delete C:\Temp\api-keys.json
delete C:\Temp\private-key.pem
delete C:\Temp\large-transfer.dat

checkpoint DLP_Test_Complete
"@

$dlpCommands | Out-File -FilePath "dlp-test.txt" -Encoding UTF8

Write-Host "`n================================" -ForegroundColor Cyan
Write-Host " Examples Complete" -ForegroundColor Cyan
Write-Host "================================" -ForegroundColor Cyan
Write-Host "[*] Check the 'downloads' folder for exfiltrated test files" -ForegroundColor Yellow
Write-Host "[*] Review EDR/DLP alerts for triggered detections" -ForegroundColor Yellow
Write-Host "[*] Check log files for detailed execution history" -ForegroundColor Yellow