Option Explicit
Private Declare Function SysStringLen Lib "oleaut32" (ByVal Text As LongPtr) As Long
Private Declare Function SysStringByteLen Lib "oleaut32" (ByVal Text As LongPtr) As Long
Private Declare Function SysStringLenOf Lib "oleaut32" Alias "SysStringLen" (ByVal Text As String) As Long
Private Declare Function SysStringByteLenOf Lib "oleaut32" Alias "SysStringByteLen" (ByVal Text As String) As Long

Private Sub Show(ByVal Name As String, ByVal Text As String)
  Console.WriteLine Name & " " & CStr(Len(Text)) & " " & CStr(SysStringLen(StrPtr(Text))) & " " & CStr(SysStringByteLen(StrPtr(Text)))
End Sub

Private Sub Fail()
  Err.Raise 5
End Sub

Sub Main()
  Dim S As String
  Dim T As String
  Dim I As Long
  Dim D As Double
  Console.Show
  Show "empty", S
  S = "hello"
  Show "assigned", S
  Show "joined", S & " world"
  Show "space", Space$(1000)
  Show "string", String$(70000, "x")
  Show "left", Left$(S, 2)
  Show "mid", Mid$("abcdef", 2, 3)
  Show "number", CStr(12345)
  Show "boolean", CStr(True)
  T = CStr(DateSerial(2026, 12, 19))
  Console.WriteLine "date " & CStr(SysStringLen(StrPtr(T)) = Len(T)) & " " & CStr(SysStringByteLen(StrPtr(T)) = (2 * Len(T))) & " " & CStr(Len(T) > 7)
  D = Val("  123.5  ")
  Show "val", CStr(D)
  For I = 1 To 100
    T = String$(I Mod 7, "a")
  Next I
  Show "reused", T
  Console.WriteLine "literal " & CStr(SysStringLenOf("constant")) & " " & CStr(SysStringByteLenOf("constant"))
  Console.WriteLine "true " & CStr(SysStringLenOf(True & "")) & " " & CStr(SysStringByteLenOf(False & ""))
  Console.WriteLine "typename " & CStr(SysStringLenOf(TypeName(New Thing)))
  Fail
  Console.WriteLine "source " & CStr(SysStringLenOf(Err.Source) = Len(Err.Source)) & " " & CStr(Len(Err.Source) > 0)
End Sub
