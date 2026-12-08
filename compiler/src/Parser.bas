Attribute VB_Name = "Parser"
' The parser: builds the syntax tree of one file from its tokens, with VB6's
' statements and operator precedence. A part of the language that is not
' built yet is reported as such and skipped, never guessed.
Option Explicit

Private Current As Long
' How many one-line Ifs the parser is inside; there an Else ends a statement.
Private LineIfDepth As Long

' Codes of the parser's messages.
Private Const CodeSyntax As Long = 1001&
Private Const CodeExpected As Long = 1002&
Private Const CodeBlock As Long = 1003&
Private Const CodeOutside As Long = 1004&
Private Const CodeNotSupported As Long = 9001&

' Parses one file and gives its NodeModule.
Public Function ParseFile(ByVal File As Long) As Long
    Dim Module As Long
    Dim First As Long
    Dim Last As Long
    Dim Member As Long
    Current = Tokens.FileFirstToken(File)
    Module = SyntaxTree.NewNode(SyntaxTree.NodeModule, Current)
    Do While Tokens.TokenKind(Current) <> Tokens.TokenEndOfFile
        If AtStatementEnd() Then
            Advance
        Else
            Member = ParseMember()
            If Member <> 0& Then
                If First = 0& Then First = Member Else SyntaxTree.SetNext Last, Member
                Last = Member
            End If
            If Diagnostics.TooManyErrors() Then Exit Do
        End If
    Loop
    SyntaxTree.SetChildA Module, First
    ParseFile = Module
End Function

' ---- tokens ----

Private Sub Advance()
    If Tokens.TokenKind(Current) <> Tokens.TokenEndOfFile Then Current = Current + 1&
End Sub

Private Function AtKeyword(ByVal Keyword As Long) As Boolean
    AtKeyword = (Tokens.TokenKind(Current) = Tokens.TokenKeyword) And (Tokens.TokenValue(Current) = Keyword)
End Function

Private Function KeywordAhead(ByVal Offset As Long, ByVal Keyword As Long) As Boolean
    ' Nothing follows the end of a file (VB6's And works out both sides, so
    ' callers may ask at the end).
    KeywordAhead = False
    If Tokens.TokenKind(Current) = Tokens.TokenEndOfFile Then Exit Function
    KeywordAhead = (Tokens.TokenKind(Current + Offset) = Tokens.TokenKeyword) And (Tokens.TokenValue(Current + Offset) = Keyword)
End Function

Private Function AtOperator(ByVal Operator As Long) As Boolean
    AtOperator = (Tokens.TokenKind(Current) = Tokens.TokenOperator) And (Tokens.TokenValue(Current) = Operator)
End Function

' True at a name whose text (without type character) is Word, in any case.
Private Function AtWord(Word As String) As Boolean
    AtWord = False
    If Tokens.TokenKind(Current) = Tokens.TokenName Then
        AtWord = (TextTools.AsciiLower(Tokens.TokenNameText(Current)) = Word)
    End If
End Function

Private Function AtStatementEnd() As Boolean
    Dim Kind As Long
    Kind = Tokens.TokenKind(Current)
    AtStatementEnd = (Kind = Tokens.TokenLineEnd) Or (Kind = Tokens.TokenColon) Or (Kind = Tokens.TokenEndOfFile)
    If LineIfDepth > 0& And Kind = Tokens.TokenKeyword Then
        If Tokens.TokenValue(Current) = Keywords.KeywordElse Then AtStatementEnd = True
    End If
End Function

Private Function AtLineEnd() As Boolean
    Dim Kind As Long
    Kind = Tokens.TokenKind(Current)
    AtLineEnd = (Kind = Tokens.TokenLineEnd) Or (Kind = Tokens.TokenEndOfFile)
End Function

' Skips the rest of the line after an error.
Private Sub SkipLine()
    Do While Not AtLineEnd()
        Advance
    Loop
End Sub

Private Sub ReportHere(ByVal Code As Long, Text As String)
    Diagnostics.ReportToken Current, Code, Text
End Sub

' Reports "Expected: What" and skips the line.
Private Sub Expected(What As String)
    ReportHere CodeExpected, "Expected: " & What
    SkipLine
End Sub

' Reports a part of the language that is not built yet and skips the line.
Private Sub NotSupported(What As String)
    ReportHere CodeNotSupported, What & " is not supported yet"
    SkipLine
End Sub

' Ends a statement: the next token must end it.
Private Function EndStatement() As Boolean
    If AtStatementEnd() Then
        EndStatement = True
    Else
        Expected "end of statement"
        EndStatement = False
    End If
End Function

' ---- module level ----

Private Function ParseMember() As Long
    Dim Visibility As Long
    Dim Start As Long
    ParseMember = 0&
    Start = Current
    If AtWord("attribute") Then
        ParseMember = ParseAttribute()
        Exit Function
    End If
    If AtKeyword(Keywords.KeywordOption) Then
        ParseMember = ParseOption()
        Exit Function
    End If
    Visibility = SyntaxTree.VisibilityDefault
    If AtKeyword(Keywords.KeywordPublic) Or AtKeyword(Keywords.KeywordGlobal) Then
        Visibility = SyntaxTree.VisibilityPublic
        Advance
    ElseIf AtKeyword(Keywords.KeywordPrivate) Then
        Visibility = SyntaxTree.VisibilityPrivate
        Advance
    ElseIf AtKeyword(Keywords.KeywordFriend) Then
        NotSupported "Friend"
        Exit Function
    End If
    If AtKeyword(Keywords.KeywordSub) Or AtKeyword(Keywords.KeywordFunction) Then
        ParseMember = ParseProcedure(Visibility)
    ElseIf AtKeyword(Keywords.KeywordDeclare) Then
        ParseMember = ParseDeclare(Visibility)
    ElseIf AtKeyword(Keywords.KeywordDim) And Visibility = SyntaxTree.VisibilityDefault Then
        Advance
        ParseMember = ParseVariables(SyntaxTree.VisibilityPrivate, SyntaxTree.NodeVariables)
    ElseIf AtKeyword(Keywords.KeywordStatic) Then
        NotSupported "Static"
    ElseIf AtKeyword(Keywords.KeywordProperty) Then
        NotSupported "Property"
    ElseIf AtKeyword(Keywords.KeywordConst) Then
        NotSupported "Const"
    ElseIf AtKeyword(Keywords.KeywordType) Then
        NotSupported "Type"
        SkipBlock "type"
    ElseIf AtKeyword(Keywords.KeywordEnum) Then
        NotSupported "Enum"
        SkipBlock "enum"
    ElseIf AtKeyword(Keywords.KeywordEvent) Then
        NotSupported "Event"
    ElseIf Visibility <> SyntaxTree.VisibilityDefault And Tokens.TokenKind(Current) = Tokens.TokenName Then
        ParseMember = ParseVariables(Visibility, SyntaxTree.NodeVariables)
    ElseIf Visibility <> SyntaxTree.VisibilityDefault And AtKeyword(Keywords.KeywordWithEvents) Then
        NotSupported "WithEvents"
    ElseIf AtWord("deftype") Then
        NotSupported "DefType"
    Else
        If Tokens.TokenKind(Current) = Tokens.TokenName Then
            If Left$(TextTools.AsciiLower(Tokens.TokenNameText(Current)), 3&) = "def" And Len(Tokens.TokenNameText(Current)) = 6& Then
                NotSupported "A Def statement"
                Exit Function
            End If
        End If
        ReportHere CodeOutside, "Invalid outside procedure"
        SkipLine
    End If
End Function

' Skips lines up to and including "End <Word>" (after a block that is not
' supported yet).
Private Sub SkipBlock(Word As String)
    Do While Tokens.TokenKind(Current) <> Tokens.TokenEndOfFile
        If AtKeyword(Keywords.KeywordEnd) Then
            Advance
            If TextTools.AsciiLower(Tokens.TokenSpelling(Current)) = Word Then
                SkipLine
                Exit Sub
            End If
        End If
        Advance
    Loop
End Sub

Private Function ParseAttribute() As Long
    Dim Node As Long
    Node = SyntaxTree.NewNode(SyntaxTree.NodeAttribute, Current)
    Advance
    If Tokens.TokenKind(Current) <> Tokens.TokenName Then
        Expected "attribute name"
        ParseAttribute = 0&
        Exit Function
    End If
    SyntaxTree.SetChildA Node, Current
    Advance
    Do While AtOperator(Tokens.OperatorDot) Or Tokens.TokenKind(Current) = Tokens.TokenName
        Advance
    Loop
    If Not AtOperator(Tokens.OperatorEqual) Then
        Expected "="
        ParseAttribute = 0&
        Exit Function
    End If
    Advance
    If AtOperator(Tokens.OperatorMinus) Then Advance
    SyntaxTree.SetChildC Node, Current
    SkipLine
    ParseAttribute = Node
End Function

Private Function ParseOption() As Long
    Dim Node As Long
    Node = SyntaxTree.NewNode(SyntaxTree.NodeOption, Current)
    Advance
    ParseOption = 0&
    If AtWord("explicit") Then
        Advance
    ElseIf AtWord("compare") Then
        Advance
        If AtWord("binary") Then
            Advance
        ElseIf AtWord("text") Then
            NotSupported "Option Compare Text"
            Exit Function
        Else
            Expected "Binary or Text"
            Exit Function
        End If
    ElseIf AtWord("base") Then
        NotSupported "Option Base"
        Exit Function
    ElseIf AtKeyword(Keywords.KeywordPrivate) Then
        NotSupported "Option Private Module"
        Exit Function
    Else
        Expected "Base or Compare or Explicit or Private"
        Exit Function
    End If
    If EndStatement() Then ParseOption = Node
End Function

' A type after "As": a keyword or a name. Gives its token, or 0 after an error.
Private Function ParseTypeName() As Long
    ParseTypeName = 0&
    If AtKeyword(Keywords.KeywordNew) Then
        NotSupported "As New"
        Exit Function
    End If
    If Tokens.TokenKind(Current) = Tokens.TokenKeyword Or Tokens.TokenKind(Current) = Tokens.TokenName Then
        ParseTypeName = Current
        Advance
        If AtOperator(Tokens.OperatorDot) Then
            NotSupported "A qualified type name"
            ParseTypeName = 0&
            Exit Function
        End If
        If AtOperator(Tokens.OperatorStar) Then
            NotSupported "String * n"
            ParseTypeName = 0&
        End If
    Else
        Expected "type name"
    End If
End Function

' Declarators after Dim, Private or Public: name [As type], ...
Private Function ParseVariables(ByVal Visibility As Long, ByVal Kind As Long) As Long
    Dim Node As Long
    Dim First As Long
    Dim Last As Long
    Dim Declarator As Long
    ParseVariables = 0&
    Node = SyntaxTree.NewNode(Kind, Current)
    SyntaxTree.SetValue Node, Visibility
    Do
        If AtKeyword(Keywords.KeywordWithEvents) Then
            NotSupported "WithEvents"
            Exit Function
        End If
        If Tokens.TokenKind(Current) <> Tokens.TokenName Then
            Expected "identifier"
            Exit Function
        End If
        Declarator = SyntaxTree.NewNode(SyntaxTree.NodeDeclarator, Current)
        Advance
        If AtOperator(Tokens.OperatorOpen) Then
            NotSupported "An array"
            Exit Function
        End If
        If AtKeyword(Keywords.KeywordAs) Then
            Advance
            SyntaxTree.SetChildC Declarator, ParseTypeName()
            If SyntaxTree.ChildC(Declarator) = 0& Then Exit Function
        End If
        If First = 0& Then First = Declarator Else SyntaxTree.SetNext Last, Declarator
        Last = Declarator
        If Not AtOperator(Tokens.OperatorComma) Then Exit Do
        Advance
    Loop
    SyntaxTree.SetChildA Node, First
    If EndStatement() Then ParseVariables = Node
End Function

' (parameters) of a procedure or Declare. Gives the first parameter; Ok is
' False after an error.
Private Function ParseParameters(Ok As Boolean) As Long
    Dim First As Long
    Dim Last As Long
    Dim Parameter As Long
    Dim Passing As Long
    Ok = False
    ParseParameters = 0&
    If Not AtOperator(Tokens.OperatorOpen) Then
        Ok = True
        Exit Function
    End If
    Advance
    If AtOperator(Tokens.OperatorClose) Then
        Advance
        Ok = True
        Exit Function
    End If
    Do
        If AtKeyword(Keywords.KeywordOptional) Then
            NotSupported "Optional"
            Exit Function
        End If
        Passing = SyntaxTree.PassDefault
        If AtKeyword(Keywords.KeywordByVal) Then
            Passing = SyntaxTree.PassByVal
            Advance
        ElseIf AtKeyword(Keywords.KeywordByRef) Then
            Passing = SyntaxTree.PassByRef
            Advance
        End If
        If AtKeyword(Keywords.KeywordParamArray) Then
            NotSupported "ParamArray"
            Exit Function
        End If
        If Tokens.TokenKind(Current) <> Tokens.TokenName Then
            Expected "identifier"
            Exit Function
        End If
        Parameter = SyntaxTree.NewNode(SyntaxTree.NodeParameter, Current)
        SyntaxTree.SetValue Parameter, Passing
        Advance
        If AtOperator(Tokens.OperatorOpen) Then
            NotSupported "An array parameter"
            Exit Function
        End If
        If AtKeyword(Keywords.KeywordAs) Then
            Advance
            SyntaxTree.SetChildC Parameter, ParseTypeName()
            If SyntaxTree.ChildC(Parameter) = 0& Then Exit Function
        End If
        If AtOperator(Tokens.OperatorEqual) Then
            NotSupported "A default value"
            Exit Function
        End If
        If First = 0& Then First = Parameter Else SyntaxTree.SetNext Last, Parameter
        Last = Parameter
        If AtOperator(Tokens.OperatorClose) Then Exit Do
        If Not AtOperator(Tokens.OperatorComma) Then
            Expected ")"
            Exit Function
        End If
        Advance
    Loop
    Advance
    Ok = True
    ParseParameters = First
End Function

Private Function ParseProcedure(ByVal Visibility As Long) As Long
    Dim Node As Long
    Dim Kind As Long
    Dim Ok As Boolean
    Dim EndWord As Long
    ParseProcedure = 0&
    If AtKeyword(Keywords.KeywordSub) Then
        Kind = SyntaxTree.ProcedureSub
        EndWord = Keywords.KeywordSub
    Else
        Kind = SyntaxTree.ProcedureFunction
        EndWord = Keywords.KeywordFunction
    End If
    Advance
    If Tokens.TokenKind(Current) <> Tokens.TokenName Then
        Expected "identifier"
        SkipProcedure EndWord
        Exit Function
    End If
    Node = SyntaxTree.NewNode(SyntaxTree.NodeProcedure, Current)
    SyntaxTree.SetValue Node, Kind
    SyntaxTree.SetFlags Node, Visibility
    Advance
    SyntaxTree.SetChildA Node, ParseParameters(Ok)
    If Not Ok Then
        SkipProcedure EndWord
        Exit Function
    End If
    If AtKeyword(Keywords.KeywordAs) Then
        If Kind = SyntaxTree.ProcedureSub Then
            Expected "end of statement"
            SkipProcedure EndWord
            Exit Function
        End If
        Advance
        SyntaxTree.SetChildC Node, ParseTypeName()
        If SyntaxTree.ChildC(Node) = 0& Then
            SkipProcedure EndWord
            Exit Function
        End If
    End If
    If Not EndStatement() Then
        SkipProcedure EndWord
        Exit Function
    End If
    SyntaxTree.SetChildB Node, ParseStatements()
    If AtKeyword(Keywords.KeywordEnd) And KeywordAhead(1&, EndWord) Then
        Advance
        Advance
        If EndStatement() Then ParseProcedure = Node
    Else
        ' Stopped at the next procedure: the End line is missing, and what
        ' follows belongs to that procedure.
        If AtNextMember() Then
            If EndWord = Keywords.KeywordSub Then ReportHere CodeExpected, "Expected: End Sub" Else ReportHere CodeExpected, "Expected: End Function"
        Else
            If EndWord = Keywords.KeywordSub Then Expected "End Sub" Else Expected "End Function"
            SkipProcedure EndWord
        End If
    End If
End Function

' True at a word that starts a new module-level member.
Private Function AtNextMember() As Boolean
    AtNextMember = AtKeyword(Keywords.KeywordSub) Or AtKeyword(Keywords.KeywordFunction) Or AtKeyword(Keywords.KeywordPublic) Or AtKeyword(Keywords.KeywordPrivate) Or AtKeyword(Keywords.KeywordDeclare)
End Function

' After an error in a procedure's first line: skips to its End line.
Private Sub SkipProcedure(ByVal EndWord As Long)
    Do While Tokens.TokenKind(Current) <> Tokens.TokenEndOfFile
        If AtKeyword(Keywords.KeywordEnd) And KeywordAhead(1&, EndWord) Then
            SkipLine
            Exit Sub
        End If
        Advance
    Loop
End Sub

Private Function ParseDeclare(ByVal Visibility As Long) As Long
    Dim Node As Long
    Dim Kind As Long
    Dim Ok As Boolean
    ParseDeclare = 0&
    Advance
    If AtKeyword(Keywords.KeywordSub) Then
        Kind = SyntaxTree.ProcedureSub
    ElseIf AtKeyword(Keywords.KeywordFunction) Then
        Kind = SyntaxTree.ProcedureFunction
    Else
        Expected "Sub or Function"
        Exit Function
    End If
    Advance
    If Tokens.TokenKind(Current) <> Tokens.TokenName Then
        Expected "identifier"
        Exit Function
    End If
    Node = SyntaxTree.NewNode(SyntaxTree.NodeDeclare, Current)
    SyntaxTree.SetValue Node, Kind
    SyntaxTree.SetFlags Node, Visibility
    Advance
    If Not AtWord("lib") Then
        Expected "Lib"
        Exit Function
    End If
    Advance
    If Tokens.TokenKind(Current) <> Tokens.TokenText Then
        Expected "string constant"
        Exit Function
    End If
    SyntaxTree.SetChildD Node, Current
    Advance
    If AtWord("alias") Then
        Advance
        If Tokens.TokenKind(Current) <> Tokens.TokenText Then
            Expected "string constant"
            Exit Function
        End If
        SyntaxTree.SetChildE Node, Current
        Advance
    End If
    SyntaxTree.SetChildA Node, ParseParameters(Ok)
    If Not Ok Then Exit Function
    If AtKeyword(Keywords.KeywordAs) Then
        If Kind = SyntaxTree.ProcedureSub Then
            Expected "end of statement"
            Exit Function
        End If
        Advance
        SyntaxTree.SetChildC Node, ParseTypeName()
        If SyntaxTree.ChildC(Node) = 0& Then Exit Function
    End If
    If EndStatement() Then ParseDeclare = Node
End Function

' ---- statements ----

' True at a word that ends a block of statements (the caller checks which).
Private Function AtBlockEnd() As Boolean
    AtBlockEnd = False
    If Tokens.TokenKind(Current) = Tokens.TokenEndOfFile Then
        AtBlockEnd = True
    ElseIf Tokens.TokenKind(Current) = Tokens.TokenKeyword Then
        Select Case Tokens.TokenValue(Current)
        Case Keywords.KeywordElse, Keywords.KeywordElseIf, Keywords.KeywordLoop, Keywords.KeywordNext, Keywords.KeywordWend, Keywords.KeywordCase
            AtBlockEnd = True
        Case Keywords.KeywordEnd
            If Tokens.TokenKind(Current + 1&) = Tokens.TokenKeyword Then
                Select Case Tokens.TokenValue(Current + 1&)
                Case Keywords.KeywordSub, Keywords.KeywordFunction, Keywords.KeywordIf, Keywords.KeywordProperty, Keywords.KeywordSelect, Keywords.KeywordWith, Keywords.KeywordType, Keywords.KeywordEnum
                    AtBlockEnd = True
                End Select
            End If
        Case Keywords.KeywordSub, Keywords.KeywordFunction, Keywords.KeywordPublic, Keywords.KeywordPrivate, Keywords.KeywordDeclare
            ' A new procedure: the one in hand lacks its End line.
            AtBlockEnd = True
        End Select
    End If
End Function

' Statements up to a block end; gives the first.
Private Function ParseStatements() As Long
    Dim First As Long
    Dim Last As Long
    Dim Statement As Long
    Do
        Do While Tokens.TokenKind(Current) = Tokens.TokenLineEnd Or Tokens.TokenKind(Current) = Tokens.TokenColon
            Advance
        Loop
        If AtBlockEnd() Then Exit Do
        Statement = ParseStatement()
        If Statement <> 0& Then
            If First = 0& Then First = Statement Else SyntaxTree.SetNext Last, Statement
            Last = Statement
        End If
        If Diagnostics.TooManyErrors() Then Exit Do
    Loop
    ParseStatements = First
End Function

' Statements of a one-line If: up to the line end, or to Else when StopAtElse.
Private Function ParseLineStatements(ByVal StopAtElse As Boolean) As Long
    Dim First As Long
    Dim Last As Long
    Dim Statement As Long
    Do
        Do While Tokens.TokenKind(Current) = Tokens.TokenColon
            Advance
        Loop
        If AtLineEnd() Then Exit Do
        If StopAtElse And AtKeyword(Keywords.KeywordElse) Then Exit Do
        Statement = ParseStatement()
        If Statement <> 0& Then
            If First = 0& Then First = Statement Else SyntaxTree.SetNext Last, Statement
            Last = Statement
        End If
        If Not (Tokens.TokenKind(Current) = Tokens.TokenColon) Then Exit Do
    Loop
    ParseLineStatements = First
End Function

Private Function ParseStatement() As Long
    ParseStatement = 0&
    If Tokens.TokenKind(Current) = Tokens.TokenKeyword Then
        Select Case Tokens.TokenValue(Current)
        Case Keywords.KeywordDim
            Advance
            ParseStatement = ParseVariables(SyntaxTree.VisibilityPrivate, SyntaxTree.NodeDim)
        Case Keywords.KeywordIf
            ParseStatement = ParseIf(False)
        Case Keywords.KeywordFor
            ParseStatement = ParseFor()
        Case Keywords.KeywordDo
            ParseStatement = ParseDo()
        Case Keywords.KeywordWhile
            ParseStatement = ParseWhile()
        Case Keywords.KeywordExit
            ParseStatement = ParseExit()
        Case Keywords.KeywordCall
            ParseStatement = ParseCallStatement()
        Case Keywords.KeywordLet
            Advance
            ParseStatement = ParseAssignOrCall()
        Case Keywords.KeywordStatic: NotSupported "Static"
        Case Keywords.KeywordConst: NotSupported "Const"
        Case Keywords.KeywordReDim: NotSupported "ReDim"
        Case Keywords.KeywordErase: NotSupported "Erase"
        Case Keywords.KeywordSelect
            NotSupported "Select Case"
            SkipStatementBlock Keywords.KeywordSelect
        Case Keywords.KeywordWith
            NotSupported "With"
            SkipStatementBlock Keywords.KeywordWith
        Case Keywords.KeywordSet: NotSupported "Set"
        Case Keywords.KeywordGoTo: NotSupported "GoTo"
        Case Keywords.KeywordGoSub: NotSupported "GoSub"
        Case Keywords.KeywordReturn: NotSupported "Return"
        Case Keywords.KeywordOn: NotSupported "On"
        Case Keywords.KeywordResume: NotSupported "Resume"
        Case Keywords.KeywordError: NotSupported "Error"
        Case Keywords.KeywordStop: NotSupported "Stop"
        Case Keywords.KeywordEnd: NotSupported "End"
        Case Keywords.KeywordRaiseEvent: NotSupported "RaiseEvent"
        Case Keywords.KeywordLSet: NotSupported "LSet"
        Case Keywords.KeywordRSet: NotSupported "RSet"
        Case Else
            ReportHere CodeSyntax, "Syntax error"
            SkipLine
        End Select
    ElseIf Tokens.TokenKind(Current) = Tokens.TokenName Then
        If Tokens.TokenKind(Current + 1&) = Tokens.TokenColon And Tokens.TokenSuffix(Current) = Tokens.SuffixNone Then
            NotSupported "A line label"
        Else
            ParseStatement = ParseAssignOrCall()
        End If
    ElseIf Tokens.TokenKind(Current) = Tokens.TokenNumber Then
        NotSupported "A line number"
    ElseIf Tokens.TokenKind(Current) = Tokens.TokenOperator And Tokens.TokenValue(Current) = Tokens.OperatorDot Then
        NotSupported "With"
    Else
        ReportHere CodeSyntax, "Syntax error"
        SkipLine
    End If
End Function

' After a block statement that is not supported yet: skips its lines up to
' and including "End <word>" (nested blocks of the same word included),
' stopping at the end of the procedure.
Private Sub SkipStatementBlock(ByVal Keyword As Long)
    Dim Depth As Long
    Depth = 1&
    Do While Tokens.TokenKind(Current) <> Tokens.TokenEndOfFile
        If AtKeyword(Keywords.KeywordEnd) Then
            If KeywordAhead(1&, Keyword) Then
                Depth = Depth - 1&
                If Depth = 0& Then
                    SkipLine
                    Exit Sub
                End If
            ElseIf KeywordAhead(1&, Keywords.KeywordSub) Or KeywordAhead(1&, Keywords.KeywordFunction) Then
                Exit Sub
            End If
        ElseIf AtKeyword(Keyword) Then
            If Tokens.TokenKind(Current - 1&) = Tokens.TokenLineEnd Or Tokens.TokenKind(Current - 1&) = Tokens.TokenColon Then Depth = Depth + 1&
        End If
        Advance
    Loop
End Sub

' name = value, or a call: name, name args, name(arg).
Private Function ParseAssignOrCall() As Long
    Dim Target As Long
    Dim Node As Long
    Dim Arguments As Long
    Dim Last As Long
    Dim Inner As Long
    ParseAssignOrCall = 0&
    If Tokens.TokenKind(Current) <> Tokens.TokenName Then
        Expected "identifier"
        Exit Function
    End If
    Target = ParsePostfix()
    If Target = 0& Then Exit Function
    If AtOperator(Tokens.OperatorEqual) Then
        Advance
        Node = SyntaxTree.NewNode(SyntaxTree.NodeAssign, SyntaxTree.TokenOf(Target))
        SyntaxTree.SetChildA Node, Target
        SyntaxTree.SetChildB Node, ParseExpression()
        If SyntaxTree.ChildB(Node) = 0& Then Exit Function
        If EndStatement() Then ParseAssignOrCall = Node
        Exit Function
    End If
    Node = SyntaxTree.NewNode(SyntaxTree.NodeCall, SyntaxTree.TokenOf(Target))
    If SyntaxTree.KindOf(Target) = SyntaxTree.NodeApply And Not AtStatementEnd() And Not AtOperator(Tokens.OperatorComma) Then
        ' "Show (2 + 3) * 4": the parentheses only start the first argument.
        ' Read the arguments again from the "(".
        If SyntaxTree.KindOf(SyntaxTree.ChildA(Target)) = SyntaxTree.NodeName Or SyntaxTree.KindOf(SyntaxTree.ChildA(Target)) = SyntaxTree.NodeDot Then
            Current = SyntaxTree.TokenOf(SyntaxTree.ChildA(Target)) + 1&
            If AtOperator(Tokens.OperatorOpen) Then
                SyntaxTree.SetChildA Node, SyntaxTree.ChildA(Target)
                SyntaxTree.SetChildB Node, ParseArgumentList()
                If SyntaxTree.ChildB(Node) = 0& Then Exit Function
                If EndStatement() Then ParseAssignOrCall = Node
                Exit Function
            End If
        End If
        Expected "end of statement"
        Exit Function
    End If
    If SyntaxTree.KindOf(Target) = SyntaxTree.NodeApply Then
        ' "F(x)" or "F (x), y": the parentheses are VB6's parenthesised first
        ' argument, which passes a copy.
        If SyntaxTree.ChainLength(SyntaxTree.ChildB(Target)) <> 1& Then
            If AtStatementEnd() Then
                Expected "="
                Exit Function
            End If
        End If
        If SyntaxTree.ChainLength(SyntaxTree.ChildB(Target)) = 1& Then
            Inner = SyntaxTree.NewNode(SyntaxTree.NodeParenthesis, SyntaxTree.TokenOf(SyntaxTree.ChildB(Target)))
            SyntaxTree.SetChildA Inner, SyntaxTree.ChildB(Target)
            Arguments = Inner
            Last = Inner
            SyntaxTree.SetChildA Node, SyntaxTree.ChildA(Target)
            If AtOperator(Tokens.OperatorComma) Then
                Advance
                SyntaxTree.SetNext Last, ParseArgumentList()
                If SyntaxTree.NextOf(Last) = 0& Then Exit Function
            End If
            SyntaxTree.SetChildB Node, Arguments
            If EndStatement() Then ParseAssignOrCall = Node
            Exit Function
        End If
        Expected "end of statement"
        Exit Function
    End If
    SyntaxTree.SetChildA Node, Target
    If Not AtStatementEnd() Then
        SyntaxTree.SetChildB Node, ParseArgumentList()
        If SyntaxTree.ChildB(Node) = 0& Then Exit Function
    End If
    If EndStatement() Then ParseAssignOrCall = Node
End Function

' Call name[(arguments)]
Private Function ParseCallStatement() As Long
    Dim Target As Long
    Dim Node As Long
    ParseCallStatement = 0&
    Advance
    If Tokens.TokenKind(Current) <> Tokens.TokenName Then
        Expected "identifier"
        Exit Function
    End If
    Target = ParsePostfix()
    If Target = 0& Then Exit Function
    Node = SyntaxTree.NewNode(SyntaxTree.NodeCall, SyntaxTree.TokenOf(Target))
    SyntaxTree.SetFlags Node, 1&
    If SyntaxTree.KindOf(Target) = SyntaxTree.NodeApply Then
        SyntaxTree.SetChildA Node, SyntaxTree.ChildA(Target)
        SyntaxTree.SetChildB Node, SyntaxTree.ChildB(Target)
    Else
        SyntaxTree.SetChildA Node, Target
    End If
    If EndStatement() Then ParseCallStatement = Node
End Function

' Expressions separated by commas; gives the first, or 0 after an error.
Private Function ParseArgumentList() As Long
    Dim First As Long
    Dim Last As Long
    Dim Argument As Long
    ParseArgumentList = 0&
    Do
        If AtOperator(Tokens.OperatorComma) Then
            NotSupported "A missing argument"
            Exit Function
        End If
        Argument = ParseExpression()
        If Argument = 0& Then Exit Function
        If First = 0& Then First = Argument Else SyntaxTree.SetNext Last, Argument
        Last = Argument
        If Not AtOperator(Tokens.OperatorComma) Then Exit Do
        Advance
    Loop
    ParseArgumentList = First
End Function

' If ... Then, or (AsElseIf) the ElseIf part of a block If.
Private Function ParseIf(ByVal AsElseIf As Boolean) As Long
    Dim Node As Long
    Dim ElseNode As Long
    ParseIf = 0&
    Node = SyntaxTree.NewNode(SyntaxTree.NodeIf, Current)
    Advance
    SyntaxTree.SetChildA Node, ParseExpression()
    If SyntaxTree.ChildA(Node) = 0& Then Exit Function
    If Not AtKeyword(Keywords.KeywordThen) Then
        Expected "Then"
        Exit Function
    End If
    Advance
    If Not AtLineEnd() And Not AsElseIf Then
        ' The one-line form: If c Then a: b Else d. (After ElseIf ... Then,
        ' statements on the same line start the block.)
        LineIfDepth = LineIfDepth + 1&
        SyntaxTree.SetChildB Node, ParseLineStatements(True)
        LineIfDepth = LineIfDepth - 1&
        If AtKeyword(Keywords.KeywordElse) Then
            Advance
            SyntaxTree.SetChildC Node, ParseLineStatements(False)
        End If
        If Not AtLineEnd() Then
            Expected "end of statement"
            Exit Function
        End If
        ParseIf = Node
        Exit Function
    End If
    SyntaxTree.SetChildB Node, ParseStatements()
    If AtKeyword(Keywords.KeywordElseIf) Then
        ElseNode = ParseIf(True)
        If ElseNode = 0& Then Exit Function
        SyntaxTree.SetChildC Node, ElseNode
        ParseIf = Node
        Exit Function
    End If
    If AtKeyword(Keywords.KeywordElse) Then
        ' Statements may follow Else on its own line.
        Advance
        SyntaxTree.SetChildC Node, ParseStatements()
    End If
    If AtKeyword(Keywords.KeywordEnd) And KeywordAhead(1&, Keywords.KeywordIf) Then
        Advance
        Advance
        If EndStatement() Then ParseIf = Node
    Else
        ReportHere CodeBlock, "Block If without End If"
        SkipLine
    End If
End Function

Private Function ParseFor() As Long
    Dim Node As Long
    Dim Counter As Long
    ParseFor = 0&
    Node = SyntaxTree.NewNode(SyntaxTree.NodeFor, Current)
    Advance
    If AtKeyword(Keywords.KeywordEach) Then
        NotSupported "For Each"
        Exit Function
    End If
    If Tokens.TokenKind(Current) <> Tokens.TokenName Then
        Expected "identifier"
        Exit Function
    End If
    Counter = SyntaxTree.NewNode(SyntaxTree.NodeName, Current)
    SyntaxTree.SetChildA Node, Counter
    Advance
    If Not AtOperator(Tokens.OperatorEqual) Then
        Expected "="
        Exit Function
    End If
    Advance
    SyntaxTree.SetChildB Node, ParseExpression()
    If SyntaxTree.ChildB(Node) = 0& Then Exit Function
    If Not AtKeyword(Keywords.KeywordTo) Then
        Expected "To"
        Exit Function
    End If
    Advance
    SyntaxTree.SetChildC Node, ParseExpression()
    If SyntaxTree.ChildC(Node) = 0& Then Exit Function
    If AtKeyword(Keywords.KeywordStep) Then
        Advance
        SyntaxTree.SetChildD Node, ParseExpression()
        If SyntaxTree.ChildD(Node) = 0& Then Exit Function
    End If
    If Not EndStatement() Then Exit Function
    SyntaxTree.SetChildE Node, ParseStatements()
    If Not AtKeyword(Keywords.KeywordNext) Then
        ReportHere CodeBlock, "For without Next"
        SkipLine
        Exit Function
    End If
    Advance
    If Tokens.TokenKind(Current) = Tokens.TokenName Then
        If TextTools.AsciiLower(Tokens.TokenNameText(Current)) <> TextTools.AsciiLower(Tokens.TokenNameText(SyntaxTree.TokenOf(Counter))) Then
            ReportHere CodeBlock, "Invalid Next control variable reference"
            SkipLine
            Exit Function
        End If
        Advance
        If AtOperator(Tokens.OperatorComma) Then
            NotSupported "Next with several counters"
            Exit Function
        End If
    End If
    If EndStatement() Then ParseFor = Node
End Function

Private Function ParseDo() As Long
    Dim Node As Long
    ParseDo = 0&
    Node = SyntaxTree.NewNode(SyntaxTree.NodeDo, Current)
    Advance
    SyntaxTree.SetValue Node, SyntaxTree.DoTestNone
    If AtKeyword(Keywords.KeywordWhile) Or AtKeyword(Keywords.KeywordUntil) Then
        If AtKeyword(Keywords.KeywordWhile) Then SyntaxTree.SetValue Node, SyntaxTree.DoTestWhileFirst Else SyntaxTree.SetValue Node, SyntaxTree.DoTestUntilFirst
        Advance
        SyntaxTree.SetChildA Node, ParseExpression()
        If SyntaxTree.ChildA(Node) = 0& Then Exit Function
    End If
    If Not EndStatement() Then Exit Function
    SyntaxTree.SetChildB Node, ParseStatements()
    If Not AtKeyword(Keywords.KeywordLoop) Then
        ReportHere CodeBlock, "Do without Loop"
        SkipLine
        Exit Function
    End If
    Advance
    If AtKeyword(Keywords.KeywordWhile) Or AtKeyword(Keywords.KeywordUntil) Then
        If SyntaxTree.ValueOf(Node) <> SyntaxTree.DoTestNone Then
            ReportHere CodeSyntax, "Syntax error"
            SkipLine
            Exit Function
        End If
        If AtKeyword(Keywords.KeywordWhile) Then SyntaxTree.SetValue Node, SyntaxTree.DoTestWhileLast Else SyntaxTree.SetValue Node, SyntaxTree.DoTestUntilLast
        Advance
        SyntaxTree.SetChildA Node, ParseExpression()
        If SyntaxTree.ChildA(Node) = 0& Then Exit Function
    End If
    If EndStatement() Then ParseDo = Node
End Function

Private Function ParseWhile() As Long
    Dim Node As Long
    ParseWhile = 0&
    Node = SyntaxTree.NewNode(SyntaxTree.NodeWhile, Current)
    Advance
    SyntaxTree.SetChildA Node, ParseExpression()
    If SyntaxTree.ChildA(Node) = 0& Then Exit Function
    If Not EndStatement() Then Exit Function
    SyntaxTree.SetChildB Node, ParseStatements()
    If Not AtKeyword(Keywords.KeywordWend) Then
        ReportHere CodeBlock, "While without Wend"
        SkipLine
        Exit Function
    End If
    Advance
    If EndStatement() Then ParseWhile = Node
End Function

Private Function ParseExit() As Long
    Dim Node As Long
    ParseExit = 0&
    Node = SyntaxTree.NewNode(SyntaxTree.NodeExit, Current)
    Advance
    If Tokens.TokenKind(Current) = Tokens.TokenKeyword Then
        Select Case Tokens.TokenValue(Current)
        Case Keywords.KeywordFor, Keywords.KeywordDo, Keywords.KeywordSub, Keywords.KeywordFunction, Keywords.KeywordLoop
            SyntaxTree.SetValue Node, Tokens.TokenValue(Current)
            Advance
            If EndStatement() Then ParseExit = Node
            Exit Function
        Case Keywords.KeywordProperty
            NotSupported "Exit Property"
            Exit Function
        End Select
    End If
    Expected "Do or For or Function or Loop or Property or Sub"
End Function

' ---- expressions ----

Public Function ParseExpression() As Long
    ParseExpression = ParseImp()
End Function

Private Function Binary(ByVal Operator As Long, ByVal Token As Long, ByVal Left As Long, ByVal Right As Long) As Long
    Dim Node As Long
    Node = SyntaxTree.NewNode(SyntaxTree.NodeBinary, Token)
    SyntaxTree.SetValue Node, Operator
    SyntaxTree.SetChildA Node, Left
    SyntaxTree.SetChildB Node, Right
    Binary = Node
End Function

Private Function ParseImp() As Long
    Dim Left As Long
    Dim Right As Long
    Dim Token As Long
    Left = ParseEqv()
    Do While Left <> 0& And AtKeyword(Keywords.KeywordImp)
        Token = Current
        Advance
        Right = ParseEqv()
        If Right = 0& Then Left = 0& Else Left = Binary(SyntaxTree.BinaryImp, Token, Left, Right)
    Loop
    ParseImp = Left
End Function

Private Function ParseEqv() As Long
    Dim Left As Long
    Dim Right As Long
    Dim Token As Long
    Left = ParseXor()
    Do While Left <> 0& And AtKeyword(Keywords.KeywordEqv)
        Token = Current
        Advance
        Right = ParseXor()
        If Right = 0& Then Left = 0& Else Left = Binary(SyntaxTree.BinaryEqv, Token, Left, Right)
    Loop
    ParseEqv = Left
End Function

Private Function ParseXor() As Long
    Dim Left As Long
    Dim Right As Long
    Dim Token As Long
    Left = ParseOr()
    Do While Left <> 0& And AtKeyword(Keywords.KeywordXor)
        Token = Current
        Advance
        Right = ParseOr()
        If Right = 0& Then Left = 0& Else Left = Binary(SyntaxTree.BinaryXor, Token, Left, Right)
    Loop
    ParseXor = Left
End Function

Private Function ParseOr() As Long
    Dim Left As Long
    Dim Right As Long
    Dim Token As Long
    Left = ParseAnd()
    Do While Left <> 0& And AtKeyword(Keywords.KeywordOr)
        Token = Current
        Advance
        Right = ParseAnd()
        If Right = 0& Then Left = 0& Else Left = Binary(SyntaxTree.BinaryOr, Token, Left, Right)
    Loop
    ParseOr = Left
End Function

Private Function ParseAnd() As Long
    Dim Left As Long
    Dim Right As Long
    Dim Token As Long
    Left = ParseNot()
    Do While Left <> 0& And AtKeyword(Keywords.KeywordAnd)
        Token = Current
        Advance
        Right = ParseNot()
        If Right = 0& Then Left = 0& Else Left = Binary(SyntaxTree.BinaryAnd, Token, Left, Right)
    Loop
    ParseAnd = Left
End Function

Private Function ParseNot() As Long
    Dim Node As Long
    Dim Operand As Long
    If AtKeyword(Keywords.KeywordNot) Then
        Node = SyntaxTree.NewNode(SyntaxTree.NodeUnary, Current)
        SyntaxTree.SetValue Node, SyntaxTree.UnaryNot
        Advance
        Operand = ParseNot()
        If Operand = 0& Then
            ParseNot = 0&
        Else
            SyntaxTree.SetChildA Node, Operand
            ParseNot = Node
        End If
    Else
        ParseNot = ParseComparison()
    End If
End Function

Private Function ParseComparison() As Long
    Dim Left As Long
    Dim Right As Long
    Dim Token As Long
    Dim Operator As Long
    Left = ParseConcatenation()
    Do While Left <> 0&
        Operator = 0&
        If Tokens.TokenKind(Current) = Tokens.TokenOperator Then
            Select Case Tokens.TokenValue(Current)
            Case Tokens.OperatorEqual: Operator = SyntaxTree.BinaryEqual
            Case Tokens.OperatorNotEqual: Operator = SyntaxTree.BinaryNotEqual
            Case Tokens.OperatorLess: Operator = SyntaxTree.BinaryLess
            Case Tokens.OperatorLessEqual: Operator = SyntaxTree.BinaryLessEqual
            Case Tokens.OperatorGreater: Operator = SyntaxTree.BinaryGreater
            Case Tokens.OperatorGreaterEqual: Operator = SyntaxTree.BinaryGreaterEqual
            End Select
        ElseIf AtKeyword(Keywords.KeywordLike) Then
            Operator = SyntaxTree.BinaryLike
        ElseIf AtKeyword(Keywords.KeywordIs) Then
            Operator = SyntaxTree.BinaryIs
        End If
        If Operator = 0& Then Exit Do
        Token = Current
        Advance
        Right = ParseConcatenation()
        If Right = 0& Then Left = 0& Else Left = Binary(Operator, Token, Left, Right)
    Loop
    ParseComparison = Left
End Function

Private Function ParseConcatenation() As Long
    Dim Left As Long
    Dim Right As Long
    Dim Token As Long
    Left = ParseAdditive()
    Do While Left <> 0& And AtOperator(Tokens.OperatorAmpersand)
        Token = Current
        Advance
        Right = ParseAdditive()
        If Right = 0& Then Left = 0& Else Left = Binary(SyntaxTree.BinaryConcatenate, Token, Left, Right)
    Loop
    ParseConcatenation = Left
End Function

Private Function ParseAdditive() As Long
    Dim Left As Long
    Dim Right As Long
    Dim Token As Long
    Dim Operator As Long
    Left = ParseModulo()
    Do While Left <> 0&
        If AtOperator(Tokens.OperatorPlus) Then
            Operator = SyntaxTree.BinaryAdd
        ElseIf AtOperator(Tokens.OperatorMinus) Then
            Operator = SyntaxTree.BinarySubtract
        Else
            Exit Do
        End If
        Token = Current
        Advance
        Right = ParseModulo()
        If Right = 0& Then Left = 0& Else Left = Binary(Operator, Token, Left, Right)
    Loop
    ParseAdditive = Left
End Function

Private Function ParseModulo() As Long
    Dim Left As Long
    Dim Right As Long
    Dim Token As Long
    Left = ParseIntegerDivision()
    Do While Left <> 0& And AtKeyword(Keywords.KeywordMod)
        Token = Current
        Advance
        Right = ParseIntegerDivision()
        If Right = 0& Then Left = 0& Else Left = Binary(SyntaxTree.BinaryModulo, Token, Left, Right)
    Loop
    ParseModulo = Left
End Function

Private Function ParseIntegerDivision() As Long
    Dim Left As Long
    Dim Right As Long
    Dim Token As Long
    Left = ParseMultiplicative()
    Do While Left <> 0& And AtOperator(Tokens.OperatorBackslash)
        Token = Current
        Advance
        Right = ParseMultiplicative()
        If Right = 0& Then Left = 0& Else Left = Binary(SyntaxTree.BinaryIntegerDivide, Token, Left, Right)
    Loop
    ParseIntegerDivision = Left
End Function

Private Function ParseMultiplicative() As Long
    Dim Left As Long
    Dim Right As Long
    Dim Token As Long
    Dim Operator As Long
    Left = ParseNegation()
    Do While Left <> 0&
        If AtOperator(Tokens.OperatorStar) Then
            Operator = SyntaxTree.BinaryMultiply
        ElseIf AtOperator(Tokens.OperatorSlash) Then
            Operator = SyntaxTree.BinaryDivide
        Else
            Exit Do
        End If
        Token = Current
        Advance
        Right = ParseNegation()
        If Right = 0& Then Left = 0& Else Left = Binary(Operator, Token, Left, Right)
    Loop
    ParseMultiplicative = Left
End Function

' Unary minus binds less tightly than ^ (-2 ^ 2 is -4), as in VB6.
Private Function ParseNegation() As Long
    Dim Node As Long
    Dim Operand As Long
    Dim Operator As Long
    If AtOperator(Tokens.OperatorMinus) Or AtOperator(Tokens.OperatorPlus) Then
        If AtOperator(Tokens.OperatorMinus) Then Operator = SyntaxTree.UnaryNegate Else Operator = SyntaxTree.UnaryPlus
        Node = SyntaxTree.NewNode(SyntaxTree.NodeUnary, Current)
        SyntaxTree.SetValue Node, Operator
        Advance
        Operand = ParseNegation()
        If Operand = 0& Then
            ParseNegation = 0&
        Else
            SyntaxTree.SetChildA Node, Operand
            ParseNegation = Node
        End If
    Else
        ParseNegation = ParsePower()
    End If
End Function

Private Function ParsePower() As Long
    Dim Left As Long
    Dim Right As Long
    Dim Token As Long
    Left = ParsePostfix()
    Do While Left <> 0& And AtOperator(Tokens.OperatorCaret)
        Token = Current
        Advance
        If AtOperator(Tokens.OperatorMinus) Or AtOperator(Tokens.OperatorPlus) Then
            Right = ParseNegation()
        Else
            Right = ParsePostfix()
        End If
        If Right = 0& Then Left = 0& Else Left = Binary(SyntaxTree.BinaryPower, Token, Left, Right)
    Loop
    ParsePower = Left
End Function

' A primary followed by any number of (arguments) and .name.
Private Function ParsePostfix() As Long
    Dim Node As Long
    Dim Applied As Long
    Dim Dotted As Long
    Node = ParsePrimary()
    Do While Node <> 0&
        If AtOperator(Tokens.OperatorOpen) Then
            Applied = SyntaxTree.NewNode(SyntaxTree.NodeApply, SyntaxTree.TokenOf(Node))
            SyntaxTree.SetChildA Applied, Node
            Advance
            If AtOperator(Tokens.OperatorClose) Then
                Advance
            Else
                SyntaxTree.SetChildB Applied, ParseArgumentList()
                If SyntaxTree.ChildB(Applied) = 0& Then
                    ParsePostfix = 0&
                    Exit Function
                End If
                If Not AtOperator(Tokens.OperatorClose) Then
                    Expected ")"
                    ParsePostfix = 0&
                    Exit Function
                End If
                Advance
            End If
            Node = Applied
        ElseIf AtOperator(Tokens.OperatorDot) Then
            Advance
            If Tokens.TokenKind(Current) <> Tokens.TokenName And Tokens.TokenKind(Current) <> Tokens.TokenKeyword Then
                Expected "identifier"
                ParsePostfix = 0&
                Exit Function
            End If
            Dotted = SyntaxTree.NewNode(SyntaxTree.NodeDot, Current)
            SyntaxTree.SetChildA Dotted, Node
            Advance
            Node = Dotted
        ElseIf AtOperator(Tokens.OperatorBang) Then
            NotSupported "The ! operator"
            ParsePostfix = 0&
            Exit Function
        Else
            Exit Do
        End If
    Loop
    ParsePostfix = Node
End Function

Private Function ParsePrimary() As Long
    Dim Node As Long
    Dim Inner As Long
    ParsePrimary = 0&
    Select Case Tokens.TokenKind(Current)
    Case Tokens.TokenNumber
        ParsePrimary = SyntaxTree.NewNode(SyntaxTree.NodeNumber, Current)
        Advance
    Case Tokens.TokenText
        ParsePrimary = SyntaxTree.NewNode(SyntaxTree.NodeText, Current)
        Advance
    Case Tokens.TokenName
        ParsePrimary = SyntaxTree.NewNode(SyntaxTree.NodeName, Current)
        Advance
    Case Tokens.TokenKeyword
        Select Case Tokens.TokenValue(Current)
        Case Keywords.KeywordNot
            ParsePrimary = ParseNot()
        Case Keywords.KeywordTrue, Keywords.KeywordFalse
            Node = SyntaxTree.NewNode(SyntaxTree.NodeBoolean, Current)
            If Tokens.TokenValue(Current) = Keywords.KeywordTrue Then SyntaxTree.SetValue Node, -1& Else SyntaxTree.SetValue Node, 0&
            Advance
            ParsePrimary = Node
        Case Keywords.KeywordNothing: NotSupported "Nothing"
        Case Keywords.KeywordNew: NotSupported "New"
        Case Keywords.KeywordTypeOf: NotSupported "TypeOf"
        Case Keywords.KeywordEmpty: NotSupported "Empty"
        Case Keywords.KeywordNull: NotSupported "Null"
        Case Keywords.KeywordString, Keywords.KeywordDate, Keywords.KeywordError
            NotSupported "The function " & Tokens.TokenSpelling(Current)
        Case Else
            Expected "expression"
        End Select
    Case Tokens.TokenOperator
        If Tokens.TokenValue(Current) = Tokens.OperatorOpen Then
            Node = SyntaxTree.NewNode(SyntaxTree.NodeParenthesis, Current)
            Advance
            Inner = ParseExpression()
            If Inner = 0& Then Exit Function
            If Not AtOperator(Tokens.OperatorClose) Then
                Expected ")"
                Exit Function
            End If
            Advance
            SyntaxTree.SetChildA Node, Inner
            ParsePrimary = Node
        ElseIf Tokens.TokenValue(Current) = Tokens.OperatorHash Then
            NotSupported "A date literal"
        ElseIf Tokens.TokenValue(Current) = Tokens.OperatorDot Then
            NotSupported "With"
        Else
            Expected "expression"
        End If
    Case Tokens.TokenInvalid
        ReportHere CodeSyntax, "Invalid character"
        SkipLine
    Case Else
        Expected "expression"
    End Select
End Function
