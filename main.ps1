
# ==========================================
# KIEN IT AUTOMATION TOOLKIT
# Version: 1.0.0
# Main Application
# ==========================================

# ------------------------------------------
# 1. Load Modules
# ------------------------------------------

$modulePaths = @(
    "$PSScriptRoot\modules\Logging.ps1",
    "$PSScriptRoot\modules\Common.ps1",
    "$PSScriptRoot\modules\Network.ps1",
    "$PSScriptRoot\modules\Report.ps1"
)

try {

    foreach ($modulePath in $modulePaths) {

        if (-not (Test-Path -LiteralPath $modulePath -PathType Leaf)) {
            throw "Module not found: $modulePath"
        }

        . $modulePath
    }

    # Verify required functions
    $requiredFunctions = @(
        "Write-ToolkitLog",
        "New-DiagnosticResult",
        "Write-DiagnosticResults",
        "Show-NetworkConfiguration",
        "Test-GatewayConnection",
        "Test-InternetConnection",
        "Test-DnsResolution",
        "Show-NetworkAdapters",
        "Test-TcpPort",
        "Get-NetworkDiagnosticResults",
        "Show-NetworkDiagnosticSummary",
        "Export-DiagnosticReport",
        "Export-HtmlDiagnosticReport"
    )

    $missingFunctions = @(
        $requiredFunctions | Where-Object {
            -not (Get-Command $_ -CommandType Function -ErrorAction SilentlyContinue)
        }
    )

    if ($missingFunctions.Count -gt 0) {
        throw "Missing functions: $($missingFunctions -join ', ')"
    }

}
catch {
    $startupError = $_.Exception.Message

    Write-Host "`n[STARTUP ERROR]" -ForegroundColor Red
    Write-Host $startupError -ForegroundColor Red
    Write-Host "`nApplication cannot start." -ForegroundColor Yellow

    # Logging may already be available if a later module failed to load.
    if (Get-Command Write-ToolkitLog -CommandType Function -ErrorAction SilentlyContinue) {
        try {
            Write-ToolkitLog `
                -Message "Application startup failed: $startupError" `
                -Level ERROR
        }
        catch {
            Write-Warning "Unable to write startup error to the log."
        }
    }

    return
}


# ------------------------------------------
# 2. Safe Application Logging
# ------------------------------------------

function Write-ApplicationLog {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Message,

        [ValidateSet("INFO", "WARNING", "ERROR")]
        [string]$Level = "INFO"
    )

    try {
        Write-ToolkitLog -Message $Message -Level $Level
    }
    catch {
        # Logging must never interrupt the diagnostic workflow.
        Write-Warning "Unable to write application log: $($_.Exception.Message)"
    }
}


# ------------------------------------------
# 3. Main Menu
# ------------------------------------------

function Show-MainMenu {

    Clear-Host

    Write-Host "==========================================" -ForegroundColor Cyan
    Write-Host "       KIEN IT AUTOMATION TOOLKIT         " -ForegroundColor Cyan
    Write-Host "                 v1.0.0                   " -ForegroundColor Cyan
    Write-Host "==========================================" -ForegroundColor Cyan

    Write-Host ""
    Write-Host "  NETWORK DIAGNOSTICS" -ForegroundColor Yellow

    Write-Host "  [1] Network Configuration"
    Write-Host "  [2] Test Gateway Connection"
    Write-Host "  [3] Test Internet Connection"
    Write-Host "  [4] Test DNS Resolution"
    Write-Host "  [5] Network Adapter Information"
    Write-Host "  [6] TCP Port Connectivity Test"
    Write-Host "  [7] Full Network Diagnostic Summary"

    Write-Host ""
    Write-Host "  REPORTS" -ForegroundColor Yellow

    Write-Host "  [8] Export Network Diagnostic Report (CSV)"
    Write-Host "  [9] Export Network Diagnostic Report (HTML)"
    Write-Host ""
    Write-Host "  [0] Exit"

    Write-Host ""
}


# ------------------------------------------
# 4. Application
# ------------------------------------------

function Start-Application {

    Write-ApplicationLog -Message "Application started"

    do {

        Show-MainMenu

        $choice = Read-Host "Select an option"

        Write-ApplicationLog -Message "User selected option: $choice"

        if ($choice -eq "0") {
            Write-ApplicationLog -Message "Application stopped"

            Write-Host "`nThank you for using Kien IT Toolkit!" -ForegroundColor Green
            break
        }

        $previousErrorActionPreference = $ErrorActionPreference

        try {

            # Convert unexpected PowerShell errors into catchable errors
            $ErrorActionPreference = "Stop"

            switch ($choice) {

                "1" {
                    Show-NetworkConfiguration
                }

                "2" {
                    Test-GatewayConnection
                }

                "3" {
                    Test-InternetConnection
                }

                "4" {
                    Test-DnsResolution
                }

                "5" {
                    Show-NetworkAdapters
                }

                "6" {
                    Test-TcpPort
                }

                "7" {
                    Show-NetworkDiagnosticSummary
                }

                "8" {
                    Write-Host "`n[ EXPORT CSV DIAGNOSTIC REPORT ]" -ForegroundColor Cyan
                    Write-Host "`nRunning network diagnostics..." -ForegroundColor Yellow

                    $results = @(Get-NetworkDiagnosticResults)

                    Export-DiagnosticReport -Results $results
                }

                "9" {
                    Write-Host "`n[ EXPORT HTML DIAGNOSTIC REPORT ]" -ForegroundColor Cyan
                    Write-Host "`nRunning network diagnostics..." -ForegroundColor Yellow

                    $results = @(Get-NetworkDiagnosticResults)

                    Export-HtmlDiagnosticReport -Results $results
                }
                default {
                    Write-ApplicationLog `
                        -Message "Invalid menu selection: $choice" `
                        -Level WARNING

                    Write-Host "`nInvalid option. Please try again." -ForegroundColor Red
                }
            }

        }
        catch {

            Write-Host "`n[APPLICATION ERROR]" -ForegroundColor Red
            Write-Host $_.Exception.Message -ForegroundColor Red

            Write-ApplicationLog `
                -Message "Application error: $($_.Exception.Message)" `
                -Level ERROR
        }
        finally {
            $ErrorActionPreference = $previousErrorActionPreference
        }

        Write-Host ""
        Read-Host "Press Enter to continue" | Out-Null

    } while ($true)
}


# ------------------------------------------
# 5. Application Entry Point
# ------------------------------------------

if ($MyInvocation.InvocationName -ne ".") {
    Start-Application
}
