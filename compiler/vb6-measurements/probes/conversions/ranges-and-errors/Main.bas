Attribute VB_Name = "ProbeMain"
' Probe conversions\ranges-and-errors: conversions that compiler\vb6-measurements had not
' measured, for OperatorRules.ConversionRule (Target-Design 6.9). Each line is
' "<case>=TypeName/VarType/value" or "=E<error number>". Explicit conversions (CByte, CCur,
' ...) and implicit ones (assignment to a typed variable, Set) are both measured. Values
' are written without regional settings (Str$).
Option Explicit

' Runs every section and writes output.txt.
Public Sub Main()
    ProbeOpen
    Booleans
    Ranges
    Rounding
    Objects
    SpecialValues
    ProbeClose
End Sub

' Conversions from and to Boolean.
Private Sub Booleans()
    Dim V As Variant
    Dim b As Byte, i As Integer, c As Currency, dt As Date, f As Boolean
    On Error Resume Next
    Err.Clear: V = Empty: V = CByte(True): Rv "CByte(True)", V
    Err.Clear: b = 7: b = True: Rv "Byte = True", CVar(b)
    Err.Clear: V = Empty: V = CInt(True): Rv "CInt(True)", V
    Err.Clear: V = Empty: V = CLng(True): Rv "CLng(True)", V
    Err.Clear: V = Empty: V = CSng(True): Rv "CSng(True)", V
    Err.Clear: V = Empty: V = CDbl(True): Rv "CDbl(True)", V
    Err.Clear: V = Empty: V = CCur(True): Rv "CCur(True)", V
    Err.Clear: V = Empty: V = CDec(True): Rv "CDec(True)", V
    Err.Clear: V = Empty: V = CDate(True): Rv "CDate(True)", V
    Err.Clear: dt = 7: dt = True: Rv "Date = True", CVar(dt)
    Err.Clear: V = Empty: V = CBool("True"): Rv "CBool(text True)", V
    Err.Clear: V = Empty: V = CBool("abc"): Rv "CBool(text abc)", V
    Err.Clear: V = Empty: V = CBool("1"): Rv "CBool(text 1)", V
    Err.Clear: V = Empty: V = CBool("1e400"): Rv "CBool(text 1e400)", V
    Err.Clear: f = False: f = "abc": Rv "Boolean = text abc", CVar(f)
    Err.Clear: V = Empty: V = CBool(CDate(0.5)): Rv "CBool(Date 0.5)", V
    Err.Clear: V = Empty: V = CBool(CCur(0.0001)): Rv "CBool(Currency 0.0001)", V
    Err.Clear: V = Empty: V = CBool(CDec(0)): Rv "CBool(Decimal 0)", V
End Sub

' The ranges of Currency, Decimal and Date.
Private Sub Ranges()
    Dim V As Variant
    Dim c As Currency, dt As Date, l As Long, i As Integer
    Dim dm As Variant
    On Error Resume Next
    Err.Clear: V = Empty: V = CCur(9E+14): Rv "CCur(Double 9E+14)", V
    Err.Clear: V = Empty: V = CCur(1E+15): Rv "CCur(Double 1E+15)", V
    Err.Clear: V = Empty: V = CCur(-1E+15): Rv "CCur(Double -1E+15)", V
    Err.Clear: V = Empty: V = CCur(CSng(1E+10)): Rv "CCur(Single 1E+10)", V
    Err.Clear: V = Empty: V = CCur(CSng(1E+20)): Rv "CCur(Single 1E+20)", V
    Err.Clear: V = Empty: V = CCur(CDec(922337203685477@) * 10): Rv "CCur(Decimal 9.2E+15)", V
    Err.Clear: V = Empty: V = CCur(CDate(2958465)): Rv "CCur(Date max)", V
    Err.Clear: c = 0: c = 1E+15: Rv "Currency = Double 1E+15", CVar(c)
    dm = CDec(79228162514264@) * CDec(1000000000000@) * CDec(1000)
    Err.Clear: V = Empty: V = CDec(7E+28): Rv "CDec(Double 7E+28)", V
    Err.Clear: V = Empty: V = CDec(1E+29): Rv "CDec(Double 1E+29)", V
    Err.Clear: V = Empty: V = CDec(CSng(1E+20)): Rv "CDec(Single 1E+20)", V
    Err.Clear: V = Empty: V = CDec(CSng(1E+29)): Rv "CDec(Single 1E+29)", V
    Err.Clear: V = Empty: V = CDec(CCur(922337203685477@)): Rv "CDec(Currency max)", V
    Err.Clear: V = Empty: V = CSng(dm): Rv "CSng(Decimal 7.9E+28)", V
    Err.Clear: V = Empty: V = CDbl(dm): Rv "CDbl(Decimal 7.9E+28)", V
    Err.Clear: V = Empty: V = CCur(dm): Rv "CCur(Decimal 7.9E+28)", V
    Err.Clear: V = Empty: V = CLng(dm): Rv "CLng(Decimal 7.9E+28)", V
    Err.Clear: V = Empty: V = CDate(2958465): Rv "CDate(Long 2958465)", V
    Err.Clear: V = Empty: V = CDate(2958466): Rv "CDate(Long 2958466)", V
    Err.Clear: V = Empty: V = CDate(-657434): Rv "CDate(Long -657434)", V
    Err.Clear: V = Empty: V = CDate(-657435): Rv "CDate(Long -657435)", V
    Err.Clear: V = Empty: V = CDate(CInt(-32768)): Rv "CDate(Integer -32768)", V
    Err.Clear: V = Empty: V = CDate(CSng(3000000)): Rv "CDate(Single 3E+6)", V
    Err.Clear: V = Empty: V = CDate(CCur(3000000)): Rv "CDate(Currency 3E+6)", V
    Err.Clear: V = Empty: V = CDate(CDec(3000000)): Rv "CDate(Decimal 3E+6)", V
    Err.Clear: V = Empty: V = CDate(1E+10): Rv "CDate(Double 1E+10)", V
    Err.Clear: dt = 0: dt = 2958466: Rv "Date = Long 2958466", CVar(dt)
    Err.Clear: V = Empty: V = CDate("abc"): Rv "CDate(text abc)", V
    Err.Clear: V = Empty: V = CLng(CDate(2958465.9)): Rv "CLng(Date max)", V
    Err.Clear: V = Empty: V = CLng(CDate(-657434)): Rv "CLng(Date min)", V
    Err.Clear: V = Empty: V = CInt(CDate(40000)): Rv "CInt(Date 40000)", V
    Err.Clear: V = Empty: V = CByte(CDate(300)): Rv "CByte(Date 300)", V
    Err.Clear: V = Empty: V = CSng(CDate(2958465.5)): Rv "CSng(Date max)", V
    Err.Clear: V = Empty: V = CSng(CCur(922337203685477@)): Rv "CSng(Currency max)", V
    Err.Clear: V = Empty: V = CDbl(CCur(922337203685477@)): Rv "CDbl(Currency max)", V
End Sub

' Rounding into whole numbers.
Private Sub Rounding()
    Dim V As Variant
    On Error Resume Next
    Err.Clear: V = Empty: V = CLng(CCur(2.5)): Rv "CLng(Currency 2.5)", V
    Err.Clear: V = Empty: V = CLng(CCur(3.5)): Rv "CLng(Currency 3.5)", V
    Err.Clear: V = Empty: V = CLng(CDec(2.5)): Rv "CLng(Decimal 2.5)", V
    Err.Clear: V = Empty: V = CLng(CDate(2.5)): Rv "CLng(Date 2.5)", V
    Err.Clear: V = Empty: V = CLng(CCur(900000000000@)): Rv "CLng(Currency 9E+11)", V
    Err.Clear: V = Empty: V = CByte(CCur(255.5)): Rv "CByte(Currency 255.5)", V
    Err.Clear: V = Empty: V = CByte(-0.5): Rv "CByte(Double -0.5)", V
End Sub

' Objects in conversions: Nothing (91), no default member (438), Set from a Variant that
' holds no object, an object of another class.
Private Sub Objects()
    Dim V As Variant
    Dim o As Object
    Dim pc As ProbeClass
    Dim l As Long, s As String, d As Double, f As Boolean
    Dim v5 As Variant, vNull As Variant, vErr As Variant, vEmpty As Variant, vText As Variant
    On Error Resume Next
    v5 = 5: vNull = Null: vErr = CVErr(5): vText = "abc"
    Err.Clear: l = 7: l = o: Rv "Long = Nothing", CVar(l)
    Err.Clear: s = "x": s = o: Rv "String = Nothing", CVar(s)
    Set o = New ProbeClass
    Err.Clear: l = 7: l = o: Rv "Long = object without default", CVar(l)
    Err.Clear: s = "x": s = o: Rv "String = object without default", CVar(s)
    Err.Clear: V = Empty: V = o: Rv "Variant = object without default", V
    Err.Clear: V = Empty: Set V = o: Rv "Set Variant = object", V
    Set o = New ProbeDefault
    Err.Clear: l = 7: l = o: Rv "Long = object with default 4", CVar(l)
    Err.Clear: s = "x": s = o: Rv "String = object with default 4", CVar(s)
    Err.Clear: d = 7: d = o: Rv "Double = object with default 4", CVar(d)
    Err.Clear: f = False: f = o: Rv "Boolean = object with default 4", CVar(f)
    Err.Clear: Set pc = Nothing: Set pc = o: Rv "Set ProbeClass = ProbeDefault object", CVar(pc Is Nothing)
    Err.Clear: Set o = New ProbeClass: Set o = v5: Rv "Set Object = Variant 5", CVar(o Is Nothing)
    Err.Clear: Set o = New ProbeClass: Set o = vNull: Rv "Set Object = Variant Null", CVar(o Is Nothing)
    Err.Clear: Set o = New ProbeClass: Set o = vErr: Rv "Set Object = Variant Error", CVar(o Is Nothing)
    Err.Clear: Set o = New ProbeClass: Set o = vEmpty: Rv "Set Object = Variant Empty", CVar(o Is Nothing)
    Err.Clear: Set o = New ProbeClass: Set o = vText: Rv "Set Object = Variant text", CVar(o Is Nothing)
End Sub

' Null, Empty and Error values given to typed variables.
Private Sub SpecialValues()
    Dim V As Variant
    Dim vNull As Variant, vErr As Variant, vEmpty As Variant
    Dim b As Byte, l As Long, d As Double, c As Currency, dt As Date, s As String, f As Boolean
    On Error Resume Next
    vNull = Null: vErr = CVErr(5)
    Err.Clear: l = 7: l = vNull: Rv "Long = Null", CVar(l)
    Err.Clear: s = "x": s = vNull: Rv "String = Null", CVar(s)
    Err.Clear: f = True: f = vNull: Rv "Boolean = Null", CVar(f)
    Err.Clear: dt = 7: dt = vNull: Rv "Date = Null", CVar(dt)
    Err.Clear: c = 7: c = vNull: Rv "Currency = Null", CVar(c)
    Err.Clear: l = 7: l = vErr: Rv "Long = Error", CVar(l)
    Err.Clear: s = "x": s = vErr: Rv "String = Error", CVar(s)
    Err.Clear: d = 7: d = vErr: Rv "Double = Error", CVar(d)
    Err.Clear: f = True: f = vErr: Rv "Boolean = Error", CVar(f)
    Err.Clear: V = Empty: V = CStr(vErr): Rv "CStr(Error)", V
    Err.Clear: V = Empty: V = CLng(vErr): Rv "CLng(Error)", V
    Err.Clear: V = Empty: V = vErr: Rv "Variant = Error", V
    Err.Clear: b = 7: b = vEmpty: Rv "Byte = Empty", CVar(b)
    Err.Clear: s = "x": s = vEmpty: Rv "String = Empty", CVar(s)
    Err.Clear: f = True: f = vEmpty: Rv "Boolean = Empty", CVar(f)
    Err.Clear: dt = 7: dt = vEmpty: Rv "Date = Empty", CVar(dt)
    Err.Clear: c = 7: c = vEmpty: Rv "Currency = Empty", CVar(c)
End Sub
