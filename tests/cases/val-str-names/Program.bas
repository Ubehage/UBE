Option Explicit
Function Str(ByVal N As Long) As String
  Str = "own" & N
End Function
Sub Main()
  WriteLine Str(5)
  WriteLine CStr(Val(12))
  WriteLine CStr(Val("  -1 2.5e1x"))
  WriteLine CStr(Val(True))
  WriteLine CStr(Val(""))
  WriteLine Strings.Str(7)
End Sub
