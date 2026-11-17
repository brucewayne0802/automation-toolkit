function New-DiagnosticResult {
    param(
        [string]$Category,
        [string]$Check,

        [ValidateSet("PASS", "WARNING", "FAIL", "ERROR", "INFO")]
        [string]$Status,

        [string]$Details
    )

    [PSCustomObject]@{
        Category = $Category
        Check    = $Check
        Status   = $Status
        Details  = $Details
        Time     = Get-Date
    }
}


function Get-DiagnosticSummary {
    param(
        [object[]]$Results
    )

    # PowerShell treats @($null) as an array containing one null element.
    # Filter null entries first so both $null and @() produce zero counts.
    $normalizedResults = @(
        $Results | Where-Object { $null -ne $_ }
    )

    [PSCustomObject]@{
        Total   = $normalizedResults.Count
        Pass    = @($normalizedResults | Where-Object Status -eq "PASS").Count
        Warning = @($normalizedResults | Where-Object Status -eq "WARNING").Count
        Fail    = @($normalizedResults | Where-Object Status -eq "FAIL").Count
        Error   = @($normalizedResults | Where-Object Status -eq "ERROR").Count
        Info    = @($normalizedResults | Where-Object Status -eq "INFO").Count
    }
}



function Write-DiagnosticResults {
    param(
        [object[]]$Results
    )

    Write-Host "`n========== DIAGNOSTIC RESULTS ==========" -ForegroundColor Cyan

    $Results |
        Select-Object Category, Check, Status, Details |
        Format-Table -AutoSize -Wrap

    # Write diagnostic results to log file
    foreach ($result in $Results) {

        $logLevel = switch ($result.Status) {
            "PASS"    { "INFO" }
            "INFO"    { "INFO" }
            "WARNING" { "WARNING" }
            "FAIL"    { "ERROR" }
            "ERROR"   { "ERROR" }
        }

        Write-ToolkitLog `
            -Message "$($result.Category) | $($result.Check) | $($result.Status) | $($result.Details)" `
            -Level $logLevel `
            -LogName network-diagnostics
    }

    $summary = Get-DiagnosticSummary -Results $Results

    Write-Host "`n========== SUMMARY ==========" -ForegroundColor Cyan
    Write-Host "Total   : $($summary.Total)"
    Write-Host "PASS    : $($summary.Pass)" -ForegroundColor Green
    Write-Host "WARNING : $($summary.Warning)" -ForegroundColor Yellow
    Write-Host "FAIL    : $($summary.Fail)" -ForegroundColor Red
    Write-Host "ERROR   : $($summary.Error)" -ForegroundColor Red
}
