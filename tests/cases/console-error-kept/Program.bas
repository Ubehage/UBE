Function Main() As Long
  Console.Show
  Dim B As Byte
  Dim L As Long
  L = 300
  B = L
  Console.WriteLine Err.Number
  Console.WriteLine "after"
  Main = Err.Number
End Function
