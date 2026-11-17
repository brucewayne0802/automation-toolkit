# ==========================================
# KIEN IT AUTOMATION TOOLKIT
# Module: Network Diagnostics
# ==========================================

function Get-NetworkConfiguration {
    try {
        $configurations = Get-NetIPConfiguration -ErrorAction Stop |
            Where-Object { $_.IPv4Address -or $_.IPv6Address }

        $results = foreach ($config in $configurations) {
            $adapter = Get-NetAdapter `
                -InterfaceIndex $config.InterfaceIndex `
                -ErrorAction SilentlyContinue

            $ipInterface = Get-NetIPInterface `
                -InterfaceIndex $config.InterfaceIndex `
                -AddressFamily IPv4 `
                -ErrorAction SilentlyContinue

            $ipv4 = @(
                $config.IPv4Address | ForEach-Object {
                    "$($_.IPAddress)/$($_.PrefixLength)"
                }
            ) -join ", "

            $ipv4Type = "Not Available"

            if ($config.IPv4Address) {
                $ipv4Addresses = @(
                    $config.IPv4Address |
                        ForEach-Object { $_.IPAddress } |
                        Where-Object {
                            -not [string]::IsNullOrWhiteSpace($_)
                        }
                )

                if ($ipv4Addresses.Count -gt 0 -and
                    @(
                        $ipv4Addresses |
                            Where-Object { $_ -notlike "169.254.*" }
                    ).Count -eq 0) {
                    $ipv4Type = "APIPA"
                }
                else {
                    $ipv4Type = "Normal"
                }
            }

            $ipv6 = @(
                $config.IPv6Address | ForEach-Object {
                    $_.IPAddress
                }
            ) -join ", "

            [PSCustomObject]@{
                ComputerName = $env:COMPUTERNAME
                Interface    = $config.InterfaceAlias
                Status       = $adapter.Status
                IPv4         = $ipv4
                IPv4Type     = $ipv4Type
                IPv6         = $ipv6
                Gateway      = ($config.IPv4DefaultGateway.NextHop -join ", ")
                IPv6Gateway  = ($config.IPv6DefaultGateway.NextHop -join ", ")
                DHCP         = $ipInterface.Dhcp
                DNS          = (
                    $config.DNSServer.ServerAddresses |
                        Select-Object -Unique
                ) -join ", "
            }
        }

        return $results
    }
    catch {
        Write-Error "Unable to retrieve network configuration: $($_.Exception.Message)"
    }
}


function Show-NetworkConfiguration {
    Write-Host "`n[ NETWORK CONFIGURATION ]" -ForegroundColor Cyan

    $results = Get-NetworkConfiguration

    if ($results) {
        $results |
            Format-Table `
                ComputerName,
                Interface,
                Status,
                IPv4,
                IPv4Type,
                IPv6,
                Gateway,
                IPv6Gateway,
                DHCP,
                DNS `
                -AutoSize -Wrap
    }
    else {
        Write-Host "No network configuration found." -ForegroundColor Yellow
    }
}


function Get-GatewayConnectionResult {
    try {
        $routes = @(
            Get-NetRoute `
                -DestinationPrefix "0.0.0.0/0" `
                -ErrorAction Stop
        )

        if (-not $routes -or $routes.Count -eq 0) {
            return New-DiagnosticResult `
                -Category "Network" `
                -Check "Gateway Connectivity" `
                -Status "FAIL" `
                -Details "No default gateway found"
        }

        # Retrieve interface metrics for each candidate route.
        $rankedRoutes = foreach ($candidateRoute in $routes) {
            $interfaceMetric = $null

            if ($null -ne $candidateRoute.InterfaceIndex) {
                $ipInterface = Get-NetIPInterface `
                    -InterfaceIndex $candidateRoute.InterfaceIndex `
                    -AddressFamily IPv4 `
                    -ErrorAction SilentlyContinue

                if ($null -ne $ipInterface -and
                    $null -ne $ipInterface.InterfaceMetric) {
                    $interfaceMetric = [int]$ipInterface.InterfaceMetric
                }
            }

            [PSCustomObject]@{
                Route           = $candidateRoute
                RouteMetric     = [int]$candidateRoute.RouteMetric
                InterfaceMetric = $interfaceMetric
                HasFullMetric   = ($null -ne $interfaceMetric)
            }
        }

        # Prefer routes with complete metrics.
        $completeMetricRoutes = @(
            $rankedRoutes | Where-Object { $_.HasFullMetric }
        )

        if ($completeMetricRoutes.Count -gt 0) {
            $selectedRoute = $completeMetricRoutes |
                Sort-Object {
                    $_.RouteMetric + $_.InterfaceMetric
                } |
                Select-Object -First 1

            $metricNote = "Selected using route and interface metrics."
        }
        else {
            # If interface metrics are unavailable, do not assume 0.
            # Fall back to RouteMetric only and disclose the limitation.
            $selectedRoute = $rankedRoutes |
                Sort-Object RouteMetric |
                Select-Object -First 1

            $metricNote = "Interface metric unavailable; selected using route metric only."
        }

        $route = $selectedRoute.Route
        $gateway = $route.NextHop

        if ([string]::IsNullOrWhiteSpace($gateway) -or
            $gateway -eq "0.0.0.0") {
            return New-DiagnosticResult `
                -Category "Network" `
                -Check "Gateway Connectivity" `
                -Status "FAIL" `
                -Details "Default route does not contain a valid next-hop gateway."
        }

        $connected = Test-Connection `
            -ComputerName $gateway `
            -Count 2 `
            -Quiet `
            -ErrorAction Stop

        if ($connected) {
            $status = "PASS"
            $details = "$gateway responded to ICMP echo requests. $metricNote"
        }
        else {
            $status = "WARNING"
            $details = "$gateway did not respond to ICMP echo requests. This does not necessarily mean the gateway is unreachable because ICMP may be filtered. $metricNote"
        }

        return New-DiagnosticResult `
            -Category "Network" `
            -Check "Gateway Connectivity" `
            -Status $status `
            -Details $details
    }
    catch {
        return New-DiagnosticResult `
            -Category "Network" `
            -Check "Gateway Connectivity" `
            -Status "ERROR" `
            -Details $_.Exception.Message
    }
}


function Test-GatewayConnection {
    Write-Host "`n[ GATEWAY CONNECTION ]" -ForegroundColor Cyan

    $result = Get-GatewayConnectionResult

    Write-DiagnosticResults -Results @($result)
}


function Get-InternetConnectionResult {
    $target = "1.1.1.1"

    try {
        $connected = Test-Connection `
            -ComputerName $target `
            -Count 2 `
            -Quiet `
            -ErrorAction Stop

        if ($connected) {
            $status = "PASS"
            $details = "$target responded to ICMP echo requests."
        }
        else {
            $status = "WARNING"
            $details = "$target did not respond to ICMP echo requests. This alone does not prove Internet access is unavailable because ICMP may be filtered. Review DNS and TCP/HTTPS results as well."
        }

        return New-DiagnosticResult `
            -Category "Network" `
            -Check "Internet Connectivity" `
            -Status $status `
            -Details $details
    }
    catch {
        return New-DiagnosticResult `
            -Category "Network" `
            -Check "Internet Connectivity" `
            -Status "ERROR" `
            -Details $_.Exception.Message
    }
}


function Test-InternetConnection {
    Write-Host "`n[ INTERNET CONNECTION ]" -ForegroundColor Cyan

    $result = Get-InternetConnectionResult

    Write-DiagnosticResults -Results @($result)
}


function Get-DnsResolutionResult {
    $target = "example.com"

    try {
        $dnsRecords = Resolve-DnsName `
            -Name $target `
            -Type A `
            -DnsOnly `
            -ErrorAction Stop

        $ipAddresses = @(
            $dnsRecords |
                Where-Object { $_.Type -eq "A" } |
                Select-Object -ExpandProperty IPAddress -Unique
        )

        if ($ipAddresses.Count -gt 0) {
            $status = "PASS"
            $details = "$target resolved to $($ipAddresses -join ', ')"
        }
        else {
            $status = "WARNING"
            $details = "DNS query completed but no IPv4 address was returned"
        }

        return New-DiagnosticResult `
            -Category "Network" `
            -Check "DNS Resolution" `
            -Status $status `
            -Details $details
    }
    catch {
        return New-DiagnosticResult `
            -Category "Network" `
            -Check "DNS Resolution" `
            -Status "FAIL" `
            -Details "DNS lookup failed: $($_.Exception.Message)"
    }
}


function Test-DnsResolution {
    Write-Host "`n[ DNS RESOLUTION ]" -ForegroundColor Cyan

    $result = Get-DnsResolutionResult

    Write-DiagnosticResults -Results @($result)
}


function Get-NetworkAdapters {
    try {
        $adapters = Get-NetAdapter -ErrorAction Stop

        $results = foreach ($adapter in $adapters) {
            [PSCustomObject]@{
                Name           = $adapter.Name
                Description    = $adapter.InterfaceDescription
                Status         = $adapter.Status
                LinkSpeed      = $adapter.LinkSpeed
                MacAddress     = $adapter.MacAddress
                InterfaceIndex = $adapter.InterfaceIndex
                MediaType      = $adapter.MediaType
                Virtual        = $adapter.Virtual
            }
        }

        return $results
    }
    catch {
        Write-Error "Unable to retrieve network adapters: $($_.Exception.Message)"
    }
}


function Show-NetworkAdapters {
    Write-Host "`n[ NETWORK ADAPTERS ]" -ForegroundColor Cyan

    $adapters = Get-NetworkAdapters

    if ($adapters) {
        $adapters |
            Format-Table `
                Name,
                Status,
                LinkSpeed,
                MacAddress,
                MediaType,
                Virtual `
                -AutoSize -Wrap
    }
    else {
        Write-Host "No network adapters found." -ForegroundColor Yellow
    }
}


function Get-TcpPortResult {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Target,

        [Parameter(Mandatory = $true)]
        [ValidateRange(1, 65535)]
        [int]$Port
    )

    try {
        $connection = Test-NetConnection `
            -ComputerName $Target `
            -Port $Port `
            -WarningAction SilentlyContinue `
            -ErrorAction Stop

        if ($connection.TcpTestSucceeded) {
            $status = "PASS"
            $details = "TCP connection to $Target on port $Port succeeded"
        }
        else {
            $status = "WARNING"
            $details = "TCP connection to $Target on port $Port failed. Check routing, firewall rules, and whether the destination service is listening."
        }

        return New-DiagnosticResult `
            -Category "Network" `
            -Check "TCP Port Connectivity" `
            -Status $status `
            -Details $details
    }
    catch {
        return New-DiagnosticResult `
            -Category "Network" `
            -Check "TCP Port Connectivity" `
            -Status "ERROR" `
            -Details $_.Exception.Message
    }
}


function Test-TcpPort {
    Write-Host "`n[ TCP PORT CONNECTIVITY TEST ]" -ForegroundColor Cyan

    $target = Read-Host "Enter hostname or IP address"
    $portInput = Read-Host "Enter TCP port"

    if ([string]::IsNullOrWhiteSpace($target)) {
        Write-Host "[ERROR] Hostname or IP cannot be empty." -ForegroundColor Red
        return
    }

    $portNumber = 0

    if (-not [int]::TryParse($portInput, [ref]$portNumber) -or
        $portNumber -lt 1 -or $portNumber -gt 65535) {
        Write-Host "[ERROR] Invalid TCP port. Use a number from 1 to 65535." -ForegroundColor Red
        return
    }

    Write-Host "`nTesting $target on TCP port $portNumber ..." -ForegroundColor Yellow

    $result = Get-TcpPortResult -Target $target -Port $portNumber

    Write-DiagnosticResults -Results @($result)
}


function Get-NetworkDiagnosticResults {
    $results = @()

    # 1. Gateway Connectivity (ICMP)
    $results += Get-GatewayConnectionResult

    # 2. Internet Connectivity (ICMP)
    $results += Get-InternetConnectionResult

    # 3. DNS Resolution
    $results += Get-DnsResolutionResult

    # 4. HTTPS Connectivity (TCP 443)
    $results += Get-TcpPortResult `
        -Target "example.com" `
        -Port 443

    return $results
}


function Show-NetworkDiagnosticSummary {
    Write-Host "`n[ FULL NETWORK DIAGNOSTICS ]" -ForegroundColor Cyan

    $results = Get-NetworkDiagnosticResults

    Write-DiagnosticResults -Results $results
}