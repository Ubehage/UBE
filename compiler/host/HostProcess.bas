Attribute VB_Name = "HostProcess"
' Running the tools a build needs (UBE host, Target-Design 5.6), with the same
' public names as the VB6 host's bootstrap\host\HostProcess.bas.
'
' Only the type is here so far: the declarations of the compiler's own source
' need it (the owner, 2026-12-08: "for all future locks like this you may add
' otherwise later features when you need them"). The procedures come with the
' minimal UBE host (compiler\Progress.md).
Option Explicit

' One tool run. The caller fills in the first group, StartTool and WaitTools
' fill in the rest.
Public Type ToolRun
    Program As String              ' the full path of the executable
    Arguments() As String          ' Arguments(0 To ArgumentCount - 1), quoted here as needed
    ArgumentCount As Long
    Folder As String               ' the working folder; "" for the compiler's own
    TimeLimitSeconds As Long       ' 0 or less for no limit
    Started As Boolean
    Finished As Boolean
    ExitCode As Long
    TimedOut As Boolean
    Output As String               ' standard output and error, as UTF-8 text
    Milliseconds As Long
    Message As String              ' why it could not be started or waited for
    Warning As String              ' what the host could not do as intended, for the log
    Slot As Long                   ' the host's record of the running process
End Type
