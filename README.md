# Kien IT Automation Toolkit

**A PowerShell-based network diagnostics toolkit for Windows IT Support and Helpdesk workflows.**

Kien IT Automation Toolkit collects essential network information, runs connectivity checks, records diagnostic events, and exports results to CSV and HTML reports. It is designed as a practical IT Support portfolio project with a modular structure and Pester tests.

> Version: **1.0.0**  
> Platform: **Windows**  
> PowerShell: **Windows PowerShell 5.1 and PowerShell 7**

## Screenshots

### Main menu

![Kien IT Automation Toolkit main menu](docs/images/main-menu.png)

### HTML diagnostic report

![Example HTML diagnostic report](docs/images/html-report.png)

## Features

### Network diagnostics

- Display network configuration, including interface status, IPv4/IPv6 addresses, gateway, DHCP, and DNS information.
- Test connectivity to the default gateway using ICMP.
- Test external IPv4 reachability using `1.1.1.1`.
- Resolve `example.com` and inspect returned IPv4 records.
- Display network adapter status, link speed, MAC address, media type, and virtual-adapter information.
- Test a user-specified hostname/IP address and TCP port.
- Run a combined diagnostic covering gateway, Internet ICMP, DNS, and TCP/HTTPS (port 443).

### Logging and reports

- Write timestamped application and network-diagnostics logs.
- Export diagnostic results to CSV and HTML.
- Include a summary of PASS, WARNING, FAIL, and ERROR results in reports.
- Use UTF-8 output for Vietnamese and other Unicode text.
- Validate report filenames and avoid overwriting existing reports.

### Safety

The diagnostic workflow is intended to be **read-only**: it inspects network configuration and tests connectivity. It does not intentionally change IP settings, DNS settings, routes, firewall rules, or adapter configuration.

ICMP may be filtered by a firewall or network policy. A failed ping alone does not prove that Internet access is unavailable. The combined diagnostic also checks DNS and TCP connectivity. A successful TCP connection confirms that the TCP connection was established; it does not by itself validate TLS certificates or an application-level HTTP response.

## Requirements

- A Windows computer.
- Windows PowerShell 5.1 or PowerShell 7.
- Built-in Windows networking cmdlets/modules used by the toolkit, including `NetTCPIP` and `NetAdapter`.
- Internet/network access for external connectivity checks.
- [Pester](https://pester.dev/) is required only to run the automated test suite.

No third-party PowerShell module is required to run the diagnostic menu itself.

## Getting started

1. Download or clone this repository.
2. Open PowerShell in the project directory.
3. If script execution is blocked by the current execution policy, allow scripts for the current process only:

   ```powershell
   Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass -Force
   ```

4. Start the toolkit:

   ```powershell
   .\main.ps1
   ```

The application displays an interactive menu. Select an option by entering its number.

## Menu

| Option | Function |
|---|---|
| `1` | Network Configuration |
| `2` | Test Gateway Connection |
| `3` | Test Internet Connection |
| `4` | Test DNS Resolution |
| `5` | Network Adapter Information |
| `6` | TCP Port Connectivity Test |
| `7` | Full Network Diagnostic Summary |
| `8` | Export Network Diagnostic Report (CSV) |
| `9` | Export Network Diagnostic Report (HTML) |
| `0` | Exit |

The TCP test prompts for a hostname/IP address and port. For example, `chatgpt.com` and `443` test TCP connectivity to an HTTPS endpoint.

## Project structure

```text
kien-it-automation-toolkit/
├── main.ps1
├── modules/
│   ├── Common.ps1
│   ├── Logging.ps1
│   ├── Network.ps1
│   └── Report.ps1
├── config/
├── docs/
│   └── images/
│       ├── main-menu.png
│       └── html-report.png
├── logs/       # Runtime logs (generated)
├── reports/    # CSV/HTML reports (generated)
└── tests/
    ├── Common.Tests.ps1
    ├── Logging.Tests.ps1
    ├── Main.Tests.ps1
    ├── Network.Tests.ps1
    └── Report.Tests.ps1
```

## Automated tests

The project uses [Pester](https://pester.dev/) for unit tests. Install Pester if it is not already available in your PowerShell environment:

```powershell
Install-Module -Name Pester -Scope CurrentUser -Force
```

Run the complete test suite from the project root:

```powershell
Invoke-Pester .\tests\ -Output Detailed
```

Run an individual test file, for example:

```powershell
Invoke-Pester .\tests\Network.Tests.ps1 -Output Detailed
```

The current source includes **81 Pester test cases** across the five test files. The project has been exercised with Windows PowerShell 5.1 and PowerShell 7; run the suite in both environments when validating changes.

## Output locations

- Application log: `logs/application.log`
- Network diagnostic log: `logs/network-diagnostics.log`
- CSV and HTML reports: `reports/`

Logs and reports are runtime artifacts. They should generally not be committed to source control. The repository's `.gitignore` is configured to ignore their contents.

## Troubleshooting notes

- **Gateway ping fails:** check the physical/Wi-Fi connection, IP configuration, default route, and whether ICMP is filtered.
- **Internet ICMP fails but TCP works:** ICMP may be blocked; do not conclude that Internet access is unavailable based on ping alone.
- **DNS resolution fails:** inspect the configured DNS servers and test name resolution again.
- **TCP port test fails:** verify the destination hostname, port, local firewall, proxy/network policy, and remote service availability.
- **Report export fails:** check that the project directory is writable and that a report with the same filename does not already exist.

## Scope and limitations

This toolkit focuses on basic Windows endpoint network diagnostics. It is not a full network-monitoring platform, vulnerability scanner, packet analyzer, or replacement for enterprise monitoring tools. Results represent the state observed at the time each check runs.

## Roadmap

- Complete end-to-end validation on additional Windows environments.
- Add additional screenshots and sanitized sample reports to the documentation.
- Expand troubleshooting scenarios and lab-based failure simulations.

## Author

**Kien IT Automation Toolkit** — a hands-on PowerShell project created to practice Windows networking, troubleshooting, automation, logging, reporting, and test-driven development for IT Support / Helpdesk workflows.
