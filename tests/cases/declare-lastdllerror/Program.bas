Declare Function CloseHandle Lib "kernel32" (ByVal hObject As LongPtr) As Long
Declare Sub SetLastError Lib "kernel32" (ByVal dwErrCode As Long)
Declare Function GetTickCount Lib "kernel32" () As Long
Function Main() As Long
  Dim X As Long
  Dim Ok As Boolean
  Ok = (Err.LastDllError = 0)
  X = CloseHandle(0)
  If Err.LastDllError <> 6 Then Ok = False
  If Err.Number <> 0 Then Ok = False
  X = 1
  On Error GoTo 0
  If Err.LastDllError <> 6 Then Ok = False
  SetLastError 77
  If Err.LastDllError <> 77 Then Ok = False
  SetLastError 0
  X = GetTickCount()
  If Err.LastDllError <> 0 Then Ok = False
  SetLastError 5
  Err.Clear
  If Err.LastDllError <> 0 Then Ok = False
  If Ok Then Main = 1
End Function
