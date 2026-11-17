
# ==========================================
# KIEN IT AUTOMATION TOOLKIT
# TEST: NETWORK MODULE
# Framework: Pester 5+
# ==========================================

BeforeAll {
    # Load dependencies
    $commonPath = Join-Path $PSScriptRoot "..\modules\Common.ps1"
    $networkPath = Join-Path $PSScriptRoot "..\modules\Network.ps1"

    . $commonPath
    . $networkPath
}


# ==========================================
# TEST: Get-GatewayConnectionResult
# ==========================================

Describe "Get-GatewayConnectionResult" {

    Context "When gateway is reachable" {

        It "Should return PASS" {

            Mock Get-NetRoute {
                [PSCustomObject]@{
                    NextHop = "192.0.2.1"
                    RouteMetric = 10
                }
            }

            Mock Test-Connection {
                return $true
            }

            $result = Get-GatewayConnectionResult

            $result.Status | Should -Be "PASS"
            $result.Category | Should -Be "Network"
            $result.Check | Should -Be "Gateway Connectivity"
        }
    }

    Context "When gateway does not respond" {

        It "Should return WARNING" {

            Mock Get-NetRoute {
                [PSCustomObject]@{
                    NextHop = "192.0.2.1"
                    RouteMetric = 10
                }
            }

            Mock Test-Connection {
                return $false
            }

            $result = Get-GatewayConnectionResult

            $result.Status | Should -Be "WARNING"
            $result.Details | Should -Match "did not respond"
            $result.Details | Should -Match "ICMP may be filtered"
        }
    }

    Context "When no default gateway exists" {

        It "Should return FAIL" {

            Mock Get-NetRoute {
                return $null
            }

            $result = Get-GatewayConnectionResult

            $result.Status | Should -Be "FAIL"
            $result.Details | Should -Be "No default gateway found"
        }
    }

    Context "When an unexpected error occurs" {

        It "Should return ERROR" {

            Mock Get-NetRoute {
                throw "Simulated route error"
            }

            $result = Get-GatewayConnectionResult

            $result.Status | Should -Be "ERROR"
            $result.Details | Should -Match "Simulated route error"
        }
    }
}


# ==========================================
# TEST: Get-InternetConnectionResult
# ==========================================

Describe "Get-InternetConnectionResult" {

    Context "When internet target is reachable" {

        It "Should return PASS" {

            Mock Test-Connection {
                return $true
            }

            $result = Get-InternetConnectionResult

            $result.Status | Should -Be "PASS"
            $result.Details | Should -Match "1.1.1.1"
            $result.Details | Should -Match "ICMP echo requests"
        }
    }

    Context "When internet target does not respond" {

        It "Should return WARNING" {

            Mock Test-Connection {
                return $false
            }

            $result = Get-InternetConnectionResult

            $result.Status | Should -Be "WARNING"
            $result.Details | Should -Match "did not respond"
            $result.Details | Should -Match "does not prove"
            $result.Details | Should -Match "ICMP may be filtered"
        }
    }

    Context "When an unexpected error occurs" {

        It "Should return ERROR" {

            Mock Test-Connection {
                throw "Simulated connection error"
            }

            $result = Get-InternetConnectionResult

            $result.Status | Should -Be "ERROR"
            $result.Details | Should -Match "Simulated connection error"
        }
    }
}


# ==========================================
# TEST: Get-DnsResolutionResult
# ==========================================

Describe "Get-DnsResolutionResult" {

    Context "When DNS resolution succeeds" {

        It "Should return PASS when IPv4 records are found" {

            Mock Resolve-DnsName {
                @(
                    [PSCustomObject]@{
                        Type      = "A"
                        IPAddress = "93.184.216.34"
                    }
                )
            }

            $result = Get-DnsResolutionResult

            $result.Status | Should -Be "PASS"
            $result.Category | Should -Be "Network"
            $result.Check | Should -Be "DNS Resolution"
            $result.Details | Should -Match "93.184.216.34"
        }
    }

    Context "When DNS returns no IPv4 records" {

        It "Should return WARNING" {

            Mock Resolve-DnsName {
                @(
                    [PSCustomObject]@{
                        Type      = "AAAA"
                        IPAddress = "2001:db8::1"
                    }
                )
            }

            $result = Get-DnsResolutionResult

            $result.Status | Should -Be "WARNING"
            $result.Details | Should -Match "no IPv4 address"
        }
    }

    Context "When DNS lookup fails" {

        It "Should return FAIL" {

            Mock Resolve-DnsName {
                throw "Simulated DNS error"
            }

            $result = Get-DnsResolutionResult

            $result.Status | Should -Be "FAIL"
            $result.Details | Should -Match "Simulated DNS error"
        }
    }
}


# ==========================================
# TEST: Get-TcpPortResult
# ==========================================

Describe "Get-TcpPortResult" {

    Context "When TCP connection succeeds" {

        It "Should return PASS" {

            Mock Test-NetConnection {
                [PSCustomObject]@{
                    TcpTestSucceeded = $true
                }
            }

            $result = Get-TcpPortResult `
                -Target "example.com" `
                -Port 443

            $result.Status | Should -Be "PASS"
            $result.Category | Should -Be "Network"
            $result.Check | Should -Be "TCP Port Connectivity"
            $result.Details | Should -Match "example.com"
            $result.Details | Should -Match "443"
        }
    }

    Context "When TCP connection fails" {

        It "Should return WARNING" {

            Mock Test-NetConnection {
                [PSCustomObject]@{
                    TcpTestSucceeded = $false
                }
            }

            $result = Get-TcpPortResult `
                -Target "example.com" `
                -Port 443

            $result.Status | Should -Be "WARNING"
            $result.Details | Should -Match "failed"
        }
    }

    Context "When TCP connection throws an exception" {

        It "Should return ERROR" {

            Mock Test-NetConnection {
                throw "Simulated TCP error"
            }

            $result = Get-TcpPortResult `
                -Target "example.com" `
                -Port 443

            $result.Status | Should -Be "ERROR"
            $result.Details | Should -Match "Simulated TCP error"
        }
    }
}


# ==========================================
# TEST: Get-NetworkConfiguration
# ==========================================

Describe "Get-NetworkConfiguration" {

    BeforeEach {

        Mock Get-NetAdapter {
            [PSCustomObject]@{
                Status = "Up"
            }
        }

        Mock Get-NetIPInterface {
            [PSCustomObject]@{
                Dhcp = "Enabled"
            }
        }
    }

    Context "When a normal IPv4 configuration exists" {

        It "Should return the correct network configuration" {

            Mock Get-NetIPConfiguration {
                [PSCustomObject]@{
                    InterfaceIndex = 1
                    InterfaceAlias = "Ethernet"
                    IPv4Address = @(
                        [PSCustomObject]@{
                            IPAddress = "192.168.1.100"
                            PrefixLength = 24
                        }
                    )
                    IPv6Address = @()
                    IPv4DefaultGateway = @(
                        [PSCustomObject]@{
                            NextHop = "192.168.1.1"
                        }
                    )
                    IPv6DefaultGateway = @(
                        [PSCustomObject]@{
                            NextHop = "fe80::1"
                        }
                    )
                    DNSServer = [PSCustomObject]@{
                        ServerAddresses = @("8.8.8.8", "1.1.1.1")
                    }
                }
            }

            $result = Get-NetworkConfiguration

            $result.Interface | Should -Be "Ethernet"
            $result.Status | Should -Be "Up"
            $result.IPv4 | Should -Be "192.168.1.100/24"
            $result.IPv4Type | Should -Be "Normal"
            $result.Gateway | Should -Be "192.168.1.1"
            $result.IPv6Gateway | Should -Be "fe80::1"
            $result.DHCP | Should -Be "Enabled"
            $result.DNS | Should -Be "8.8.8.8, 1.1.1.1"
        }
    }

    Context "When an APIPA address exists" {

        It "Should identify the IPv4 type as APIPA" {

            Mock Get-NetIPConfiguration {
                [PSCustomObject]@{
                    InterfaceIndex = 2
                    InterfaceAlias = "Ethernet"
                    IPv4Address = @(
                        [PSCustomObject]@{
                            IPAddress = "169.254.10.20"
                            PrefixLength = 16
                        }
                    )
                    IPv6Address = @()
                    IPv4DefaultGateway = @()
                    DNSServer = [PSCustomObject]@{
                        ServerAddresses = @()
                    }
                }
            }

            $result = Get-NetworkConfiguration

            $result.IPv4Type | Should -Be "APIPA"
        }
    }

    Context "When both normal IPv4 and APIPA addresses exist" {

        It "Should classify the interface as Normal" {

            Mock Get-NetIPConfiguration {
                [PSCustomObject]@{
                    InterfaceIndex = 4
                    InterfaceAlias = "Ethernet"
                    IPv4Address = @(
                        [PSCustomObject]@{
                            IPAddress = "192.168.1.50"
                            PrefixLength = 24
                        },
                        [PSCustomObject]@{
                            IPAddress = "169.254.10.20"
                            PrefixLength = 16
                        }
                    )
                    IPv6Address = @()
                    IPv4DefaultGateway = @()
                    IPv6DefaultGateway = @()
                    DNSServer = [PSCustomObject]@{
                        ServerAddresses = @()
                    }
                }
            }

            $result = Get-NetworkConfiguration

            $result.IPv4Type | Should -Be "Normal"
        }
    }

    Context "When only IPv6 configuration exists" {

        It "Should return Not Available for IPv4Type" {

            Mock Get-NetIPConfiguration {
                [PSCustomObject]@{
                    InterfaceIndex = 3
                    InterfaceAlias = "Ethernet"
                    IPv4Address = @()
                    IPv6Address = @(
                        [PSCustomObject]@{
                            IPAddress = "2001:db8::10"
                        }
                    )
                    IPv4DefaultGateway = @()
                    DNSServer = [PSCustomObject]@{
                        ServerAddresses = @("2001:4860:4860::8888")
                    }
                }
            }

            $result = Get-NetworkConfiguration

            $result.IPv4Type | Should -Be "Not Available"
            $result.IPv6 | Should -Be "2001:db8::10"
        }
    }

    Context "When no network configuration exists" {

        It "Should return no results" {

            Mock Get-NetIPConfiguration {
                @()
            }

            $result = @(Get-NetworkConfiguration)

            $result.Count | Should -Be 0
        }
    }
}


# ==========================================
# TEST: Get-NetworkAdapters
# ==========================================

Describe "Get-NetworkAdapters" {

    Context "When network adapters are available" {

        It "Should return the correct adapter information" {

            Mock Get-NetAdapter {
                @(
                    [PSCustomObject]@{
                        Name = "Ethernet"
                        InterfaceDescription = "Intel Ethernet Connection"
                        Status = "Up"
                        LinkSpeed = "1 Gbps"
                        MacAddress = "AA-BB-CC-DD-EE-FF"
                        InterfaceIndex = 1
                        MediaType = "802.3"
                        Virtual = $false
                    }
                )
            }

            $result = Get-NetworkAdapters

            $result.Name | Should -Be "Ethernet"
            $result.Description | Should -Be "Intel Ethernet Connection"
            $result.Status | Should -Be "Up"
            $result.LinkSpeed | Should -Be "1 Gbps"
            $result.MacAddress | Should -Be "AA-BB-CC-DD-EE-FF"
            $result.InterfaceIndex | Should -Be 1
            $result.MediaType | Should -Be "802.3"
            $result.Virtual | Should -Be $false
        }
    }

    Context "When multiple network adapters are available" {

        It "Should return all adapters" {

            Mock Get-NetAdapter {
                @(
                    [PSCustomObject]@{
                        Name = "Ethernet"
                        InterfaceDescription = "Ethernet Adapter"
                        Status = "Up"
                        LinkSpeed = "1 Gbps"
                        MacAddress = "AA-BB-CC-DD-EE-01"
                        InterfaceIndex = 1
                        MediaType = "802.3"
                        Virtual = $false
                    },
                    [PSCustomObject]@{
                        Name = "Wi-Fi"
                        InterfaceDescription = "Wireless Adapter"
                        Status = "Up"
                        LinkSpeed = "300 Mbps"
                        MacAddress = "AA-BB-CC-DD-EE-02"
                        InterfaceIndex = 2
                        MediaType = "Native 802.11"
                        Virtual = $false
                    }
                )
            }

            $result = @(Get-NetworkAdapters)

            $result.Count | Should -Be 2
            $result.Name | Should -Contain "Ethernet"
            $result.Name | Should -Contain "Wi-Fi"
        }
    }

    Context "When no network adapters are available" {

        It "Should return no results" {

            Mock Get-NetAdapter {
                @()
            }

            $result = @(Get-NetworkAdapters)

            $result.Count | Should -Be 0
        }
    }

    Context "When retrieving adapters throws an exception" {

        It "Should report an error" {

            Mock Get-NetAdapter {
                throw "Simulated adapter error"
            }

            $output = @(Get-NetworkAdapters 2>&1)

            $output.Count | Should -Be 1

            $output[0] |
                Should -BeOfType ([System.Management.Automation.ErrorRecord])

            $output[0].ToString() |
                Should -Match "Simulated adapter error"
        }
    }
}


# ==========================================
# TEST: Get-NetworkDiagnosticResults
# ==========================================

Describe "Get-NetworkDiagnosticResults" {

    It "Should return all four network diagnostic results in order" {

        Mock Get-GatewayConnectionResult {
            New-DiagnosticResult `
                -Category "Network" `
                -Check "Gateway Connectivity" `
                -Status "PASS" `
                -Details "Gateway reachable"
        }

        Mock Get-InternetConnectionResult {
            New-DiagnosticResult `
                -Category "Network" `
                -Check "Internet Connectivity" `
                -Status "PASS" `
                -Details "Internet reachable"
        }

        Mock Get-DnsResolutionResult {
            New-DiagnosticResult `
                -Category "Network" `
                -Check "DNS Resolution" `
                -Status "PASS" `
                -Details "DNS resolved"
        }

        Mock Get-TcpPortResult {
            New-DiagnosticResult `
                -Category "Network" `
                -Check "TCP Port Connectivity" `
                -Status "PASS" `
                -Details "HTTPS reachable"
        } -ParameterFilter {
            $Target -eq "example.com" -and $Port -eq 443
        }

        $results = @(Get-NetworkDiagnosticResults)

        $results.Count | Should -Be 4

        $results[0].Check | Should -Be "Gateway Connectivity"
        $results[1].Check | Should -Be "Internet Connectivity"
        $results[2].Check | Should -Be "DNS Resolution"
        $results[3].Check | Should -Be "TCP Port Connectivity"

        Should -Invoke Get-GatewayConnectionResult -Times 1
        Should -Invoke Get-InternetConnectionResult -Times 1
        Should -Invoke Get-DnsResolutionResult -Times 1

        Should -Invoke Get-TcpPortResult -Times 1 -ParameterFilter {
            $Target -eq "example.com" -and $Port -eq 443
        }
    }
}


# ==========================================
# TEST: Gateway route selection
# ==========================================

Describe "Get-GatewayConnectionResult route selection" {

    It "Should choose the route with the lowest combined route and interface metric" {

        Mock Get-NetRoute {
            @(
                [PSCustomObject]@{
                    NextHop = "192.0.2.10"
                    RouteMetric = 5
                    InterfaceIndex = 1
                },
                [PSCustomObject]@{
                    NextHop = "192.0.2.20"
                    RouteMetric = 10
                    InterfaceIndex = 2
                }
            )
        }

        Mock Get-NetIPInterface {
            if ($InterfaceIndex -eq 1) {
                [PSCustomObject]@{
                    InterfaceMetric = 50
                }
            }
            else {
                [PSCustomObject]@{
                    InterfaceMetric = 2
                }
            }
        }

        Mock Test-Connection {
            return $true
        }

        $result = Get-GatewayConnectionResult

        $result.Status | Should -Be "PASS"

        # Verify that the selected route's gateway was passed to Test-Connection.
        Should -Invoke Test-Connection -Times 1 -ParameterFilter {
            $ComputerName -eq "192.0.2.20"
        }
    }
}


# ==========================================
# TEST: Gateway metric fallback
# ==========================================

Describe "Get-GatewayConnectionResult fallback metric selection" {

    It "Should use RouteMetric when InterfaceMetric is unavailable" {

        Mock Get-NetRoute {
            @(
                [PSCustomObject]@{
                    NextHop = "192.0.2.10"
                    RouteMetric = 5
                    InterfaceIndex = 1
                },
                [PSCustomObject]@{
                    NextHop = "192.0.2.20"
                    RouteMetric = 10
                    InterfaceIndex = 2
                }
            )
        }

        Mock Get-NetIPInterface {
            return $null
        }

        Mock Test-Connection {
            return $true
        }

        $result = Get-GatewayConnectionResult

        $result.Status | Should -Be "PASS"
        $result.Details | Should -Match "Interface metric unavailable"
        $result.Details | Should -Match "route metric only"

        Should -Invoke Test-Connection -Times 1 -ParameterFilter {
            $ComputerName -eq "192.0.2.10"
        }
    }
}
