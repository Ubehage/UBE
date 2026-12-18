VERSION 1.0 CLASS
BEGIN
  MultiUse = -1
END
Attribute VB_Name = "Class1"
Option Explicit

'Class_Terminate changes Err's source and help in four ways (Mode).
Public Mode As Long

Private Sub Class_Terminate()
  Console.WriteLine "  in terminate: [" & Err.Source & "] [" & Err.HelpFile & "] [" & Err.HelpContext & "]"
  If (Mode = 1) Then Err.Raise 1000, "inside", , "in.hlp", 5
  If (Mode = 2) Then
    Err.Source = String$(1000, "s")
    Err.HelpFile = String$(1000, "h")
    Err.HelpContext = 77
  End If
  If (Mode = 3) Then Err.Clear
End Sub
