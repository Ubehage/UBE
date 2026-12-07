Attribute VB_Name = "Directives"
' P2, #If and #Const (Target-Design 6.2, 6.3): which lines of a file are live.
'
' P2 works on a file's tokens right after the scanner, in the same work item. A line
' whose first token is # followed by If, ElseIf, Else, End If, EndIf or Const, written
' exactly as the directive's form, is a directive: its expression is read by the
' ordinary expression parser and worked out by the ordinary constant folder, and the
' line becomes one Directive token. The lines of a part #If leaves out become one
' InactiveText token each run, and the scanner's faults inside them are dropped. The
' parser passes over both kinds of token, so tree, tokens and text still reproduce
' the file.
'
' What VB6 does here was measured (probe compiler\vb6-measurements\probes\directives):
' - a # line that is not exactly a directive (#Else Foo, #If 1 without Then) is no
'   directive: in a left-out part it is left out, in a live part it is an ordinary line;
' - every #If, #ElseIf and #Const is worked out, also in a left-out part, and a #Const
'   takes effect there too; a #Const name is known from its line on;
' - numbers, text and dates written in the line are constants; a #Const name, a project
'   constant and a name the compiler supplies are held as in a Variant, and so is a name
'   that is not defined, which is the Integer 0 (UNDEF & "x" is "0x", UNDEF = "0" True);
' - a #Const name hides a project constant of the same name; #If follows the module's
'   Option Compare.
'
' Shared source: this module keeps to the profile of Target-Design 5.7. A work item
' writes only its own file's slot; the constants and settings are read before the job.
Option Explicit

' A fault found by P2, reported after the job.
Private Type DirectiveProblem
    Code As Long
    Start As Long
    Length As Long
    What As String
End Type

Private Type FileProblems
    Items() As DirectiveProblem
    Count As Long
End Type

' What one file's P2 works with.
Private Type FileDirectives
    File As Long
    InLibrary As Boolean
    Text As String
    Mode As CompareMode
    ' The #Const names (in ASCII lower case) and values defined so far.
    Names() As String
    Values() As ConstantValue
    NameCount As Long
End Type

' The kinds of directive line.
Private Const LineOrdinary As Long = 0
Private Const LineIf As Long = 1
Private Const LineElseIf As Long = 2
Private Const LineElse As Long = 3
Private Const LineEndIf As Long = 4
Private Const LineConst As Long = 5

Private Problems() As FileProblems
Private ProblemTotal As Long
Private Settings As RegionalText
' The ConditionalConstants of the project and of the library (names in ASCII lower case).
Private ProjectNames() As String
Private ProjectValues() As Long
Private ProjectCount As Long
Private LibraryNames() As String
Private LibraryValues() As Long
Private LibraryCount As Long

' Keeps the ConditionalConstants of the project and of the library, after P0.
Public Sub PrepareConstants(Project As ProjectInfo, Library As ProjectInfo, ByVal HasLibrary As Boolean)
    Dim Index As Long
    ProjectCount = Project.ConstantCount
    ReDim ProjectNames(0 To ProjectCount)
    ReDim ProjectValues(0 To ProjectCount)
    For Index = 0 To ProjectCount - 1
        ProjectNames(Index) = AsciiLower(Project.ConstantNames(Index))
        ProjectValues(Index) = Project.ConstantValues(Index)
    Next
    LibraryCount = 0
    If HasLibrary Then LibraryCount = Library.ConstantCount
    ReDim LibraryNames(0 To LibraryCount)
    ReDim LibraryValues(0 To LibraryCount)
    For Index = 0 To LibraryCount - 1
        LibraryNames(Index) = AsciiLower(Library.ConstantNames(Index))
        LibraryValues(Index) = Library.ConstantValues(Index)
    Next
End Sub

' Makes room for the faults of FileCount files and reads the regional settings once
' (Target-Design 6.10), before the scan job.
Public Sub PrepareDirectives(ByVal FileCount As Long)
    HostText.RegionalSettings Settings
    Erase Problems
    ProblemTotal = FileCount
    If FileCount > 0 Then ReDim Problems(0 To FileCount - 1)
End Sub

' Adds the faults the job found in every file to the diagnostics, in file order.
Public Sub ReportDirectiveProblems()
    Dim File As Long
    Dim Index As Long
    For File = 0 To ProblemTotal - 1
        For Index = 0 To Problems(File).Count - 1
            With Problems(File).Items(Index)
                Diagnostics.AddError .Code, File, .Start, .Length, .What
            End With
        Next
    Next
End Sub

' P2 for one file, after its scan: works out its directives and replaces its tokens.
Public Sub ApplyDirectives(ByVal File As Long, Text As String, ByVal InLibrary As Boolean)
    Dim State As ParseState
    Dim Context As FileDirectives
    Dim Tokens() As SourceToken
    Dim Count As Long
    Dim Out() As SourceToken
    Dim OutCount As Long
    Dim FrameOuter() As Boolean, FrameLive() As Boolean, FrameTaken() As Boolean, FrameInElse() As Boolean
    Dim FrameStart() As Long, FrameLength() As Long
    Dim FrameCount As Long
    Dim DeadStarts() As Long, DeadEnds() As Long
    Dim DeadCount As Long
    Dim DeadFrom As Long
    Dim First As Long, LineEnd As Long, Index As Long
    Dim Kind As Long, Expression As Long, NameToken As Long, WordEnd As Long
    Dim Live As Boolean, Truth As Boolean
    Dim Value As ConstantValue
    If Problems(File).Count = 0 Then ReDim Problems(File).Items(0 To 3)
    If Not SourceScan.HasHashLine(File) Then Exit Sub
    SourceScan.CopyTokens File, Tokens, Count
    ParseCore.StartParse State, File
    Context.File = File
    Context.InLibrary = InLibrary
    Context.Text = Text
    Context.Mode = CompareBinary
    ReDim Context.Names(0 To 3)
    ReDim Context.Values(0 To 3)
    ReDim Out(0 To Count)
    ReDim FrameOuter(0 To 7): ReDim FrameLive(0 To 7): ReDim FrameTaken(0 To 7): ReDim FrameInElse(0 To 7)
    ReDim FrameStart(0 To 7): ReDim FrameLength(0 To 7)
    ReDim DeadStarts(0 To 7): ReDim DeadEnds(0 To 7)
    DeadFrom = -1
    Live = True
    First = 0
    Do While First < Count
        LineEnd = First
        Do While LineEnd < Count
            If Tokens(LineEnd).Kind = TokenLineEnd Then Exit Do
            LineEnd = LineEnd + 1
        Loop
        Kind = ReadDirective(State, Tokens, First, LineEnd, Expression, NameToken, WordEnd)
        If Kind <> LineOrdinary Then
            If DeadFrom >= 0 Then
                CloseDeadPart Out, OutCount, DeadStarts, DeadEnds, DeadCount, DeadFrom, Tokens(First).Start
                DeadFrom = -1
            End If
            Select Case Kind
            Case LineIf, LineElseIf
                Truth = Condition(State, Context, Expression)
                If Kind = LineIf Then
                    If FrameCount > UBound(FrameOuter) Then
                        ReDim Preserve FrameOuter(0 To 2 * FrameCount): ReDim Preserve FrameLive(0 To 2 * FrameCount)
                        ReDim Preserve FrameTaken(0 To 2 * FrameCount): ReDim Preserve FrameInElse(0 To 2 * FrameCount)
                        ReDim Preserve FrameStart(0 To 2 * FrameCount): ReDim Preserve FrameLength(0 To 2 * FrameCount)
                    End If
                    FrameOuter(FrameCount) = Live
                    FrameTaken(FrameCount) = Truth
                    FrameInElse(FrameCount) = False
                    FrameLive(FrameCount) = Live And Truth
                    FrameStart(FrameCount) = Tokens(First).Start
                    FrameLength(FrameCount) = WordEnd - Tokens(First).Start
                    FrameCount = FrameCount + 1
                ElseIf FrameCount = 0 Then
                    AddProblem File, CodeDirectiveWithoutIf, Tokens(First).Start, WordEnd - Tokens(First).Start, ""
                ElseIf FrameInElse(FrameCount - 1) Then
                    AddProblem File, CodeDirectiveElseIfAfterElse, Tokens(First).Start, WordEnd - Tokens(First).Start, ""
                Else
                    FrameLive(FrameCount - 1) = FrameOuter(FrameCount - 1) And Not FrameTaken(FrameCount - 1) And Truth
                    FrameTaken(FrameCount - 1) = FrameTaken(FrameCount - 1) Or Truth
                End If
            Case LineElse
                If FrameCount = 0 Then
                    AddProblem File, CodeDirectiveElseWithoutIf, Tokens(First).Start, WordEnd - Tokens(First).Start, ""
                ElseIf FrameInElse(FrameCount - 1) Then
                    AddProblem File, CodeDirectiveElseWithoutIf, Tokens(First).Start, WordEnd - Tokens(First).Start, ""
                Else
                    FrameInElse(FrameCount - 1) = True
                    FrameLive(FrameCount - 1) = FrameOuter(FrameCount - 1) And Not FrameTaken(FrameCount - 1)
                    FrameTaken(FrameCount - 1) = True
                End If
            Case LineEndIf
                If FrameCount = 0 Then
                    AddProblem File, CodeDirectiveWithoutIf, Tokens(First).Start, WordEnd - Tokens(First).Start, ""
                Else
                    FrameCount = FrameCount - 1
                End If
            Case LineConst
                If Evaluate(State, Context, Expression, Value) Then DefineConstant State, Context, NameToken, Value
            End Select
            If FrameCount = 0 Then Live = True Else Live = FrameLive(FrameCount - 1)
            AddOut Out, OutCount, TokenDirective, Tokens(First).Start, Tokens(LineEnd - 1).Start + Tokens(LineEnd - 1).Length - Tokens(First).Start
            If LineEnd < Count Then AddOut Out, OutCount, TokenLineEnd, Tokens(LineEnd).Start, Tokens(LineEnd).Length
        ElseIf Live Then
            For Index = First To LineEnd
                If Index < Count Then
                    If OutCount > UBound(Out) Then ReDim Preserve Out(0 To 2 * OutCount)
                    Out(OutCount) = Tokens(Index)
                    OutCount = OutCount + 1
                End If
            Next
            NoteOptionCompare Tokens, First, LineEnd, Context
        ElseIf DeadFrom < 0 Then
            DeadFrom = Tokens(First).Start
        End If
        First = LineEnd + 1
    Loop
    If DeadFrom >= 0 Then CloseDeadPart Out, OutCount, DeadStarts, DeadEnds, DeadCount, DeadFrom, Len(Text)
    For Index = 0 To FrameCount - 1
        AddProblem File, CodeDirectiveIfNotClosed, FrameStart(Index), FrameLength(Index), ""
    Next
    SourceScan.ReplaceTokens File, Out, OutCount
    If DeadCount > 0 Then SourceScan.DropProblemsInside File, DeadStarts, DeadEnds, DeadCount
End Sub

' Reads the line from token First to LineEnd (its line end, or the token count) as a
' directive: returns its kind, or LineOrdinary when it is not exactly a directive's
' form. Expression is the node of its expression (If, ElseIf, Const), NameToken the
' token of a #Const name, WordEnd the offset after the directive's word.
Private Function ReadDirective(State As ParseState, Tokens() As SourceToken, ByVal First As Long, ByVal LineEnd As Long, _
        Expression As Long, NameToken As Long, WordEnd As Long) As Long
    Dim Keyword As Long
    Dim Kind As Long
    If First >= LineEnd Then Exit Function
    If Tokens(First).Kind <> TokenHash Then Exit Function
    State.Position = First
    State.ProblemCount = 0
    State.ProblemLine = -1
    State.StackCount = 0
    State.ExpressionDepth = 0
    State.TooDeep = False
    ParseCore.Advance State
    If ParseCore.CurrentKind(State) <> TokenWord Or State.Position >= LineEnd Then Exit Function
    Keyword = ParseCore.CurrentKeyword(State)
    WordEnd = Tokens(State.Position).Start + Tokens(State.Position).Length
    ParseCore.Advance State
    Select Case Keyword
    Case KeywordIf, KeywordElseIf
        Expression = ParseExpressions.ParseExpression(State)
        If State.ProblemCount > 0 Or Not ParseCore.AtKeyword(State, KeywordThen) Then Exit Function
        ParseCore.Advance State
        If Keyword = KeywordIf Then Kind = LineIf Else Kind = LineElseIf
    Case KeywordElse
        Kind = LineElse
    Case KeywordEndIf
        Kind = LineEndIf
    Case KeywordEnd
        If Not ParseCore.AtKeyword(State, KeywordIf) Then Exit Function
        WordEnd = Tokens(State.Position).Start + Tokens(State.Position).Length
        ParseCore.Advance State
        Kind = LineEndIf
    Case KeywordConst
        If ParseCore.CurrentKind(State) <> TokenWord Then Exit Function
        NameToken = State.Position
        ParseCore.Advance State
        If ParseCore.CurrentKind(State) <> TokenEqual Then Exit Function
        ParseCore.Advance State
        Expression = ParseExpressions.ParseExpression(State)
        If State.ProblemCount > 0 Then Exit Function
        Kind = LineConst
    Case Else
        Exit Function
    End Select
    If Not ParseCore.AtLineEnd(State) Then Exit Function
    If State.Position < LineEnd Then Exit Function
    ReadDirective = Kind
End Function

' Works out the condition of #If or #ElseIf as a Boolean; a condition that fails is
' reported and counts as False.
Private Function Condition(State As ParseState, Context As FileDirectives, ByVal Expression As Long) As Boolean
    Dim Value As ConstantValue
    Dim Truth As ConstantValue
    Dim Status As Long
    If Not Evaluate(State, Context, Expression, Value) Then Exit Function
    Status = ConstantFold.FoldConversion(Value, KindBoolean, Settings, Truth)
    If Status <> 0 Then
        ReportStatus State, Context, Expression, Status, ""
        Exit Function
    End If
    Condition = (WholeCompare(Truth.Number, WholeFromLong(0)) <> 0)
End Function

' Works out an expression; reports a failure at the expression and returns False.
Private Function Evaluate(State As ParseState, Context As FileDirectives, ByVal Expression As Long, Value As ConstantValue) As Boolean
    Dim Status As Long
    Dim What As String
    Status = ValueOf(State, Context, Expression, Value, What)
    ' The folder names no operation: Decimal arithmetic, Option Compare Text, the
    ' regional words for True and False.
    If Status = FoldNotBuilt And Len(What) = 0 Then What = "this operation"
    If Status <> 0 Then
        ReportStatus State, Context, Expression, Status, What
        Exit Function
    End If
    Evaluate = True
End Function

' The value of an expression node; returns 0 or the folder's failure, with What
' naming what is not built yet.
Private Function ValueOf(State As ParseState, Context As FileDirectives, ByVal Node As Long, Value As ConstantValue, What As String) As Long
    Dim Item As SyntaxNode
    Dim Left As ConstantValue, Right As ConstantValue
    Dim Status As Long
    Item = State.Tree.Nodes(Node)
    Select Case Item.Kind
    Case NodeLiteral
        ValueOf = LiteralValue(State, Context, Item.FirstToken, Value)
    Case NodeName
        Value = NamedValue(State, Context, Item.FirstToken)
    Case NodeParenthesis
        ValueOf = ValueOf(State, Context, State.Tree.Children(Item.FirstChild), Value, What)
    Case NodeUnary
        Status = ValueOf(State, Context, State.Tree.Children(Item.FirstChild), Right, What)
        If Status = 0 Then
            If Item.Flags = OperatorAdd Then
                Value = Right
            Else
                Status = ConstantFold.FoldOperator(Item.Flags, Left, Right, FormConstant, Context.Mode, Settings, Value)
            End If
        End If
        ValueOf = Status
    Case NodeBinary
        Status = ValueOf(State, Context, State.Tree.Children(Item.FirstChild), Left, What)
        If Status = 0 Then Status = ValueOf(State, Context, State.Tree.Children(Item.FirstChild + 1), Right, What)
        If Status = 0 Then Status = ConstantFold.FoldOperator(Item.Flags, Left, Right, FormConstant, Context.Mode, Settings, Value)
        ValueOf = Status
    Case NodeIndex, NodeMember
        ' VB6 works some functions out here (#Const X = Len("a") is 1; probe directives).
        What = "a function or member in #If or #Const"
        ValueOf = FoldNotBuilt
    Case Else
        ValueOf = FoldNotConstant
    End Select
End Function

' The value of a literal token: a number, text, a date, True, False, Empty or Null;
' Nothing is error 425 (VB6: "Invalid use of object").
Private Function LiteralValue(State As ParseState, Context As FileDirectives, ByVal Token As Long, Value As ConstantValue) As Long
    Dim Piece As String
    Piece = TokenText(State, Context, Token)
    Select Case State.Tokens(Token).Kind
    Case TokenNumber
        LiteralValue = ConstantText.FoldNumberLiteral(Piece, State.Tokens(Token).Flags, Value)
    Case TokenString
        Value = ConstantText.StringLiteralValue(Piece)
    Case TokenDate
        LiteralValue = ConstantText.FoldDateLiteral(Piece, Value)
    Case Else
        Select Case State.Tokens(Token).Flags And (SuffixUnit - 1)
        Case KeywordTrue
            Value = ConstantFold.BooleanConstant(True)
        Case KeywordFalse
            Value = ConstantFold.BooleanConstant(False)
        Case KeywordEmpty
            Value = ConstantFold.KindOnlyConstant(KindEmpty)
        Case KeywordNull
            Value = ConstantFold.KindOnlyConstant(KindNull)
        Case Else
            LiteralValue = 425
        End Select
    End Select
End Function

' The value of a name: a #Const of the file defined before this line, a project
' constant, a name the compiler supplies, or else the Integer 0; held as in a Variant.
Private Function NamedValue(State As ParseState, Context As FileDirectives, ByVal Token As Long) As ConstantValue
    Dim Wanted As String
    Dim Index As Long
    Dim Value As ConstantValue
    Wanted = NameText(State, Context, Token)
    For Index = Context.NameCount - 1 To 0 Step -1
        If Context.Names(Index) = Wanted Then
            Value = Context.Values(Index)
            Value.InVariant = True
            NamedValue = Value
            Exit Function
        End If
    Next
    If Context.InLibrary Then
        Index = FindName(LibraryNames, LibraryCount, Wanted)
        If Index >= 0 Then Value = ConstantFold.WholeConstant(KindInteger, WholeFromLong(LibraryValues(Index)))
    Else
        Index = FindName(ProjectNames, ProjectCount, Wanted)
        If Index >= 0 Then Value = ConstantFold.WholeConstant(KindInteger, WholeFromLong(ProjectValues(Index)))
    End If
    If Index < 0 Then Value = SuppliedValue(Wanted)
    Value.InVariant = True
    NamedValue = Value
End Function

' The index of a name in a list, or -1.
Private Function FindName(Names() As String, ByVal Count As Long, Wanted As String) As Long
    Dim Index As Long
    For Index = 0 To Count - 1
        If Names(Index) = Wanted Then
            FindName = Index
            Exit Function
        End If
    Next
    FindName = -1
End Function

' A name the compiler supplies for #If, or the Integer 0 that a name nobody defined is.
' As VB6: Win16 is 0 and Win32 is 1 (probe directives). The target is 64-bit Windows on
' x64 (Target-Design 4.1): Win64 and TargetX64 are 1, TargetArm64 is 0. IS_IN_IDE is
' False in a program built to run by itself (language-details 6).
Private Function SuppliedValue(Wanted As String) As ConstantValue
    Select Case Wanted
    Case "win32", "win64", "targetx64"
        SuppliedValue = ConstantFold.WholeConstant(KindInteger, WholeFromLong(1))
    Case "is_in_ide"
        SuppliedValue = ConstantFold.BooleanConstant(False)
    Case Else
        SuppliedValue = ConstantFold.WholeConstant(KindInteger, WholeFromLong(0))
    End Select
End Function

' Defines a #Const name; a name the file has defined already is a duplicate.
Private Sub DefineConstant(State As ParseState, Context As FileDirectives, ByVal Token As Long, Value As ConstantValue)
    Dim Wanted As String
    Dim Index As Long
    Wanted = NameText(State, Context, Token)
    For Index = 0 To Context.NameCount - 1
        If Context.Names(Index) = Wanted Then
            AddProblem Context.File, CodeDuplicateDefinition, State.Tokens(Token).Start, State.Tokens(Token).Length, ""
            Exit Sub
        End If
    Next
    If Context.NameCount > UBound(Context.Names) Then
        ReDim Preserve Context.Names(0 To 2 * Context.NameCount - 1)
        ReDim Preserve Context.Values(0 To 2 * Context.NameCount - 1)
    End If
    Context.Names(Context.NameCount) = Wanted
    Context.Values(Context.NameCount) = Value
    Context.NameCount = Context.NameCount + 1
End Sub

' Reports a folder's failure at an expression.
Private Sub ReportStatus(State As ParseState, Context As FileDirectives, ByVal Expression As Long, ByVal Status As Long, What As String)
    Dim Item As SyntaxNode
    Dim Start As Long
    Dim Finish As Long
    Dim Code As Long
    Item = State.Tree.Nodes(Expression)
    Start = State.Tokens(Item.FirstToken).Start
    Finish = State.Tokens(Item.LastToken).Start + State.Tokens(Item.LastToken).Length
    Select Case Status
    Case FoldNotBuilt
        Code = CodeConstantNotBuilt
    Case FoldNotConstant
        Code = CodeConstantRequired
    Case Else
        Code = CodeConstantError + Status
    End Select
    AddProblem Context.File, Code, Start, Finish - Start, What
End Sub

' Notes an ordinary live line Option Compare Text or Option Compare Binary.
Private Sub NoteOptionCompare(Tokens() As SourceToken, ByVal First As Long, ByVal LineEnd As Long, Context As FileDirectives)
    If LineEnd - First < 3 Then Exit Sub
    If WordKeyword(Tokens(First)) <> KeywordOption Then Exit Sub
    If WordKeyword(Tokens(First + 1)) <> KeywordCompare Then Exit Sub
    Select Case WordKeyword(Tokens(First + 2))
    Case KeywordText
        Context.Mode = CompareText
    Case KeywordBinary
        Context.Mode = CompareBinary
    End Select
End Sub

' The keyword number of a word token, or 0.
Private Function WordKeyword(Token As SourceToken) As Long
    If Token.Kind = TokenWord Then WordKeyword = Token.Flags And (SuffixUnit - 1)
End Function

' A token's text.
Private Function TokenText(State As ParseState, Context As FileDirectives, ByVal Token As Long) As String
    TokenText = Mid$(Context.Text, State.Tokens(Token).Start + 1, State.Tokens(Token).Length)
End Function

' A name's text in ASCII lower case, without a type suffix or brackets.
Private Function NameText(State As ParseState, Context As FileDirectives, ByVal Token As Long) As String
    Dim Piece As String
    Dim Suffix As Long
    Piece = TokenText(State, Context, Token)
    Suffix = (State.Tokens(Token).Flags And (FlagBracketed - 1)) \ SuffixUnit
    If Suffix = SuffixLongLong Then
        Piece = Left$(Piece, Len(Piece) - 2)
    ElseIf Suffix <> SuffixNone Then
        Piece = Left$(Piece, Len(Piece) - 1)
    End If
    If (State.Tokens(Token).Flags And FlagBracketed) <> 0 And Len(Piece) >= 2 Then Piece = Mid$(Piece, 2, Len(Piece) - 2)
    NameText = AsciiLower(Piece)
End Function

' Ends a left-out part: one InactiveText token from From to before Finish (0-based
' offsets), and the range for dropping the scanner's faults inside it.
Private Sub CloseDeadPart(Out() As SourceToken, OutCount As Long, DeadStarts() As Long, DeadEnds() As Long, DeadCount As Long, _
        ByVal From As Long, ByVal Finish As Long)
    If Finish <= From Then Exit Sub
    AddOut Out, OutCount, TokenInactiveText, From, Finish - From
    If DeadCount > UBound(DeadStarts) Then
        ReDim Preserve DeadStarts(0 To 2 * DeadCount)
        ReDim Preserve DeadEnds(0 To 2 * DeadCount)
    End If
    DeadStarts(DeadCount) = From
    DeadEnds(DeadCount) = Finish
    DeadCount = DeadCount + 1
End Sub

' Adds a token to the new list.
Private Sub AddOut(Out() As SourceToken, OutCount As Long, ByVal Kind As Long, ByVal Start As Long, ByVal Length As Long)
    If OutCount > UBound(Out) Then ReDim Preserve Out(0 To 2 * OutCount)
    Out(OutCount).Kind = Kind
    Out(OutCount).Flags = 0
    Out(OutCount).Start = Start
    Out(OutCount).Length = Length
    OutCount = OutCount + 1
End Sub

' Records a fault of a file.
Private Sub AddProblem(ByVal File As Long, ByVal Code As Long, ByVal Start As Long, ByVal Length As Long, What As String)
    Dim Count As Long
    Count = Problems(File).Count
    If Count > UBound(Problems(File).Items) Then ReDim Preserve Problems(File).Items(0 To 2 * Count - 1)
    Problems(File).Items(Count).Code = Code
    Problems(File).Items(Count).Start = Start
    Problems(File).Items(Count).Length = Length
    Problems(File).Items(Count).What = What
    Problems(File).Count = Count + 1
End Sub
