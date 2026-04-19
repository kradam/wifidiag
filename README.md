# wifidiag

## Screenshot

![Screenshot of wifidiag main screen showing real-time WiFi diagnostics. The interface displays ping results, WiFi SSID, signal strength, and other radio details.](screenshot.png)

A real-time WiFi diagnostics tool for Windows that monitors ping latency and logs network timeouts along with WiFi radio information.

## Features

- Pings a target IP once per second and displays live results
- Shows current WiFi SSID, band, signal strength, radio type, and BSSID
- Signal strength is color-coded: green (≥70%), yellow (≥40%), red (<40%)
- Logs every timeout to `wifidiag.log` with full radio context (signal, band, radio type, BSSID)
- Rolling display of the last 5 pings and last 10 timeouts
- No-flicker screen refresh
- `Ctrl+R` or `F5` resets all counters

## Requirements

- Windows with PowerShell 5.1 or later
- A WiFi adapter (the script uses `netsh wlan show interfaces`)

## Usage

```powershell
# Monitor default gateway (192.168.1.1)
.\wifidiag.ps1

# Monitor a custom IP address
.\wifidiag.ps1 -Target 10.0.0.1
```

### Parameters

| Parameter | Default       | Description                  |
|-----------|---------------|------------------------------|
| `-Target` | `192.168.1.1` | IP address or hostname to ping |

## Log file

Timeouts are appended to `wifidiag.log` in the same directory as the script. Each entry includes timestamp, target, and WiFi radio details:

```
2026-04-19 10:05:33 [192.168.1.1] TIMEOUT  |  Sig: 65%  Band: 5 GHz  Radio: 802.11ax  BSSID: aa:bb:cc:dd:ee:ff
```

## Keyboard shortcuts

| Key      | Action                        |
|----------|-------------------------------|
| `Ctrl+R` | Reset counters and clear view |
| `F5`     | Reset counters and clear view |
| `Ctrl+C` | Exit the script               |
