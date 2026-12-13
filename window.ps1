# Keeps the windows sharp on every screen, whatever its scale. Call Enable-SharpDisplay before loading WPF: later is too late.
# Works with Windows PowerShell 5.1 and PowerShell 7. Keep it in plain ASCII.

Add-Type -Namespace DockerShortcuts -Name Native -MemberDefinition @"
[DllImport("user32.dll")] public static extern IntPtr SetThreadDpiAwarenessContext(IntPtr context);
[DllImport("user32.dll")] public static extern bool AllowSetForegroundWindow(int process);
[DllImport("user32.dll")] public static extern uint GetDpiForWindow(IntPtr window);
[DllImport("user32.dll")] public static extern int GetSystemMetricsForDpi(int index, uint dpi);
[DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern IntPtr LoadImageW(IntPtr module, string name, uint type, int width, int height, uint flags);
[DllImport("user32.dll")] public static extern IntPtr SendMessageW(IntPtr window, uint message, IntPtr which, IntPtr icon);
"@

# Without this, Windows stretches the picture of the window on a screen that has another scale
function Enable-SharpDisplay {
    [AppContext]::SetSwitch('Switch.System.Windows.DoNotScaleForDpiChanges', $false)
    [void][DockerShortcuts.Native]::SetThreadDpiAwarenessContext([IntPtr](-4))
}

# Gives the title bar and the taskbar the picture of the .ico that has the exact size for this screen
function Set-SharpIcon($Window, [string]$Path) {
    $handle = (New-Object Windows.Interop.WindowInteropHelper $Window).Handle
    $dpi = [DockerShortcuts.Native]::GetDpiForWindow($handle)
    foreach ($kind in @(@{ Which = 0; Metric = 49 }, @{ Which = 1; Metric = 11 })) {
        $size = [DockerShortcuts.Native]::GetSystemMetricsForDpi($kind.Metric, $dpi)
        $icon = [DockerShortcuts.Native]::LoadImageW([IntPtr]::Zero, $Path, 1, $size, $size, 0x10)
        if ($icon -ne [IntPtr]::Zero) { [void][DockerShortcuts.Native]::SendMessageW($handle, 0x80, [IntPtr]$kind.Which, $icon) }
    }
}

# Returns a signal for the first window of an application. If one is already open, asks it to come to the front and returns nothing.
function Get-FirstWindowSignal([string]$Name) {
    $first = $false
    $signal = New-Object System.Threading.EventWaitHandle $false, 'AutoReset', "Local\DockerShortcuts.$Name", ([ref]$first)
    if ($first) { return $signal }
    [void][DockerShortcuts.Native]::AllowSetForegroundWindow(-1)
    [void]$signal.Set()
    $signal.Dispose()
}

# The same icon for the same situation in every window
function Get-StatusGlyph([string]$Kind) {
    $code = switch ($Kind) {
        'ok' { 0xE73E }        # check mark
        'busy' { 0xE895 }      # arrows
        'download' { 0xE896 }  # down arrow
        'info' { 0xE946 }      # i in a circle
        'stopped' { 0xE71A }   # square
        'docker' { 0xEA39 }    # cross in a circle
        'network' { 0xF384 }   # globe, crossed out
        'disk' { 0xEDA2 }      # hard disk
        'wait' { 0xE916 }      # stopwatch
        'missing' { 0xE721 }   # magnifying glass
        default { 0xE7BA }     # warning triangle
    }
    return [string][char]$code
}
