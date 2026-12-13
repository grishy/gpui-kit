# Runs the ignored GPUI clipboard regression on a private window station, so
# the interactive clipboard is never read or written. See docs/FORK.md.
# Run it elevated: Windows lets only administrators name a window station.
#
#   cargo test --manifest-path vendor\gpui_platform_windows\Cargo.toml --lib --no-run
#   powershell -ExecutionPolicy Bypass -File script\clipboard-test.ps1 <test binary>
param([Parameter(Mandatory)][string]$TestBinary)
$ErrorActionPreference = 'Stop'

Add-Type @'
using System;
using System.ComponentModel;
using System.Runtime.InteropServices;
using System.Text;

public static class PrivateStation {
    const uint GENERIC_ALL = 0x10000000, CREATE_NO_WINDOW = 0x08000000, INFINITE = 0xFFFFFFFF;

    [DllImport("user32", SetLastError = true, CharSet = CharSet.Unicode)]
    static extern IntPtr CreateWindowStationW(string name, uint flags, uint access, IntPtr security);
    [DllImport("user32", SetLastError = true, CharSet = CharSet.Unicode)]
    static extern IntPtr CreateDesktopW(string name, IntPtr device, IntPtr devmode, uint flags, uint access, IntPtr security);
    [DllImport("user32")] static extern IntPtr GetProcessWindowStation();
    [DllImport("user32", SetLastError = true)] static extern bool SetProcessWindowStation(IntPtr station);
    [DllImport("user32")] static extern bool CloseDesktop(IntPtr desktop);
    [DllImport("user32")] static extern bool CloseWindowStation(IntPtr station);

    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    struct STARTUPINFO {
        public int cb; public string reserved, desktop, title;
        public int x, y, width, height, columns, rows, fill, flags;
        public short show, reserved2;
        public IntPtr reserved3, stdin, stdout, stderr;
    }
    [StructLayout(LayoutKind.Sequential)]
    struct PROCESS_INFORMATION { public IntPtr process, thread; public int processId, threadId; }

    [DllImport("kernel32", SetLastError = true, CharSet = CharSet.Unicode)]
    static extern bool CreateProcessW(string application, StringBuilder commandLine, IntPtr processSecurity,
        IntPtr threadSecurity, bool inheritHandles, uint flags, IntPtr environment, string directory,
        ref STARTUPINFO startup, out PROCESS_INFORMATION process);
    [DllImport("kernel32")] static extern uint WaitForSingleObject(IntPtr handle, uint milliseconds);
    [DllImport("kernel32")] static extern bool GetExitCodeProcess(IntPtr process, out uint code);

    static void Check(bool ok, string what) {
        if (!ok) throw new Win32Exception(Marshal.GetLastWin32Error(), what + " failed");
    }

    // Runs `commandLine` on a new desktop of a new station called `name` and returns its exit code.
    public static uint Run(string name, string commandLine) {
        IntPtr station = CreateWindowStationW(name, 0, GENERIC_ALL, IntPtr.Zero);
        Check(station != IntPtr.Zero, "CreateWindowStation");

        // A desktop is created in the calling process's station, so switch for one call.
        IntPtr interactive = GetProcessWindowStation();
        Check(SetProcessWindowStation(station), "SetProcessWindowStation");
        IntPtr desktop = CreateDesktopW("Default", IntPtr.Zero, IntPtr.Zero, 0, GENERIC_ALL, IntPtr.Zero);
        int desktopError = Marshal.GetLastWin32Error();
        Check(SetProcessWindowStation(interactive), "SetProcessWindowStation");
        if (desktop == IntPtr.Zero) throw new Win32Exception(desktopError, "CreateDesktop failed");

        STARTUPINFO startup = new STARTUPINFO();
        startup.cb = Marshal.SizeOf(typeof(STARTUPINFO));
        startup.desktop = name + "\\Default";
        PROCESS_INFORMATION process;
        Check(CreateProcessW(null, new StringBuilder(commandLine), IntPtr.Zero, IntPtr.Zero, false,
            CREATE_NO_WINDOW, IntPtr.Zero, null, ref startup, out process), "CreateProcess");

        WaitForSingleObject(process.process, INFINITE);
        uint code;
        GetExitCodeProcess(process.process, out code);

        // Closing the last handles destroys the station and its clipboard.
        CloseDesktop(desktop);
        CloseWindowStation(station);
        return code;
    }
}
'@

$name = "NearWordClipboard-$([guid]::NewGuid())"
$log = Join-Path $env:TEMP "$name.log"
$test = "`"$TestBinary`" platform::tests::test_clipboard --exact --ignored"
$code = [PrivateStation]::Run($name, "cmd.exe /c `"$test > `"$log`" 2>&1`"")

$output = Get-Content $log
Remove-Item $log
$output
# The test harness also exits with 0 when the name matches no test.
if ($code -eq 0 -and -not ($output -match 'test result: ok\. 1 passed')) {
    throw 'The clipboard test did not run.'
}
exit $code
