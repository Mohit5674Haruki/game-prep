param([switch]$SelfTest)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[Windows.Forms.Application]::EnableVisualStyles()

$sessionId = (Get-Process -Id $PID).SessionId
$local = $env:LOCALAPPDATA
$apps = @(
    @{ Name = 'Spotify'; Images = @("$env:APPDATA\Spotify\Spotify.exe", "$env:ProgramFiles\WindowsApps\SpotifyAB.SpotifyMusic_*\Spotify.exe"); CanEnd = $true }
    @{ Name = 'Medal (clips and overlay)'; Images = @("$local\Medal\current\Medal.exe", "$local\Medal\app-*\Medal.exe"); CanEnd = $true }
    @{ Name = 'Ollama (local models)'; Images = @("$local\Programs\Ollama\ollama app.exe", "$local\Programs\Ollama\ollama.exe"); CanEnd = $true }
    @{ Name = 'Hermes Gateway'; Images = @("$local\hermes\tools\python-*\python.exe"); CanEnd = $true }
    @{ Name = 'OpenClaw Tray'; Images = @("$local\OpenClawTray\OpenClaw.Tray.WinUI.exe"); CanEnd = $true }
    @{ Name = 'Epic Games Launcher'; Images = @("$env:ProgramFiles\Epic Games\Launcher\Portal\Binaries\Win64\EpicGamesLauncher.exe", "${env:ProgramFiles(x86)}\Epic Games\Launcher\Portal\Binaries\Win64\EpicGamesLauncher.exe"); CanEnd = $false }
    @{ Name = 'ChatGPT / Codex'; Images = @("$env:ProgramFiles\WindowsApps\OpenAI.Codex_*\app\ChatGPT.exe", "$local\Programs\ChatGPT\ChatGPT.exe"); CanEnd = $false }
)
$imageNames = @($apps.Images | ForEach-Object { [IO.Path]::GetFileNameWithoutExtension($_) } | Sort-Object -Unique)
$startupAdvice = [ordered]@{
    'Hermes_Gateway' = 'Optional if you only run your local assistant on demand.'
    'Ollama' = 'Optional unless you need local AI models available in the background.'
    'OpenClawTray' = 'Optional if you do not use the OpenClaw tray controls.'
    'Spotify' = 'Optional. Open it manually when you want music.'
    'Medal' = 'Keep it on if you want automatic clips or its in-game overlay.'
    'EpicGamesLauncher' = 'Start on demand. Keep it open while playing games that need it.'
    'Steam' = 'Start on demand. Keep it open while playing games that need it.'
    'RobloxPlayerBeta' = 'Start on demand if Roblox still launches normally from your browser.'
    'Windows Terminal' = 'Optional if you do not need a terminal at sign-in.'
    'Glide Dock' = 'Optional if you prefer to open your dock manually.'
    'Microsoft.Lists' = 'Optional if you do not use Lists at sign-in.'
    'MicrosoftEdgeAutoLaunch*' = 'Optional if you do not need Edge preloaded at sign-in.'
    'OneDrive' = 'Keep it on if you need files or Desktop changes synced automatically.'
    'Proton VPN' = 'Keep it on if you rely on automatic VPN protection.'
    'Tailscale' = 'Keep it on if you rely on remote access or a Tailscale network.'
}

function Get-AppProcesses {
    $processes = @(Get-Process -Name $imageNames -ErrorAction SilentlyContinue)
    foreach ($app in $apps) {
        $appProcesses = @(foreach ($process in $processes) {
            try {
                if ($process.SessionId -ne $sessionId -or !$process.Path) { continue }
                $path = $process.Path
                $pathMatches = $false
                foreach ($pattern in $app.Images) {
                    if ($path -like $pattern) { $pathMatches = $true; break }
                }
                if (!$pathMatches) { continue }

                if ($app.Name -eq 'Hermes Gateway') {
                    $details = Get-CimInstance Win32_Process -Filter "ProcessId=$($process.Id)" -ErrorAction SilentlyContinue
                    if ($details.CommandLine -notmatch '(?i)\s-m\s+hermes_cli\.main\s+gateway(?:\s|$)') { continue }
                }
                if (!$process.HasExited) { $process }
            } catch [InvalidOperationException] {
                # The app exited while the process list was being read.
            }
        })
        if ($appProcesses.Count) {
            [pscustomobject]@{ App = $app; Processes = $appProcesses }
        }
    }
}

$form = New-Object Windows.Forms.Form
$form.Text = 'Game Prep'
$form.StartPosition = 'CenterScreen'
$form.ClientSize = [Drawing.Size]::new(735, 450)
$form.MinimumSize = [Drawing.Size]::new(720, 425)
$form.Font = [Drawing.Font]::new('Segoe UI', 10)
$form.AutoScaleMode = 'Dpi'

$tabs = [Windows.Forms.TabControl]::new()
$tabs.Dock = 'Fill'
$prep = [Windows.Forms.TabPage]::new('Before gaming')
$startup = [Windows.Forms.TabPage]::new('Startup guide')
$watch = [Windows.Forms.TabPage]::new('Process watch')
$tabs.TabPages.AddRange(@($prep, $startup, $watch))
$form.Controls.Add($tabs)

function New-TabLayout($page, [int]$headerHeight) {
    $layout = [Windows.Forms.TableLayoutPanel]::new()
    $layout.Padding = [Windows.Forms.Padding]::new(12)
    $layout.Dock = 'Fill'
    $layout.ColumnCount = 1
    $layout.RowCount = 4
    [void]$layout.RowStyles.Add([Windows.Forms.RowStyle]::new('Absolute', $headerHeight))
    [void]$layout.RowStyles.Add([Windows.Forms.RowStyle]::new('Percent', 100))
    [void]$layout.RowStyles.Add([Windows.Forms.RowStyle]::new('AutoSize'))
    [void]$layout.RowStyles.Add([Windows.Forms.RowStyle]::new('Absolute', 44))
    $page.Controls.Add($layout)
    return $layout
}

function New-Label($layout, [int]$row, [string]$value) {
    $label = [Windows.Forms.Label]::new()
    $label.Text = $value
    $label.Dock = 'Fill'
    $label.TextAlign = 'MiddleLeft'
    $layout.Controls.Add($label, 0, $row)
    return $label
}

function New-List($layout, [string[]]$columns, [int[]]$widths, [bool]$checkboxes) {
    $list = [Windows.Forms.ListView]::new()
    $list.Dock = 'Fill'
    $list.View = 'Details'
    $list.CheckBoxes = $checkboxes
    $list.FullRowSelect = $true
    for ($i = 0; $i -lt $columns.Count; $i++) {
        [void]$list.Columns.Add($columns[$i], $widths[$i])
    }
    $layout.Controls.Add($list, 0, 1)
    return ,$list
}

function New-ButtonRow($layout) {
    $row = [Windows.Forms.FlowLayoutPanel]::new()
    $row.Dock = 'Fill'
    $row.AutoSize = $true
    $layout.Controls.Add($row, 0, 2)
    return $row
}

function New-Button($row, [string]$label) {
    $button = [Windows.Forms.Button]::new()
    $button.Text = $label
    $button.AutoSize = $true
    $button.Height = 33
    $row.Controls.Add($button)
    return $button
}

$prepLayout = New-TabLayout $prep 64
$memoryLabel = New-Label $prepLayout 0 'Reading memory usage...'
$appList = New-List $prepLayout @('Running optional app', 'RAM (approx.)', 'Processes') @(330, 140, 100) $true
$prepButtons = New-ButtonRow $prepLayout
$refreshButton = New-Button $prepButtons 'Refresh'
$closeButton = New-Button $prepButtons 'Close checked apps'
$endButton = New-Button $prepButtons 'End checked tasks...'
$startupButton = New-Button $prepButtons 'Startup apps'
$gameModeButton = New-Button $prepButtons 'Game Mode'
$statusLabel = New-Label $prepLayout 3 'Check the apps you can close, then use Close checked apps.'

$startupLayout = New-TabLayout $startup 58
[void](New-Label $startupLayout 0 'These entries can be reviewed in Windows Startup Apps. An entry can appear here even if it is disabled or the app is closed.')
$startupList = New-List $startupLayout @('Startup entry', 'When to keep it enabled') @(180, 490) $false
$startupButtons = New-ButtonRow $startupLayout
$openStartupButton = New-Button $startupButtons 'Open Windows Startup Apps'
$scanStartupButton = New-Button $startupButtons 'Refresh entries'
$startupStatus = New-Label $startupLayout 3 'Review these apps based on what you use. Windows manages the settings.'

function Update-StartupGuide {
    $entries = @(Get-CimInstance Win32_StartupCommand | ForEach-Object Name | Sort-Object -Unique)
    $startupList.BeginUpdate()
    try {
        $startupList.Items.Clear()
        foreach ($pattern in $startupAdvice.Keys) {
            if (!($entries -like $pattern)) { continue }
            $name = if ($pattern -eq 'MicrosoftEdgeAutoLaunch*') { 'Microsoft Edge' } else { $pattern }
            $item = [Windows.Forms.ListViewItem]::new($name)
            [void]$item.SubItems.Add($startupAdvice[$pattern])
            [void]$startupList.Items.Add($item)
        }
    } finally {
        $startupList.EndUpdate()
    }
    if (!$startupList.Items.Count) { $startupStatus.Text = 'No recognized optional startup entries were found.' }
}

$watchLayout = New-TabLayout $watch 50
[void](New-Label $watchLayout 0 'Start watching before launching your game. This samples new processes every 3 seconds and shows up to 200 entries from your session.')
$watchList = New-List $watchLayout @('Detected at', 'Process', 'PID', 'RAM (approx.)') @(115, 275, 92, 130) $false
$watchButtons = New-ButtonRow $watchLayout
$watchButton = New-Button $watchButtons 'Start watching'
$copyButton = New-Button $watchButtons 'Copy list'
$watchStatus = New-Label $watchLayout 3 'Watching is off. The process list stays in this window unless copied.'

function Update-AppList {
    $checked = @($appList.CheckedItems | ForEach-Object Text)
    $appList.BeginUpdate()
    try {
        $appList.Items.Clear()
        foreach ($entry in Get-AppProcesses) {
            $ram = ($entry.Processes | Measure-Object WorkingSet64 -Sum).Sum / 1MB
            $item = [Windows.Forms.ListViewItem]::new($entry.App.Name)
            [void]$item.SubItems.Add(('{0:N0} MB' -f $ram))
            [void]$item.SubItems.Add([string]$entry.Processes.Count)
            $item.Tag = $entry.App
            [void]$appList.Items.Add($item)
            $item.Checked = $checked -contains $item.Text
        }
    } finally {
        $appList.EndUpdate()
    }
    $os = Get-CimInstance Win32_OperatingSystem
    $memoryLabel.Text = ('Available RAM {0:N2} GB / {1:N2} GB usable' -f ($os.FreePhysicalMemory / 1MB), ($os.TotalVisibleMemorySize / 1MB)) + "`r`nClose optional apps before launching your game."
}

$settleTimer = [Windows.Forms.Timer]::new()
$closingApps = [Collections.Generic.List[string]]::new()
$settleTimer.Interval = 2500
$settleTimer.Add_Tick({
    $settleTimer.Stop()
    Update-AppList
    $closeButton.Enabled = $true
    $endButton.Enabled = $true
    $stillRunning = @($appList.Items | Where-Object { $closingApps.Contains($_.Text) } | ForEach-Object Text)
    if ($stillRunning.Count) {
        $statusLabel.Text = 'Still running: ' + ($stillRunning -join ', ') + '. Use the app or tray menu to quit.'
    } else {
        $statusLabel.Text = 'The selected apps have closed. Available RAM has been refreshed.'
    }
})

function Close-CheckedApps([bool]$force) {
    $selected = @($appList.CheckedItems | ForEach-Object Text)
    if (!$selected.Count) {
        $statusLabel.Text = 'Check at least one running app first.'
        return
    }

    $entries = @(Get-AppProcesses | Where-Object { $selected -contains $_.App.Name })
    if ($force) {
        $entries = @($entries | Where-Object { $_.App.CanEnd })
        if (!$entries.Count) {
            $statusLabel.Text = 'Use Close checked apps for ChatGPT / Codex and Epic Games Launcher.'
            return
        }
        $names = $entries | ForEach-Object { $_.App.Name }
        $confirm = [Windows.Forms.MessageBox]::Show($form,
            ('Immediately end {0}? Save any work and finish recordings or downloads first.' -f ($names -join ', ')),
            'End checked tasks', 'YesNo', 'Warning', 'Button2')
        if ($confirm -ne 'Yes') { return }
    }

    $closeButton.Enabled = $false
    $endButton.Enabled = $false
    $closingApps.Clear()
    foreach ($entry in $entries) {
        $closingApps.Add($entry.App.Name)
        foreach ($process in $entry.Processes) {
            try {
                if ($process.HasExited) { continue }
                if ($force) { $process.Kill() }
                elseif ($process.MainWindowHandle -ne [IntPtr]::Zero) { [void]$process.CloseMainWindow() }
            } catch [InvalidOperationException], [ComponentModel.Win32Exception] {
                # The refresh reports anything that remains running.
            } finally {
                $process.Dispose()
            }
        }
    }
    $statusLabel.Text = 'Waiting for the selected apps to close...'
    $settleTimer.Start()
}

$refreshButton.Add_Click({ Update-AppList; $statusLabel.Text = 'Memory and running apps refreshed.' })
$closeButton.Add_Click({ Close-CheckedApps $false })
$endButton.Add_Click({ Close-CheckedApps $true })
$startupButton.Add_Click({ Start-Process 'ms-settings:startupapps' })
$openStartupButton.Add_Click({ Start-Process 'ms-settings:startupapps' })
$scanStartupButton.Add_Click({ Update-StartupGuide })
$gameModeButton.Add_Click({ Start-Process 'ms-settings:gaming-gamemode' })

$seen = [Collections.Generic.HashSet[string]]::new()
function Read-ProcessSnapshot([bool]$showNew) {
    $current = [Collections.Generic.HashSet[string]]::new()
    $watchList.BeginUpdate()
    try {
        foreach ($process in Get-Process) {
            try {
                if ($process.SessionId -ne $sessionId -or $process.HasExited) { continue }
                $key = '{0}:{1}' -f $process.Id, $process.StartTime.Ticks
                [void]$current.Add($key)
                if ($showNew -and !$seen.Contains($key)) {
                    $item = [Windows.Forms.ListViewItem]::new((Get-Date -Format 'HH:mm:ss'))
                    [void]$item.SubItems.Add($process.ProcessName)
                    [void]$item.SubItems.Add([string]$process.Id)
                    [void]$item.SubItems.Add(('{0:N0} MB' -f ($process.WorkingSet64 / 1MB)))
                    [void]$watchList.Items.Insert(0, $item)
                    if ($watchList.Items.Count -gt 200) { $watchList.Items.RemoveAt(200) }
                }
            } catch [InvalidOperationException], [ComponentModel.Win32Exception] {
                # Some processes exit or restrict access before sampling finishes.
            } finally {
                $process.Dispose()
            }
        }
    } finally {
        $watchList.EndUpdate()
    }
    $seen.Clear()
    $seen.UnionWith($current)
}

$watchTimer = [Windows.Forms.Timer]::new()
$watchTimer.Interval = 3000
$watchTimer.Add_Tick({ Read-ProcessSnapshot $true })
$watchButton.Add_Click({
    if ($watchTimer.Enabled) {
        $watchTimer.Stop()
        $watchButton.Text = 'Start watching'
        $watchStatus.Text = 'Watching stopped. Copy the list to keep or share the results.'
    } else {
        Read-ProcessSnapshot $false
        $watchTimer.Start()
        $watchButton.Text = 'Stop watching'
        $watchStatus.Text = 'Watching for new processes. Short-lived processes can occur between samples.'
    }
})
$copyButton.Add_Click({
    if (!$watchList.Items.Count) { $watchStatus.Text = 'No new processes have been captured yet.'; return }
    $lines = @('Time | Process | PID | RAM') + @(foreach ($item in $watchList.Items) {
        ($item.SubItems | ForEach-Object Text) -join ' | '
    })
    [Windows.Forms.Clipboard]::SetText(($lines -join "`r`n"))
    $watchStatus.Text = 'Process list copied.'
})

try {
    Update-AppList
    Update-StartupGuide
    if ($SelfTest) {
        if ($form.Controls.Count -ne 1 -or $tabs.TabPages.Count -ne 3 -or $imageNames.Count -lt 8) { throw 'Game Prep setup failed.' }
        if ($appList.CheckedItems.Count) { throw 'Apps must start unchecked.' }
        Read-ProcessSnapshot $false
        if (!$seen.Count) { throw 'Could not read processes in this session.' }
        $probe = Start-Process -FilePath "$env:windir\System32\WindowsPowerShell\v1.0\powershell.exe" -ArgumentList '-NoProfile -Command Start-Sleep -Seconds 12' -WindowStyle Hidden -PassThru
        try {
            Read-ProcessSnapshot $true
            if (!($watchList.Items | Where-Object { $_.SubItems[2].Text -eq [string]$probe.Id })) { throw 'Process watch missed the test process.' }
        } finally {
            if (!$probe.HasExited) { $probe.Kill(); $probe.WaitForExit() }
            $probe.Dispose()
        }
        Write-Output ('Game Prep verified. Matched apps: ' + (($appList.Items | ForEach-Object Text) -join ', '))
    } else {
        [void]$form.ShowDialog()
    }
} finally {
    $watchTimer.Dispose()
    $settleTimer.Dispose()
    $form.Dispose()
}
