# ==========================================
# KIEN IT AUTOMATION TOOLKIT
# TEST: LOGGING MODULE
# Framework: Pester 5+
# ==========================================

BeforeAll {
    # Keep test log files inside Pester's temporary TestDrive.
    # Set the path before dot-sourcing so the module uses the isolated folder.
    $script:ToolkitLogDirectory = Join-Path $TestDrive "logs"

    $modulePath = Join-Path $PSScriptRoot "..\modules\Logging.ps1"
    . $modulePath

    # Generate unique test messages.
    $testId = [guid]::NewGuid().ToString()
    $testMessage = "Pester logging test $testId"
    $testMessage2 = "Pester append test $testId"
}


Describe "Write-ToolkitLog" {

    Context "When writing valid log entries" {

        It "Should create an application log entry" {
            Write-ToolkitLog -Message $testMessage -Level INFO

            $logFile = Join-Path $script:ToolkitLogDirectory "application.log"

            Test-Path -LiteralPath $logFile | Should -BeTrue

            $content = Get-Content -LiteralPath $logFile -Raw
            $content | Should -Match ([regex]::Escape("[INFO] $testMessage"))
        }

        It "Should write WARNING level correctly" {
            Write-ToolkitLog -Message $testMessage -Level WARNING

            $logFile = Join-Path $script:ToolkitLogDirectory "application.log"
            $content = Get-Content -LiteralPath $logFile -Raw

            $content | Should -Match ([regex]::Escape("[WARNING] $testMessage"))
        }

        It "Should write ERROR level correctly" {
            Write-ToolkitLog -Message $testMessage -Level ERROR

            $logFile = Join-Path $script:ToolkitLogDirectory "application.log"
            $content = Get-Content -LiteralPath $logFile -Raw

            $content | Should -Match ([regex]::Escape("[ERROR] $testMessage"))
        }

        It "Should include a valid timestamp" {
            $logFile = Join-Path $script:ToolkitLogDirectory "application.log"
            $content = Get-Content -LiteralPath $logFile -Raw
            $pattern = "\[\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2}\]"

            $content | Should -Match $pattern
        }

        It "Should write network diagnostics to a separate log file" {
            Write-ToolkitLog -Message "Network log test" -LogName "network-diagnostics"

            $logFile = Join-Path $script:ToolkitLogDirectory "network-diagnostics.log"

            Test-Path -LiteralPath $logFile | Should -BeTrue
            (Get-Content -LiteralPath $logFile -Raw) |
                Should -Match ([regex]::Escape("[INFO] Network log test"))
        }
    }


    Context "When appending log entries" {

        It "Should preserve previous log entries" {
            Write-ToolkitLog -Message $testMessage -Level INFO
            Write-ToolkitLog -Message $testMessage2 -Level INFO

            $logFile = Join-Path $script:ToolkitLogDirectory "application.log"
            $content = Get-Content -LiteralPath $logFile -Raw

            $content | Should -Match ([regex]::Escape($testMessage))
            $content | Should -Match ([regex]::Escape($testMessage2))
        }

        It "Should not insert another UTF-8 BOM when appending" {
            $logFile = Join-Path $script:ToolkitLogDirectory "bom-test.log"

            Write-ToolkitLog -Message "First entry" -LogName "application"
            $applicationLog = Join-Path $script:ToolkitLogDirectory "application.log"
            $bytes = [System.IO.File]::ReadAllBytes($applicationLog)

            # A UTF-8 BOM is expected at the start of the file.
            [System.BitConverter]::ToString($bytes[0..2]) | Should -Be "EF-BB-BF"

            Write-ToolkitLog -Message "Second entry"
            $bytesAfterAppend = [System.IO.File]::ReadAllBytes($applicationLog)
            $textAfterAppend = [System.Text.Encoding]::UTF8.GetString($bytesAfterAppend)

            # The decoded text should contain both entries and no embedded BOM.
            $textAfterAppend | Should -Match "First entry"
            $textAfterAppend | Should -Match "Second entry"
            ([regex]::Matches($textAfterAppend, [string][char]0xFEFF)).Count |
                Should -Be 1
        }

        It "Should preserve Vietnamese characters" {
            $message = "Mạng nội bộ - Kiểm tra kết nối thành công"

            Write-ToolkitLog -Message $message

            $logFile = Join-Path $script:ToolkitLogDirectory "application.log"
            $content = Get-Content -LiteralPath $logFile -Raw

            $content | Should -Match ([regex]::Escape($message))
        }

        It "Should keep a multi-line message on one physical log line" {
            $message = "First line`r`nSecond line"

            Write-ToolkitLog -Message $message

            $logFile = Join-Path $script:ToolkitLogDirectory "application.log"
            $lines = @(Get-Content -LiteralPath $logFile)

            ($lines | Where-Object { $_ -match "First line Second line" }).Count |
                Should -Be 1
        }
    }


    Context "When using invalid parameters" {

        It "Should reject an invalid log level" {
            {
                Write-ToolkitLog -Message "Invalid level test" -Level "DEBUG"
            } | Should -Throw
        }

        It "Should reject an invalid log name" {
            {
                Write-ToolkitLog -Message "Invalid log name test" -LogName "unknown"
            } | Should -Throw
        }
    }


    Context "When log writing fails" {

        It "Should not throw when the log directory cannot be created" {
            $originalDirectory = $script:ToolkitLogDirectory
            $blockingFile = Join-Path $TestDrive "not-a-directory"

            Set-Content -LiteralPath $blockingFile -Value "blocking file"
            $script:ToolkitLogDirectory = Join-Path $blockingFile "logs"

            try {
                {
                    Write-ToolkitLog -Message "This should not terminate the caller"
                } | Should -Not -Throw
            }
            finally {
                $script:ToolkitLogDirectory = $originalDirectory
            }
        }
    }
}
