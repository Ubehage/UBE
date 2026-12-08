Attribute VB_Name = "modCheck"
'Checks that a parsed unit makes a program: exactly one Main, and values that fit where they are stored.
Option Explicit

Private Const LONG_LARGEST As String = "2147483647"
Private Const LONG_SMALLEST_MAGNITUDE As String = "2147483648"
Private Const LONGLONG_LARGEST As String = "9223372036854775807"
Private Const LONGLONG_SMALLEST_MAGNITUDE As String = "9223372036854775808"

'Checks the unit and returns its Main node (0 after an error, which it records in the unit).
Public Function CheckProgram(Unit As SourceUnit) As Long
  Dim Node As Long
  Dim MainNode As Long
  Dim Statement As Long

  Node = Unit.Nodes(Unit.Root).FirstChild
  Do While (Node <> 0)
    If ((Unit.Nodes(Node).Kind = NODE_SUB) Or (Unit.Nodes(Node).Kind = NODE_FUNCTION)) Then
      If (MainNode <> 0) Then
        SetErrorAt Unit, Unit.Nodes(Node).Token, "Main is already declared on line " & CStr(Unit.Tokens(Unit.Nodes(MainNode).Token).Line) & "."
        Exit Function
      End If
      MainNode = Node
    End If
    Node = Unit.Nodes(Node).NextSibling
  Loop
  If (MainNode = 0) Then
    SetError Unit, "The program has no Sub Main() or Function Main() As Long to start in.", 0, 0
    Exit Function
  End If

  Statement = Unit.Nodes(MainNode).FirstChild
  Do While (Statement <> 0)
    If (Unit.Nodes(Statement).Kind = NODE_ASSIGNMENT) Then
      If (Unit.Nodes(MainNode).Kind = NODE_SUB) Then
        SetErrorAt Unit, Unit.Nodes(Statement).Token, "Sub Main has no value; write Function Main() As Long to give the program an exit code."
        Exit Function
      End If
      If Not CheckNumbers(Unit, Unit.Nodes(Statement).Flags, Unit.Nodes(Statement).Extra) Then Exit Function
      If Not CheckLoneNumber(Unit, Unit.Nodes(Statement).Extra) Then Exit Function
    End If
    Statement = Unit.Nodes(Statement).NextSibling
  Loop
  CheckProgram = MainNode
End Function

'Checks every number in the expression nodes First to Top: it must fit in a LongLong (the largest negative
'one only right after a minus sign). Returns False after recording an error.
Private Function CheckNumbers(Unit As SourceUnit, ByVal First As Long, ByVal Top As Long) As Boolean
  Dim Node As Long
  Dim Negated As Boolean

  For Node = First To Top
    If (Unit.Nodes(Node).Kind = NODE_NUMBER) Then
      Negated = False
      If (Node < Top) Then Negated = ((Unit.Nodes(Node + 1).Kind = NODE_NEGATE) And (Unit.Nodes(Node + 1).FirstChild = Node))
      If Not DigitsFit(NumberText(Unit, Node), Negated, LONGLONG_LARGEST, LONGLONG_SMALLEST_MAGNITUDE) Then
        SetErrorAt Unit, Unit.Nodes(Node).Token, "The number " & Shortened(NumberText(Unit, Node)) & _
          " is too large: whole numbers go from -9223372036854775808 to 9223372036854775807."
        Exit Function
      End If
    End If
  Next Node
  CheckNumbers = True
End Function

'Checks a number standing alone (with or without a minus sign) that is stored in Main: when it cannot fit
'in a Long, that is known now and refused. Returns False after recording an error.
Private Function CheckLoneNumber(Unit As SourceUnit, ByVal Top As Long) As Boolean
  Dim Number As Long
  Dim Negated As Boolean

  Number = Top
  If (Unit.Nodes(Top).Kind = NODE_NEGATE) Then
    Number = Unit.Nodes(Top).FirstChild
    Negated = True
  End If
  If (Unit.Nodes(Number).Kind = NODE_NUMBER) Then
    If Not DigitsFit(NumberText(Unit, Number), Negated, LONG_LARGEST, LONG_SMALLEST_MAGNITUDE) Then
      If Negated Then
        SetErrorAt Unit, Unit.Nodes(Top).Token, "The number -" & Shortened(NumberText(Unit, Number)) & " does not fit in a Long (-2147483648 to 2147483647)."
      Else
        SetErrorAt Unit, Unit.Nodes(Top).Token, "The number " & Shortened(NumberText(Unit, Number)) & " does not fit in a Long (-2147483648 to 2147483647)."
      End If
      Exit Function
    End If
  End If
  CheckLoneNumber = True
End Function

'Returns a number node's digits without leading zeros.
Public Function NumberText(Unit As SourceUnit, ByVal Node As Long) As String
  Dim Digits As String
  Dim Start As Long

  Digits = TokenText(Unit, Unit.Nodes(Node).Extra)
  Start = 1
  Do While ((Start < Len(Digits)) And (Mid$(Digits, Start, 1) = "0"))
    Start = (Start + 1)
  Loop
  NumberText = Mid$(Digits, Start)
End Function

'Tells whether digits (no leading zeros) fit below a limit, by comparing them as text (no arithmetic).
Private Function DigitsFit(ByVal Digits As String, ByVal Negated As Boolean, ByVal Largest As String, ByVal SmallestMagnitude As String) As Boolean
  Dim Limit As String

  If Negated Then Limit = SmallestMagnitude Else Limit = Largest
  If (Len(Digits) <> Len(Limit)) Then
    DigitsFit = (Len(Digits) < Len(Limit))
  Else
    DigitsFit = (StrComp(Digits, Limit, vbBinaryCompare) <= 0)
  End If
End Function

'Returns text cut to 30 characters with ... after it, for long numbers in messages.
Private Function Shortened(ByVal Text As String) As String
  If (Len(Text) > 30) Then
    Shortened = Left$(Text, 30) & "..."
  Else
    Shortened = Text
  End If
End Function
