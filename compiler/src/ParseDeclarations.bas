Attribute VB_Name = "ParseDeclarations"
' P4, Parse (Target-Design 6.4): the entry for one file's parse (a work item of
' the job JobParseFiles), the file's items, procedures and declarations
' (lang-doc/grammar/language.ebnf). Each work item writes only its own file's
' tree and faults; ReportParseProblems adds the faults to the diagnostics
' after the job.
'
' Shared source: this module keeps to the profile of Target-Design 5.7.
Option Explicit

' One file's faults.
Private Type ProblemList
    Items() As ParseProblem
    Count As Long
End Type

Private FileProblems() As ProblemList
Private ProblemFileTotal As Long

' Makes room for the trees and faults of FileCount files, before the job.
Public Sub PrepareParse(ByVal FileCount As Long)
    SyntaxTree.PrepareTrees FileCount
    Erase FileProblems
    ProblemFileTotal = FileCount
    If FileCount > 0 Then ReDim FileProblems(0 To FileCount - 1)
End Sub

' Parses file File (its tokens from P3) into its tree.
Public Sub ParseFile(ByVal File As Long)
    Dim State As ParseState
    Dim Mark As Long
    StartParse State, File
    Mark = MarkChildren(State)
    If AtKeyword(State, KeywordVersion) Then Call ParseHeader(State)
    Do
        PassSeparators State
        If CurrentKind(State) = 0 Then Exit Do
        Call ParseModuleItem(State)
        If Not AtStatementEnd(State) And ClosingAt(State) = 0 Then Call ErrorRestOfLine(State, CodeExpected, "end of statement")
    Loop
    State.Tree.Root = FinishNodeTo(State, NodeModule, 0, 0, State.TokenCount - 1, Mark)
    SyntaxTree.StoreTree File, State.Tree
    FileProblems(File).Items = State.Problems
    FileProblems(File).Count = State.ProblemCount
End Sub

' Adds every file's parse faults to the diagnostics, in file order.
Public Sub ReportParseProblems()
    Dim File As Long
    Dim Index As Long
    For File = 0 To ProblemFileTotal - 1
        For Index = 0 To FileProblems(File).Count - 1
            Diagnostics.AddError FileProblems(File).Items(Index).Code, File, FileProblems(File).Items(Index).Start, _
                FileProblems(File).Items(Index).Length, FileProblems(File).Items(Index).What
        Next
    Next
End Sub

' Parses a class or form file's head: the VERSION line, and the BEGIN ... END
' block when one follows (blocks inside it nest).
Private Function ParseHeader(State As ParseState) As Long
    Dim First As Long
    Dim Mark As Long
    Dim Depth As Long
    First = State.Position
    Mark = MarkChildren(State)
    Do While Not AtLineEnd(State)
        Advance State
    Loop
    PassSeparators State
    If AtKeyword(State, KeywordBegin) Then
        Do
            If CurrentKind(State) = 0 Then Exit Do
            If AtKeyword(State, KeywordBegin) Then
                Depth = Depth + 1
            ElseIf AtKeyword(State, KeywordEnd) And (KindAhead(State, 1) = TokenLineEnd Or KindAhead(State, 1) = 0) Then
                Depth = Depth - 1
            End If
            Do While Not AtLineEnd(State)
                Advance State
            Loop
            If Depth = 0 Then Exit Do
            PassSeparators State
        Loop
    End If
    ParseHeader = FinishNode(State, NodeHeader, 0, First, Mark)
End Function

' Parses one item of the module: a declaration, an option or a procedure.
Private Function ParseModuleItem(State As ParseState) As Long
    Dim Ahead As Long
    Select Case CurrentKeyword(State)
    Case KeywordAttribute
        ParseModuleItem = ParseAttribute(State)
    Case KeywordOption
        ParseModuleItem = ParseOption(State)
    Case KeywordDefBool, KeywordDefByte, KeywordDefCur, KeywordDefDate, KeywordDefDbl, KeywordDefDec, KeywordDefInt, _
         KeywordDefLng, KeywordDefObj, KeywordDefSng, KeywordDefStr, KeywordDefVar
        ParseModuleItem = ParseDefType(State)
    Case KeywordImplements
        ParseModuleItem = ParseImplements(State)
    Case KeywordSub, KeywordFunction, KeywordProperty
        ParseModuleItem = ParseProcedure(State)
    Case KeywordDim
        ParseModuleItem = ParseVariables(State)
    Case KeywordConst
        ParseModuleItem = ParseConst(State)
    Case KeywordType
        ParseModuleItem = ParseTypeBlock(State)
    Case KeywordEnum
        ParseModuleItem = ParseEnumBlock(State)
    Case KeywordDeclare
        ParseModuleItem = ParseDeclare(State)
    Case KeywordEvent
        ParseModuleItem = ParseEvent(State)
    Case KeywordAsm, KeywordIntrinsic
        Select Case KeywordAhead(State, 1)
        Case KeywordSub, KeywordFunction
            ParseModuleItem = ParseProcedure(State)
        Case Else
            ParseModuleItem = ErrorRestOfLine(State, CodeInvalidOutsideProcedure)
        End Select
    Case KeywordNative
        If KeywordAhead(State, 1) = KeywordType Then
            ParseModuleItem = ParseNativeType(State)
        Else
            ParseModuleItem = ErrorRestOfLine(State, CodeInvalidOutsideProcedure)
        End If
    Case KeywordPublic, KeywordPrivate, KeywordFriend, KeywordGlobal, KeywordStatic
        Ahead = KeywordAhead(State, 1)
        If Ahead = KeywordStatic And CurrentKeyword(State) <> KeywordStatic Then Ahead = KeywordAhead(State, 2)
        If Ahead = KeywordNative And KeywordAhead(State, 2) <> KeywordType Then Ahead = KeywordNone
        Select Case Ahead
        Case KeywordSub, KeywordFunction, KeywordProperty, KeywordAsm, KeywordIntrinsic
            ParseModuleItem = ParseProcedure(State)
        Case KeywordNative
            ParseModuleItem = ParseNativeType(State)
        Case KeywordConst
            ParseModuleItem = ParseConst(State)
        Case KeywordType
            ParseModuleItem = ParseTypeBlock(State)
        Case KeywordEnum
            ParseModuleItem = ParseEnumBlock(State)
        Case KeywordDeclare
            ParseModuleItem = ParseDeclare(State)
        Case KeywordEvent
            ParseModuleItem = ParseEvent(State)
        Case Else
            If CurrentKeyword(State) = KeywordStatic Then
                ParseModuleItem = ErrorRestOfLine(State, CodeInvalidOutsideProcedure)
            Else
                ParseModuleItem = ParseVariables(State)
            End If
        End Select
    Case Else
        ParseModuleItem = ErrorRestOfLine(State, CodeInvalidOutsideProcedure)
    End Select
End Function

' Takes Public, Private, Friend or Global when it stands at the cursor and
' returns its VisibilityKind.
Private Function TakeVisibility(State As ParseState) As Long
    Select Case CurrentKeyword(State)
    Case KeywordPublic
        TakeVisibility = VisibilityPublic
    Case KeywordPrivate
        TakeVisibility = VisibilityPrivate
    Case KeywordFriend
        TakeVisibility = VisibilityFriend
    Case KeywordGlobal
        TakeVisibility = VisibilityGlobal
    Case Else
        Exit Function
    End Select
    Advance State
End Function

' Parses Attribute name = value { , value }.
Public Function ParseAttribute(State As ParseState) As Long
    Dim First As Long
    Dim Mark As Long
    First = State.Position
    Mark = MarkChildren(State)
    Advance State
    Call ParseTypeName(State)
    Call ExpectKind(State, TokenEqual, "=")
    Do
        Call ParseExpression(State)
        If CurrentKind(State) <> TokenComma Then Exit Do
        Advance State
    Loop
    ParseAttribute = FinishNode(State, NodeAttribute, 0, First, Mark)
End Function

' Parses Option Explicit, Option Base n, Option Compare Binary | Text and
' Option Private Module.
Private Function ParseOption(State As ParseState) As Long
    Dim First As Long
    Dim Mark As Long
    Dim Flags As Long
    First = State.Position
    Mark = MarkChildren(State)
    Advance State
    Flags = CurrentKeyword(State)
    Select Case Flags
    Case KeywordExplicit
        Advance State
        PushNone State
    Case KeywordBase
        Advance State
        If CurrentKind(State) = TokenNumber Then
            Call TakeLeaf(State, NodeLiteral, 0)
        Else
            AddProblemHere State, CodeExpected, "0 or 1"
            Call EmptyNode(State, NodeError)
        End If
    Case KeywordCompare
        Advance State
        If AtKeyword(State, KeywordBinary) Or AtKeyword(State, KeywordText) Then
            Call TakeLeaf(State, NodeName, 0)
        Else
            AddProblemHere State, CodeExpected, "Binary or Text"
            Call EmptyNode(State, NodeError)
        End If
    Case KeywordPrivate
        Advance State
        Call ExpectKeyword(State, KeywordModule, "Module")
        PushNone State
    Case Else
        Flags = 0
        AddProblemHere State, CodeExpected, "Explicit, Base, Compare or Private"
        PushNone State
    End Select
    ParseOption = FinishNode(State, NodeOption, Flags, First, Mark)
End Function

' Parses DefInt and the others: letter [- letter] { , ... }.
Private Function ParseDefType(State As ParseState) As Long
    Dim First As Long
    Dim Mark As Long
    Dim Flags As Long
    Dim RangeFirst As Long
    Dim RangeMark As Long
    First = State.Position
    Mark = MarkChildren(State)
    Flags = CurrentKeyword(State)
    Advance State
    Do
        RangeFirst = State.Position
        RangeMark = MarkChildren(State)
        Call ExpectKind(State, TokenWord, "letter")
        If CurrentKind(State) = TokenMinus Then
            Advance State
            Call ExpectKind(State, TokenWord, "letter")
        End If
        Call FinishNode(State, NodeLetterRange, 0, RangeFirst, RangeMark)
        If CurrentKind(State) <> TokenComma Then Exit Do
        Advance State
    Loop
    ParseDefType = FinishNode(State, NodeDefType, Flags, First, Mark)
End Function

' Parses Implements name.
Private Function ParseImplements(State As ParseState) As Long
    Dim First As Long
    Dim Mark As Long
    First = State.Position
    Mark = MarkChildren(State)
    Advance State
    Call ParseTypeName(State)
    ParseImplements = FinishNode(State, NodeImplements, 0, First, Mark)
End Function

' Parses a Sub, Function or Property with its body and End line.
Private Function ParseProcedure(State As ParseState) As Long
    Dim First As Long
    Dim Mark As Long
    Dim Flags As Long
    Dim Kind As Long
    Dim EndWord As Long
    Dim BodyFirst As Long
    Dim BodyMark As Long
    First = State.Position
    Mark = MarkChildren(State)
    Flags = TakeVisibility(State) * VisibilityUnit
    If AtKeyword(State, KeywordStatic) Then
        Advance State
        Flags = Flags + ProcedureStatic
    End If
    If AtKeyword(State, KeywordAsm) Then
        Advance State
        Flags = Flags + ProcedureAsm
    ElseIf AtKeyword(State, KeywordIntrinsic) Then
        Advance State
        Flags = Flags + ProcedureIntrinsic
    End If
    EndWord = CurrentKeyword(State)
    Select Case EndWord
    Case KeywordConvert
        Kind = ProcedureConvert
        Advance State
    Case KeywordSub
        Kind = ProcedureSub
        Advance State
    Case KeywordFunction
        Kind = ProcedureFunction
        Advance State
    Case KeywordProperty
        Advance State
        Select Case CurrentKeyword(State)
        Case KeywordGet
            Kind = ProcedureGet
        Case KeywordLet
            Kind = ProcedureLet
        Case KeywordSet
            Kind = ProcedureSet
        End Select
        If Kind = 0 Then
            AddProblemHere State, CodeExpected, "Get or Let or Set"
            Kind = ProcedureGet
        Else
            Advance State
        End If
    End Select
    Call ParseNameLeaf(State)
    If CurrentKind(State) = TokenOpenParen Then
        Call ParseParameters(State)
    Else
        PushNone State
    End If
    ParseOptionalAsType State
    BodyFirst = State.Position
    BodyMark = MarkChildren(State)
    If Not AtStatementEnd(State) Then Call ErrorRestOfLine(State, CodeExpected, "end of statement")
    If (Flags And (ProcedureAsm + ProcedureIntrinsic)) <> 0 Then
        Call ParseBodyOfAttributes(State, (Flags And ProcedureAsm) <> 0, BodyFirst, BodyMark)
    Else
        Call ParseBlockFrom(State, CloseEndProcedure, BodyFirst, BodyMark)
    End If
    If ClosingAt(State) = CloseEndProcedure Then
        Advance State
        If CurrentKeyword(State) <> EndWord Then AddProblemHere State, CodeExpected, "End " & Keywords.KeywordSpelling(EndWord)
        Advance State
    Else
        AddProblemAtToken State, CodeExpected, First, "End " & Keywords.KeywordSpelling(EndWord)
    End If
    ParseProcedure = FinishNode(State, NodeProcedure, Flags + Kind, First, Mark)
End Function

' Parses the body of an Intrinsic procedure (Attribute lines only) or of an
' Asm procedure (Attribute lines, then its assembly as one AsmText token),
' up to its End line.
Private Function ParseBodyOfAttributes(State As ParseState, ByVal IsAsm As Boolean, ByVal First As Long, ByVal Mark As Long) As Long
    Dim Closing As Long
    Do
        PassSeparators State
        If CurrentKind(State) = 0 Then Exit Do
        Closing = ClosingAt(State)
        If Closing = CloseEndProcedure Or Closing = CloseProcedureStart Then Exit Do
        If AtKeyword(State, KeywordAttribute) Then
            Call ParseAttribute(State)
            If Not AtStatementEnd(State) Then Call ErrorRestOfLine(State, CodeExpected, "end of statement")
        ElseIf IsAsm And CurrentKind(State) = TokenAsmText Then
            Call TakeLeaf(State, NodeAsmText, 0)
        Else
            Call ErrorRestOfLine(State, CodeOnlyAttributes)
        End If
    Loop
    ParseBodyOfAttributes = FinishNode(State, NodeBlock, 0, First, Mark)
End Function

' Parses [visibility] Native Type name, its items and End Type (spec 3.5).
Private Function ParseNativeType(State As ParseState) As Long
    Dim First As Long
    Dim Mark As Long
    Dim Flags As Long
    Dim Closed As Boolean
    Dim Ahead As Long
    First = State.Position
    Mark = MarkChildren(State)
    If Not AtKeyword(State, KeywordNative) Then
        Flags = CurrentKeyword(State)
        Advance State
    End If
    Advance State
    Advance State
    Call ParseNameLeaf(State)
    Do
        PassSeparators State
        If CurrentKind(State) = 0 Then Exit Do
        If AtKeyword(State, KeywordEnd) And KeywordAhead(State, 1) = KeywordType Then
            Advance State
            Advance State
            Closed = True
            Exit Do
        End If
        Ahead = CurrentKeyword(State)
        Select Case Ahead
        Case KeywordPublic, KeywordPrivate, KeywordFriend
            Ahead = KeywordAhead(State, 1)
            If Ahead = KeywordStatic Then Ahead = KeywordAhead(State, 2)
        End Select
        Select Case Ahead
        Case KeywordOption
            Call ParseNativeOption(State)
        Case KeywordAttribute
            Call ParseAttribute(State)
        Case KeywordLiteral
            Call ParseLiteralBlock(State)
        Case KeywordOperator
            Call ParseOperator(State)
        Case KeywordSub, KeywordFunction, KeywordProperty, KeywordConvert, KeywordStatic, KeywordAsm, KeywordIntrinsic
            Call ParseProcedure(State)
        Case Else
            If CurrentKind(State) <> TokenWord Then
                Call ErrorRestOfLine(State, CodeSyntaxError)
            Else
                Call ParseField(State)
            End If
        End Select
        If Not AtStatementEnd(State) And ClosingAt(State) = 0 Then Call ErrorRestOfLine(State, CodeExpected, "end of statement")
    Loop
    If Not Closed Then AddProblemAtToken State, CodeExpected, First, "End Type"
    ParseNativeType = FinishNode(State, NodeNativeType, Flags, First, Mark)
End Function

' Parses Option Set | Element | Align n | Bits n | Size n inside a Native Type.
Private Function ParseNativeOption(State As ParseState) As Long
    Dim First As Long
    Dim Mark As Long
    Dim Flags As Long
    First = State.Position
    Mark = MarkChildren(State)
    Advance State
    Flags = CurrentKeyword(State)
    Select Case Flags
    Case KeywordSet, KeywordElement
        Advance State
        PushNone State
    Case KeywordAlign, KeywordBits, KeywordSize
        Advance State
        If CurrentKind(State) = TokenNumber Then
            Call TakeLeaf(State, NodeLiteral, 0)
        Else
            AddProblemHere State, CodeExpected, "number"
            Call EmptyNode(State, NodeError)
        End If
    Case Else
        Flags = 0
        AddProblemHere State, CodeExpected, "Set, Element, Align, Bits or Size"
        PushNone State
    End Select
    ParseNativeOption = FinishNode(State, NodeNativeOption, Flags, First, Mark)
End Function

' Parses a field of a Native Type: [Public | Private] name [bounds] As type,
' as a Variables node of one variable.
Private Function ParseField(State As ParseState) As Long
    Dim First As Long
    Dim Mark As Long
    Dim Flags As Long
    Dim ItemFirst As Long
    Dim ItemMark As Long
    First = State.Position
    Mark = MarkChildren(State)
    If AtKeyword(State, KeywordPublic) Or AtKeyword(State, KeywordPrivate) Then
        Flags = CurrentKeyword(State)
        Advance State
    End If
    ItemFirst = State.Position
    ItemMark = MarkChildren(State)
    Call ParseNameLeaf(State)
    If CurrentKind(State) = TokenOpenParen Then
        Call ParseBounds(State)
    Else
        PushNone State
    End If
    If AtKeyword(State, KeywordAs) Then
        Call ParseAsType(State)
    Else
        AddProblemHere State, CodeExpected, "As"
        PushNone State
    End If
    Call FinishNode(State, NodeVariable, 0, ItemFirst, ItemMark)
    ParseField = FinishNode(State, NodeVariables, Flags, First, Mark)
End Function

' Parses [visibility] Operator symbol name(parameters) As type, its body and
' End Operator.
Private Function ParseOperator(State As ParseState) As Long
    Dim First As Long
    Dim Mark As Long
    Dim Flags As Long
    Dim BodyFirst As Long
    Dim BodyMark As Long
    First = State.Position
    Mark = MarkChildren(State)
    Flags = TakeVisibility(State) * VisibilityUnit
    Advance State
    Call ParseOperatorSymbol(State)
    Call ParseNameLeaf(State)
    If CurrentKind(State) = TokenOpenParen Then
        Call ParseParameters(State)
    Else
        AddProblemHere State, CodeExpected, "("
        PushNone State
    End If
    ParseOptionalAsType State
    BodyFirst = State.Position
    BodyMark = MarkChildren(State)
    If Not AtStatementEnd(State) Then Call ErrorRestOfLine(State, CodeExpected, "end of statement")
    Call ParseBlockFrom(State, CloseEndProcedure, BodyFirst, BodyMark)
    If ClosingAt(State) = CloseEndProcedure Then
        Advance State
        If Not AtKeyword(State, KeywordOperator) Then AddProblemHere State, CodeExpected, "End Operator"
        Advance State
    Else
        AddProblemAtToken State, CodeExpected, First, "End Operator"
    End If
    ParseOperator = FinishNode(State, NodeOperator, Flags, First, Mark)
End Function

' Parses the operator after Operator: + - * / \ Mod ^ & = <> < <= > >= Like Is
' And Or Xor Eqv Imp Not, and the compound &= and += (two tokens).
Private Function ParseOperatorSymbol(State As ParseState) As Long
    Dim First As Long
    Dim Mark As Long
    Dim Known As Boolean
    First = State.Position
    Mark = MarkChildren(State)
    Select Case CurrentKind(State)
    Case TokenPlus, TokenAmpersand
        Advance State
        ' &= and += are two tokens with no space between.
        If CurrentKind(State) = TokenEqual And TouchesPrevious(State) Then Advance State
        Known = True
    Case TokenMinus, TokenStar, TokenSlash, TokenBackslash, TokenCaret, TokenEqual, TokenNotEqual, TokenLess, _
         TokenLessEqual, TokenGreater, TokenGreaterEqual
        Advance State
        Known = True
    Case TokenWord
        Select Case CurrentKeyword(State)
        Case KeywordMod, KeywordLike, KeywordIs, KeywordAnd, KeywordOr, KeywordXor, KeywordEqv, KeywordImp, KeywordNot
            Advance State
            Known = True
        End Select
    End Select
    If Known Then
        ParseOperatorSymbol = FinishNode(State, NodeOperatorSymbol, 0, First, Mark)
    Else
        AddProblemHere State, CodeExpected, "operator"
        ParseOperatorSymbol = EmptyNode(State, NodeError)
    End If
End Function

' Parses Literal, its items (name As type = value) and End Literal.
Private Function ParseLiteralBlock(State As ParseState) As Long
    Dim First As Long
    Dim Mark As Long
    Dim ItemFirst As Long
    Dim ItemMark As Long
    Dim Closed As Boolean
    First = State.Position
    Mark = MarkChildren(State)
    Advance State
    Do
        PassSeparators State
        If CurrentKind(State) = 0 Then Exit Do
        If AtKeyword(State, KeywordEnd) And KeywordAhead(State, 1) = KeywordLiteral Then
            Advance State
            Advance State
            Closed = True
            Exit Do
        End If
        If CurrentKind(State) <> TokenWord Or KeywordAhead(State, 1) <> KeywordAs Then Exit Do
        ItemFirst = State.Position
        ItemMark = MarkChildren(State)
        Call TakeLeaf(State, NodeName, 0)
        Call ParseAsType(State)
        Call ExpectKind(State, TokenEqual, "=")
        Call ParseExpression(State)
        Call FinishNode(State, NodeLiteralItem, 0, ItemFirst, ItemMark)
        If Not AtStatementEnd(State) Then Call ErrorRestOfLine(State, CodeExpected, "end of statement")
    Loop
    If Not Closed Then AddProblemAtToken State, CodeExpected, First, "End Literal"
    ParseLiteralBlock = FinishNode(State, NodeLiteralBlock, 0, First, Mark)
End Function

' Parses ( [parameter { , parameter }] ).
Private Function ParseParameters(State As ParseState) As Long
    Dim First As Long
    Dim Mark As Long
    First = State.Position
    Mark = MarkChildren(State)
    Advance State
    If CurrentKind(State) <> TokenCloseParen Then
        Do
            Call ParseParameter(State)
            If CurrentKind(State) <> TokenComma Then Exit Do
            Advance State
        Loop
    End If
    Call ExpectKind(State, TokenCloseParen, ")")
    ParseParameters = FinishNode(State, NodeParameters, 0, First, Mark)
End Function

' Parses [Optional] [ByVal | ByRef] [ParamArray] name [()] [As type] [= default].
Private Function ParseParameter(State As ParseState) As Long
    Dim First As Long
    Dim Mark As Long
    Dim Flags As Long
    First = State.Position
    Mark = MarkChildren(State)
    If AtKeyword(State, KeywordOptional) Then
        Flags = Flags + ParameterOptional
        Advance State
    End If
    If AtKeyword(State, KeywordByVal) Then
        Flags = Flags + ParameterByVal
        Advance State
    ElseIf AtKeyword(State, KeywordByRef) Then
        Flags = Flags + ParameterByRef
        Advance State
    End If
    If AtKeyword(State, KeywordParamArray) Then
        Flags = Flags + ParameterParamArray
        Advance State
    End If
    Call ParseNameLeaf(State)
    If CurrentKind(State) = TokenOpenParen Then
        Advance State
        Call ExpectKind(State, TokenCloseParen, ")")
        Flags = Flags + ParameterArray
    End If
    ParseOptionalAsType State
    If CurrentKind(State) = TokenEqual Then
        Advance State
        Call ParseExpression(State)
    Else
        PushNone State
    End If
    ParseParameter = FinishNode(State, NodeParameter, Flags, First, Mark)
End Function

' Parses Dim, Static, Private, Public or Global [WithEvents] variables.
Public Function ParseVariables(State As ParseState) As Long
    Dim First As Long
    Dim Mark As Long
    Dim Flags As Long
    Dim ItemFirst As Long
    Dim ItemMark As Long
    First = State.Position
    Mark = MarkChildren(State)
    Flags = CurrentKeyword(State)
    Advance State
    If AtKeyword(State, KeywordWithEvents) Then
        Flags = Flags + DeclareWithEvents
        Advance State
    End If
    Do
        ItemFirst = State.Position
        ItemMark = MarkChildren(State)
        Call ParseNameLeaf(State)
        If CurrentKind(State) = TokenOpenParen Then
            Call ParseBounds(State)
        Else
            PushNone State
        End If
        ParseOptionalAsType State
        Call FinishNode(State, NodeVariable, 0, ItemFirst, ItemMark)
        If CurrentKind(State) <> TokenComma Then Exit Do
        Advance State
    Loop
    ParseVariables = FinishNode(State, NodeVariables, Flags, First, Mark)
End Function

' Parses [visibility] Const name [As type] = value { , ... }.
Public Function ParseConst(State As ParseState) As Long
    Dim First As Long
    Dim Mark As Long
    Dim Flags As Long
    Dim ItemFirst As Long
    Dim ItemMark As Long
    First = State.Position
    Mark = MarkChildren(State)
    If Not AtKeyword(State, KeywordConst) Then
        Flags = CurrentKeyword(State)
        Advance State
    End If
    Call ExpectKeyword(State, KeywordConst, "Const")
    Do
        ItemFirst = State.Position
        ItemMark = MarkChildren(State)
        Call ParseNameLeaf(State)
        ParseOptionalAsType State
        Call ExpectKind(State, TokenEqual, "=")
        Call ParseExpression(State)
        Call FinishNode(State, NodeConstItem, 0, ItemFirst, ItemMark)
        If CurrentKind(State) <> TokenComma Then Exit Do
        Advance State
    Loop
    ParseConst = FinishNode(State, NodeConst, Flags, First, Mark)
End Function

' Parses [visibility] Type name, its members (name [bounds] As type, any word as
' a name, S4) and End Type.
Private Function ParseTypeBlock(State As ParseState) As Long
    Dim First As Long
    Dim Mark As Long
    Dim Flags As Long
    Dim ItemFirst As Long
    Dim ItemMark As Long
    Dim Closed As Boolean
    First = State.Position
    Mark = MarkChildren(State)
    If Not AtKeyword(State, KeywordType) Then
        Flags = CurrentKeyword(State)
        Advance State
    End If
    Advance State
    Call ParseNameLeaf(State)
    Do
        PassSeparators State
        If CurrentKind(State) = 0 Then Exit Do
        If AtKeyword(State, KeywordEnd) And KeywordAhead(State, 1) = KeywordType Then
            Advance State
            Advance State
            Closed = True
            Exit Do
        End If
        ' A member line is a word followed by ( or As; anything else means the
        ' End Type line is missing.
        If CurrentKind(State) <> TokenWord Then Exit Do
        If KindAhead(State, 1) <> TokenOpenParen And KeywordAhead(State, 1) <> KeywordAs Then Exit Do
        ItemFirst = State.Position
        ItemMark = MarkChildren(State)
        Call TakeLeaf(State, NodeName, 0)
        If CurrentKind(State) = TokenOpenParen Then
            Call ParseBounds(State)
        Else
            PushNone State
        End If
        If AtKeyword(State, KeywordAs) Then
            Call ParseAsType(State)
        Else
            AddProblemHere State, CodeExpected, "As"
            PushNone State
        End If
        Call FinishNode(State, NodeVariable, 0, ItemFirst, ItemMark)
        If Not AtStatementEnd(State) And ClosingAt(State) = 0 Then Call ErrorRestOfLine(State, CodeExpected, "end of statement")
    Loop
    If Not Closed Then AddProblemAtToken State, CodeExpected, First, "End Type"
    ParseTypeBlock = FinishNode(State, NodeTypeBlock, Flags, First, Mark)
End Function

' Parses [visibility] Enum name, its members (name [= value]) and End Enum.
Private Function ParseEnumBlock(State As ParseState) As Long
    Dim First As Long
    Dim Mark As Long
    Dim Flags As Long
    Dim ItemFirst As Long
    Dim ItemMark As Long
    Dim Closed As Boolean
    First = State.Position
    Mark = MarkChildren(State)
    If Not AtKeyword(State, KeywordEnum) Then
        Flags = CurrentKeyword(State)
        Advance State
    End If
    Advance State
    Call ParseNameLeaf(State)
    Do
        PassSeparators State
        If CurrentKind(State) = 0 Then Exit Do
        If AtKeyword(State, KeywordEnd) And KeywordAhead(State, 1) = KeywordEnum Then
            Advance State
            Advance State
            Closed = True
            Exit Do
        End If
        ' A member line is a word alone or followed by =; anything else means
        ' the End Enum line is missing.
        If CurrentKind(State) <> TokenWord Then Exit Do
        Select Case KindAhead(State, 1)
        Case TokenEqual, TokenLineEnd, TokenColon, 0
        Case Else
            Exit Do
        End Select
        ItemFirst = State.Position
        ItemMark = MarkChildren(State)
        Call TakeLeaf(State, NodeName, 0)
        If CurrentKind(State) = TokenEqual Then
            Advance State
            Call ParseExpression(State)
        Else
            PushNone State
        End If
        Call FinishNode(State, NodeEnumMember, 0, ItemFirst, ItemMark)
    Loop
    If Not Closed Then AddProblemAtToken State, CodeExpected, First, "End Enum"
    ParseEnumBlock = FinishNode(State, NodeEnumBlock, Flags, First, Mark)
End Function

' Parses [visibility] Declare Sub | Function name Lib "dll" [Alias "name"]
' [(parameters)] [As type].
Private Function ParseDeclare(State As ParseState) As Long
    Dim First As Long
    Dim Mark As Long
    Dim Flags As Long
    First = State.Position
    Mark = MarkChildren(State)
    Flags = TakeVisibility(State) * VisibilityUnit
    Advance State
    If AtKeyword(State, KeywordFunction) Then
        Flags = Flags + ProcedureFunction
        Advance State
    Else
        Flags = Flags + ProcedureSub
        Call ExpectKeyword(State, KeywordSub, "Sub or Function")
    End If
    Call ParseNameLeaf(State)
    Call ExpectKeyword(State, KeywordLib, "Lib")
    Call ParseStringLeaf(State)
    If AtKeyword(State, KeywordAlias) Then
        Advance State
        Call ParseStringLeaf(State)
    Else
        PushNone State
    End If
    If CurrentKind(State) = TokenOpenParen Then
        Call ParseParameters(State)
    Else
        PushNone State
    End If
    ParseOptionalAsType State
    ParseDeclare = FinishNode(State, NodeDeclare, Flags, First, Mark)
End Function

' Parses a string literal leaf.
Private Function ParseStringLeaf(State As ParseState) As Long
    If CurrentKind(State) = TokenString Then
        ParseStringLeaf = TakeLeaf(State, NodeLiteral, 0)
    Else
        AddProblemHere State, CodeExpected, "string"
        ParseStringLeaf = EmptyNode(State, NodeError)
    End If
End Function

' Parses [Public] Event name [(parameters)].
Private Function ParseEvent(State As ParseState) As Long
    Dim First As Long
    Dim Mark As Long
    First = State.Position
    Mark = MarkChildren(State)
    Call TakeVisibility(State)
    Advance State
    Call ParseNameLeaf(State)
    If CurrentKind(State) = TokenOpenParen Then
        Call ParseParameters(State)
    Else
        PushNone State
    End If
    ParseEvent = FinishNode(State, NodeEvent, 0, First, Mark)
End Function
