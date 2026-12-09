Declare Function NoDll Lib "nosuchlibrary" () As Long
Function Main() As Long
  If NoDll() = 0 Then Main = 1 Else Main = 2
End Function
