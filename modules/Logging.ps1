# ==========================================
# KIEN IT AUTOMATION TOOLKIT
# MODULE: LOGGING
# ==========================================

# Project paths
$script:ToolkitProjectRoot = Split-Path -Parent $PSScriptRoot

# Use the project logs directory by default, but allow callers (such as Pester)
# to provide an isolated directory before dot-sourcing this module.
if ([string]::IsNullOrWhiteSpace($script:ToolkitLogDirectory)) {
    $script:ToolkitLogDirectory = Join-Path $script:ToolkitProjectRoot "logs"
}


function Write-ToolkitLog {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Message,

        [ValidateSet("INFO", "WARNING", "ERROR")]
        [string]$Level = "INFO",

        [ValidateSet("application", "network-diagnostics")]
        [string]$LogName = "application"
    )

    $fileStream = $null
    $streamWriter = $null

    try {
        # Create logs directory if it does not exist.
        if (-not (Test-Path -LiteralPath $script:ToolkitLogDirectory -PathType Container)) {
            New-Item -ItemType Directory `
                -Path $script:ToolkitLogDirectory `
                -Force `
                -ErrorAction Stop | Out-Null
        }

        # Build log file path.
        $logFile = Join-Path $script:ToolkitLogDirectory "$LogName.log"

        # Use an invariant timestamp format across Windows regional settings.
        $timestamp = (Get-Date).ToString(
            "yyyy-MM-dd HH:mm:ss",
            [System.Globalization.CultureInfo]::InvariantCulture
        )

        # Keep each event on a single physical line to preserve log readability.
        $singleLineMessage = $Message -replace '\r\n|\r|\n', ' '
        $logEntry = "[$timestamp] [$Level] $singleLineMessage"

        # Write UTF-8 with BOM when creating a new file. When appending, the
        # StreamWriter writes no additional preamble to the existing file.
        $fileStream = [System.IO.File]::Open(
            $logFile,
            [System.IO.FileMode]::Append,
            [System.IO.FileAccess]::Write,
            [System.IO.FileShare]::Read
        )

        $encoding = New-Object System.Text.UTF8Encoding($true)
        $streamWriter = New-Object System.IO.StreamWriter($fileStream, $encoding)

        $streamWriter.WriteLine($logEntry)
        $streamWriter.Flush()
    }
    catch {
        Write-Warning "Unable to write log: $($_.Exception.Message)"
    }
    finally {
        try {
            if ($null -ne $streamWriter) {
                $streamWriter.Dispose()
            }
            elseif ($null -ne $fileStream) {
                $fileStream.Dispose()
            }
        }
        catch {
            Write-Warning "Unable to close log file cleanly: $($_.Exception.Message)"
        }
    }
}
