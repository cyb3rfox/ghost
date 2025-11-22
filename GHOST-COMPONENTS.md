# GHOST Framework - Complete File List
## Genuine Host Operations Security Tester
### "Zero Footprint. Maximum Impact."

## 🎯 Core Execution Scripts
- `ghost.ps1` - Main GHOST execution engine (WMI-based)
- `ghost-v2.ps1` - Enhanced multi-method execution (WMI/PSRemoting/WinRS)
- `Invoke-GHOSTOrchestrator.ps1` - Enterprise orchestration controller
- `Start-GHOST.ps1` - Interactive setup and management interface

## 🏃 Quick Start Scripts
- `run-ghost.ps1` - PowerShell helper for easy execution
- `run-ghost.bat` - Batch wrapper for CMD environments

## 📝 Command Files (Attack Scenarios)
- `ghost-minimal.txt` - 5-minute validation test
- `ghost-commands.txt` - Standard reconnaissance and enumeration
- `ghost-advanced.txt` - Sophisticated attack techniques
- `ghost-pivoting.txt` - Lateral movement and pivot discovery
- `ghost-filetransfer.txt` - Data exfiltration simulation
- `ghost-filetransfer-advanced.txt` - Advanced DLP evasion patterns

## 🛠️ Helper Utilities
- `New-GHOSTTestFiles.ps1` - Generate test files for upload operations
- `GHOST-FileTransfer-Examples.ps1` - File transfer usage examples
- `Rename-ToGHOST.ps1` - Utility to rename legacy EDR framework files

## 📚 Documentation
- `GHOST-README.md` - Complete framework documentation
- `blogpost-ghost-framework.md` - Public announcement blog post
- `ghost-targets-sample.json` - Sample configuration for orchestration

## 💡 Quick Start Commands

### Single Target Test
```powershell
# Quick test with auto-detection
.\ghost.ps1 -TargetComputer SERVER01 -CommandFile ghost-minimal.txt

# Using specific method
.\ghost-v2.ps1 -TargetComputer SERVER01 -Method PSRemoting -CommandFile ghost-commands.txt
```

### Multi-Target Orchestration
```powershell
# Interactive setup
.\Start-GHOST.ps1 -Interactive

# Direct orchestration
.\Invoke-GHOSTOrchestrator.ps1 -ConfigFile ghost-targets.json -Parallel -EnablePivoting
```

### Generate Test Files
```powershell
# Create test files for upload operations
.\New-GHOSTTestFiles.ps1 -IncludeSensitive
```

## 🎨 Framework Philosophy
GHOST operates on a simple principle: **Only attack code runs on targets, never framework code.**

This ensures:
- ✅ Analysts see real attack patterns
- ✅ No framework signatures to detect
- ✅ Authentic adversary simulation
- ✅ Zero footprint on target systems
- ✅ Maximum training value for SOC teams

## 📊 Key Features
- **Multi-Method Execution**: WMI, PSRemoting, WinRS, Auto-detect
- **Enterprise Scale**: Test 1 to 1000+ systems
- **Automatic Pivoting**: Discover and test lateral movement paths
- **Rich Reporting**: HTML dashboards with MITRE ATT&CK mapping
- **Flexible Commands**: Simple text files, no complex configs
- **Zero Dependencies**: Uses only native Windows capabilities

## 🔒 Security Note
GHOST is designed for authorized security testing only. Always ensure:
- Written authorization for all target systems
- Isolated test environment for initial runs
- SOC team awareness of testing schedule
- Proper cleanup after testing

---

**GHOST Framework v2.0** - Built by defenders, for defenders.
*Transforming EDR testing from tool detection to adversary detection.*