Attribute VB_Name = "modCheck"
'Checks that a parsed unit makes a program: exactly one Main, and values that fit where they are stored.
Option Explicit

Private Const LONG_LARGEST As String = "2147483647"
Private Const LONG_SMALLEST_MAGNITUDE As String = "2147483648"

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
      If Not FitsInLong(Unit, Unit.Nodes(Statement).Extra) Then
        SetErrorAt Unit, Unit.Nodes(Unit.Nodes(Statement).Extra).Token, "The number " & Shortened(NumberText(Unit, Unit.Nodes(Statement).Extra)) & _
          " does not fit in a Long (-2147483648 to 2147483647)."
        Exit Function
      End If
    End If
    Statement = Unit.Nodes(Statement).NextSibling
  Loop
  CheckProgram = MainNode
End Function

'Returns a number node's value as decimal text without leading zeros, with - when it is negative.
Public Function NumberText(Unit As SourceUnit, ByVal Node As Long) As String
  Dim Digits As String

  Digits = TokenText(Unit, Unit.Nodes(Node).Extra)
  Do While ((Len(Digits) > 1) And (Left$(Digits, 1) = "0"))
    Digits = Mid$(Digits, 2)
  Loop
  If ((Unit.Nodes(Node).Flags = 1) And (Digits <> "0")) Then Digits = "-" & Digits
  NumberText = Digits
End Function

'Tells whether a number node's value fits in a Long, by comparing its digits (no arithmetic involved).
Private Function FitsInLong(Unit As SourceUnit, ByVal Node As Long) As Boolean
  Dim Digits As String
  Dim Limit As String

  Digits = NumberText(Unit, Node)
  If (Left$(Digits, 1) = "-") Then
    Digits = Mid$(Digits, 2)
    Limit = LONG_SMALLEST_MAGNITUDE
  Else
    Limit = LONG_LARGEST
  End If
  If (Len(Digits) <> Len(Limit)) Then
    FitsInLong = (Len(Digits) < Len(Limit))
  Else
    FitsInLong = (StrComp(Digits, Limit, vbBinaryCompare) <= 0)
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
