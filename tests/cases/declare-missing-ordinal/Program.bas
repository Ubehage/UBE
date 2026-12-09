Declare Sub NoEntry Lib "kernel32" Alias "#65000" ()
Function Main() As Long
  NoEntry
  Main = Err.Number
End Function
