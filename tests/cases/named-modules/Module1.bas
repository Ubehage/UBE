Attribute VB_Name = "Module1"
Option Explicit
Sub Main()
  WriteLine Module2.G(Y:=5, X:=1)
  WriteLine G(X:=3)
  Module2.Put Text:="named", Count:=2
End Sub
