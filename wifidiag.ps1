param(
    [string]$Target = "192.168.1.1"
)

# Log file – always next to the script, regardless of the current directory
$logFile = Join-Path $PSScriptRoot "wifidiag.log"

# --- Display configuration ---
$maxRecentPings    = 5   # how many recent ping results to show
$maxRecentTimeouts = 10  # how many recent timeouts to show (tail style)

# State
$recentPings    = [System.Collections.Generic.Queue[string]]::new()
$recentTimeouts = [System.Collections.Generic.Queue[string]]::new()
$totalPings     = 0
$totalTimeouts  = 0
$startTime      = Get-Date
$firstRun       = $true
$prevLineCount  = 0

function Write-PL {
    param([string]$Text = "", [string]$Color = "")
    $w = [Console]::WindowWidth
    $padded = $Text.PadRight($w)
    if ($Color) { Write-Host $padded -ForegroundColor $Color }
    else         { Write-Host $padded }
}

function Get-WifiInfo {
    $raw = netsh wlan show interfaces 2>$null
    $info = @{ Signal = "N/A"; RadioType = "N/A"; BSSID = "N/A"; SSID = "N/A"; Band = "N/A" }
    foreach ($line in $raw) {
        if ($line -match '^\s+Signal\s+:\s+(.+)$')      { $info.Signal    = $Matches[1].Trim() }
        if ($line -match '^\s+Radio type\s+:\s+(.+)$')  { $info.RadioType = $Matches[1].Trim() }
        if ($line -match '^\s+BSSID\s+:\s+(.+)$')       { $info.BSSID     = $Matches[1].Trim() }
        if ($line -match '^\s+SSID\s+:\s+(.+)$')        { $info.SSID      = $Matches[1].Trim() }
        if ($line -match '^\s+Band\s+:\s+(.+)$')        { $info.Band      = $Matches[1].Trim() }
    }
    return $info
}

while ($true) {
    $result  = Test-Connection -ComputerName $Target -Count 1 -ErrorAction SilentlyContinue
    $wifi    = Get-WifiInfo
    $now     = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    $totalPings++

    if ($result) {
        # PowerShell 7+ uses Latency; PS 5.x uses ResponseTime
        $time    = if ($null -ne $result.Latency) { $result.Latency } else { $result.ResponseTime }
        $entry   = "$now [$Target] OK - response time: ${time} ms"
        $isOk    = $true
    }
    else {
        $entry   = "$now [$Target] TIMEOUT"
        $isOk    = $false
        $totalTimeouts++
    }

    # Update queues
    $recentPings.Enqueue($entry)
    if ($recentPings.Count -gt $maxRecentPings) { [void]$recentPings.Dequeue() }

    if (-not $isOk) {
        $timeoutEntry = "$entry  |  Sig: $($wifi.Signal)  Band: $($wifi.Band)  Radio: $($wifi.RadioType)  BSSID: $($wifi.BSSID)"
        $recentTimeouts.Enqueue($timeoutEntry)
        if ($recentTimeouts.Count -gt $maxRecentTimeouts) { [void]$recentTimeouts.Dequeue() }

        # Save to log including radio data
        Add-Content -Path $logFile -Value $timeoutEntry
    }

    # --- Screen refresh (no flicker) ---
    if ($firstRun) {
        Clear-Host
        $firstRun = $false
    } else {
        [Console]::SetCursorPosition(0, 0)
    }
    $lineCount = 0

    $elapsed = (Get-Date) - $startTime
    $elapsedStr = "{0:D2}:{1:D2}:{2:D2}" -f [int]$elapsed.TotalHours, $elapsed.Minutes, $elapsed.Seconds

    $fw = 72  # inner frame width
    $hl = "═" * $fw
    Write-PL ("╔{0}╗" -f $hl) "Cyan"; $lineCount++
    Write-PL ("  Ping monitor: {0,-20}       Elapsed: {1}" -f $Target, $elapsedStr) "Cyan"; $lineCount++
    Write-PL ("  Total: {0} pings  |  Timeouts: {1}" -f $totalPings, $totalTimeouts) "Cyan"; $lineCount++
    Write-PL ("╠{0}╣" -f $hl) "Cyan"; $lineCount++

    # WiFi signal color
    $sigNum = 0
    if ($wifi.Signal -match '(\d+)') { $sigNum = [int]$Matches[1] }
    $sigColor = if ($sigNum -ge 70) { "Green" } elseif ($sigNum -ge 40) { "Yellow" } else { "Red" }

    Write-PL ("  WiFi: {0,-30}  Band: {1}" -f $wifi.SSID, $wifi.Band) "Cyan"; $lineCount++

    # Multi-color line – pad last segment to overwrite any leftover characters
    $w        = [Console]::WindowWidth
    $fixedLen = 54  # "  Signal: "(10) + signal(12) + "  Radio: "(9) + radioType(14) + "  BSSID: "(9)
    $bssidPad = $wifi.BSSID.PadRight([Math]::Max(0, $w - $fixedLen - 1))
    Write-Host -NoNewline "  Signal: "                        -ForegroundColor Cyan
    Write-Host -NoNewline ("{0,-12}" -f $wifi.Signal)         -ForegroundColor $sigColor
    Write-Host -NoNewline "  Radio: "                         -ForegroundColor Cyan
    Write-Host -NoNewline ("{0,-14}" -f $wifi.RadioType)      -ForegroundColor White
    Write-Host -NoNewline "  BSSID: "                         -ForegroundColor Cyan
    Write-Host $bssidPad                                       -ForegroundColor Magenta
    $lineCount++

    Write-PL ("╚{0}╝" -f $hl) "Cyan"; $lineCount++
    Write-PL "  [Ctrl+R] / [F5]  Reset counters" "DarkGray"; $lineCount++
    Write-PL ""; $lineCount++

    Write-PL "--- Recent pings (last $maxRecentPings) ---" "Yellow"; $lineCount++
    foreach ($line in $recentPings) {
        if ($line -match "TIMEOUT") {
            Write-PL $line "Red"
        } else {
            Write-PL $line "Green"
        }
        $lineCount++
    }

    Write-PL ""; $lineCount++
    Write-PL "--- Recent timeouts (last $maxRecentTimeouts) ---" "Yellow"; $lineCount++
    if ($recentTimeouts.Count -eq 0) {
        Write-PL "  (no timeouts)" "DarkGray"; $lineCount++
    } else {
        foreach ($line in $recentTimeouts) {
            Write-PL $line "Red"; $lineCount++
        }
    }

    # Clear lines from the previous iteration if output shrank
    if ($lineCount -lt $prevLineCount) {
        $blank = ' ' * [Console]::WindowWidth
        for ($i = $lineCount; $i -lt $prevLineCount; $i++) {
            Write-Host $blank
        }
        [Console]::SetCursorPosition(0, $lineCount)
    }
    $prevLineCount = $lineCount

    # Wait with key handling: Ctrl+R or F5 = reset counters
    $deadline = (Get-Date).AddSeconds(1)
    while ((Get-Date) -lt $deadline) {
        if ([Console]::KeyAvailable) {
            $key = [Console]::ReadKey($true)
            if (($key.Key -eq 'R' -and ($key.Modifiers -band [ConsoleModifiers]::Control)) -or $key.Key -eq 'F5') {
                $recentPings.Clear()
                $recentTimeouts.Clear()
                $totalPings    = 0
                $totalTimeouts = 0
                $startTime     = Get-Date
                $firstRun      = $true
                $prevLineCount = 0
                Clear-Host
                break
            }
        }
        Start-Sleep -Milliseconds 50
    }
}