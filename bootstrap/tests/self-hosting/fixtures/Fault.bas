Attribute VB_Name = "Fault"
Public Before As Long
Public Missing As Long
Public Following As Long
' Assigns around a failing call; the failed assignment is skipped and the next one still runs.
Public Sub Prepare()
    Before = 3
    Missing = Fail()
    Following = 7
End Sub
' Raises a source error; the caller's statement fails and its target keeps its value.
Private Function Fail() As Long
    Err.Raise 5
    Fail = 99
End Function
