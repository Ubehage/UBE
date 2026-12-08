Attribute VB_Name = "modParser"
'Builds the tree of a unit from its tokens. Understands only what UBE can compile so far; everything else
'is refused with a message that names its place.
Option Explicit

'Builds the unit's tree from its tokens. Stops at the first error, which it records in the unit.
Public Sub ParseModule(Unit As SourceUnit)
  Unit.Cursor = 1
  Unit.Root = AddNode(Unit, NODE_MODULE, 1, 0)
  Do
    SkipEmptyLines Unit
    If (Unit.Tokens(Unit.Cursor).Kind = TOKEN_END_OF_FILE) Then Exit Do
    ParseTopLevel Unit
    If HasError(Unit) Then Exit Sub
  Loop
End Sub

'Moves past line ends.
Private Sub SkipEmptyLines(Unit As SourceUnit)
  Do While (Unit.Tokens(Unit.Cursor).Kind = TOKEN_END_OF_LINE)
    Unit.Cursor = (Unit.Cursor + 1)
  Loop
End Sub

'Returns the current token and moves to the next one (never past the end of the file).
Private Function TakeToken(Unit As SourceUnit) As Long
  TakeToken = Unit.Cursor
  If (Unit.Tokens(Unit.Cursor).Kind <> TOKEN_END_OF_FILE) Then Unit.Cursor = (Unit.Cursor + 1)
End Function

'Expects the end of the line and moves past it; records an error otherwise.
Private Function ExpectLineEnd(Unit As SourceUnit) As Boolean
  If (Unit.Tokens(Unit.Cursor).Kind = TOKEN_END_OF_LINE) Then
    Unit.Cursor = (Unit.Cursor + 1)
    ExpectLineEnd = True
  ElseIf (Unit.Tokens(Unit.Cursor).Kind = TOKEN_END_OF_FILE) Then
    ExpectLineEnd = True
  Else
    SetErrorAt Unit, Unit.Cursor, "Nothing more was expected on this line."
  End If
End Function

'Parses one line outside any procedure.
Private Sub ParseTopLevel(Unit As SourceUnit)
  Dim Token As Long

  Token = Unit.Cursor
  If TokenIs(Unit, Token, "attribute") Then
    ParseAttribute Unit
  ElseIf TokenIs(Unit, Token, "option") Then
    ParseOption Unit
  ElseIf (TokenIs(Unit, Token, "sub") Or TokenIs(Unit, Token, "function")) Then
    ParseProcedure Unit, Token
  ElseIf TokenIs(Unit, Token, "public") Then
    If (TokenIs(Unit, (Token + 1), "sub") Or TokenIs(Unit, (Token + 1), "function")) Then
      Unit.Cursor = (Unit.Cursor + 1)
      ParseProcedure Unit, Token
    Else
      SetErrorAt Unit, (Token + 1), "Only Public Sub and Public Function are supported yet."
    End If
  ElseIf TokenIs(Unit, Token, "private") Then
    If (TokenIs(Unit, (Token + 2), "main")) Then
      SetErrorAt Unit, Token, "Main cannot be Private: the program could not start in it."
    Else
      SetErrorAt Unit, Token, "Private is not supported yet."
    End If
  ElseIf TokenIs(Unit, Token, "end") Then
    SetErrorAt Unit, Token, "This End has no Sub or Function to end."
  Else
    SetErrorAt Unit, Token, "Only Sub Main or Function Main can be written here; statements belong inside them."
  End If
End Sub

'Parses Attribute <name> = "<text>", the line VB6 writes at the top of a module.
Private Sub ParseAttribute(Unit As SourceUnit)
  Dim Node As Long

  Node = AddNode(Unit, NODE_ATTRIBUTE, TakeToken(Unit), Unit.Root)
  If (Unit.Tokens(Unit.Cursor).Kind <> TOKEN_NAME) Then
    SetErrorAt Unit, Unit.Cursor, "The name of the attribute is missing."
    Exit Sub
  End If
  Unit.Nodes(Node).Extra = TakeToken(Unit)
  If Not SymbolIs(Unit, Unit.Cursor, "=") Then
    SetErrorAt Unit, Unit.Cursor, "= was expected here."
    Exit Sub
  End If
  Call TakeToken(Unit)
  If (Unit.Tokens(Unit.Cursor).Kind <> TOKEN_STRING) Then
    SetErrorAt Unit, Unit.Cursor, "The value of the attribute must be a string."
    Exit Sub
  End If
  Call TakeToken(Unit)
  Call ExpectLineEnd(Unit)
End Sub

'Parses Option Explicit; it is always on in UBE.
Private Sub ParseOption(Unit As SourceUnit)
  Dim Token As Long

  Token = TakeToken(Unit)
  If Not TokenIs(Unit, Unit.Cursor, "explicit") Then
    SetErrorAt Unit, Unit.Cursor, "Only Option Explicit is supported yet."
    Exit Sub
  End If
  Call TakeToken(Unit)
  Call AddNode(Unit, NODE_OPTION_EXPLICIT, Token, Unit.Root)
  Call ExpectLineEnd(Unit)
End Sub

'Parses Sub Main() or Function Main() As Long, its statements and its End. StartToken is its first token
'(Public, Sub or Function); the cursor is on Sub or Function.
Private Sub ParseProcedure(Unit As SourceUnit, ByVal StartToken As Long)
  Dim Node As Long
  Dim IsFunction As Boolean
  Dim Kind As String
  Dim Token As Long

  IsFunction = TokenIs(Unit, Unit.Cursor, "function")
  If IsFunction Then
    Kind = "Function"
    Node = AddNode(Unit, NODE_FUNCTION, StartToken, Unit.Root)
  Else
    Kind = "Sub"
    Node = AddNode(Unit, NODE_SUB, StartToken, Unit.Root)
  End If
  Call TakeToken(Unit)

  If Not TokenIs(Unit, Unit.Cursor, "main") Then
    SetErrorAt Unit, Unit.Cursor, "Only Sub Main and Function Main are supported yet."
    Exit Sub
  End If
  Unit.Nodes(Node).Extra = TakeToken(Unit)
  If Not SymbolIs(Unit, Unit.Cursor, "(") Then
    SetErrorAt Unit, Unit.Cursor, "( was expected after Main."
    Exit Sub
  End If
  Call TakeToken(Unit)
  If Not SymbolIs(Unit, Unit.Cursor, ")") Then
    SetErrorAt Unit, Unit.Cursor, "Main has no parameters; ) was expected here."
    Exit Sub
  End If
  Call TakeToken(Unit)
  If IsFunction Then
    If Not TokenIs(Unit, Unit.Cursor, "as") Then
      SetErrorAt Unit, Unit.Cursor, "Function Main must be declared As Long: its value is the program's exit code."
      Exit Sub
    End If
    Call TakeToken(Unit)
    If Not TokenIs(Unit, Unit.Cursor, "long") Then
      SetErrorAt Unit, Unit.Cursor, "Function Main must return a Long: its value is the program's exit code."
      Exit Sub
    End If
    Call TakeToken(Unit)
  End If
  If Not ExpectLineEnd(Unit) Then Exit Sub

  Do
    SkipEmptyLines Unit
    Token = Unit.Cursor
    If (Unit.Tokens(Token).Kind = TOKEN_END_OF_FILE) Then
      SetErrorAt Unit, StartToken, Kind & " Main has no End " & Kind & "."
      Exit Sub
    ElseIf TokenIs(Unit, Token, "end") Then
      If TokenIs(Unit, (Token + 1), LCaseAscii(Kind)) Then
        Unit.Cursor = (Token + 2)
        Call ExpectLineEnd(Unit)
        Exit Sub
      ElseIf (TokenIs(Unit, (Token + 1), "sub") Or TokenIs(Unit, (Token + 1), "function")) Then
        SetErrorAt Unit, Token, "This End does not match " & Kind & " Main; End " & Kind & " was expected."
      Else
        SetErrorAt Unit, Token, "End without Sub or Function is not supported yet."
      End If
      Exit Sub
    ElseIf (TokenIs(Unit, Token, "sub") Or TokenIs(Unit, Token, "function") Or TokenIs(Unit, Token, "public") Or TokenIs(Unit, Token, "private")) Then
      SetErrorAt Unit, Token, "A procedure cannot be inside another one; End " & Kind & " is missing above this line."
      Exit Sub
    End If
    ParseStatement Unit, Node
    If HasError(Unit) Then Exit Sub
  Loop
End Sub

'Parses one statement inside a procedure: so far only Main = <whole number>.
Private Sub ParseStatement(Unit As SourceUnit, ByVal Procedure As Long)
  Dim Token As Long
  Dim Node As Long

  Token = Unit.Cursor
  If (Unit.Tokens(Token).Kind = TOKEN_NAME) And SymbolIs(Unit, (Token + 1), "=") Then
    If Not TokenIs(Unit, Token, "main") Then
      SetErrorAt Unit, Token, "Only Main can be given a value yet."
      Exit Sub
    End If
    Node = AddNode(Unit, NODE_ASSIGNMENT, Token, Procedure)
    Unit.Cursor = (Token + 2)
    Unit.Nodes(Node).Extra = ParseValue(Unit, Node)
    If HasError(Unit) Then Exit Sub
    Call ExpectLineEnd(Unit)
  ElseIf (Unit.Tokens(Token).Kind = TOKEN_NAME) Then
    SetErrorAt Unit, Token, """" & TokenText(Unit, Token) & """ is not supported yet."
  Else
    SetErrorAt Unit, Token, "A statement was expected here."
  End If
End Sub

'Parses a value: a whole number with any number of + and - signs before it. Returns its node.
Private Function ParseValue(Unit As SourceUnit, ByVal Parent As Long) As Long
  Dim Start As Long
  Dim Negative As Boolean
  Dim Node As Long

  Start = Unit.Cursor
  Do
    If SymbolIs(Unit, Unit.Cursor, "-") Then
      Negative = Not Negative
    ElseIf Not SymbolIs(Unit, Unit.Cursor, "+") Then
      Exit Do
    End If
    Call TakeToken(Unit)
  Loop
  Select Case Unit.Tokens(Unit.Cursor).Kind
    Case TOKEN_NUMBER
      Node = AddNode(Unit, NODE_NUMBER, Start, Parent)
      Unit.Nodes(Node).Extra = TakeToken(Unit)
      If Negative Then Unit.Nodes(Node).Flags = 1
      ParseValue = Node
    Case TOKEN_END_OF_LINE, TOKEN_END_OF_FILE
      SetErrorAt Unit, Unit.Cursor, "A value is missing here."
    Case Else
      SetErrorAt Unit, Unit.Cursor, "Only whole numbers are supported as values yet."
  End Select
End Function

'Returns text with A-Z made lower case; nothing else changes (no regional settings involved).
Private Function LCaseAscii(ByVal Text As String) As String
  Dim Index As Long
  Dim Code As Long

  For Index = 1 To Len(Text)
    Code = AscW(Mid$(Text, Index, 1))
    If ((Code >= 65) And (Code <= 90)) Then Mid$(Text, Index, 1) = ChrW$(Code + 32)
  Next Index
  LCaseAscii = Text
End Function
