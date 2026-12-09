Declare Function NoDll Lib "nosuchlibrary" () As Long
Function Main() As Long
  Dim X As Long
  X = 5
  X = NoDll()
  Main = X * 100 + Err.Number
End Function
