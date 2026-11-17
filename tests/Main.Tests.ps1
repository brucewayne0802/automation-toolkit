# ==========================================
# KIEN IT AUTOMATION TOOLKIT
# TEST: MAIN APPLICATION
# Framework: Pester 6
# ==========================================

BeforeAll {
    $mainPath = Join-Path $PSScriptRoot "..\\main.ps1"

    # Dot-sourcing should load modules and define functions without
    # starting the interactive menu.
    . $mainPath
}

Describe "Main application initialization" {
    It "Should load all functions required by the application menu" {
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

        foreach ($functionName in $requiredFunctions) {
            Get-Command $functionName -CommandType Function -ErrorAction SilentlyContinue |
                Should -Not -BeNullOrEmpty
        }
    }

    It "Should define the main menu and application functions" {
        Get-Command Show-MainMenu -CommandType Function |
            Should -Not -BeNullOrEmpty

        Get-Command Start-Application -CommandType Function |
            Should -Not -BeNullOrEmpty
    }
}

Describe "Main application entry point" {
    It "Should contain no PowerShell parser errors" {
        $tokens = $null
        $parseErrors = $null

        [System.Management.Automation.Language.Parser]::ParseFile(
            $mainPath,
            [ref]$tokens,
            [ref]$parseErrors
        ) | Should -Not -BeNullOrEmpty

        $parseErrors.Count | Should -Be 0
    }

    It "Should guard Start-Application behind a dot-source check" {
        $tokens = $null
        $parseErrors = $null

        $ast = [System.Management.Automation.Language.Parser]::ParseFile(
            $mainPath,
            [ref]$tokens,
            [ref]$parseErrors
        )

        $startCalls = @(
            $ast.FindAll({
                param($node)

                $node -is [System.Management.Automation.Language.CommandAst] -and
                $node.GetCommandName() -eq "Start-Application"
            }, $true)
        )

        $startCalls.Count | Should -Be 1

        $parent = $startCalls[0].Parent

        while ($null -ne $parent -and
            $parent -isnot [System.Management.Automation.Language.IfStatementAst]) {
            $parent = $parent.Parent
        }

        $content = Get-Content -LiteralPath $mainPath -Raw
        $content | Should -Match 'if\s*\(\s*\$MyInvocation\.InvocationName\s+-ne\s+"\."\s*\)\s*\{\s*Start-Application\s*\}'
    }

    It "Should define the startup error logging fallback" {
        $content = Get-Content -LiteralPath $mainPath -Raw

        $content | Should -Match 'Application startup failed:'
        $content | Should -Match 'Write-ToolkitLog'
    }
}


Describe "Application logging resilience" {
    It "Should not interrupt application flow when the log writer throws" {
        Mock Write-ToolkitLog {
            throw "Log unavailable"
        }

        { Write-ApplicationLog -Message "Test event" -Level ERROR } |
            Should -Not -Throw
    }

    It "Should forward the message and level to the log writer" {
        Mock Write-ToolkitLog {}

        Write-ApplicationLog -Message "Test event" -Level WARNING

        Should -Invoke Write-ToolkitLog -Times 1 -ParameterFilter {
            $Message -eq "Test event" -and $Level -eq "WARNING"
        }
    }
}
