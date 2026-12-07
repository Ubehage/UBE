Attribute VB_Name = "ParseCore"
' The machinery of P4 (Target-Design 6.4) that the parser's modules share: the
' state of one file's parse, the cursor over its tokens, the building of
' nodes, faults, and the nesting limits.
'
' The cursor stands on significant tokens only: comments and line
' continuations are passed over (they stay in the token list, and nodes span
' them). A logical line ends at a LineEnd token; a statement at a LineEnd or a
' Colon.
'
' Nodes are made bottom-up on a stack: a parse procedure leaves exactly one
' entry on the stack, a node or NoNode, and FinishNode makes a node of the
' entries pushed since a mark. Each parse writes only its own ParseState, so
' files are parsed in parallel without locks.
'
' Shared source: this module keeps to the profile of Target-Design 5.7.
Option Explicit

' A fault found while parsing, reported after the job: a diagnostic code, where,
' and the diagnostic's first argument.
Public Type ParseProblem
    Code As Long
    Start As Long
    Length As Long
    What As String
End Type

' Everything one file's parse works on.
Public Type ParseState
    File As Long
    Tokens() As SourceToken
    TokenCount As Long
    Position As Long                ' the current significant token, or TokenCount
    LastUsed As Long                ' the last token taken, or -1
    Tree As FileTree
    Stack() As Long
    StackCount As Long
    Problems() As ParseProblem
    ProblemCount As Long
    ProblemLine As Long             ' the logical line of the latest fault
    ExpressionDepth As Long
    BlockDepth As Long
    MaxExpressions As Long
    MaxBlocks As Long
    TooDeep As Boolean              ' a nesting limit was passed on this line
    PendingNext As Long             ' For loops still to close by "Next j, i"
End Type

' Starts a parse of a file's tokens.
Public Sub StartParse(State As ParseState, ByVal File As Long)
    State.File = File
    SourceScan.CopyTokens File, State.Tokens, State.TokenCount
    State.Position = 0
    State.LastUsed = -1
    State.Tree.NodeCount = 0
    State.Tree.ChildTotal = 0
    State.Tree.Root = NoNode
    ReDim State.Tree.Nodes(0 To 63)
    ReDim State.Tree.Children(0 To 63)
    ReDim State.Stack(0 To 63)
    State.StackCount = 0
    ReDim State.Problems(0 To 3)
    State.ProblemCount = 0
    State.ProblemLine = -1
    State.ExpressionDepth = 0
    State.BlockDepth = 0
    State.MaxExpressions = HostLimits.MaxNesting(NestingExpressions)
    State.MaxBlocks = HostLimits.MaxNesting(NestingBlocks)
    State.TooDeep = False
    State.PendingNext = 0
    PassInsignificant State
End Sub

' ---- the cursor -------------------------------------------------------------

' Moves past comments and continuations.
Private Sub PassInsignificant(State As ParseState)
    Dim Kind As Long
    Do While State.Position < State.TokenCount
        Kind = State.Tokens(State.Position).Kind
        If Not IsInsignificant(Kind) Then Exit Do
        State.Position = State.Position + 1
    Loop
End Sub

' Tells whether the parser passes over a token of the kind: comments, line
' continuations, and the directive lines and left-out parts of P2.
Private Function IsInsignificant(ByVal Kind As Long) As Boolean
    Select Case Kind
    Case TokenComment, TokenContinuation, TokenDirective, TokenInactiveText
        IsInsignificant = True
    End Select
End Function

' Takes the current token.
Public Sub Advance(State As ParseState)
    If State.Position >= State.TokenCount Then Exit Sub
    State.LastUsed = State.Position
    State.Position = State.Position + 1
    PassInsignificant State
End Sub

' The kind of the current token, or 0 at the end of the file.
Public Function CurrentKind(State As ParseState) As Long
    If State.Position < State.TokenCount Then CurrentKind = State.Tokens(State.Position).Kind
End Function

' The keyword number of the current token, or 0 when it is no keyword.
Public Function CurrentKeyword(State As ParseState) As Long
    If State.Position < State.TokenCount Then
        If State.Tokens(State.Position).Kind = TokenWord Then CurrentKeyword = State.Tokens(State.Position).Flags And (SuffixUnit - 1)
    End If
End Function

' The kind of the significant token Ahead places after the current one.
Public Function KindAhead(State As ParseState, ByVal Ahead As Long) As Long
    Dim Index As Long
    Index = IndexAhead(State, Ahead)
    If Index < State.TokenCount Then KindAhead = State.Tokens(Index).Kind
End Function

' The keyword number of the significant token Ahead places after the current one.
Public Function KeywordAhead(State As ParseState, ByVal Ahead As Long) As Long
    Dim Index As Long
    Index = IndexAhead(State, Ahead)
    If Index < State.TokenCount Then
        If State.Tokens(Index).Kind = TokenWord Then KeywordAhead = State.Tokens(Index).Flags And (SuffixUnit - 1)
    End If
End Function

' The index of the significant token Ahead places after the current one.
Private Function IndexAhead(State As ParseState, ByVal Ahead As Long) As Long
    Dim Index As Long
    Dim Kind As Long
    Index = State.Position
    Do While Ahead > 0 And Index < State.TokenCount
        Index = Index + 1
        Do While Index < State.TokenCount
            Kind = State.Tokens(Index).Kind
            If Not IsInsignificant(Kind) Then Exit Do
            Index = Index + 1
        Loop
        Ahead = Ahead - 1
    Loop
    IndexAhead = Index
End Function

' Tells whether the current token is a word with the given keyword number.
Public Function AtKeyword(State As ParseState, ByVal Keyword As Long) As Boolean
    AtKeyword = (CurrentKeyword(State) = Keyword)
End Function

' Tells whether the current token ends a statement (a line end, a colon or
' the end of the file).
Public Function AtStatementEnd(State As ParseState) As Boolean
    Dim Kind As Long
    Kind = CurrentKind(State)
    AtStatementEnd = (Kind = 0 Or Kind = TokenLineEnd Or Kind = TokenColon)
End Function

' Tells whether the current token ends a logical line.
Public Function AtLineEnd(State As ParseState) As Boolean
    Dim Kind As Long
    Kind = CurrentKind(State)
    AtLineEnd = (Kind = 0 Or Kind = TokenLineEnd)
End Function

' Tells whether the current token stands right after the previous one, with no
' space between (Foo(1) is an index, Foo (1) a call with an argument).
Public Function TouchesPrevious(State As ParseState) As Boolean
    If State.Position < 1 Or State.Position >= State.TokenCount Then Exit Function
    TouchesPrevious = (State.Tokens(State.Position - 1).Start + State.Tokens(State.Position - 1).Length = State.Tokens(State.Position).Start)
End Function

' Passes over line ends and colons between statements.
Public Sub PassSeparators(State As ParseState)
    Dim Kind As Long
    Do
        Kind = CurrentKind(State)
        If Kind <> TokenLineEnd And Kind <> TokenColon Then Exit Do
        If Kind = TokenLineEnd Then State.TooDeep = False
        Advance State
    Loop
End Sub

' Takes the current token when it is a word with the keyword number; otherwise
' reports "Expected: <What>". Returns whether it was there.
Public Function ExpectKeyword(State As ParseState, ByVal Keyword As Long, What As String) As Boolean
    If AtKeyword(State, Keyword) Then
        Advance State
        ExpectKeyword = True
    Else
        AddProblemHere State, CodeExpected, What
    End If
End Function

' Takes the current token when it is of the kind; otherwise reports
' "Expected: <What>". Returns whether it was there.
Public Function ExpectKind(State As ParseState, ByVal Kind As Long, What As String) As Boolean
    If CurrentKind(State) = Kind Then
        Advance State
        ExpectKind = True
    Else
        AddProblemHere State, CodeExpected, What
    End If
End Function

' ---- nodes --------------------------------------------------------------------

' The stack position from which the next node's children start.
Public Function MarkChildren(State As ParseState) As Long
    MarkChildren = State.StackCount
End Function

' Pushes a node or NoNode onto the stack.
Public Sub PushChild(State As ParseState, ByVal Node As Long)
    If State.StackCount > UBound(State.Stack) Then ReDim Preserve State.Stack(0 To 2 * State.StackCount - 1)
    State.Stack(State.StackCount) = Node
    State.StackCount = State.StackCount + 1
End Sub

' Pushes NoNode, for an optional child that is absent.
Public Sub PushNone(State As ParseState)
    PushChild State, NoNode
End Sub

' Puts NoNode below the entry on top of the stack, for an optional child that
' turns out to be absent only after the next child was parsed.
Public Sub InsertNoneBelowTop(State As ParseState)
    PushChild State, State.Stack(State.StackCount - 1)
    State.Stack(State.StackCount - 2) = NoNode
End Sub

' Makes a node of the entries pushed since Mark, from FirstToken to the last
' token taken, and leaves it on the stack in their place. Returns its index.
Public Function FinishNode(State As ParseState, ByVal Kind As Long, ByVal Flags As Long, ByVal FirstToken As Long, ByVal Mark As Long) As Long
    FinishNode = FinishNodeTo(State, Kind, Flags, FirstToken, State.LastUsed, Mark)
End Function

' As FinishNode, with the last token given (FirstToken - 1 for a node with no
' tokens).
Public Function FinishNodeTo(State As ParseState, ByVal Kind As Long, ByVal Flags As Long, ByVal FirstToken As Long, ByVal LastToken As Long, ByVal Mark As Long) As Long
    Dim Count As Long
    Dim Index As Long
    Dim Node As Long
    Count = State.StackCount - Mark
    Do While State.Tree.ChildTotal + Count > UBound(State.Tree.Children) + 1
        ReDim Preserve State.Tree.Children(0 To 2 * (UBound(State.Tree.Children) + 1) - 1)
    Loop
    For Index = 0 To Count - 1
        State.Tree.Children(State.Tree.ChildTotal + Index) = State.Stack(Mark + Index)
    Next
    Node = State.Tree.NodeCount
    If Node > UBound(State.Tree.Nodes) Then ReDim Preserve State.Tree.Nodes(0 To 2 * Node - 1)
    If LastToken < FirstToken Then LastToken = FirstToken - 1
    State.Tree.Nodes(Node).Kind = Kind
    State.Tree.Nodes(Node).Flags = Flags
    State.Tree.Nodes(Node).FirstToken = FirstToken
    State.Tree.Nodes(Node).LastToken = LastToken
    State.Tree.Nodes(Node).FirstChild = State.Tree.ChildTotal
    State.Tree.Nodes(Node).ChildCount = Count
    State.Tree.ChildTotal = State.Tree.ChildTotal + Count
    State.Tree.NodeCount = Node + 1
    State.StackCount = Mark
    PushChild State, Node
    FinishNodeTo = Node
End Function

' Makes a node of the current token alone and takes it.
Public Function TakeLeaf(State As ParseState, ByVal Kind As Long, ByVal Flags As Long) As Long
    Dim First As Long
    Dim Mark As Long
    First = State.Position
    Mark = MarkChildren(State)
    Advance State
    TakeLeaf = FinishNode(State, Kind, Flags, First, Mark)
End Function

' Makes a node with no tokens at the current position.
Public Function EmptyNode(State As ParseState, ByVal Kind As Long) As Long
    EmptyNode = FinishNodeTo(State, Kind, 0, State.Position, State.Position - 1, MarkChildren(State))
End Function

' The first token of a node made already.
Public Function NodeFirstToken(State As ParseState, ByVal Node As Long) As Long
    If Node = NoNode Then
        NodeFirstToken = State.Position
    Else
        NodeFirstToken = State.Tree.Nodes(Node).FirstToken
    End If
End Function

' Reports a fault at the current token and makes an Error node of the rest of
' the logical line.
Public Function ErrorRestOfLine(State As ParseState, ByVal Code As Long, Optional What As String = "") As Long
    Dim First As Long
    Dim Mark As Long
    AddProblemHere State, Code, What
    First = State.Position
    Mark = MarkChildren(State)
    Do While Not AtLineEnd(State)
        Advance State
    Loop
    ErrorRestOfLine = FinishNodeTo(State, NodeError, 0, First, State.Position - 1, Mark)
End Function

' ---- faults ---------------------------------------------------------------------

' Records a fault at the current token (or just after the last one at the end
' of a line). Only the first fault of a logical line is kept, because the
' later ones follow from it.
Public Sub AddProblemHere(State As ParseState, ByVal Code As Long, Optional What As String = "")
    Dim Start As Long
    Dim Length As Long
    Dim Line As Long
    If State.TooDeep Then Exit Sub
    ' The scanner has reported an invalid character already.
    If State.Position < State.TokenCount Then
        If State.Tokens(State.Position).Kind = TokenInvalid Then Exit Sub
    End If
    Line = LineOfToken(State, State.Position)
    If Line = State.ProblemLine Then Exit Sub
    State.ProblemLine = Line
    If State.Position < State.TokenCount And Not AtLineEnd(State) Then
        Start = State.Tokens(State.Position).Start
        Length = State.Tokens(State.Position).Length
    ElseIf State.LastUsed >= 0 Then
        Start = State.Tokens(State.LastUsed).Start + State.Tokens(State.LastUsed).Length
    End If
    AddProblemAt State, Code, Start, Length, What
End Sub

' Records a fault at a token (a block's opening line, for a missing closing
' line), whatever line the cursor is on.
Public Sub AddProblemAtToken(State As ParseState, ByVal Code As Long, ByVal Token As Long, What As String)
    If Token < 0 Or Token >= State.TokenCount Then Exit Sub
    AddProblemAt State, Code, State.Tokens(Token).Start, State.Tokens(Token).Length, What
End Sub

' Records a fault.
Private Sub AddProblemAt(State As ParseState, ByVal Code As Long, ByVal Start As Long, ByVal Length As Long, What As String)
    Dim Count As Long
    Count = State.ProblemCount
    If Count > UBound(State.Problems) Then ReDim Preserve State.Problems(0 To 2 * Count - 1)
    State.Problems(Count).Code = Code
    State.Problems(Count).Start = Start
    State.Problems(Count).Length = Length
    State.ProblemCount = Count + 1
    State.Problems(Count).What = What
End Sub

' A number for the logical line of a token: the count of line ends before it.
' Only equality matters, so the line ends are counted from the latest fault.
Private Function LineOfToken(State As ParseState, ByVal Token As Long) As Long
    Dim Index As Long
    Index = Token
    If Index >= State.TokenCount Then Index = State.TokenCount - 1
    ' The start of the line end before the token stands for its line.
    Do While Index > 0
        If State.Tokens(Index - 1).Kind = TokenLineEnd Then Exit Do
        Index = Index - 1
    Loop
    LineOfToken = Index
End Function

' ---- nesting --------------------------------------------------------------------

' Counts one more level of expression nesting. Returns False, after reporting
' it once for the line, when the seed's limit is passed (5.8 rule 5).
Public Function EnterExpression(State As ParseState) As Boolean
    State.ExpressionDepth = State.ExpressionDepth + 1
    If State.ExpressionDepth > State.MaxExpressions Then
        If Not State.TooDeep Then AddProblemHere State, CodeNestingTooDeep
        State.TooDeep = True
        Exit Function
    End If
    EnterExpression = True
End Function

' Counts one level of expression nesting less.
Public Sub LeaveExpression(State As ParseState)
    State.ExpressionDepth = State.ExpressionDepth - 1
End Sub

' Counts one more level of block nesting. Returns False, after reporting it,
' when the seed's limit is passed.
Public Function EnterBlock(State As ParseState) As Boolean
    State.BlockDepth = State.BlockDepth + 1
    If State.BlockDepth > State.MaxBlocks Then
        If Not State.TooDeep Then AddProblemHere State, CodeNestingTooDeep
        State.TooDeep = True
        Exit Function
    End If
    EnterBlock = True
End Function

' Counts one level of block nesting less.
Public Sub LeaveBlock(State As ParseState)
    State.BlockDepth = State.BlockDepth - 1
End Sub
