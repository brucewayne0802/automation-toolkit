BeforeAll {
    $commonPath = Join-Path $PSScriptRoot "..\modules\Common.ps1"
    $loggingPath = Join-Path $PSScriptRoot "..\modules\Logging.ps1"
    $reportPath = Join-Path $PSScriptRoot "..\modules\Report.ps1"

    . $commonPath
    . $loggingPath
    . $reportPath

    # Use a temporary directory for report tests.
    $testReportDirectory = Join-Path $TestDrive "reports"

    $script:ToolkitReportDirectory = $testReportDirectory
}

Describe "Export-DiagnosticReport" {

    BeforeEach {
        Mock Write-ToolkitLog {}
        $results = @(
            [PSCustomObject]@{
                Category = "Network"
                Check    = "Gateway Connectivity"
                Status   = "PASS"
                Details  = "Gateway is reachable"
                Time     = Get-Date
            }
            [PSCustomObject]@{
                Category = "Network"
                Check    = "DNS Resolution"
                Status   = "WARNING"
                Details  = "DNS response is delayed"
                Time     = Get-Date
            }
        )
    }

    It "Should export a CSV report successfully" {
        $filePath = Export-DiagnosticReport `
            -Results $results `
            -FileName "Test-Report.csv"

        $filePath | Should -Not -BeNullOrEmpty
        Test-Path -LiteralPath $filePath | Should -BeTrue
    }

    It "Should automatically add CSV extension" {
        $filePath = Export-DiagnosticReport `
            -Results $results `
            -FileName "Csv-Extension-Test"

        [System.IO.Path]::GetExtension($filePath) |
            Should -Be ".csv"
    }

    It "Should export all diagnostic results" {
        $filePath = Export-DiagnosticReport `
            -Results $results `
            -FileName "Test-Data.csv"

        $importedData = @(Import-Csv -LiteralPath $filePath)

        $importedData.Count | Should -Be 2
        $importedData[0].Check | Should -Be "Gateway Connectivity"
        $importedData[1].Status | Should -Be "WARNING"
    }

    It "Should reject file paths outside the reports directory" {
        $filePath = Export-DiagnosticReport `
            -Results $results `
            -FileName "..\Outside"

        $filePath | Should -BeNullOrEmpty
        Test-Path -LiteralPath (Join-Path $TestDrive "Outside.csv") | Should -BeFalse
    }

    It "Should not overwrite an existing CSV report" {
        $existingPath = Join-Path $script:ToolkitReportDirectory "Existing-Report.csv"
        Set-Content -LiteralPath $existingPath -Value "original-content"

        $filePath = Export-DiagnosticReport `
            -Results $results `
            -FileName "Existing-Report.csv"

        $filePath | Should -BeNullOrEmpty
        (Get-Content -LiteralPath $existingPath -Raw).Trim() |
            Should -Be "original-content"
    }

    It "Should return null and clean up when CSV writing is denied" {
        Mock Write-ReportFileContent {
            throw [System.UnauthorizedAccessException]::new("Access denied")
        }

        $filePath = Export-DiagnosticReport `
            -Results $results `
            -FileName "Denied-Report.csv"

        $filePath | Should -BeNullOrEmpty
        Test-Path -LiteralPath (Join-Path $script:ToolkitReportDirectory "Denied-Report.csv") |
            Should -BeFalse
    }

    It "Should write UTF-8 with BOM and preserve Vietnamese text" {
        $vietnameseResults = @(
            [PSCustomObject]@{
                Category = "Mạng"
                Check    = "Kiểm tra kết nối"
                Status   = "PASS"
                Details  = "Kết nối Internet hoạt động bình thường"
                Time     = [datetime]"2026-11-17T14:00:00"
            }
        )

        $filePath = Export-DiagnosticReport `
            -Results $vietnameseResults `
            -FileName "Vietnamese-Report.csv"

        $bytes = [System.IO.File]::ReadAllBytes($filePath)
        ($bytes[0..2] -join ",") | Should -Be "239,187,191"

        $importedData = @(Import-Csv -LiteralPath $filePath)
        $importedData[0].Category | Should -Be "Mạng"
        $importedData[0].Details | Should -Be "Kết nối Internet hoạt động bình thường"
        $importedData[0].Time | Should -Be "2026-11-17T14:00:00"
    }

    It "Should keep the report when success logging fails" {
        Mock Write-ToolkitLog {
            throw "Log unavailable"
        }

        $filePath = Export-DiagnosticReport `
            -Results $results `
            -FileName "Logging-Failure.csv"

        $filePath | Should -Not -BeNullOrEmpty
        Test-Path -LiteralPath $filePath | Should -BeTrue
    }

    It "Should return null when results are empty" {
        $filePath = Export-DiagnosticReport `
            -Results @() `
            -FileName "Empty-Report.csv"

        $filePath | Should -BeNullOrEmpty
    }
}

Describe "Export-HtmlDiagnosticReport" {

    BeforeEach {
        Mock Write-ToolkitLog {}
        $results = @(
            [PSCustomObject]@{
                Category = "Network"
                Check    = "Gateway Connectivity"
                Status   = "PASS"
                Details  = "Gateway is reachable"
                Time     = Get-Date
            }
            [PSCustomObject]@{
                Category = "Network"
                Check    = "DNS Resolution"
                Status   = "WARNING"
                Details  = "DNS response is delayed"
                Time     = Get-Date
            }
        )
    }

    It "Should export an HTML report successfully" {
        $filePath = Export-HtmlDiagnosticReport `
            -Results $results `
            -FileName "Test-Report.html"

        $filePath | Should -Not -BeNullOrEmpty
        Test-Path -LiteralPath $filePath | Should -BeTrue
    }

    It "Should automatically add HTML extension" {
        $filePath = Export-HtmlDiagnosticReport `
            -Results $results `
            -FileName "Html-Extension-Test"

        [System.IO.Path]::GetExtension($filePath) |
            Should -Be ".html"
    }

    It "Should contain diagnostic summary" {
        $filePath = Export-HtmlDiagnosticReport `
            -Results $results `
            -FileName "Test-Summary.html"

        $html = Get-Content -LiteralPath $filePath -Raw

        $html | Should -Match "Total Checks"
        $html | Should -Match "Gateway Connectivity"
        $html | Should -Match "DNS Resolution"
        $html | Should -Match "WARNING"
    }

    It "Should HTML-encode special characters" {
        $specialResults = @(
            [PSCustomObject]@{
                Category = "Network"
                Check    = "HTML Test"
                Status   = "PASS"
                Details  = '<script>alert("test")</script>'
                Time     = Get-Date
            }
        )

        $filePath = Export-HtmlDiagnosticReport `
            -Results $specialResults `
            -FileName "Test-Encoding.html"

        $html = Get-Content -LiteralPath $filePath -Raw

        $html | Should -Match "&lt;script&gt;"
        $html | Should -Not -Match '<script>alert'
    }

    It "Should reject file paths outside the reports directory" {
        $filePath = Export-HtmlDiagnosticReport `
            -Results $results `
            -FileName "..\Outside"

        $filePath | Should -BeNullOrEmpty
        Test-Path -LiteralPath (Join-Path $TestDrive "Outside.html") | Should -BeFalse
    }

    It "Should not overwrite an existing HTML report" {
        $existingPath = Join-Path $script:ToolkitReportDirectory "Existing-Report.html"
        Set-Content -LiteralPath $existingPath -Value "original-content"

        $filePath = Export-HtmlDiagnosticReport `
            -Results $results `
            -FileName "Existing-Report.html"

        $filePath | Should -BeNullOrEmpty
        (Get-Content -LiteralPath $existingPath -Raw).Trim() |
            Should -Be "original-content"
    }

    It "Should return null and clean up when HTML writing is denied" {
        Mock Write-ReportFileContent {
            throw [System.UnauthorizedAccessException]::new("Access denied")
        }

        $filePath = Export-HtmlDiagnosticReport `
            -Results $results `
            -FileName "Denied-Report.html"

        $filePath | Should -BeNullOrEmpty
        Test-Path -LiteralPath (Join-Path $script:ToolkitReportDirectory "Denied-Report.html") |
            Should -BeFalse
    }

    It "Should write UTF-8 with BOM and preserve Vietnamese text" {
        $vietnameseResults = @(
            [PSCustomObject]@{
                Category = "Mạng"
                Check    = "Kiểm tra DNS"
                Status   = "PASS"
                Details  = "Đã phân giải tên miền thành công"
                Time     = [datetime]"2026-11-17T14:00:00"
            }
        )

        $filePath = Export-HtmlDiagnosticReport `
            -Results $vietnameseResults `
            -FileName "Vietnamese-Report.html"

        $bytes = [System.IO.File]::ReadAllBytes($filePath)
        ($bytes[0..2] -join ",") | Should -Be "239,187,191"

        $html = Get-Content -LiteralPath $filePath -Raw
        $decodedHtml = [System.Net.WebUtility]::HtmlDecode($html)
        $decodedHtml | Should -Match "Mạng"
        $decodedHtml | Should -Match "Kiểm tra DNS"
        $decodedHtml | Should -Match "Đã phân giải tên miền thành công"
    }

    It "Should keep the report when success logging fails" {
        Mock Write-ToolkitLog {
            throw "Log unavailable"
        }

        $filePath = Export-HtmlDiagnosticReport `
            -Results $results `
            -FileName "Logging-Failure.html"

        $filePath | Should -Not -BeNullOrEmpty
        Test-Path -LiteralPath $filePath | Should -BeTrue
    }

    It "Should return null when results are empty" {
        $filePath = Export-HtmlDiagnosticReport `
            -Results @() `
            -FileName "Empty-Report.html"

        $filePath | Should -BeNullOrEmpty
    }
}
