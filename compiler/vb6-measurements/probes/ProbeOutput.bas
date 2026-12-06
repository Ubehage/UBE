Attribute VB_Name = "ProbeOutput"
' The output of a probe of the VB6 comparison suite (Target-Design 9.2). A probe writes
' one line "name=value" per result into output.txt in the folder named on its command
' line. The procedures are typed (no Variant parameter), so that probes run on the UBE
' compiler long before Variant exists.
Option Explicit

Private OutFile As Integer

' Opens output.txt in the folder named on the command line.
Public Sub ProbeOpen()
    Dim Folder As String
    Folder = Replace(Command$, """", "")
    If Len(Folder) > 0 And Right$(Folder, 1) <> "\" Then Folder = Folder & "\"
    OutFile = FreeFile
    Open Folder & "output.txt" For Output As #OutFile
End Sub

' Closes the output.
Public Sub ProbeClose()
    Close #OutFile
End Sub

' Writes one result as text.
Public Sub RText(Name As String, Value As String)
    Print #OutFile, Name & "=" & Value
End Sub

' Writes one result as a whole number.
Public Sub RLong(Name As String, ByVal Value As Long)
    Print #OutFile, Name & "=" & CStr(Value)
End Sub

' Writes one result as True or False, independent of the regional settings.
Public Sub RBool(Name As String, ByVal Value As Boolean)
    If Value Then Print #OutFile, Name & "=True" Else Print #OutFile, Name & "=False"
End Sub
