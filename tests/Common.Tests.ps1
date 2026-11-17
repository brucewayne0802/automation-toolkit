
# ==========================================
# KIEN IT AUTOMATION TOOLKIT
# TEST: COMMON MODULE
# Framework: Pester 6
# ==========================================

BeforeAll {
    # Common.ps1 depends on Write-ToolkitLog, which is mocked in the tests below.
    if (-not (Get-Command Write-ToolkitLog -ErrorAction SilentlyContinue)) {
        function Write-ToolkitLog {
            param(
                [string]$Message,
                [string]$Level,
                [string]$LogName
            )
        }
    }

    # Load Common module
    $modulePath = Join-Path $PSScriptRoot "..\modules\Common.ps1"

    . $modulePath
}


# ==========================================
# TEST: New-DiagnosticResult
# ==========================================

Describe "New-DiagnosticResult" {

    Context "When creating a valid diagnostic result" {

        BeforeAll {
            $result = New-DiagnosticResult `
                -Category "Network" `
                -Check "Gateway Connectivity" `
                -Status "PASS" `
                -Details "192.168.1.1 is reachable"
        }

        It "Should return a PSCustomObject" {
            $result -is [PSCustomObject] | Should -BeTrue
        }

        It "Should contain all required properties" {

            $properties = $result.PSObject.Properties.Name

            $properties | Should -Contain "Category"
            $properties | Should -Contain "Check"
            $properties | Should -Contain "Status"
            $properties | Should -Contain "Details"
            $properties | Should -Contain "Time"
        }

        It "Should contain the correct Category" {
            $result.Category | Should -Be "Network"
        }

        It "Should contain the correct Check" {
            $result.Check | Should -Be "Gateway Connectivity"
        }

        It "Should contain the correct Status" {
            $result.Status | Should -Be "PASS"
        }

        It "Should contain the correct Details" {
            $result.Details | Should -Be "192.168.1.1 is reachable"
        }

        It "Should contain a valid timestamp" {
            $result.Time | Should -BeOfType [datetime]
        }
    }


    Context "When creating a diagnostic result with invalid Status" {

        It "Should throw an error" {

            {
                New-DiagnosticResult `
                    -Category "Network" `
                    -Check "Gateway Connectivity" `
                    -Status "UNKNOWN" `
                    -Details "Invalid status test"
            } | Should -Throw
        }
    }
}


# ==========================================
# TEST: Get-DiagnosticSummary
# ==========================================

Describe "Get-DiagnosticSummary" {

    BeforeAll {

        $testResults = @(
            New-DiagnosticResult -Category "Network" -Check "Test 1" -Status "PASS" -Details "Success"
            New-DiagnosticResult -Category "Network" -Check "Test 2" -Status "PASS" -Details "Success"
            New-DiagnosticResult -Category "Network" -Check "Test 3" -Status "WARNING" -Details "Warning"
            New-DiagnosticResult -Category "Network" -Check "Test 4" -Status "FAIL" -Details "Failed"
            New-DiagnosticResult -Category "Network" -Check "Test 5" -Status "ERROR" -Details "Error"
            New-DiagnosticResult -Category "Network" -Check "Test 6" -Status "INFO" -Details "Information"
        )

        $summary = Get-DiagnosticSummary -Results $testResults
    }

    It "Should return the correct total count" {
        $summary.Total | Should -Be 6
    }

    It "Should count PASS correctly" {
        $summary.Pass | Should -Be 2
    }

    It "Should count WARNING correctly" {
        $summary.Warning | Should -Be 1
    }

    It "Should count FAIL correctly" {
        $summary.Fail | Should -Be 1
    }

    It "Should count ERROR correctly" {
        $summary.Error | Should -Be 1
    }

    It "Should count INFO correctly" {
        $summary.Info | Should -Be 1
    }
}


# ==========================================
# ADDITIONAL TEST: EMPTY SUMMARY INPUT
# ==========================================

Describe "Get-DiagnosticSummary with empty input" {

    It "Should return zero counts for an empty result array" {
        $summary = Get-DiagnosticSummary -Results @()

        $summary.Total   | Should -Be 0
        $summary.Pass    | Should -Be 0
        $summary.Warning | Should -Be 0
        $summary.Fail    | Should -Be 0
        $summary.Error   | Should -Be 0
        $summary.Info    | Should -Be 0
    }

    It "Should return zero counts when Results is null" {
        $summary = Get-DiagnosticSummary -Results $null

        $summary.Total   | Should -Be 0
        $summary.Pass    | Should -Be 0
        $summary.Warning | Should -Be 0
        $summary.Fail    | Should -Be 0
        $summary.Error   | Should -Be 0
        $summary.Info    | Should -Be 0
    }
}


# ==========================================
# TEST: Write-DiagnosticResults
# ==========================================

Describe "Write-DiagnosticResults" {

    BeforeEach {
        Mock Write-ToolkitLog {}
    }

    It "Should log each result with its category and the correct log level" {
        $results = @(
            New-DiagnosticResult -Category "Network" -Check "Gateway" -Status "PASS" -Details "Reachable"
            New-DiagnosticResult -Category "Network" -Check "Internet" -Status "WARNING" -Details "No response"
            New-DiagnosticResult -Category "Network" -Check "DNS" -Status "FAIL" -Details "Resolution failed"
            New-DiagnosticResult -Category "Network" -Check "TCP" -Status "ERROR" -Details "Test error"
            New-DiagnosticResult -Category "Network" -Check "Info check" -Status "INFO" -Details "Informational"
        )

        Write-DiagnosticResults -Results $results | Out-Null

        Should -Invoke Write-ToolkitLog -Times 5 -Exactly
        Should -Invoke Write-ToolkitLog -Times 1 -Exactly -ParameterFilter {
            $Message -eq "Network | Gateway | PASS | Reachable" -and
            $Level -eq "INFO" -and
            $LogName -eq "network-diagnostics"
        }
        Should -Invoke Write-ToolkitLog -Times 1 -Exactly -ParameterFilter {
            $Message -eq "Network | Internet | WARNING | No response" -and
            $Level -eq "WARNING"
        }
        Should -Invoke Write-ToolkitLog -Times 1 -Exactly -ParameterFilter {
            $Message -eq "Network | DNS | FAIL | Resolution failed" -and
            $Level -eq "ERROR"
        }
        Should -Invoke Write-ToolkitLog -Times 1 -Exactly -ParameterFilter {
            $Message -eq "Network | TCP | ERROR | Test error" -and
            $Level -eq "ERROR"
        }
        Should -Invoke Write-ToolkitLog -Times 1 -Exactly -ParameterFilter {
            $Message -eq "Network | Info check | INFO | Informational" -and
            $Level -eq "INFO"
        }
    }

    It "Should not write log entries when Results is empty" {
        Write-DiagnosticResults -Results @() | Out-Null

        Should -Invoke Write-ToolkitLog -Times 0 -Exactly
    }
}
