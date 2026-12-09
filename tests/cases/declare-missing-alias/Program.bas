Declare Sub NoEntry Lib "kernel32" Alias "NoSuchFunctionAtAll" ()
Function Main() As Long
  NoEntry
  Main = Err.Number
End Function
