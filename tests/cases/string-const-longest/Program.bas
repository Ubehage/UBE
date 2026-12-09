Const K0 = "xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx"
Const K1 = K0 & K0
Const K2 = K1 & K1
Const K3 = K2 & K2
Const K4 = K3 & K3
Const K5 = K4 & K4
Const K6 = K5 & K5
Const K7 = K6 & K6
Const K8 = K7 & K7
Const K9 = K8 & K8
Const K10 = K9 & K9
Const K11 = K10 & K10
Const K12 = K11 & K11
Const K13 = K12 & K12
Const K14 = K13 & K13

Function Main() As Long
  If Len(K14) = 1048576 Then Main = 1
End Function
