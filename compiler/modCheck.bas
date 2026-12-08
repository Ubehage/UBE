Attribute VB_Name = "modCheck"
'Checks that a parsed unit makes a program: a Main, procedures with names of their own, every name declared
'before it is used, and values that fit where they are stored. Links every name to its Dim or procedure.
Option Explicit

Private Const LONGLONG_LARGEST As String = "9223372036854775807"
Private Const LONGLONG_SMALLEST_MAGNITUDE As String = "9223372036854775808"

'The variables a procedure has declared so far, found by name: an open-addressing hash table.
Private Type NameTable
  Keys() As String     'folded names; "" = free
  Nodes() As Long      'their Dim nodes
  Size As Long         'a power of 2
  Count As Long
End Type

'Checks the unit and returns its Main node (0 after an error, which it records in the unit). The procedures
'are known by name before any of them is checked, so they may be written in any order.
Public Function CheckProgram(Unit As SourceUnit) As Long
  Dim Procedures As NameTable
  Dim Node As Long
  Dim MainNode As Long
  Dim Found As Long
  Dim Folded As String

  NewNameTable Procedures
  Node = Unit.Nodes(Unit.Root).FirstChild
  Do While (Node <> 0)
    If IsProcedure(Unit, Node) Then
      Folded = TokenFolded(Unit, Unit.Nodes(Node).Extra)
      Found = LookUp(Procedures, Folded)
      If (Found <> 0) Then
        SetErrorAt Unit, Unit.Nodes(Node).Token, TokenText(Unit, Unit.Nodes(Node).Extra) & " is already declared on line " & _
          CStr(Unit.Tokens(Unit.Nodes(Found).Token).Line) & "."
        Exit Function
      End If
      AddName Procedures, Folded, Node
    End If
    Node = Unit.Nodes(Node).NextSibling
  Loop
  MainNode = LookUp(Procedures, "main")
  If (MainNode = 0) Then
    SetError Unit, "The program has no Sub Main() or Function Main() As Long to start in.", 0, 0
    Exit Function
  End If

  Node = Unit.Nodes(Unit.Root).FirstChild
  Do While (Node <> 0)
    If IsProcedure(Unit, Node) Then
      If Not CheckProcedure(Unit, Procedures, Node) Then Exit Function
    End If
    Node = Unit.Nodes(Node).NextSibling
  Loop
  CheckProgram = MainNode
End Function

'Tells whether a node is a Sub or a Function.
Private Function IsProcedure(Unit As SourceUnit, ByVal Node As Long) As Boolean
  IsProcedure = ((Unit.Nodes(Node).Kind = NODE_SUB) Or (Unit.Nodes(Node).Kind = NODE_FUNCTION))
End Function

'Checks a procedure's statements in the order of the source, those inside blocks included (a Dim inside an
'If counts from there on, as in VB6). Returns False after recording an error.
Private Function CheckProcedure(Unit As SourceUnit, Procedures As NameTable, ByVal Procedure As Long) As Boolean
  Dim Names As NameTable
  Dim Statement As Long
  Dim Target As Long

  NewNameTable Names
  Statement = Unit.Nodes(Procedure).FirstChild
  Do While (Statement <> 0)
    Select Case Unit.Nodes(Statement).Kind
      Case NODE_DIM
        If Not CheckDim(Unit, Names, Procedure, Statement) Then Exit Function
      Case NODE_ASSIGNMENT
        Target = LookUp(Names, TokenFolded(Unit, Unit.Nodes(Statement).Token))
        If (Target = 0) Then
          ReportNotVariable Unit, Procedures, Procedure, Unit.Nodes(Statement).Token
          Exit Function
        End If
        Unit.Nodes(Statement).Link = Target
        If Not CheckExpression(Unit, Names, Procedures, Unit.Nodes(Statement).Flags, Unit.Nodes(Statement).Extra) Then Exit Function
        If Not CheckLoneNumber(Unit, Unit.Nodes(Statement).Extra, Unit.Nodes(Target).Flags) Then Exit Function
      Case NODE_CALL_STATEMENT
        If Not CheckCallStatement(Unit, Names, Procedures, Procedure, Statement) Then Exit Function
      Case NODE_LOOP
        If (Unit.Nodes(Statement).Flags = LOOP_FOR) Then
          If Not CheckCounter(Unit, Names, Procedure, Statement) Then Exit Function
        End If
      Case NODE_BRANCH, NODE_WHILE_TEST, NODE_UNTIL_TEST, NODE_FOR_VALUE, NODE_SELECT, NODE_CASE_VALUE, NODE_CASE_LOW, NODE_CASE_HIGH
        If (Unit.Nodes(Statement).Flags <> 0) Then
          If Not CheckExpression(Unit, Names, Procedures, Unit.Nodes(Statement).Flags, Unit.Nodes(Statement).Extra) Then Exit Function
        End If
    End Select
    Statement = NextInSource(Unit, Statement, Procedure)
  Loop
  CheckProcedure = True
End Function

'Records why a name that is not a variable of the procedure cannot be given a value.
Private Sub ReportNotVariable(Unit As SourceUnit, Procedures As NameTable, ByVal Procedure As Long, ByVal Token As Long)
  Dim Found As Long

  Found = LookUp(Procedures, TokenFolded(Unit, Token))
  If (Found = 0) Then
    Call FindName(Unit, Procedures, Token)
  ElseIf (Unit.Nodes(Found).Kind = NODE_FUNCTION) Then
    SetErrorAt Unit, Token, TokenText(Unit, Token) & " is a Function; its value can only be set inside it."
  ElseIf TokenIs(Unit, Token, "main") Then
    SetErrorAt Unit, Token, "Sub Main has no value; write Function Main() As Long to give the program an exit code."
  Else
    SetErrorAt Unit, Token, TokenText(Unit, Token) & " is a Sub; it has no value."
  End If
End Sub

'Checks a call statement: the name is a Sub or a Function (whose value is not used). Without Call, a
'variable's name alone is not a call. Links the statement to the procedure.
Private Function CheckCallStatement(Unit As SourceUnit, Names As NameTable, Procedures As NameTable, ByVal Procedure As Long, ByVal Statement As Long) As Boolean
  Dim Token As Long
  Dim Found As Long

  Token = Unit.Nodes(Statement).Token
  Found = LookUp(Names, TokenFolded(Unit, Token))
  If ((Found <> 0) And (Found <> Unit.Nodes(Procedure).Link)) Then
    SetErrorAt Unit, Token, TokenText(Unit, Token) & " is a variable; it cannot be called."
    Exit Function
  End If
  Found = FindProcedure(Unit, Procedures, Token)
  If (Found = 0) Then Exit Function
  Unit.Nodes(Statement).Link = Found
  CheckCallStatement = True
End Function

'Returns the procedure of a name, or 0 after recording that there is none.
Private Function FindProcedure(Unit As SourceUnit, Procedures As NameTable, ByVal Token As Long) As Long
  FindProcedure = LookUp(Procedures, TokenFolded(Unit, Token))
  If (FindProcedure = 0) Then SetErrorAt Unit, Token, "There is no Sub or Function called """ & TokenText(Unit, Token) & """."
End Function

'Checks the counter of a For loop: a declared whole-number variable; links the loop to its Dim.
Private Function CheckCounter(Unit As SourceUnit, Names As NameTable, ByVal Procedure As Long, ByVal LoopNode As Long) As Boolean
  Dim Counter As Long

  Counter = Unit.Nodes(LoopNode).Extra
  Unit.Nodes(LoopNode).Link = FindName(Unit, Names, Counter)
  If (Unit.Nodes(LoopNode).Link = 0) Then Exit Function
  If (Unit.Nodes(LoopNode).Link = Unit.Nodes(Procedure).Link) Then
    SetErrorAt Unit, Counter, TokenText(Unit, Counter) & " is the value of this Function; it cannot be the counter of a For. Count in a variable instead."
    Exit Function
  End If
  If (Unit.Nodes(Unit.Nodes(LoopNode).Link).Flags = TYPE_BOOLEAN) Then
    SetErrorAt Unit, Counter, "A Boolean as the counter of a For is not supported yet."
    Exit Function
  End If
  CheckCounter = True
End Function

'Checks one variable of a Dim, or the value of a Function: its name is new and its type is known; then
'adds it to the names.
Private Function CheckDim(Unit As SourceUnit, Names As NameTable, ByVal Procedure As Long, ByVal Node As Long) As Boolean
  Dim Folded As String
  Dim TypeCode As Long
  Dim Found As Long

  Folded = TokenFolded(Unit, Unit.Nodes(Node).Token)
  If ((Folded = TokenFolded(Unit, Unit.Nodes(Procedure).Extra)) And (Node <> Unit.Nodes(Procedure).Link)) Then
    SetErrorAt Unit, Unit.Nodes(Node).Token, TokenText(Unit, Unit.Nodes(Node).Token) & " is already declared: it is the name of this procedure."
    Exit Function
  End If
  Found = LookUp(Names, Folded)
  If (Found <> 0) Then
    SetErrorAt Unit, Unit.Nodes(Node).Token, """" & TokenText(Unit, Unit.Nodes(Node).Token) & """ is already declared on line " & _
      CStr(Unit.Tokens(Unit.Nodes(Found).Token).Line) & "."
    Exit Function
  End If
  TypeCode = TypeFromName(TokenFolded(Unit, Unit.Nodes(Node).Extra))
  If (TypeCode = TYPE_NONE) Then
    If IsTypeNotSupportedYet(TokenFolded(Unit, Unit.Nodes(Node).Extra)) Then
      SetErrorAt Unit, Unit.Nodes(Node).Extra, "The type " & TokenText(Unit, Unit.Nodes(Node).Extra) & " is not supported yet."
    Else
      SetErrorAt Unit, Unit.Nodes(Node).Extra, "There is no type called """ & TokenText(Unit, Unit.Nodes(Node).Extra) & """."
    End If
    Exit Function
  End If
  Unit.Nodes(Node).Flags = TypeCode
  AddName Names, Folded, Node
  CheckDim = True
End Function

'Checks the expression nodes First to Top: every name is a variable (linked to its Dim) or a Function (linked
'to it; a variable of the procedure wins, as in VB6), and every number fits in a LongLong (the largest
'negative one only right after a minus sign). Returns False after an error.
Private Function CheckExpression(Unit As SourceUnit, Names As NameTable, Procedures As NameTable, ByVal First As Long, ByVal Top As Long) As Boolean
  Dim Node As Long
  Dim Negated As Boolean
  Dim Token As Long
  Dim Found As Long

  For Node = First To Top
    Select Case Unit.Nodes(Node).Kind
      Case NODE_NAME, NODE_CALL
        Token = Unit.Nodes(Node).Token
        Found = LookUp(Names, TokenFolded(Unit, Token))
        If (Found <> 0) Then
          'With (), the name of the Function it is in calls it again; a variable cannot be called.
          If (Unit.Nodes(Node).Kind = NODE_CALL) Then
            If Not IsFunctionValue(Unit, Found) Then
              SetErrorAt Unit, Token, TokenText(Unit, Token) & " is a variable, not a Function."
              Exit Function
            End If
            Found = 0
          End If
        End If
        If (Found = 0) Then
          Found = LookUp(Procedures, TokenFolded(Unit, Token))
          If (Found = 0) Then
            If (Unit.Nodes(Node).Kind = NODE_CALL) Then Call FindProcedure(Unit, Procedures, Token) Else Call FindName(Unit, Names, Token)
            Exit Function
          End If
          If (Unit.Nodes(Found).Kind = NODE_SUB) Then
            SetErrorAt Unit, Token, TokenText(Unit, Token) & " is a Sub; it has no value. Only a Function gives a value."
            Exit Function
          End If
        End If
        Unit.Nodes(Node).Link = Found
      Case NODE_NUMBER
        Negated = False
        If (Node < Top) Then Negated = ((Unit.Nodes(Node + 1).Kind = NODE_NEGATE) And (Unit.Nodes(Node + 1).FirstChild = Node))
        If Not DigitsFit(NumberText(Unit, Node), Negated, LONGLONG_LARGEST, LONGLONG_SMALLEST_MAGNITUDE) Then
          SetErrorAt Unit, Unit.Nodes(Node).Token, "The number " & Shortened(NumberText(Unit, Node)) & _
            " is too large: whole numbers go from -9223372036854775808 to 9223372036854775807."
          Exit Function
        End If
    End Select
  Next Node
  CheckExpression = True
End Function

'Tells whether a Dim is the value of a Function (the variable with the Function's name).
Private Function IsFunctionValue(Unit As SourceUnit, ByVal Declaration As Long) As Boolean
  Dim Parent As Long

  Parent = Unit.Nodes(Declaration).Parent
  If (Unit.Nodes(Parent).Kind = NODE_FUNCTION) Then IsFunctionValue = (Unit.Nodes(Parent).Link = Declaration)
End Function

'Returns the Dim node of a name, or 0 after recording that it is not declared.
Private Function FindName(Unit As SourceUnit, Names As NameTable, ByVal Token As Long) As Long
  FindName = LookUp(Names, TokenFolded(Unit, Token))
  If (FindName = 0) Then SetErrorAt Unit, Token, """" & TokenText(Unit, Token) & """ is not declared. Declare it with Dim before it is used."
End Function

'Makes an empty table of names.
Private Sub NewNameTable(Names As NameTable)
  Names.Size = 64
  Names.Count = 0
  ReDim Names.Keys(0 To (Names.Size - 1)) As String
  ReDim Names.Nodes(0 To (Names.Size - 1)) As Long
End Sub

'Returns the node stored for a folded name, or 0.
Private Function LookUp(Names As NameTable, ByVal Folded As String) As Long
  Dim Slot As Long

  Slot = (HashOf(Folded) And (Names.Size - 1))
  Do While (Len(Names.Keys(Slot)) > 0)
    If (StrComp(Names.Keys(Slot), Folded, vbBinaryCompare) = 0) Then
      LookUp = Names.Nodes(Slot)
      Exit Function
    End If
    Slot = ((Slot + 1) And (Names.Size - 1))
  Loop
End Function

'Stores a folded name that is not in the table yet; the table doubles when half full.
Private Sub AddName(Names As NameTable, ByVal Folded As String, ByVal Node As Long)
  Dim OldKeys() As String
  Dim OldNodes() As Long
  Dim Index As Long
  Dim Slot As Long

  If (((Names.Count + 1) * 2&) > Names.Size) Then
    OldKeys = Names.Keys
    OldNodes = Names.Nodes
    Names.Size = (Names.Size * 2&)
    ReDim Names.Keys(0 To (Names.Size - 1)) As String
    ReDim Names.Nodes(0 To (Names.Size - 1)) As Long
    Names.Count = 0
    For Index = 0 To UBound(OldKeys)
      If (Len(OldKeys(Index)) > 0) Then AddName Names, OldKeys(Index), OldNodes(Index)
    Next Index
  End If
  Slot = (HashOf(Folded) And (Names.Size - 1))
  Do While (Len(Names.Keys(Slot)) > 0)
    Slot = ((Slot + 1) And (Names.Size - 1))
  Loop
  Names.Keys(Slot) = Folded
  Names.Nodes(Slot) = Node
  Names.Count = (Names.Count + 1)
End Sub

'Returns a hash of a text (kept below 2^24, so no overflow).
Private Function HashOf(ByVal Text As String) As Long
  Dim Index As Long
  Dim Hash As Long

  Hash = 5381
  For Index = 1 To Len(Text)
    Hash = ((((Hash * 33&) Xor (AscW(Mid$(Text, Index, 1)) And &HFFFF&))) And &HFFFFFF)
  Next Index
  HashOf = Hash
End Function

'Checks a number standing alone (with or without a minus sign) that is stored in a TargetType: when it
'cannot fit, that is known now and refused. Returns False after recording an error.
Private Function CheckLoneNumber(Unit As SourceUnit, ByVal Top As Long, ByVal TargetType As Long) As Boolean
  Dim Number As Long
  Dim Negated As Boolean
  Dim Sign As String

  If (TargetType = TYPE_BOOLEAN) Then
    'Every number fits in a Boolean: any value but 0 becomes True.
    CheckLoneNumber = True
    Exit Function
  End If
  Number = Top
  If (Unit.Nodes(Top).Kind = NODE_NEGATE) Then
    Number = Unit.Nodes(Top).FirstChild
    Negated = True
  End If
  If (Unit.Nodes(Number).Kind = NODE_NUMBER) Then
    If Not DigitsFit(NumberText(Unit, Number), Negated, TypeLargest(TargetType), TypeSmallestMagnitude(TargetType)) Then
      If Negated Then Sign = "-"
      SetErrorAt Unit, Unit.Nodes(Top).Token, "The number " & Sign & Shortened(NumberText(Unit, Number)) & " does not fit in " & _
        TypeTitle(TargetType, True) & " (" & TypeSmallest(TargetType) & " to " & TypeLargest(TargetType) & ")."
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
