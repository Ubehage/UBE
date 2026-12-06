# Closes the message box that VB6 sometimes shows when it starts, so that scripted VB6
# runs are not left waiting for someone to click OK.
#
# The usual box says "Method '~' of object '~' failed". Its title names whichever part of VB6
# was loading (Resource Editor, Visual Component Manager, Data View). The vbAdvance add-in
# shows its own box about the Windows Clipboard for the same reason. They are harmless,
# appear at random, and cannot be switched off; see VB6.md. On the VB6 virtual machine
# Data View shows "Automation error / Application-defined or object-defined error" at
# every IDE start, which is harmless too.
#
# This script watches the one VB6 process given by -TargetId (a VB6 the caller started)
# until it or the process given by -ParentId has ended. It closes only dialog boxes of that
# process that show exactly one of those texts, never a box of another VB6, such as one a
# person is working in.
param(
    [Parameter(Mandatory=$true)][int]$ParentId,
    [Parameter(Mandatory=$true)][int]$TargetId,
    [int]$IntervalMilliseconds = 500
)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

Add-Type -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using System.Text;

public static class StartupMessageWindows {
    private delegate bool WindowCallback(IntPtr window, IntPtr parameter);
    [DllImport("user32.dll")] private static extern bool EnumWindows(WindowCallback callback, IntPtr parameter);
    [DllImport("user32.dll")] private static extern bool EnumChildWindows(IntPtr parent, WindowCallback callback, IntPtr parameter);
    [DllImport("user32.dll")] private static extern uint GetWindowThreadProcessId(IntPtr window, out uint processId);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] private static extern int GetClassName(IntPtr window, StringBuilder text, int capacity);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] private static extern int GetWindowText(IntPtr window, StringBuilder text, int capacity);
    [DllImport("user32.dll")] private static extern bool IsWindowVisible(IntPtr window);
    [DllImport("user32.dll")] private static extern bool PostMessage(IntPtr window, uint message, IntPtr first, IntPtr second);

    private const uint CloseMessage = 0x0010;       // WM_CLOSE
    private const string DialogClass = "#32770";    // the standard Windows dialog box

    private static string Text(IntPtr window) {
        StringBuilder text = new StringBuilder(1024);
        GetWindowText(window, text, text.Capacity);
        return text.ToString();
    }

    // Closes every visible dialog box of the given processes that shows the given text and,
    // when title is not empty, has exactly that title. A text containing a line break is
    // compared after line breaks are made "\n". Returns the titles of the boxes it closed.
    public static string[] Close(uint[] processIds, string message, string title) {
        List<string> closed = new List<string>();
        HashSet<uint> wanted = new HashSet<uint>(processIds);
        EnumWindows(delegate(IntPtr window, IntPtr unused) {
            uint owner;
            GetWindowThreadProcessId(window, out owner);
            if (!wanted.Contains(owner) || !IsWindowVisible(window)) return true;
            StringBuilder className = new StringBuilder(64);
            GetClassName(window, className, className.Capacity);
            if (className.ToString() != DialogClass) return true;
            if (title.Length > 0 && Text(window) != title) return true;
            bool matches = false;
            EnumChildWindows(window, delegate(IntPtr child, IntPtr unusedChild) {
                if (Text(child).Replace("\r\n", "\n") == message) { matches = true; return false; }
                return true;
            }, IntPtr.Zero);
            if (matches) {
                closed.Add(Text(window));
                PostMessage(window, CloseMessage, IntPtr.Zero, IntPtr.Zero);
            }
            return true;
        }, IntPtr.Zero);
        return closed.ToArray();
    }
}
'@

# Each entry: the box's text, and its title ('' = any title).
$messages = @(
    @("Method '~' of object '~' failed", ''),
    @('An error occured while accessing the Windows Clipboard. It is possible that another application has it locked. As a result, some or all of the vbAdvance toolbar icons may not be displayed.', ''),
    # On the VB6 virtual machine (UBE Build W11) Data View fails to load at every IDE start;
    # the owner, 2026-12-06: "It does not affect VB6."
    @("Automation error`nApplication-defined or object-defined error", 'Data View')
)
$ids = [uint32[]]@([uint32]$TargetId)
while ($true) {
    if ($null -eq (Get-Process -Id $ParentId -ErrorAction SilentlyContinue)) { break }
    $target = Get-Process -Id $TargetId -ErrorAction SilentlyContinue
    if ($null -eq $target -or $target.ProcessName -ne 'VB6') { break }
    foreach ($message in $messages) {
        foreach ($title in [StartupMessageWindows]::Close($ids, $message[0], $message[1])) {
            Write-Output "Closed the VB6 start-up message from: $title"
        }
    }
    Start-Sleep -Milliseconds $IntervalMilliseconds
}
