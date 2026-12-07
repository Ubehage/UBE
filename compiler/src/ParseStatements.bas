Attribute VB_Name = "ParseStatements"
' P4's blocks and statements (Target-Design 6.4; lang-doc/grammar/language.ebnf).
'
' A block is the statements up to a line that closes it. A closing line that
' belongs to no open block is reported in VB6's words ("Next without For") and
' passed over. A block left open is closed where its procedure ends (End Sub,
' or the next procedure's first line) and reported at its opening line ("Block
' If without End If"). "Next j, i" closes the two innermost For loops.
'
' Shared source: this module keeps to the profile of Target-Design 5.7.
Option Explicit

' The lines that close blocks, as bits for ParseBlock's Accepts.
Public Const CloseEndIf As Long = 1
Public Const CloseElseIf As Long = 2
Public Const CloseElse As Long = 4
Public Const CloseCase As Long = 8
Public Const CloseEndSelect As Long = 16
Public Const CloseNext As Long = 32
Public Const CloseLoop As Long = 64
Public Const CloseWend As Long = 128
Public Const CloseEndWith As Long = 256
Public Const CloseEndProcedure As Long = 512
Public Const CloseProcedureStart As Long = 1024
Public Const CloseEndSyncLock As Long = 2048

' The closing line that starts at the current token, or 0.
Public Function ClosingAt(State As ParseState) As Long
    Select Case CurrentKeyword(State)
    Case KeywordEndIf
        ClosingAt = CloseEndIf
    Case KeywordElseIf
        ClosingAt = CloseElseIf
    Case KeywordElse
        ClosingAt = CloseElse
    Case KeywordCase
        ClosingAt = CloseCase
    Case KeywordNext
        ClosingAt = CloseNext
    Case KeywordLoop
        ClosingAt = CloseLoop
    Case KeywordWend
        ClosingAt = CloseWend
    Case KeywordEnd
        Select Case KeywordAhead(State, 1)
        Case KeywordIf
            ClosingAt = CloseEndIf
        Case KeywordSelect
            ClosingAt = CloseEndSelect
        Case KeywordWith
            ClosingAt = CloseEndWith
        Case KeywordSub, KeywordFunction, KeywordProperty, KeywordOperator, KeywordConvert
            ClosingAt = CloseEndProcedure
        Case KeywordSyncLock
            ClosingAt = CloseEndSyncLock
        End Select
    Case KeywordSub, KeywordFunction, KeywordProperty
        ClosingAt = CloseProcedureStart
    Case KeywordAsm, KeywordIntrinsic
        Select Case KeywordAhead(State, 1)
        Case KeywordSub, KeywordFunction
            ClosingAt = CloseProcedureStart
        End Select
    Case KeywordPublic, KeywordPrivate, KeywordFriend, KeywordGlobal, KeywordStatic
        Select Case KeywordAhead(State, 1)
        Case KeywordSub, KeywordFunction, KeywordProperty
            ClosingAt = CloseProcedureStart
        Case KeywordStatic, KeywordAsm, KeywordIntrinsic
            Select Case KeywordAhead(State, 2)
            Case KeywordSub, KeywordFunction, KeywordProperty
                ClosingAt = CloseProcedureStart
            End Select
        End Select
    End Select
End Function

' Parses a block up to a closing line in Accepts (which it leaves), the end of
' its procedure, or the end of the file.
Public Function ParseBlock(State As ParseState, ByVal Accepts As Long) As Long
    ParseBlock = ParseBlockFrom(State, Accepts, State.Position, MarkChildren(State))
End Function

' As ParseBlock, with children pushed already since Mark (a fault on the
' procedure's first line) and the block starting at First.
Public Function ParseBlockFrom(State As ParseState, ByVal Accepts As Long, ByVal First As Long, ByVal Mark As Long) As Long
    Dim Closing As Long
    Do
        PassSeparators State
        If CurrentKind(State) = 0 Then Exit Do
        Closing = ClosingAt(State)
        If Closing <> 0 Then
            If (Accepts And Closing) <> 0 Or Closing = CloseEndProcedure Or Closing = CloseProcedureStart Then Exit Do
            Call ErrorRestOfLine(State, CodeClosingWithoutOpening, StrayMessage(Closing))
        Else
            If AtLabel(State) Then Call ParseLabel(State)
            If Not AtStatementEnd(State) Then
                Call ParseStatement(State)
                If State.PendingNext > 0 Then Exit Do
                ' A line that closes a block is left to the block that owns it.
                If Not AtStatementEnd(State) And ClosingAt(State) = 0 Then Call ErrorRestOfLine(State, CodeExpected, "end of statement")
            End If
        End If
    Loop
    ParseBlockFrom = FinishNode(State, NodeBlock, 0, First, Mark)
End Function

' VB6's message for a closing line that belongs to no open block.
Private Function StrayMessage(ByVal Closing As Long) As String
    Select Case Closing
    Case CloseEndIf
        StrayMessage = "End If without block If"
    Case CloseElseIf, CloseElse
        StrayMessage = "Else without If"
    Case CloseCase
        StrayMessage = "Case without Select Case"
    Case CloseEndSelect
        StrayMessage = "End Select without Select Case"
    Case CloseNext
        StrayMessage = "Next without For"
    Case CloseLoop
        StrayMessage = "Loop without Do"
    Case CloseWend
        StrayMessage = "Wend without While"
    Case CloseEndSyncLock
        StrayMessage = "End SyncLock without SyncLock"
    Case CloseEndWith
        StrayMessage = "End With without With"
    End Select
End Function

' Tells whether a label stands at the current token: a name and a colon, or a
' line number at the start of a line.
Private Function AtLabel(State As ParseState) As Boolean
    Select Case CurrentKind(State)
    Case TokenWord
        AtLabel = (KindAhead(State, 1) = TokenColon And CurrentKeyword(State) = KeywordNone)
    Case TokenNumber
        If State.Position = 0 Then
            AtLabel = True
        Else
            AtLabel = (State.LastUsed < 0)
            If Not AtLabel Then AtLabel = (State.Tokens(State.LastUsed).Kind = TokenLineEnd)
        End If
    End Select
End Function

' Parses a label with its colon.
Private Function ParseLabel(State As ParseState) As Long
    Dim First As Long
    Dim Mark As Long
    First = State.Position
    Mark = MarkChildren(State)
    Advance State
    If CurrentKind(State) = TokenColon Then Advance State
    ParseLabel = FinishNode(State, NodeLabel, 0, First, Mark)
    ' The label is a statement of its own in the block.
End Function

' Parses one statement.
Public Function ParseStatement(State As ParseState) As Long
    Select Case CurrentKeyword(State)
    Case KeywordIf
        ParseStatement = ParseIf(State)
    Case KeywordSelect
        ParseStatement = ParseSelect(State)
    Case KeywordFor
        ParseStatement = ParseFor(State)
    Case KeywordDo
        ParseStatement = ParseDo(State)
    Case KeywordWhile
        ParseStatement = ParseWhileOrWith(State, NodeWhile, CloseWend, "While without Wend")
    Case KeywordWith
        ParseStatement = ParseWhileOrWith(State, NodeWith, CloseEndWith, "With without End With")
    Case KeywordGoTo
        ParseStatement = ParseJump(State, NodeGoTo)
    Case KeywordGoSub
        ParseStatement = ParseJump(State, NodeGoSub)
    Case KeywordReturn
        ParseStatement = TakeLeaf(State, NodeReturn, 0)
    Case KeywordStop
        ParseStatement = TakeLeaf(State, NodeStop, 0)
    Case KeywordOn
        ParseStatement = ParseOn(State)
    Case KeywordResume
        ParseStatement = ParseResume(State)
    Case KeywordExit
        ParseStatement = ParseExit(State)
    Case KeywordEnd
        If KindAhead(State, 1) = 0 Or KindAhead(State, 1) = TokenLineEnd Or KindAhead(State, 1) = TokenColon Or KeywordAhead(State, 1) = KeywordElse Then
            ParseStatement = TakeLeaf(State, NodeEnd, 0)
        Else
            ParseStatement = ErrorRestOfLine(State, CodeSyntaxError)
        End If
    Case KeywordDim, KeywordStatic
        ParseStatement = ParseDeclarations.ParseVariables(State)
    Case KeywordConst
        ParseStatement = ParseDeclarations.ParseConst(State)
    Case KeywordAttribute
        ParseStatement = ParseDeclarations.ParseAttribute(State)
    Case KeywordLet
        ParseStatement = ParseKeywordAssignment(State, AssignLet)
    Case KeywordSet
        ParseStatement = ParseKeywordAssignment(State, AssignSet)
    Case KeywordLSet
        ParseStatement = ParseKeywordAssignment(State, AssignLSet)
    Case KeywordRSet
        ParseStatement = ParseKeywordAssignment(State, AssignRSet)
    Case KeywordCall
        ParseStatement = ParseCall(State)
    Case KeywordReDim
        ParseStatement = ParseReDim(State)
    Case KeywordErase
        ParseStatement = ParseErase(State)
    Case KeywordRaiseEvent
        ParseStatement = ParseRaiseEvent(State)
    Case KeywordOpen
        ParseStatement = ParseOpen(State)
    Case KeywordClose
        ParseStatement = ParseClose(State)
    Case KeywordGet, KeywordPut
        ParseStatement = ParseGetPut(State)
    Case KeywordSeek
        ParseStatement = ParseSeek(State)
    Case KeywordLock, KeywordUnlock
        ParseStatement = ParseLock(State)
    Case KeywordAsm
        ' An Asm block only where the scanner found End Asm (6.3); otherwise a
        ' program's own Asm.
        If AtAsmBlock(State) Then
            ParseStatement = ParseAsmBlock(State)
        Else
            ParseStatement = ParseByWordAhead(State)
        End If
    Case KeywordSyncLock
        ' A SyncLock block only when End SyncLock follows in the procedure;
        ' otherwise a call of a program's own SyncLock (6.3).
        If EndSyncLockAhead(State) Then
            ParseStatement = ParseSyncLock(State)
        Else
            ParseStatement = ParseByWordAhead(State)
        End If
    Case KeywordCallNew
        If KindAhead(State, 1) = TokenWord Then
            ParseStatement = ParseCallNew(State)
        Else
            ParseStatement = ParseByWordAhead(State)
        End If
    Case KeywordPublic, KeywordPrivate, KeywordGlobal, KeywordFriend, KeywordType, KeywordEnum, KeywordDeclare, _
         KeywordEvent, KeywordImplements, KeywordOption, KeywordDefBool, KeywordDefByte, KeywordDefCur, KeywordDefDate, _
         KeywordDefDbl, KeywordDefDec, KeywordDefInt, KeywordDefLng, KeywordDefObj, KeywordDefSng, KeywordDefStr, KeywordDefVar
        ParseStatement = ErrorRestOfLine(State, CodeInvalidInsideProcedure)
    Case Else
        ParseStatement = ParseByWordAhead(State)
    End Select
End Function

' The statements decided by what follows their first word, and the rest:
' assignments and calls. Error, Name, Line, Width, Print, Write and Input are
' statements only in their statement forms; otherwise they are names (S4).
Private Function ParseByWordAhead(State As ParseState) As Long
    Dim Ahead As Long
    Ahead = KindAhead(State, 1)
    Select Case CurrentKeyword(State)
    Case KeywordError
        If Ahead <> TokenEqual And Ahead <> TokenDot And Ahead <> 0 And Ahead <> TokenLineEnd And Ahead <> TokenColon Then
            ParseByWordAhead = ParseErrorStatement(State)
            Exit Function
        End If
    Case KeywordName
        If Ahead <> TokenEqual And Ahead <> TokenDot And Ahead <> TokenOpenParen And Ahead <> 0 And Ahead <> TokenLineEnd And Ahead <> TokenColon Then
            ParseByWordAhead = ParseRename(State)
            Exit Function
        End If
    Case KeywordLine
        If KeywordAhead(State, 1) = KeywordInput Then
            ParseByWordAhead = ParseLineInput(State)
            Exit Function
        End If
    Case KeywordWidth
        If Ahead = TokenHash Then
            ParseByWordAhead = ParseWidth(State)
            Exit Function
        End If
    Case KeywordPrint, KeywordWrite
        If Ahead = TokenHash Then
            ParseByWordAhead = ParsePrintFile(State)
            Exit Function
        End If
    Case KeywordInput
        If Ahead = TokenHash Then
            ParseByWordAhead = ParseInputFile(State)
            Exit Function
        End If
    End Select
    ParseByWordAhead = ParseAssignmentOrCall(State)
End Function

' Parses an assignment (target = value) or a call without Call (target,
' arguments without parentheses; after a method named Print, a Print list).
Private Function ParseAssignmentOrCall(State As ParseState) As Long
    Dim First As Long
    Dim Mark As Long
    Select Case CurrentKind(State)
    Case TokenWord, TokenDot, TokenBang
    Case Else
        ParseAssignmentOrCall = ErrorRestOfLine(State, CodeSyntaxError)
        Exit Function
    End Select
    First = State.Position
    Mark = MarkChildren(State)
    Call ParseValue(State, ValueStatementHead)
    If CurrentKind(State) = TokenEqual Then
        Advance State
        Call ParseExpression(State)
        ParseAssignmentOrCall = FinishNode(State, NodeAssignment, 0, First, Mark)
        Exit Function
    End If
    If LastWasPrint(State) Then
        Call ParseOutputList(State)
        ParseAssignmentOrCall = FinishNode(State, NodeCallStatement, CallPrintList, First, Mark)
        Exit Function
    End If
    If Not AtStatementEnd(State) And Not AtKeyword(State, KeywordElse) Then ParseStatementArguments State
    ParseAssignmentOrCall = FinishNode(State, NodeCallStatement, 0, First, Mark)
End Function

' Tells whether the token taken last is the word Print (Debug.Print, Print in
' a form): what follows is a Print list.
Private Function LastWasPrint(State As ParseState) As Boolean
    If State.LastUsed < 0 Then Exit Function
    If State.Tokens(State.LastUsed).Kind <> TokenWord Then Exit Function
    LastWasPrint = ((State.Tokens(State.LastUsed).Flags And (SuffixUnit - 1)) = KeywordPrint)
End Function

' Parses Let, Set, LSet or RSet target = value.
Private Function ParseKeywordAssignment(State As ParseState, ByVal Flags As Long) As Long
    Dim First As Long
    Dim Mark As Long
    First = State.Position
    Mark = MarkChildren(State)
    Advance State
    Call ParseValue(State, ValueFull)
    Call ExpectKind(State, TokenEqual, "=")
    Call ParseExpression(State)
    ParseKeywordAssignment = FinishNode(State, NodeAssignment, Flags, First, Mark)
End Function

' Parses Call target(arguments).
Private Function ParseCall(State As ParseState) As Long
    Dim First As Long
    Dim Mark As Long
    First = State.Position
    Mark = MarkChildren(State)
    Advance State
    Call ParseValue(State, ValueFull)
    ParseCall = FinishNode(State, NodeCallStatement, CallWithKeyword, First, Mark)
End Function

' Parses If: on one line, or as a block with ElseIf and Else.
Private Function ParseIf(State As ParseState) As Long
    Dim First As Long
    Dim Mark As Long
    Dim PartFirst As Long
    Dim PartMark As Long
    First = State.Position
    Mark = MarkChildren(State)
    Advance State
    Call ParseExpression(State)
    Call ExpectKeyword(State, KeywordThen, "Then or GoTo")
    If Not AtLineEnd(State) Then
        Call ParseLineStatements(State)
        If AtKeyword(State, KeywordElse) Then
            PartFirst = State.Position
            PartMark = MarkChildren(State)
            Advance State
            Call ParseLineStatements(State)
            Call FinishNode(State, NodeElse, 0, PartFirst, PartMark)
        End If
        ParseIf = FinishNode(State, NodeIf, IfOnOneLine, First, Mark)
        Exit Function
    End If
    If EnterBlock(State) Then
        Call ParseBlock(State, CloseEndIf + CloseElseIf + CloseElse)
        Do While AtKeyword(State, KeywordElseIf)
            PartFirst = State.Position
            PartMark = MarkChildren(State)
            Advance State
            Call ParseExpression(State)
            Call ExpectKeyword(State, KeywordThen, "Then")
            Call ParseBlock(State, CloseEndIf + CloseElseIf + CloseElse)
            Call FinishNode(State, NodeElseIf, 0, PartFirst, PartMark)
        Loop
        If AtKeyword(State, KeywordElse) Then
            PartFirst = State.Position
            PartMark = MarkChildren(State)
            Advance State
            Call ParseBlock(State, CloseEndIf)
            Call FinishNode(State, NodeElse, 0, PartFirst, PartMark)
        End If
        If ClosingAt(State) = CloseEndIf Then
            If AtKeyword(State, KeywordEnd) Then Advance State
            Advance State
        Else
            AddProblemAtToken State, CodeOpeningWithoutClosing, First, "Block If without End If"
        End If
    Else
        Call EmptyNode(State, NodeBlock)
    End If
    LeaveBlock State
    ParseIf = FinishNode(State, NodeIf, 0, First, Mark)
End Function

' Parses the statements of a one-line If after Then or Else, up to Else or the
' end of the line. "Then 100" means GoTo 100.
Private Function ParseLineStatements(State As ParseState) As Long
    Dim First As Long
    Dim Mark As Long
    Dim JumpFirst As Long
    Dim JumpMark As Long
    First = State.Position
    Mark = MarkChildren(State)
    If CurrentKind(State) = TokenNumber Then
        JumpFirst = State.Position
        JumpMark = MarkChildren(State)
        Call TakeLeaf(State, NodeLabel, 0)
        Call FinishNode(State, NodeGoTo, 0, JumpFirst, JumpMark)
    End If
    Do
        If AtLineEnd(State) Or AtKeyword(State, KeywordElse) Then Exit Do
        If CurrentKind(State) = TokenColon Then
            Advance State
        Else
            Call ParseStatement(State)
            If Not AtStatementEnd(State) And Not AtKeyword(State, KeywordElse) Then Call ErrorRestOfLine(State, CodeExpected, "end of statement")
        End If
    Loop
    ParseLineStatements = FinishNode(State, NodeBlock, 0, First, Mark)
End Function

' Parses Select Case with its Case groups.
Private Function ParseSelect(State As ParseState) As Long
    Dim First As Long
    Dim Mark As Long
    Dim Closed As Boolean
    Dim Closing As Long
    First = State.Position
    Mark = MarkChildren(State)
    Advance State
    Call ExpectKeyword(State, KeywordCase, "Case")
    Call ParseExpression(State)
    If EnterBlock(State) Then
        Do
            PassSeparators State
            If CurrentKind(State) = 0 Then Exit Do
            Closing = ClosingAt(State)
            If Closing = CloseCase Then
                Call ParseCase(State)
            ElseIf Closing = CloseEndSelect Then
                Advance State
                Advance State
                Closed = True
                Exit Do
            ElseIf Closing = CloseEndProcedure Or Closing = CloseProcedureStart Then
                Exit Do
            Else
                ' Only comments may stand before the first Case.
                Call ErrorRestOfLine(State, CodeSyntaxError)
            End If
        Loop
        If Not Closed Then AddProblemAtToken State, CodeOpeningWithoutClosing, First, "Select Case without End Select"
    End If
    LeaveBlock State
    ParseSelect = FinishNode(State, NodeSelect, 0, First, Mark)
End Function

' Parses one Case line and its block.
Private Function ParseCase(State As ParseState) As Long
    Dim First As Long
    Dim Mark As Long
    Dim Flags As Long
    First = State.Position
    Mark = MarkChildren(State)
    Advance State
    If AtKeyword(State, KeywordElse) Then
        Advance State
        Flags = CaseElse
    Else
        Do
            Call ParseCaseTest(State)
            If CurrentKind(State) <> TokenComma Then Exit Do
            Advance State
        Loop
    End If
    Call ParseBlock(State, CloseCase + CloseEndSelect)
    ParseCase = FinishNode(State, NodeCase, Flags, First, Mark)
End Function

' Parses one test of a Case line: value, low To high, or [Is] operator value.
Private Function ParseCaseTest(State As ParseState) As Long
    Dim First As Long
    Dim Mark As Long
    Dim Flags As Long
    Dim Operator As Long
    First = State.Position
    Mark = MarkChildren(State)
    If AtKeyword(State, KeywordIs) Then Advance State
    Operator = ComparisonAt(State)
    If Operator <> 0 Then
        Flags = CaseCompare + Operator * 16
        Advance State
        Call ParseExpression(State)
    ElseIf First <> State.Position Then
        AddProblemHere State, CodeExpected, "comparison operator"
        Call EmptyNode(State, NodeError)
    Else
        Call ParseExpression(State)
        If AtKeyword(State, KeywordTo) Then
            Advance State
            Call ParseExpression(State)
            Flags = CaseRange
        End If
    End If
    ParseCaseTest = FinishNode(State, NodeCaseTest, Flags, First, Mark)
End Function

' The comparison operator at the current token, or 0.
Private Function ComparisonAt(State As ParseState) As Long
    Select Case CurrentKind(State)
    Case TokenEqual
        ComparisonAt = OperatorEqual
    Case TokenNotEqual
        ComparisonAt = OperatorNotEqual
    Case TokenLess
        ComparisonAt = OperatorLess
    Case TokenGreater
        ComparisonAt = OperatorGreater
    Case TokenLessEqual
        ComparisonAt = OperatorLessEqual
    Case TokenGreaterEqual
        ComparisonAt = OperatorGreaterEqual
    End Select
End Function

' Parses For counter = start To end [Step step] and For Each element In
' collection, the block, and Next.
Private Function ParseFor(State As ParseState) As Long
    Dim First As Long
    Dim Mark As Long
    Dim Kind As Long
    Dim Flags As Long
    Dim Counters As Long
    First = State.Position
    Mark = MarkChildren(State)
    Advance State
    If AtKeyword(State, KeywordEach) Then
        Kind = NodeForEach
        Advance State
        Call ParseValue(State, ValueFull)
        Call ExpectKeyword(State, KeywordIn, "In")
        Call ParseExpression(State)
    Else
        Kind = NodeFor
        Call ParseValue(State, ValueFull)
        Call ExpectKind(State, TokenEqual, "=")
        Call ParseExpression(State)
        Call ExpectKeyword(State, KeywordTo, "To")
        Call ParseExpression(State)
        If AtKeyword(State, KeywordStep) Then
            Advance State
            Call ParseExpression(State)
        Else
            PushNone State
        End If
    End If
    If EnterBlock(State) Then
        Call ParseBlock(State, CloseNext)
    Else
        Call EmptyNode(State, NodeBlock)
    End If
    LeaveBlock State
    If State.PendingNext > 0 Then
        ' Closed by the Next of an inner loop ("Next j, i").
        State.PendingNext = State.PendingNext - 1
        Flags = ForSharedNext
        PushNone State
    ElseIf ClosingAt(State) = CloseNext Then
        Call ParseNext(State, Counters)
        If Counters > 1 Then State.PendingNext = Counters - 1
    Else
        PushNone State
        AddProblemAtToken State, CodeOpeningWithoutClosing, First, "For without Next"
    End If
    ParseFor = FinishNode(State, Kind, Flags, First, Mark)
End Function

' Parses Next [counter { , counter }]; Counters is the count written.
Private Function ParseNext(State As ParseState, Counters As Long) As Long
    Dim First As Long
    Dim Mark As Long
    First = State.Position
    Mark = MarkChildren(State)
    Advance State
    Counters = 0
    If Not AtStatementEnd(State) Then
        Do
            Call ParseValue(State, ValueFull)
            Counters = Counters + 1
            If CurrentKind(State) <> TokenComma Then Exit Do
            Advance State
        Loop
    End If
    ParseNext = FinishNode(State, NodeNext, 0, First, Mark)
End Function

' Parses Do [While | Until condition] ... Loop [While | Until condition].
Private Function ParseDo(State As ParseState) As Long
    Dim First As Long
    Dim Mark As Long
    Dim Flags As Long
    First = State.Position
    Mark = MarkChildren(State)
    Advance State
    If AtKeyword(State, KeywordWhile) Or AtKeyword(State, KeywordUntil) Then
        If AtKeyword(State, KeywordWhile) Then Flags = DoWhileFirst Else Flags = DoUntilFirst
        Advance State
        Call ParseExpression(State)
    Else
        PushNone State
    End If
    If EnterBlock(State) Then
        Call ParseBlock(State, CloseLoop)
    Else
        Call EmptyNode(State, NodeBlock)
    End If
    LeaveBlock State
    If ClosingAt(State) = CloseLoop Then
        Advance State
        If AtKeyword(State, KeywordWhile) Or AtKeyword(State, KeywordUntil) Then
            If Flags <> 0 Then AddProblemHere State, CodeSyntaxError
            If AtKeyword(State, KeywordWhile) Then Flags = Flags + DoWhileLast Else Flags = Flags + DoUntilLast
            Advance State
            Call ParseExpression(State)
        Else
            PushNone State
        End If
    Else
        PushNone State
        AddProblemAtToken State, CodeOpeningWithoutClosing, First, "Do without Loop"
    End If
    ParseDo = FinishNode(State, NodeDo, Flags, First, Mark)
End Function

' Parses While condition ... Wend, or With object ... End With.
Private Function ParseWhileOrWith(State As ParseState, ByVal Kind As Long, ByVal Closing As Long, Missing As String) As Long
    Dim First As Long
    Dim Mark As Long
    First = State.Position
    Mark = MarkChildren(State)
    Advance State
    Call ParseExpression(State)
    If EnterBlock(State) Then
        Call ParseBlock(State, Closing)
    Else
        Call EmptyNode(State, NodeBlock)
    End If
    LeaveBlock State
    If ClosingAt(State) = Closing Then
        If AtKeyword(State, KeywordEnd) Then Advance State
        Advance State
    Else
        AddProblemAtToken State, CodeOpeningWithoutClosing, First, Missing
    End If
    ParseWhileOrWith = FinishNode(State, Kind, 0, First, Mark)
End Function

' Tells whether an Asm block starts at the cursor: Asm, its line end, then
' AsmText or the End Asm line (the scanner made AsmText only for a block).
Private Function AtAsmBlock(State As ParseState) As Boolean
    If KindAhead(State, 1) <> TokenLineEnd Then Exit Function
    If KindAhead(State, 2) = TokenAsmText Then
        AtAsmBlock = True
    ElseIf KeywordAhead(State, 2) = KeywordEnd And KeywordAhead(State, 3) = KeywordAsm Then
        AtAsmBlock = True
    End If
End Function

' Parses Asm, its assembly lines and End Asm.
Private Function ParseAsmBlock(State As ParseState) As Long
    Dim First As Long
    Dim Mark As Long
    First = State.Position
    Mark = MarkChildren(State)
    Advance State
    Advance State
    If CurrentKind(State) = TokenAsmText Then
        Call TakeLeaf(State, NodeAsmText, 0)
    Else
        PushNone State
    End If
    Advance State
    Advance State
    ParseAsmBlock = FinishNode(State, NodeAsmBlock, 0, First, Mark)
End Function

' Tells whether an End SyncLock line follows at the start of a statement
' before the end of the procedure.
Private Function EndSyncLockAhead(State As ParseState) As Boolean
    Dim Ahead As Long
    Dim Kind As Long
    Dim AtStart As Boolean
    Ahead = 1
    Do
        Kind = KindAhead(State, Ahead)
        If Kind = 0 Then Exit Function
        If AtStart And KeywordAhead(State, Ahead) = KeywordEnd Then
            Select Case KeywordAhead(State, Ahead + 1)
            Case KeywordSyncLock
                EndSyncLockAhead = True
                Exit Function
            Case KeywordSub, KeywordFunction, KeywordProperty, KeywordOperator, KeywordConvert
                Exit Function
            End Select
        End If
        AtStart = (Kind = TokenLineEnd Or Kind = TokenColon)
        Ahead = Ahead + 1
    Loop
End Function

' Parses SyncLock object, its block and End SyncLock.
Private Function ParseSyncLock(State As ParseState) As Long
    Dim First As Long
    Dim Mark As Long
    First = State.Position
    Mark = MarkChildren(State)
    Advance State
    Call ParseExpression(State)
    If EnterBlock(State) Then
        Call ParseBlock(State, CloseEndSyncLock)
    Else
        Call EmptyNode(State, NodeBlock)
    End If
    LeaveBlock State
    If ClosingAt(State) = CloseEndSyncLock Then
        Advance State
        Advance State
    Else
        AddProblemAtToken State, CodeOpeningWithoutClosing, First, "SyncLock without End SyncLock"
    End If
    ParseSyncLock = FinishNode(State, NodeSyncLock, 0, First, Mark)
End Function

' Parses the statement CallNew value: a new thread, or a program's own
' procedure named CallNew called with the value, as the binder decides (6.3).
Private Function ParseCallNew(State As ParseState) As Long
    Dim First As Long
    Dim Mark As Long
    First = State.Position
    Mark = MarkChildren(State)
    Advance State
    Call ParseValue(State, ValueFull)
    ParseCallNew = FinishNode(State, NodeCallNew, 0, First, Mark)
End Function

' Parses GoTo label or GoSub label.
Private Function ParseJump(State As ParseState, ByVal Kind As Long) As Long
    Dim First As Long
    Dim Mark As Long
    First = State.Position
    Mark = MarkChildren(State)
    Advance State
    Call ParseLabelReference(State)
    ParseJump = FinishNode(State, Kind, 0, First, Mark)
End Function

' Parses a label named in a jump: a name or a line number.
Private Function ParseLabelReference(State As ParseState) As Long
    If CurrentKind(State) = TokenWord Or CurrentKind(State) = TokenNumber Then
        ParseLabelReference = TakeLeaf(State, NodeLabel, 0)
    Else
        AddProblemHere State, CodeExpected, "label"
        ParseLabelReference = EmptyNode(State, NodeError)
    End If
End Function

' Parses On ... GoTo | GoSub labels, and On [Local] Error.
Private Function ParseOn(State As ParseState) As Long
    Dim First As Long
    Dim Mark As Long
    Dim Flags As Long
    First = State.Position
    Mark = MarkChildren(State)
    Advance State
    If AtKeyword(State, KeywordLocal) Or AtKeyword(State, KeywordError) Then
        ParseOn = ParseOnError(State, First, Mark)
        Exit Function
    End If
    Call ParseExpression(State)
    If AtKeyword(State, KeywordGoSub) Then
        Flags = OnGoSub
        Advance State
    Else
        Call ExpectKeyword(State, KeywordGoTo, "GoTo or GoSub")
    End If
    Do
        Call ParseLabelReference(State)
        If CurrentKind(State) <> TokenComma Then Exit Do
        Advance State
    Loop
    ParseOn = FinishNode(State, NodeOnGoTo, Flags, First, Mark)
End Function

' Parses the rest of On [Local] Error GoTo label | 0 | -1, or Resume Next.
Private Function ParseOnError(State As ParseState, ByVal First As Long, ByVal Mark As Long) As Long
    Dim Flags As Long
    Dim LabelFirst As Long
    Dim LabelMark As Long
    If AtKeyword(State, KeywordLocal) Then
        Flags = OnErrorLocal
        Advance State
    End If
    Call ExpectKeyword(State, KeywordError, "Error")
    If AtKeyword(State, KeywordGoTo) Then
        Flags = Flags + OnErrorGoTo
        Advance State
        If CurrentKind(State) = TokenMinus Then
            LabelFirst = State.Position
            LabelMark = MarkChildren(State)
            Advance State
            Call ExpectKind(State, TokenNumber, "1")
            Call FinishNode(State, NodeLabel, 0, LabelFirst, LabelMark)
        Else
            Call ParseLabelReference(State)
        End If
    ElseIf AtKeyword(State, KeywordResume) Then
        Advance State
        Call ExpectKeyword(State, KeywordNext, "Next")
        Flags = Flags + OnErrorResumeNext
        PushNone State
    Else
        AddProblemHere State, CodeExpected, "GoTo or Resume"
        PushNone State
    End If
    ParseOnError = FinishNode(State, NodeOnError, Flags, First, Mark)
End Function

' Parses Resume [Next | label].
Private Function ParseResume(State As ParseState) As Long
    Dim First As Long
    Dim Mark As Long
    Dim Flags As Long
    First = State.Position
    Mark = MarkChildren(State)
    Advance State
    If AtKeyword(State, KeywordNext) Then
        Advance State
        Flags = ResumeNext
        PushNone State
    ElseIf CurrentKind(State) = TokenWord Or CurrentKind(State) = TokenNumber Then
        Call ParseLabelReference(State)
    Else
        PushNone State
    End If
    ParseResume = FinishNode(State, NodeResume, Flags, First, Mark)
End Function

' Parses Exit Do | For | Function | Property | Sub.
Private Function ParseExit(State As ParseState) As Long
    Dim First As Long
    Dim Mark As Long
    Dim Flags As Long
    First = State.Position
    Mark = MarkChildren(State)
    Advance State
    Select Case CurrentKeyword(State)
    Case KeywordDo, KeywordFor, KeywordFunction, KeywordProperty, KeywordSub, KeywordLoop, KeywordOperator, KeywordConvert
        ' Exit Loop (spec 3.12), Exit Operator and Exit Convert (3.5) are UBE's.
        Flags = CurrentKeyword(State)
        Advance State
    Case Else
        AddProblemHere State, CodeExpected, "Do or For or Function or Property or Sub"
    End Select
    ParseExit = FinishNode(State, NodeExit, Flags, First, Mark)
End Function

' Parses Error number.
Private Function ParseErrorStatement(State As ParseState) As Long
    Dim First As Long
    Dim Mark As Long
    First = State.Position
    Mark = MarkChildren(State)
    Advance State
    Call ParseExpression(State)
    ParseErrorStatement = FinishNode(State, NodeErrorStatement, 0, First, Mark)
End Function

' Parses ReDim [Preserve] name(bounds) [As type] { , ... }.
Private Function ParseReDim(State As ParseState) As Long
    Dim First As Long
    Dim Mark As Long
    Dim Flags As Long
    Dim ItemFirst As Long
    Dim ItemMark As Long
    First = State.Position
    Mark = MarkChildren(State)
    Advance State
    If AtKeyword(State, KeywordPreserve) Then
        Advance State
        Flags = ReDimPreserve
    End If
    Do
        ItemFirst = State.Position
        ItemMark = MarkChildren(State)
        Call ParseValue(State, ValueNoIndex)
        If CurrentKind(State) = TokenOpenParen Then
            Call ParseBounds(State)
        Else
            AddProblemHere State, CodeExpected, "("
            Call EmptyNode(State, NodeError)
        End If
        ParseOptionalAsType State
        Call FinishNode(State, NodeReDimItem, 0, ItemFirst, ItemMark)
        If CurrentKind(State) <> TokenComma Then Exit Do
        Advance State
    Loop
    ParseReDim = FinishNode(State, NodeReDim, Flags, First, Mark)
End Function

' Parses Erase array { , array }.
Private Function ParseErase(State As ParseState) As Long
    Dim First As Long
    Dim Mark As Long
    First = State.Position
    Mark = MarkChildren(State)
    Advance State
    Do
        Call ParseValue(State, ValueFull)
        If CurrentKind(State) <> TokenComma Then Exit Do
        Advance State
    Loop
    ParseErase = FinishNode(State, NodeErase, 0, First, Mark)
End Function

' Parses RaiseEvent name [(arguments)].
Private Function ParseRaiseEvent(State As ParseState) As Long
    Dim First As Long
    Dim Mark As Long
    First = State.Position
    Mark = MarkChildren(State)
    Advance State
    Call ParseNameLeaf(State)
    If CurrentKind(State) = TokenOpenParen Then
        Advance State
        ParseArgumentsInParentheses State
    End If
    ParseRaiseEvent = FinishNode(State, NodeRaiseEvent, 0, First, Mark)
End Function

' Parses a file number: [#] expression.
Private Sub ParseFileNumber(State As ParseState)
    If CurrentKind(State) = TokenHash Then Advance State
    Call ParseExpression(State)
End Sub

' Parses Open path [For mode] [Access access] [lock] As [#]number [Len = length].
Private Function ParseOpen(State As ParseState) As Long
    Dim First As Long
    Dim Mark As Long
    First = State.Position
    Mark = MarkChildren(State)
    Advance State
    Call ParseExpression(State)
    If AtKeyword(State, KeywordFor) Then
        Advance State
        Call ParseWords(State, 1)
    Else
        PushNone State
    End If
    If AtKeyword(State, KeywordAccess) Then
        Advance State
        Call ParseWords(State, 2)
    Else
        PushNone State
    End If
    If AtKeyword(State, KeywordShared) Then
        Call ParseWords(State, 1)
    ElseIf AtKeyword(State, KeywordLock) Then
        Call ParseWords(State, 3)
    Else
        PushNone State
    End If
    Call ExpectKeyword(State, KeywordAs, "As")
    ParseFileNumber State
    If AtKeyword(State, KeywordLen) Then
        Advance State
        Call ExpectKind(State, TokenEqual, "=")
        Call ParseExpression(State)
    Else
        PushNone State
    End If
    ParseOpen = FinishNode(State, NodeOpen, 0, First, Mark)
End Function

' Parses up to Count words (Read Write, Lock Read Write) as one leaf.
Private Function ParseWords(State As ParseState, ByVal Count As Long) As Long
    Dim First As Long
    Dim Mark As Long
    First = State.Position
    Mark = MarkChildren(State)
    If CurrentKind(State) <> TokenWord Then
        AddProblemHere State, CodeExpected, "Input, Output, Append, Binary, Random, Read, Write, Shared or Lock"
        ParseWords = EmptyNode(State, NodeError)
        Exit Function
    End If
    Do While Count > 0 And CurrentKind(State) = TokenWord And Not AtKeyword(State, KeywordAs) And Not AtKeyword(State, KeywordAccess) _
             And Not AtKeyword(State, KeywordShared) And Not (AtKeyword(State, KeywordLock) And State.Position <> First)
        Advance State
        Count = Count - 1
    Loop
    ParseWords = FinishNode(State, NodeTypeName, 0, First, Mark)
End Function

' Parses Close [[#]number { , [#]number }].
Private Function ParseClose(State As ParseState) As Long
    Dim First As Long
    Dim Mark As Long
    First = State.Position
    Mark = MarkChildren(State)
    Advance State
    If Not AtStatementEnd(State) Then
        Do
            ParseFileNumber State
            If CurrentKind(State) <> TokenComma Then Exit Do
            Advance State
        Loop
    End If
    ParseClose = FinishNode(State, NodeClose, 0, First, Mark)
End Function

' Parses Print # and Write #: number, [list].
Private Function ParsePrintFile(State As ParseState) As Long
    Dim First As Long
    Dim Mark As Long
    Dim Flags As Long
    First = State.Position
    Mark = MarkChildren(State)
    Flags = CurrentKeyword(State)
    Advance State
    ParseFileNumber State
    If CurrentKind(State) = TokenComma Then
        Advance State
        Call ParseOutputList(State)
    Else
        Call EmptyNode(State, NodeOutputList)
    End If
    ParsePrintFile = FinishNode(State, NodePrintFile, Flags, First, Mark)
End Function

' Parses a Print list: items separated by ; or , (Spc(n), Tab, Tab(n) or an
' expression), any of them left out.
Public Function ParseOutputList(State As ParseState) As Long
    Dim First As Long
    Dim Mark As Long
    Dim ItemFirst As Long
    Dim ItemMark As Long
    Dim PartFirst As Long
    Dim PartMark As Long
    Dim Flags As Long
    First = State.Position
    Mark = MarkChildren(State)
    Do While Not AtStatementEnd(State) And Not AtKeyword(State, KeywordElse)
        ItemFirst = State.Position
        ItemMark = MarkChildren(State)
        PartFirst = State.Position
        PartMark = MarkChildren(State)
        If AtKeyword(State, KeywordSpc) Then
            Advance State
            Call ExpectKind(State, TokenOpenParen, "(")
            Call ParseExpression(State)
            Call ExpectKind(State, TokenCloseParen, ")")
            Call FinishNode(State, NodeSpc, 0, PartFirst, PartMark)
        ElseIf AtKeyword(State, KeywordTab) Then
            Advance State
            If CurrentKind(State) = TokenOpenParen Then
                Advance State
                Call ParseExpression(State)
                Call ExpectKind(State, TokenCloseParen, ")")
            Else
                PushNone State
            End If
            Call FinishNode(State, NodeTab, 0, PartFirst, PartMark)
        ElseIf CurrentKind(State) = TokenSemicolon Or CurrentKind(State) = TokenComma Then
            PushNone State
        Else
            Call ParseExpression(State)
        End If
        Flags = 0
        If CurrentKind(State) = TokenSemicolon Then
            Flags = OutputSemicolon
            Advance State
        ElseIf CurrentKind(State) = TokenComma Then
            Flags = OutputComma
            Advance State
        End If
        Call FinishNode(State, NodeOutputItem, Flags, ItemFirst, ItemMark)
        If Flags = 0 Then Exit Do
    Loop
    ParseOutputList = FinishNode(State, NodeOutputList, 0, First, Mark)
End Function

' Parses Input #number, target { , target }.
Private Function ParseInputFile(State As ParseState) As Long
    Dim First As Long
    Dim Mark As Long
    First = State.Position
    Mark = MarkChildren(State)
    Advance State
    ParseFileNumber State
    Call ExpectKind(State, TokenComma, ",")
    Do
        Call ParseValue(State, ValueFull)
        If CurrentKind(State) <> TokenComma Then Exit Do
        Advance State
    Loop
    ParseInputFile = FinishNode(State, NodeInputFile, 0, First, Mark)
End Function

' Parses Line Input #number, target.
Private Function ParseLineInput(State As ParseState) As Long
    Dim First As Long
    Dim Mark As Long
    First = State.Position
    Mark = MarkChildren(State)
    Advance State
    Advance State
    ParseFileNumber State
    Call ExpectKind(State, TokenComma, ",")
    Call ParseValue(State, ValueFull)
    ParseLineInput = FinishNode(State, NodeLineInput, 0, First, Mark)
End Function

' Parses Get and Put: [#]number, [record], target.
Private Function ParseGetPut(State As ParseState) As Long
    Dim First As Long
    Dim Mark As Long
    Dim Flags As Long
    First = State.Position
    Mark = MarkChildren(State)
    Flags = CurrentKeyword(State)
    Advance State
    ParseFileNumber State
    Call ExpectKind(State, TokenComma, ",")
    If CurrentKind(State) = TokenComma Then
        PushNone State
    Else
        Call ParseExpression(State)
    End If
    Call ExpectKind(State, TokenComma, ",")
    Call ParseValue(State, ValueFull)
    ParseGetPut = FinishNode(State, NodeGetPut, Flags, First, Mark)
End Function

' Parses Seek [#]number, position.
Private Function ParseSeek(State As ParseState) As Long
    Dim First As Long
    Dim Mark As Long
    First = State.Position
    Mark = MarkChildren(State)
    Advance State
    ParseFileNumber State
    Call ExpectKind(State, TokenComma, ",")
    Call ParseExpression(State)
    ParseSeek = FinishNode(State, NodeSeek, 0, First, Mark)
End Function

' Parses Lock and Unlock: [#]number [, record | , [first] To last].
Private Function ParseLock(State As ParseState) As Long
    Dim First As Long
    Dim Mark As Long
    Dim Flags As Long
    First = State.Position
    Mark = MarkChildren(State)
    Flags = CurrentKeyword(State)
    Advance State
    ParseFileNumber State
    If CurrentKind(State) = TokenComma Then
        Advance State
        If AtKeyword(State, KeywordTo) Then
            PushNone State
        Else
            Call ParseExpression(State)
        End If
        If AtKeyword(State, KeywordTo) Then
            Advance State
            Call ParseExpression(State)
        Else
            PushNone State
        End If
    Else
        PushNone State
        PushNone State
    End If
    ParseLock = FinishNode(State, NodeLock, Flags, First, Mark)
End Function

' Parses Width #number, width.
Private Function ParseWidth(State As ParseState) As Long
    Dim First As Long
    Dim Mark As Long
    First = State.Position
    Mark = MarkChildren(State)
    Advance State
    ParseFileNumber State
    Call ExpectKind(State, TokenComma, ",")
    Call ParseExpression(State)
    ParseWidth = FinishNode(State, NodeWidth, 0, First, Mark)
End Function

' Parses Name old As new.
Private Function ParseRename(State As ParseState) As Long
    Dim First As Long
    Dim Mark As Long
    First = State.Position
    Mark = MarkChildren(State)
    Advance State
    Call ParseExpression(State)
    Call ExpectKeyword(State, KeywordAs, "As")
    Call ParseExpression(State)
    ParseRename = FinishNode(State, NodeRename, 0, First, Mark)
End Function
