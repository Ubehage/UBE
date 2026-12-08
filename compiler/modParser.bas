Attribute VB_Name = "modParser"
'Builds the tree of a unit from its tokens. Understands only what UBE can compile so far; everything else
'is refused with a message that names its place.
Option Explicit

Private Const MAX_PARENTHESES As Long = 200   'parentheses inside each other; the parser recurses for each

'The Ifs that are open while a procedure is parsed, innermost last. A stack instead of recursion, so Ifs
'can be nested as deeply as the source likes.
Private Type BlockStack
  Nodes() As Long
  Count As Long
End Type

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
  ElseIf TokenIs(Unit, Token, "dim") Then
    SetErrorAt Unit, Token, "Variables outside a procedure are not supported yet."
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
  Dim Blocks As BlockStack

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

  ReDim Blocks.Nodes(1 To 16) As Long
  Do
    SkipEmptyLines Unit
    Token = Unit.Cursor
    If (Unit.Tokens(Token).Kind = TOKEN_END_OF_FILE) Then
      If (Blocks.Count > 0) Then
        ReportOpenIf Unit, Blocks
      Else
        SetErrorAt Unit, StartToken, Kind & " Main has no End " & Kind & "."
      End If
      Exit Sub
    ElseIf (TokenIs(Unit, Token, "end") And (TokenIs(Unit, (Token + 1), "sub") Or TokenIs(Unit, (Token + 1), "function"))) Then
      If (Blocks.Count > 0) Then
        ReportOpenIf Unit, Blocks
      ElseIf TokenIs(Unit, (Token + 1), FoldName(Kind)) Then
        Unit.Cursor = (Token + 2)
        Call ExpectLineEnd(Unit)
      Else
        SetErrorAt Unit, Token, "This End does not match " & Kind & " Main; End " & Kind & " was expected."
      End If
      Exit Sub
    ElseIf (TokenIs(Unit, Token, "sub") Or TokenIs(Unit, Token, "function") Or TokenIs(Unit, Token, "public") Or TokenIs(Unit, Token, "private")) Then
      SetErrorAt Unit, Token, "A procedure cannot be inside another one; End " & Kind & " is missing above this line."
      Exit Sub
    End If
    ParseLine Unit, Node, Blocks
    If HasError(Unit) Then Exit Sub
  Loop
End Sub

'Records that the innermost open If has no End If (a procedure or the file ends first).
Private Sub ReportOpenIf(Unit As SourceUnit, Blocks As BlockStack)
  SetErrorAt Unit, Unit.Nodes(Blocks.Nodes(Blocks.Count)).Token, "This If has no End If."
End Sub

'Parses the statements of one line, separated by colons, and moves past the line's end, which also ends
'every one-line If that is open.
Private Sub ParseLine(Unit As SourceUnit, ByVal Procedure As Long, Blocks As BlockStack)
  Dim Token As Long

  Do
    Token = Unit.Cursor
    If ((Unit.Tokens(Token).Kind = TOKEN_END_OF_LINE) Or (Unit.Tokens(Token).Kind = TOKEN_END_OF_FILE)) Then
      Do While InOneLineIf(Unit, Blocks)
        Blocks.Count = (Blocks.Count - 1)
      Loop
      Call TakeToken(Unit)
      Exit Sub
    End If
    If SymbolIs(Unit, Token, ":") Then
      Call TakeToken(Unit)
    Else
      If TokenIs(Unit, Token, "if") Then
        ParseIf Unit, Procedure, Blocks
      ElseIf TokenIs(Unit, Token, "elseif") Then
        ParseElseIf Unit, Blocks
      ElseIf TokenIs(Unit, Token, "else") Then
        ParseElse Unit, Blocks
      ElseIf TokenIs(Unit, Token, "end") Then
        ParseEnd Unit, Blocks
      Else
        ParseStatement Unit, CurrentContainer(Unit, Procedure, Blocks)
        If Not HasError(Unit) Then CheckStatementEnd Unit, Blocks
      End If
      If HasError(Unit) Then Exit Sub
    End If
  Loop
End Sub

'After a statement: the line must end, or a colon must follow, or Else when a one-line If is open.
Private Sub CheckStatementEnd(Unit As SourceUnit, Blocks As BlockStack)
  Dim Token As Long

  Token = Unit.Cursor
  If ((Unit.Tokens(Token).Kind = TOKEN_END_OF_LINE) Or (Unit.Tokens(Token).Kind = TOKEN_END_OF_FILE)) Then Exit Sub
  If SymbolIs(Unit, Token, ":") Then Exit Sub
  If TokenIs(Unit, Token, "else") Then
    If InOneLineIf(Unit, Blocks) Then Exit Sub
  End If
  SetErrorAt Unit, Token, "Nothing more was expected on this line."
End Sub

'Tells whether the innermost open If is a one-line If.
Private Function InOneLineIf(Unit As SourceUnit, Blocks As BlockStack) As Boolean
  If (Blocks.Count > 0) Then InOneLineIf = (Unit.Nodes(Blocks.Nodes(Blocks.Count)).Flags = 1)
End Function

'Returns the node new statements are added to: the current branch of the innermost open If, or the procedure.
Private Function CurrentContainer(Unit As SourceUnit, ByVal Procedure As Long, Blocks As BlockStack) As Long
  If (Blocks.Count = 0) Then
    CurrentContainer = Procedure
  Else
    CurrentContainer = Unit.Nodes(Blocks.Nodes(Blocks.Count)).LastChild
  End If
End Function

'Parses If <condition> Then. When the line ends after Then, it starts a block If that End If ends; anything
'else after Then makes a one-line If, which ends with its line (VB6, measured: also "Then:").
Private Sub ParseIf(Unit As SourceUnit, ByVal Procedure As Long, Blocks As BlockStack)
  Dim Token As Long
  Dim IfNode As Long

  Token = TakeToken(Unit)
  IfNode = AddNode(Unit, NODE_IF, Token, CurrentContainer(Unit, Procedure, Blocks))
  If Not ParseCondition(Unit, IfNode, Token) Then Exit Sub
  If ((Unit.Tokens(Unit.Cursor).Kind = TOKEN_END_OF_LINE) Or (Unit.Tokens(Unit.Cursor).Kind = TOKEN_END_OF_FILE)) Then
    If InOneLineIf(Unit, Blocks) Then
      SetErrorAt Unit, Token, "A block If cannot start inside a one-line If; give it a line of its own."
      Exit Sub
    End If
  Else
    Unit.Nodes(IfNode).Flags = 1
  End If
  If (Blocks.Count = UBound(Blocks.Nodes)) Then ReDim Preserve Blocks.Nodes(1 To (Blocks.Count * 2&)) As Long
  Blocks.Count = (Blocks.Count + 1)
  Blocks.Nodes(Blocks.Count) = IfNode
End Sub

'Parses a condition and Then into a new branch of an If; Token is the If or ElseIf. Returns False after an
'error.
Private Function ParseCondition(Unit As SourceUnit, ByVal IfNode As Long, ByVal Token As Long) As Boolean
  Dim Branch As Long

  Branch = AddNode(Unit, NODE_BRANCH, Token, IfNode)
  Unit.Nodes(Branch).Flags = (Unit.NodeCount + 1)
  Unit.Nodes(Branch).Extra = ParseValue(Unit)
  If HasError(Unit) Then Exit Function
  If Not TokenIs(Unit, Unit.Cursor, "then") Then
    SetErrorAt Unit, Unit.Cursor, "Then was expected here."
    Exit Function
  End If
  Call TakeToken(Unit)
  ParseCondition = True
End Function

'Parses ElseIf <condition> Then: a new branch of the innermost block If.
Private Sub ParseElseIf(Unit As SourceUnit, Blocks As BlockStack)
  Dim Token As Long
  Dim IfNode As Long

  Token = Unit.Cursor
  If (Blocks.Count = 0) Then
    SetErrorAt Unit, Token, "This ElseIf has no If before it."
    Exit Sub
  End If
  IfNode = Blocks.Nodes(Blocks.Count)
  If (Unit.Nodes(IfNode).Flags = 1) Then
    SetErrorAt Unit, Token, "ElseIf cannot be part of a one-line If; write a block If (If ... Then at the end of its line)."
    Exit Sub
  End If
  If HasElse(Unit, IfNode) Then
    SetErrorAt Unit, Token, "ElseIf cannot come after Else."
    Exit Sub
  End If
  Call TakeToken(Unit)
  Call ParseCondition(Unit, IfNode, Token)
End Sub

'Parses Else: the last branch of the innermost If. When that one-line If has its Else already, the Else
'belongs to the one-line If around it (VB6, measured).
Private Sub ParseElse(Unit As SourceUnit, Blocks As BlockStack)
  Dim Token As Long
  Dim IfNode As Long
  Dim Closed As Boolean

  Token = TakeToken(Unit)
  Do
    If (Blocks.Count = 0) Then
      SetErrorAt Unit, Token, "This Else has no If before it."
      Exit Sub
    End If
    IfNode = Blocks.Nodes(Blocks.Count)
    If (Closed And (Unit.Nodes(IfNode).Flags = 0)) Then
      SetErrorAt Unit, Token, "This Else has no one-line If left on its line to belong to."
      Exit Sub
    End If
    If Not HasElse(Unit, IfNode) Then Exit Do
    If (Unit.Nodes(IfNode).Flags = 0) Then
      SetErrorAt Unit, Token, "This If already has an Else."
      Exit Sub
    End If
    Blocks.Count = (Blocks.Count - 1)
    Closed = True
  Loop
  Call AddNode(Unit, NODE_BRANCH, Token, IfNode)
End Sub

'Tells whether an If's last branch is its Else (the only branch without a condition).
Private Function HasElse(Unit As SourceUnit, ByVal IfNode As Long) As Boolean
  HasElse = (Unit.Nodes(Unit.Nodes(IfNode).LastChild).Flags = 0)
End Function

'Parses End If, which ends the innermost block If. End Sub and End Function are only understood at the start
'of a line (ParseProcedure).
Private Sub ParseEnd(Unit As SourceUnit, Blocks As BlockStack)
  Dim Token As Long

  Token = Unit.Cursor
  If TokenIs(Unit, (Token + 1), "if") Then
    If (Blocks.Count = 0) Then
      SetErrorAt Unit, Token, "This End If has no block If before it."
      Exit Sub
    End If
    If (Unit.Nodes(Blocks.Nodes(Blocks.Count)).Flags = 1) Then
      SetErrorAt Unit, Token, "This End If has no block If before it; a one-line If needs no End If."
      Exit Sub
    End If
    Blocks.Count = (Blocks.Count - 1)
    Unit.Cursor = (Token + 2)
    CheckStatementEnd Unit, Blocks
  ElseIf (TokenIs(Unit, (Token + 1), "sub") Or TokenIs(Unit, (Token + 1), "function")) Then
    SetErrorAt Unit, Token, "End " & TokenText(Unit, (Token + 1)) & " after other statements on its line is not supported yet; give it a line of its own."
  Else
    SetErrorAt Unit, Token, "End without Sub or Function is not supported yet."
  End If
End Sub

'Parses an expression and checks what follows it for operators that are not supported yet and a ) too many.
'Returns its top node.
Private Function ParseValue(Unit As SourceUnit) As Long
  ParseValue = ParseExpression(Unit, 0)
  If HasError(Unit) Then Exit Function
  If IsUnsupportedOperator(Unit, Unit.Cursor) Then Exit Function
  If SymbolIs(Unit, Unit.Cursor, ")") Then SetErrorAt Unit, Unit.Cursor, "This ) has no ( before it."
End Function

'Parses one statement inside a procedure: Dim, or [Let] <name> = <expression>. Container is the procedure or
'the branch of an If that the statement belongs to.
Private Sub ParseStatement(Unit As SourceUnit, ByVal Container As Long)
  Dim Token As Long
  Dim Node As Long

  If TokenIs(Unit, Unit.Cursor, "dim") Then
    ParseDim Unit, Container
    Exit Sub
  End If
  If TokenIs(Unit, Unit.Cursor, "then") Then
    SetErrorAt Unit, Unit.Cursor, "This Then has no If before it."
    Exit Sub
  End If
  If (TokenIs(Unit, Unit.Cursor, "let") And (Unit.Tokens(Unit.Cursor + 1).Kind = TOKEN_NAME)) Then Call TakeToken(Unit)
  Token = Unit.Cursor
  If ((Unit.Tokens(Token).Kind = TOKEN_NAME) And SymbolIs(Unit, (Token + 1), "=")) Then
    If TokenIsKeyword(Unit, Token) Then
      SetErrorAt Unit, Token, """" & TokenText(Unit, Token) & """ is a keyword; it cannot be given a value."
      Exit Sub
    End If
    Node = AddNode(Unit, NODE_ASSIGNMENT, Token, Container)
    Unit.Cursor = (Token + 2)
    Unit.Nodes(Node).Flags = (Unit.NodeCount + 1)
    Unit.Nodes(Node).Extra = ParseValue(Unit)
  ElseIf (Unit.Tokens(Token).Kind = TOKEN_NAME) Then
    SetErrorAt Unit, Token, """" & TokenText(Unit, Token) & """ is not supported yet."
  Else
    SetErrorAt Unit, Token, "A statement was expected here."
  End If
End Sub

'Parses Dim <name> As <type> [, <name> As <type>]...; each variable becomes a Dim node of the procedure.
'The types are checked later (modCheck).
Private Sub ParseDim(Unit As SourceUnit, ByVal Procedure As Long)
  Dim Node As Long

  Call TakeToken(Unit)
  Do
    If (Unit.Tokens(Unit.Cursor).Kind <> TOKEN_NAME) Then
      SetErrorAt Unit, Unit.Cursor, "The name of a variable was expected here."
      Exit Sub
    End If
    If TokenIsKeyword(Unit, Unit.Cursor) Then
      SetErrorAt Unit, Unit.Cursor, """" & TokenText(Unit, Unit.Cursor) & """ is a keyword; it cannot be the name of a variable."
      Exit Sub
    End If
    Node = AddNode(Unit, NODE_DIM, TakeToken(Unit), Procedure)
    If Not TokenIs(Unit, Unit.Cursor, "as") Then
      SetErrorAt Unit, Unit.Cursor, "As and a type were expected here: every variable needs a type (Variant is not supported yet)."
      Exit Sub
    End If
    Call TakeToken(Unit)
    If (Unit.Tokens(Unit.Cursor).Kind <> TOKEN_NAME) Then
      SetErrorAt Unit, Unit.Cursor, "The name of a type was expected here."
      Exit Sub
    End If
    Unit.Nodes(Node).Extra = TakeToken(Unit)
    If Not SymbolIs(Unit, Unit.Cursor, ",") Then Exit Do
    Call TakeToken(Unit)
  Loop
End Sub

'Parses an expression. Returns its top node; the nodes are made bottom-up (modUnit). Depth counts the
'parentheses (and the Nots after an operator) around it. VB6's order, measured with real VB6: arithmetic,
'then comparisons, then Not, And, Or, Xor, Eqv, Imp; each level is worked out left to right.
Private Function ParseExpression(Unit As SourceUnit, ByVal Depth As Long) As Long
  ParseExpression = ParseLogic(Unit, Depth, 1)
End Function

'Parses one level of the logic operators: Level 1 Imp, 2 Eqv, 3 Xor, 4 Or, 5 And; above 5 comes Not.
Private Function ParseLogic(Unit As SourceUnit, ByVal Depth As Long, ByVal Level As Long) As Long
  Dim LeftNode As Long
  Dim RightNode As Long
  Dim Operator As Long
  Dim Word As String
  Dim Kind As Long

  If (Level > 5) Then
    ParseLogic = ParseNot(Unit, Depth)
    Exit Function
  End If
  Select Case Level
    Case 1
      Word = "imp"
      Kind = NODE_IMP
    Case 2
      Word = "eqv"
      Kind = NODE_EQV
    Case 3
      Word = "xor"
      Kind = NODE_XOR
    Case 4
      Word = "or"
      Kind = NODE_OR
    Case Else
      Word = "and"
      Kind = NODE_AND
  End Select
  LeftNode = ParseLogic(Unit, Depth, (Level + 1))
  If HasError(Unit) Then Exit Function
  Do While TokenIs(Unit, Unit.Cursor, Word)
    Operator = TakeToken(Unit)
    RightNode = ParseLogic(Unit, Depth, (Level + 1))
    If HasError(Unit) Then Exit Function
    LeftNode = MakeNode(Unit, Kind, Operator, LeftNode, RightNode)
  Loop
  ParseLogic = LeftNode
End Function

'Parses any number of Not before a comparison; they are counted in a loop (Not Not X is X).
Private Function ParseNot(Unit As SourceUnit, ByVal Depth As Long) As Long
  Dim NotToken As Long
  Dim Odd As Boolean
  Dim Value As Long

  Do While TokenIs(Unit, Unit.Cursor, "not")
    If (NotToken = 0) Then NotToken = Unit.Cursor
    Odd = Not Odd
    Call TakeToken(Unit)
  Loop
  Value = ParseComparison(Unit, Depth)
  If HasError(Unit) Then Exit Function
  If Odd Then Value = MakeNode(Unit, NODE_NOT, NotToken, Value, 0)
  ParseNot = Value
End Function

'Parses sums joined by comparisons (= <> < > <= >=), worked out left to right.
Private Function ParseComparison(Unit As SourceUnit, ByVal Depth As Long) As Long
  Dim LeftNode As Long
  Dim RightNode As Long
  Dim Operator As Long
  Dim Comparison As Long

  LeftNode = ParseSum(Unit, Depth)
  If HasError(Unit) Then Exit Function
  Do
    Operator = Unit.Cursor
    Comparison = ComparisonAt(Unit, Operator)
    If (Comparison = 0) Then Exit Do
    Call TakeToken(Unit)
    If ((Comparison = COMPARE_NOT_EQUAL) Or (Comparison = COMPARE_LESS_OR_EQUAL) Or (Comparison = COMPARE_GREATER_OR_EQUAL)) Then Call TakeToken(Unit)
    RightNode = ParseSum(Unit, Depth)
    If HasError(Unit) Then Exit Function
    LeftNode = MakeNode(Unit, NODE_COMPARE, Operator, LeftNode, RightNode)
    Unit.Nodes(LeftNode).Flags = Comparison
  Loop
  ParseComparison = LeftNode
End Function

'Returns the comparison at a token (0 for none). <>, <= and >= are two symbols written together.
Private Function ComparisonAt(Unit As SourceUnit, ByVal Token As Long) As Long
  Dim Joined As Boolean

  If (Token >= Unit.TokenCount) Then Exit Function
  If (Unit.Tokens(Token + 1).Kind = TOKEN_SYMBOL) Then Joined = (Unit.Tokens(Token + 1).Start = (Unit.Tokens(Token).Start + 1))
  If SymbolIs(Unit, Token, "=") Then
    ComparisonAt = COMPARE_EQUAL
  ElseIf SymbolIs(Unit, Token, "<") Then
    If (Joined And SymbolIs(Unit, (Token + 1), ">")) Then
      ComparisonAt = COMPARE_NOT_EQUAL
    ElseIf (Joined And SymbolIs(Unit, (Token + 1), "=")) Then
      ComparisonAt = COMPARE_LESS_OR_EQUAL
    Else
      ComparisonAt = COMPARE_LESS
    End If
  ElseIf SymbolIs(Unit, Token, ">") Then
    If (Joined And SymbolIs(Unit, (Token + 1), "=")) Then
      ComparisonAt = COMPARE_GREATER_OR_EQUAL
    Else
      ComparisonAt = COMPARE_GREATER
    End If
  End If
End Function

'Parses terms joined by + and -, worked out left to right.
Private Function ParseSum(Unit As SourceUnit, ByVal Depth As Long) As Long
  Dim LeftNode As Long
  Dim RightNode As Long
  Dim Operator As Long
  Dim Kind As Long

  LeftNode = ParseTerm(Unit, Depth)
  If HasError(Unit) Then Exit Function
  Do
    If SymbolIs(Unit, Unit.Cursor, "+") Then
      Kind = NODE_ADD
    ElseIf SymbolIs(Unit, Unit.Cursor, "-") Then
      Kind = NODE_SUBTRACT
    Else
      Exit Do
    End If
    Operator = TakeToken(Unit)
    RightNode = ParseTerm(Unit, Depth)
    If HasError(Unit) Then Exit Function
    LeftNode = MakeNode(Unit, Kind, Operator, LeftNode, RightNode)
  Loop
  ParseSum = LeftNode
End Function

'Parses a term: signed values joined by *, worked out left to right. Returns its top node.
Private Function ParseTerm(Unit As SourceUnit, ByVal Depth As Long) As Long
  Dim LeftNode As Long
  Dim RightNode As Long
  Dim Operator As Long

  LeftNode = ParseSigned(Unit, Depth)
  If HasError(Unit) Then Exit Function
  Do
    If IsUnsupportedOperator(Unit, Unit.Cursor) Then Exit Function
    If Not SymbolIs(Unit, Unit.Cursor, "*") Then Exit Do
    Operator = TakeToken(Unit)
    RightNode = ParseSigned(Unit, Depth)
    If HasError(Unit) Then Exit Function
    LeftNode = MakeNode(Unit, NODE_MULTIPLY, Operator, LeftNode, RightNode)
  Loop
  ParseTerm = LeftNode
End Function

'Parses a value with any number of + and - signs before it; they are counted in a loop, so a long row of
'signs needs no recursion. Returns its top node.
Private Function ParseSigned(Unit As SourceUnit, ByVal Depth As Long) As Long
  Dim Negative As Boolean
  Dim SignToken As Long
  Dim Value As Long

  Do
    If SymbolIs(Unit, Unit.Cursor, "-") Then
      If (SignToken = 0) Then SignToken = Unit.Cursor
      Negative = Not Negative
    ElseIf SymbolIs(Unit, Unit.Cursor, "+") Then
      If (SignToken = 0) Then SignToken = Unit.Cursor
    Else
      Exit Do
    End If
    Call TakeToken(Unit)
  Loop
  Value = ParsePrimary(Unit, Depth)
  If HasError(Unit) Then Exit Function
  If Negative Then Value = MakeNode(Unit, NODE_NEGATE, SignToken, Value, 0)
  ParseSigned = Value
End Function

'Parses a whole number or an expression in parentheses. Returns its top node.
Private Function ParsePrimary(Unit As SourceUnit, ByVal Depth As Long) As Long
  Dim Token As Long
  Dim Node As Long

  Token = Unit.Cursor
  Select Case Unit.Tokens(Token).Kind
    Case TOKEN_NUMBER
      Node = AddNode(Unit, NODE_NUMBER, Token, 0)
      Unit.Nodes(Node).Extra = TakeToken(Unit)
      ParsePrimary = Node
    Case TOKEN_SYMBOL
      If SymbolIs(Unit, Token, "(") Then
        If (Depth >= MAX_PARENTHESES) Then
          SetErrorAt Unit, Token, "Parentheses are nested too deeply (more than " & CStr(MAX_PARENTHESES) & " inside each other)."
          Exit Function
        End If
        Call TakeToken(Unit)
        Node = ParseExpression(Unit, (Depth + 1))
        If HasError(Unit) Then Exit Function
        If IsUnsupportedOperator(Unit, Unit.Cursor) Then Exit Function
        If Not SymbolIs(Unit, Unit.Cursor, ")") Then
          SetErrorAt Unit, Unit.Cursor, "A ) is missing here."
          Exit Function
        End If
        Call TakeToken(Unit)
        ParsePrimary = Node
      Else
        SetErrorAt Unit, Token, "A value was expected here."
      End If
    Case TOKEN_NAME
      If (TokenIs(Unit, Token, "true") Or TokenIs(Unit, Token, "false")) Then
        Node = AddNode(Unit, NODE_BOOLEAN, TakeToken(Unit), 0)
        If TokenIs(Unit, Token, "true") Then Unit.Nodes(Node).Flags = -1
        ParsePrimary = Node
      ElseIf TokenIs(Unit, Token, "not") Then
        'VB6 (measured): a Not after an operator takes what follows up to the next And, Or, Xor, Eqv or Imp.
        If (Depth >= MAX_PARENTHESES) Then
          SetErrorAt Unit, Token, "Not after an operator is nested too deeply (more than " & CStr(MAX_PARENTHESES) & " inside each other)."
          Exit Function
        End If
        ParsePrimary = ParseNot(Unit, (Depth + 1))
      ElseIf TokenIsKeyword(Unit, Token) Then
        SetErrorAt Unit, Token, "A value was expected here, not the keyword """ & TokenText(Unit, Token) & """."
      Else
        ParsePrimary = AddNode(Unit, NODE_NAME, TakeToken(Unit), 0)
      End If
    Case TOKEN_END_OF_LINE, TOKEN_END_OF_FILE
      SetErrorAt Unit, Token, "A value is missing here."
    Case Else
      SetErrorAt Unit, Token, "A value was expected here."
  End Select
End Function

'Makes an operator node above the nodes of its operands (Second is 0 for one operand).
Private Function MakeNode(Unit As SourceUnit, ByVal Kind As Long, ByVal Token As Long, ByVal First As Long, ByVal Second As Long) As Long
  Dim Node As Long

  Node = AddNode(Unit, Kind, Token, 0)
  SetChildren Unit, Node, First, Second
  MakeNode = Node
End Function

'Records an error and returns True when the token is an operator that is not supported yet.
Private Function IsUnsupportedOperator(Unit As SourceUnit, ByVal Token As Long) As Boolean
  Dim Text As String

  If (SymbolIs(Unit, Token, "/") Or SymbolIs(Unit, Token, "\") Or SymbolIs(Unit, Token, "^") Or SymbolIs(Unit, Token, "&") Or TokenIs(Unit, Token, "mod")) Then
    Text = "The operator " & TokenText(Unit, Token) & " is not supported yet."
  ElseIf (TokenIs(Unit, Token, "like") Or TokenIs(Unit, Token, "is")) Then
    Text = "The operator " & TokenText(Unit, Token) & " is not supported yet."
  Else
    Exit Function
  End If
  SetErrorAt Unit, Token, Text
  IsUnsupportedOperator = True
End Function
