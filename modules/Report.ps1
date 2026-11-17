
# ==========================================
# KIEN IT AUTOMATION TOOLKIT
# MODULE: REPORT
# ==========================================

# Project paths
$script:ToolkitProjectRoot = Split-Path -Parent $PSScriptRoot

$script:ToolkitReportDirectory = Join-Path `
    $script:ToolkitProjectRoot "reports"


function Get-ValidatedReportFileName {
    param(
        [Parameter(Mandatory = $true)]
        [string]$FileName
    )

    # Report names must be plain file names, never paths.
    if ([string]::IsNullOrWhiteSpace($FileName) -or $FileName -ne $FileName.Trim()) {
        throw "Report file name cannot be empty or contain leading/trailing whitespace."
    }

    if (
        [System.IO.Path]::IsPathRooted($FileName) -or
        $FileName -in @(".", "..") -or
        $FileName -match '[\\/:<>"|?*\x00-\x1F]' -or
        $FileName.EndsWith(".") -or
        $FileName.EndsWith(" ") -or
        $FileName -match '^(CON|PRN|AUX|NUL|COM[1-9]|LPT[1-9])(\..*)?$'
    ) {
        throw "Invalid report file name '$FileName'. Use a file name only, without folders or invalid characters."
    }

    return $FileName
}


function Write-ReportFileContent {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Path,

        [Parameter(Mandatory = $true)]
        [AllowEmptyString()]
        [string]$Content
    )

    # Use the same UTF-8 BOM behavior in Windows PowerShell 5.1 and PowerShell 7.
    $encoding = [System.Text.UTF8Encoding]::new($true)

    [System.IO.File]::WriteAllText($Path, $Content, $encoding)
}

function Export-DiagnosticReport {
    param(
        [Parameter(Mandatory = $true)]
[AllowEmptyCollection()]
[object[]]$Results,

        [string]$FileName
    )

    $reportPath = $null
    $reportFileCreated = $false

    try {
        # Validate diagnostic results
        if ($Results.Count -eq 0) {
            Write-Warning "No diagnostic results available to export."
            return
        }

        # Create reports directory if it does not exist
        if (-not (Test-Path -LiteralPath $script:ToolkitReportDirectory)) {
            New-Item -ItemType Directory `
                -Path $script:ToolkitReportDirectory `
                -Force `
                -ErrorAction Stop | Out-Null
        }

        # Generate default filename
        if ([string]::IsNullOrWhiteSpace($FileName)) {
            $timestamp = Get-Date -Format "yyyyMMdd-HHmmss"
            $FileName = "Diagnostic-Report-$timestamp.csv"
        }

        # Reject paths and invalid file names before building the output path.
        $FileName = Get-ValidatedReportFileName -FileName $FileName

        # Ensure CSV extension
        if (-not $FileName.EndsWith(".csv", [StringComparison]::OrdinalIgnoreCase)) {
            $FileName += ".csv"
        }

        # Build full report path and reserve it without overwriting an existing file.
        $reportPath = Join-Path $script:ToolkitReportDirectory $FileName
        $fileStream = [System.IO.File]::Open(
            $reportPath,
            [System.IO.FileMode]::CreateNew,
            [System.IO.FileAccess]::Write,
            [System.IO.FileShare]::None
        )
        $fileStream.Dispose()
        $reportFileCreated = $true

        # Normalize values so CSV output is stable across Windows PowerShell 5.1
        # and PowerShell 7, regardless of the machine's regional date format.
        $reportData = foreach ($result in $Results) {
            $timeText = $null

            if ($null -ne $result.Time) {
                $timeText = ([datetime]$result.Time).ToString(
                    "yyyy-MM-ddTHH:mm:ss",
                    [System.Globalization.CultureInfo]::InvariantCulture
                )
            }

            [PSCustomObject]@{
                Category = $result.Category
                Check    = $result.Check
                Status   = $result.Status
                Details  = $result.Details
                Time     = $timeText
            }
        }

        # Convert to CSV without a type-information header, then write UTF-8
        # with BOM so Vietnamese text opens consistently in common Windows tools.
        $csvLines = @($reportData | ConvertTo-Csv -NoTypeInformation)
        $csvContent = $csvLines -join [Environment]::NewLine

        Write-ReportFileContent `
            -Path $reportPath `
            -Content ($csvContent + [Environment]::NewLine)

        Write-Host "`nDiagnostic report exported successfully!" -ForegroundColor Green
        Write-Host "File: $reportPath" -ForegroundColor Cyan

        # Write log
        if (Get-Command Write-ToolkitLog -ErrorAction SilentlyContinue) {
            try {
                Write-ToolkitLog `
                    -Message "Diagnostic report exported: $FileName" `
                    -Level INFO
            }
            catch {
                Write-Warning "Report was exported, but the success log could not be written: $($_.Exception.Message)"
            }
        }

        return $reportPath
    }
    catch {
        # Remove an empty or incomplete file created by this export attempt.
        if ($reportFileCreated -and $reportPath -and (Test-Path -LiteralPath $reportPath)) {
            Remove-Item -LiteralPath $reportPath -Force -ErrorAction SilentlyContinue
        }

        Write-Host "Failed to export diagnostic report: $($_.Exception.Message)" -ForegroundColor Red

        if (Get-Command Write-ToolkitLog -ErrorAction SilentlyContinue) {
            try {
                Write-ToolkitLog `
                    -Message "Report export failed: $($_.Exception.Message)" `
                    -Level ERROR
            }
            catch {
                Write-Warning "The report export failed and the error log could not be written."
            }
        }

        return $null
    }
}



# ==========================================
# HTML DIAGNOSTIC REPORT
# ==========================================

function Export-HtmlDiagnosticReport {
     param(
        [Parameter(Mandatory = $true)]
        [AllowEmptyCollection()]
        [object[]]$Results,

        [string]$FileName
    )

    $reportPath = $null
    $reportFileCreated = $false

    try {

        # Validate diagnostic results
        if ($Results.Count -eq 0) {
            Write-Warning "No diagnostic results available to export."
            return $null
        }

        # Create reports directory if it does not exist
        if (-not (Test-Path -LiteralPath $script:ToolkitReportDirectory)) {
            New-Item -ItemType Directory `
                -Path $script:ToolkitReportDirectory `
                -Force `
                -ErrorAction Stop | Out-Null
        }

        # Generate default filename
        if ([string]::IsNullOrWhiteSpace($FileName)) {
            $timestamp = Get-Date -Format "yyyyMMdd-HHmmss"
            $FileName = "Diagnostic-Report-$timestamp.html"
        }

        # Reject paths and invalid file names before building the output path.
        $FileName = Get-ValidatedReportFileName -FileName $FileName

        # Ensure HTML extension
        if (-not $FileName.EndsWith(".html", [StringComparison]::OrdinalIgnoreCase)) {
            $FileName += ".html"
        }

        # Build full report path and reserve it without overwriting an existing file.
        $reportPath = Join-Path $script:ToolkitReportDirectory $FileName
        $fileStream = [System.IO.File]::Open(
            $reportPath,
            [System.IO.FileMode]::CreateNew,
            [System.IO.FileAccess]::Write,
            [System.IO.FileShare]::None
        )
        $fileStream.Dispose()
        $reportFileCreated = $true

        # Get diagnostic summary
        $summary = Get-DiagnosticSummary -Results $Results

        # Build HTML table rows
        $htmlRows = foreach ($result in $Results) {

            # Encode values to prevent HTML injection
            $category = [System.Net.WebUtility]::HtmlEncode([string]$result.Category)
            $check = [System.Net.WebUtility]::HtmlEncode([string]$result.Check)
            $status = [System.Net.WebUtility]::HtmlEncode([string]$result.Status)
            $details = [System.Net.WebUtility]::HtmlEncode([string]$result.Details)

            $timeText = "N/A"

            if ($result.Time) {
                $timeText = ([datetime]$result.Time).ToString("yyyy-MM-dd HH:mm:ss", [System.Globalization.CultureInfo]::InvariantCulture)
            }

            $timeText = [System.Net.WebUtility]::HtmlEncode($timeText)

            # Assign CSS class based on diagnostic status
            $statusClass = switch ($result.Status) {
                "PASS"    { "status-pass" }
                "WARNING" { "status-warning" }
                "FAIL"    { "status-fail" }
                "ERROR"   { "status-error" }
                default   { "status-info" }
            }

            @"
<tr>
    <td>$category</td>
    <td>$check</td>
    <td><span class="status $statusClass">$status</span></td>
    <td>$details</td>
    <td>$timeText</td>
</tr>
"@
        }

        # Generate report timestamp
        $generatedAt = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss", [System.Globalization.CultureInfo]::InvariantCulture)

        # Build HTML document
        $htmlContent = @"
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">

    <title>Kien IT Automation Toolkit - Diagnostic Report</title>

    <style>
        * {
            box-sizing: border-box;
        }

        body {
            font-family: Arial, sans-serif;
            background: #f4f6f9;
            color: #333;
            margin: 0;
            padding: 30px;
        }

        .container {
            max-width: 1200px;
            margin: auto;
            background: #ffffff;
            padding: 30px;
            border-radius: 10px;
            box-shadow: 0 2px 10px rgba(0,0,0,0.08);
        }

        h1 {
            color: #1f2937;
            margin-bottom: 5px;
        }

        .subtitle {
            color: #6b7280;
            margin-bottom: 25px;
        }

        .summary {
            display: grid;
            grid-template-columns: repeat(auto-fit, minmax(130px, 1fr));
            gap: 15px;
            margin: 25px 0;
        }

        .summary-card {
            padding: 18px;
            border-radius: 8px;
            background: #f9fafb;
            border: 1px solid #e5e7eb;
        }

        .summary-card h3 {
            margin: 0 0 10px;
            font-size: 13px;
            color: #6b7280;
        }

        .summary-card p {
            margin: 0;
            font-size: 25px;
            font-weight: bold;
        }

        .pass { color: #15803d; }
        .warning { color: #b45309; }
        .fail { color: #dc2626; }
        .error { color: #991b1b; }

        table {
            width: 100%;
            border-collapse: collapse;
            margin-top: 20px;
        }

        th, td {
            padding: 13px;
            text-align: left;
            border-bottom: 1px solid #e5e7eb;
        }

        th {
            background: #1f2937;
            color: #ffffff;
        }

        tr:hover {
            background: #f9fafb;
        }

        .status {
            display: inline-block;
            padding: 5px 10px;
            border-radius: 20px;
            font-size: 12px;
            font-weight: bold;
        }

        .status-pass {
            background: #dcfce7;
            color: #15803d;
        }

        .status-warning {
            background: #fef3c7;
            color: #b45309;
        }

        .status-fail,
        .status-error {
            background: #fee2e2;
            color: #b91c1c;
        }

        .status-info {
            background: #dbeafe;
            color: #1d4ed8;
        }

        .footer {
            margin-top: 30px;
            padding-top: 15px;
            border-top: 1px solid #e5e7eb;
            color: #6b7280;
            font-size: 12px;
        }

        @media (max-width: 768px) {
            body {
                padding: 10px;
            }

            .container {
                padding: 15px;
                overflow-x: auto;
            }
        }
    </style>
</head>

<body>

<div class="container">

    <h1>Kien IT Automation Toolkit</h1>

    <div class="subtitle">
        Network Diagnostic Report
    </div>

    <p><strong>Generated at:</strong> $generatedAt</p>

    <div class="summary">

        <div class="summary-card">
            <h3>Total Checks</h3>
            <p>$($summary.Total)</p>
        </div>

        <div class="summary-card">
            <h3>PASS</h3>
            <p class="pass">$($summary.Pass)</p>
        </div>

        <div class="summary-card">
            <h3>WARNING</h3>
            <p class="warning">$($summary.Warning)</p>
        </div>

        <div class="summary-card">
            <h3>FAIL</h3>
            <p class="fail">$($summary.Fail)</p>
        </div>

        <div class="summary-card">
            <h3>ERROR</h3>
            <p class="error">$($summary.Error)</p>
        </div>

    </div>

    <h2>Diagnostic Details</h2>

    <table>
        <thead>
            <tr>
                <th>Category</th>
                <th>Check</th>
                <th>Status</th>
                <th>Details</th>
                <th>Time</th>
            </tr>
        </thead>

        <tbody>
            $($htmlRows -join [Environment]::NewLine)
        </tbody>
    </table>

    <div class="footer">
        Generated by Kien IT Automation Toolkit v1.0.0
    </div>

</div>

</body>
</html>
"@

        # Write HTML using the same UTF-8 encoding on PowerShell 5.1 and 7.
        Write-ReportFileContent `
            -Path $reportPath `
            -Content $htmlContent

        Write-Host "`nHTML diagnostic report exported successfully!" -ForegroundColor Green
        Write-Host "File: $reportPath" -ForegroundColor Cyan

        # Write log
        if (Get-Command Write-ToolkitLog -ErrorAction SilentlyContinue) {
            try {
                Write-ToolkitLog `
                    -Message "HTML diagnostic report exported: $FileName" `
                    -Level INFO
            }
            catch {
                Write-Warning "HTML report was exported, but the success log could not be written: $($_.Exception.Message)"
            }
        }

        return $reportPath

    }
    catch {

        # Remove an empty or incomplete file created by this export attempt.
        if ($reportFileCreated -and $reportPath -and (Test-Path -LiteralPath $reportPath)) {
            Remove-Item -LiteralPath $reportPath -Force -ErrorAction SilentlyContinue
        }

        Write-Host "Failed to export HTML report: $($_.Exception.Message)" -ForegroundColor Red

        if (Get-Command Write-ToolkitLog -ErrorAction SilentlyContinue) {
            try {
                Write-ToolkitLog `
                    -Message "HTML report export failed: $($_.Exception.Message)" `
                    -Level ERROR
            }
            catch {
                Write-Warning "The HTML report export failed and the error log could not be written."
            }
        }

        return $null
    }
}
