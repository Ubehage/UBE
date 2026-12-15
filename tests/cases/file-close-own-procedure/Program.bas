' Close at the start of a statement closes files, as in VB6, where Close is a keyword (measured 2026-12-15): a
' procedure of the program named Close (which VB6 refuses) is called with Call Close. A variable named Open
' or Close is given a value as any other (T33 part 1).
Option Explicit
Dim Calls As Long
Sub Close()
  Calls = Calls + 1
End Sub
Sub Main()
  Dim Open As Long
  Console.Show
  Open = 3
  Open "c.txt" For Output As #1
  Call Close
  Print #1, "still open"
  Console.WriteLine "after Call Close: " & CStr(Calls) & " " & CStr(Err.Number) & " " & CStr(Open)
  Close
  Print #1, "x"
  Console.WriteLine "after Close: " & CStr(Calls) & " " & CStr(Err.Number)
End Sub
