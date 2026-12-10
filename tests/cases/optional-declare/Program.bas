Private Declare Function GetModuleHandleW Lib "kernel32" (Optional ByVal Name As LongPtr = 0) As LongPtr
Sub Main()
  WriteLine (GetModuleHandleW() <> 0) & " " & (GetModuleHandleW = GetModuleHandleW(0))
End Sub
