Private Declare Sub SetLastError Lib "kernel32" (ByVal Code As Long)

Function Main() As Long
  Dim S As String
  Dim T As String
  SetLastError 1234
  S = "abc"
  T = S
  S = ""
  Main = Err.LastDllError
End Function
