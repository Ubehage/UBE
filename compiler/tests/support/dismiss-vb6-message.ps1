# Closes the message box that VB6 sometimes shows when it starts, so that scripted VB6
# runs are not left waiting for someone to click OK.
#
# The usual box says "Method '~' of object '~' failed". Its title names whichever part of VB6
# was loading (Resource Editor, Visual Component Manager, Data View). The vbAdvance add-in
# shows its own box about the Windows Clipboard for the same reason. On the build machine
# "UBE Build W11" the box is titled "Data View" and says "Automation error". They are
# harmless, appear at random, and cannot be switched off; see VB6.md.
#
# This script watches until the process given by -ParentId has ended, or the VB6 given by
# -TargetId has ended. It closes only dialog boxes that belong to the VB6 given by -TargetId
# (a VB6 the caller started itself) and show exactly one of those texts. It never touches
# another VB6, such as one a person is working in.
param(
    [Parameter(Mandatory=$true)][int]$ParentId,
    [Parameter(Mandatory=$true)][int]$TargetId,
    [int]$IntervalMilliseconds = 250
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

    // True when a box with this title shows this text: one of the known harmless boxes.
    private static bool Known(string title, string text, string[] messages) {
        foreach (string message in messages) {
            if (text == message) return true;
        }
        // The build machine's box: the text starts "Automation error" and continues on
        // another line with VB6's description.
        return title == "Data View" && text.StartsWith("Automation error");
    }

    // Closes every visible known dialog box of the given process.
    // Returns the titles of the boxes it closed.
    public static string[] Close(uint processId, string[] messages) {
        List<string> closed = new List<string>();
        EnumWindows(delegate(IntPtr window, IntPtr unused) {
            uint owner;
            GetWindowThreadProcessId(window, out owner);
            if (owner != processId || !IsWindowVisible(window)) return true;
            StringBuilder className = new StringBuilder(64);
            GetClassName(window, className, className.Capacity);
            if (className.ToString() != DialogClass) return true;
            string title = Text(window);
            bool matches = false;
            EnumChildWindows(window, delegate(IntPtr child, IntPtr unusedChild) {
                if (Known(title, Text(child), messages)) { matches = true; return false; }
                return true;
            }, IntPtr.Zero);
            if (matches) {
                closed.Add(title);
                PostMessage(window, CloseMessage, IntPtr.Zero, IntPtr.Zero);
            }
            return true;
        }, IntPtr.Zero);
        return closed.ToArray();
    }
}
'@

$messages = [string[]]@(
    "Method '~' of object '~' failed",
    'An error occured while accessing the Windows Clipboard. It is possible that another application has it locked. As a result, some or all of the vbAdvance toolbar icons may not be displayed.'
)
while ($true) {
    if ($null -eq (Get-Process -Id $ParentId -ErrorAction SilentlyContinue)) { break }
    if ($null -eq (Get-Process -Id $TargetId -ErrorAction SilentlyContinue)) { break }
    foreach ($title in [StartupMessageWindows]::Close([uint32]$TargetId, $messages)) {
        Write-Output "Closed the VB6 start-up message from: $title"
    }
    Start-Sleep -Milliseconds $IntervalMilliseconds
}
