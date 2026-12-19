Option Explicit
Private Declare Function SysStringLen Lib "oleaut32" (ByVal Text As LongPtr) As Long
Private Declare Function SysStringByteLen Lib "oleaut32" (ByVal Text As LongPtr) As Long

Sub Main()
  Dim S As String
  Console.Show
  S = Space$(2147483647)
  Console.WriteLine CStr(Len(S)) & " " & CStr(SysStringLen(StrPtr(S))) & " " & CStr(SysStringByteLen(StrPtr(S)))
  S = ""
  S = Space$(2147483648#)
  Console.WriteLine CStr(Len(S)) & " " & CStr(SysStringByteLen(StrPtr(S)))
  S = ""
End Sub
