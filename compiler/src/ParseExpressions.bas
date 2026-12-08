Attribute VB_Name = "ParseExpressions"
' P4's expressions (Target-Design 6.4; lang-doc/grammar/language.ebnf), and the
' small pieces declarations share: names, type names, As clauses and array
' bounds.
'
' Expressions are parsed by precedence climbing, from the loosest level up:
' Imp, Eqv, Xor, Or, And, Not, the comparisons (= <> < > <= >= Like Is), &,
' + and -, Mod, \, * and /, a sign, ^. Every binary level groups from the
' left, ^ included. VB6's measured rules: a sign after ^ takes the rest of the
' ^ chain (2 ^ -1 ^ 2 is 0.5, E7); comparisons follow one another (1 = 1 = 1
' is False, E12); Not may stand as any operand and takes everything to its
' right that binds tighter than And (E12). a(1) is one Index node, which the
' binder resolves.
'
' Shared source: this module keeps to the profile of Target-Design 5.7.
Option Explicit

' The ways ParseValue ends.
Public Const ValueFull As Long = 0
' At the head of a call statement: a ( with a space before it starts the
' arguments (Foo (1), 2), not an index; so does a . (Show .X in a With).
Public Const ValueStatementHead As Long = 1
' Before ReDim's bounds: no ( at all.
Public Const ValueNoIndex As Long = 2

' The precedence of the levels.
Private Const LevelComparison As Long = 7
Private Const LevelSign As Long = 13
Private Const LevelPower As Long = 14

' Parses an expression.
Public Function ParseExpression(State As ParseState) As Long
    ParseExpression = ParseLevel(State, 1)
End Function

' Parses operands joined by operators of level MinimumLevel and tighter.
Private Function ParseLevel(State As ParseState, ByVal MinimumLevel As Long) As Long
    Dim LeftNode As Long
    Dim Operator As Long
    Dim Level As Long
    Dim Mark As Long
    Dim First As Long
    Dim SignFirst As Long
    Dim SignMark As Long
    Dim Sign As Long
    If Not EnterExpression(State) Then
        ParseLevel = ErrorRestOfLine(State, CodeNestingTooDeep)
        LeaveExpression State
        Exit Function
    End If
    LeftNode = ParseOperand(State)
    Do
        If Not BinaryOperatorAt(State, Operator, Level) Then Exit Do
        If Level < MinimumLevel Then Exit Do
        First = NodeFirstToken(State, LeftNode)
        ' The left operand is on top of the stack: it is the first child.
        Mark = MarkChildren(State) - 1
        Advance State
        If Operator = OperatorPower And (CurrentKind(State) = TokenMinus Or CurrentKind(State) = TokenPlus) Then
            ' E7: the sign takes the rest of the ^ chain.
            If CurrentKind(State) = TokenMinus Then Sign = OperatorNegate Else Sign = OperatorAdd
            SignFirst = State.Position
            SignMark = MarkChildren(State)
            Advance State
            Call ParseLevel(State, LevelPower)
            Call FinishNode(State, NodeUnary, Sign, SignFirst, SignMark)
        Else
            Call ParseLevel(State, Level + 1)
        End If
        LeftNode = FinishNode(State, NodeBinary, Operator, First, Mark)
    Loop
    LeaveExpression State
    ParseLevel = LeftNode
End Function

' Tells whether the current token is a binary operator, with its kind and level.
Private Function BinaryOperatorAt(State As ParseState, Operator As Long, Level As Long) As Boolean
    BinaryOperatorAt = True
    Select Case CurrentKind(State)
    Case TokenEqual
        Operator = OperatorEqual
        Level = LevelComparison
    Case TokenNotEqual
        Operator = OperatorNotEqual
        Level = LevelComparison
    Case TokenLess
        Operator = OperatorLess
        Level = LevelComparison
    Case TokenGreater
        Operator = OperatorGreater
        Level = LevelComparison
    Case TokenLessEqual
        Operator = OperatorLessEqual
        Level = LevelComparison
    Case TokenGreaterEqual
        Operator = OperatorGreaterEqual
        Level = LevelComparison
    Case TokenAmpersand
        Operator = OperatorJoin
        Level = 8
    Case TokenPlus
        Operator = OperatorAdd
        Level = 9
    Case TokenMinus
        Operator = OperatorSubtract
        Level = 9
    Case TokenBackslash
        Operator = OperatorIntegerDivide
        Level = 11
    Case TokenStar
        Operator = OperatorMultiply
        Level = 12
    Case TokenSlash
        Operator = OperatorDivide
        Level = 12
    Case TokenCaret
        Operator = OperatorPower
        Level = LevelPower
    Case TokenWord
        Select Case CurrentKeyword(State)
        Case KeywordImp
            Operator = OperatorImp
            Level = 1
        Case KeywordEqv
            Operator = OperatorEqv
            Level = 2
        Case KeywordXor
            Operator = OperatorXor
            Level = 3
        Case KeywordOr
            Operator = OperatorOr
            Level = 4
        Case KeywordAnd
            Operator = OperatorAnd
            Level = 5
        Case KeywordLike
            Operator = OperatorLike
            Level = LevelComparison
        Case KeywordIs
            Operator = OperatorIs
            Level = LevelComparison
        Case KeywordMod
            Operator = OperatorModulo
            Level = 10
        Case Else
            BinaryOperatorAt = False
        End Select
    Case Else
        BinaryOperatorAt = False
    End Select
End Function

' Parses an operand: Not with what binds tighter than And, a sign with what
' binds tighter than a sign, or a value.
Private Function ParseOperand(State As ParseState) As Long
    Dim First As Long
    Dim Mark As Long
    Dim Operator As Long
    First = State.Position
    Mark = MarkChildren(State)
    If AtKeyword(State, KeywordNot) Then
        Advance State
        Call ParseLevel(State, LevelComparison)
        ParseOperand = FinishNode(State, NodeUnary, OperatorNot, First, Mark)
    ElseIf CurrentKind(State) = TokenMinus Or CurrentKind(State) = TokenPlus Then
        If CurrentKind(State) = TokenMinus Then Operator = OperatorNegate Else Operator = OperatorAdd
        Advance State
        Call ParseLevel(State, LevelSign)
        ParseOperand = FinishNode(State, NodeUnary, Operator, First, Mark)
    Else
        ParseOperand = ParseValue(State, ValueFull)
    End If
End Function

' Parses a value: a primary and what follows it (.name, !name, (arguments)).
Public Function ParseValue(State As ParseState, ByVal Mode As Long) As Long
    Dim First As Long
    Dim Mark As Long
    Dim Value As Long
    First = State.Position
    Value = ParsePrimary(State, Mode)
    Do
        Select Case CurrentKind(State)
        Case TokenDot, TokenBang
            ' At the head of a call statement a . with a space before it starts
            ' the arguments: Show .X in a With (probe binding).
            If Mode = ValueStatementHead And CurrentKind(State) = TokenDot And Not TouchesPrevious(State) Then Exit Do
            Mark = MarkChildren(State) - 1
            If CurrentKind(State) = TokenBang Then
                Advance State
                Call ParseMemberName(State)
                Value = FinishNode(State, NodeMember, MemberBang, First, Mark)
            Else
                Advance State
                Call ParseMemberName(State)
                Value = FinishNode(State, NodeMember, 0, First, Mark)
            End If
        Case TokenOpenParen
            ' Before ReDim's bounds an index stays part of the target only when
            ' a member follows it (ReDim Runs(0).Arguments(0 To 0)).
            If Mode = ValueNoIndex Then
                If Not MemberFollowsParentheses(State) Then Exit Do
            End If
            If Mode = ValueStatementHead And Not TouchesPrevious(State) Then Exit Do
            Mark = MarkChildren(State) - 1
            Advance State
            ParseArgumentsInParentheses State
            Value = FinishNode(State, NodeIndex, 0, First, Mark)
        Case Else
            Exit Do
        End Select
    Loop
    ParseValue = Value
End Function

' Tells whether the token after the ) that matches the ( at the cursor is .
' or ! (looking only within the logical line).
Private Function MemberFollowsParentheses(State As ParseState) As Boolean
    Dim Ahead As Long
    Dim Depth As Long
    Dim Kind As Long
    Ahead = 0
    Do
        Kind = KindAhead(State, Ahead)
        Select Case Kind
        Case 0, TokenLineEnd
            Exit Function
        Case TokenOpenParen
            Depth = Depth + 1
        Case TokenCloseParen
            Depth = Depth - 1
            If Depth = 0 Then Exit Do
        End Select
        Ahead = Ahead + 1
    Loop
    Kind = KindAhead(State, Ahead + 1)
    MemberFollowsParentheses = (Kind = TokenDot Or Kind = TokenBang)
End Function

' Parses what a value starts with.
Private Function ParsePrimary(State As ParseState, ByVal Mode As Long) As Long
    Dim First As Long
    Dim Mark As Long
    Dim Flags As Long
    First = State.Position
    Mark = MarkChildren(State)
    Select Case CurrentKind(State)
    Case TokenNumber, TokenString, TokenDate
        ParsePrimary = TakeLeaf(State, NodeLiteral, 0)
    Case TokenOpenParen
        Advance State
        If EnterExpression(State) Then
            Call ParseExpression(State)
        Else
            Call ErrorRestOfLine(State, CodeNestingTooDeep)
        End If
        LeaveExpression State
        Call ExpectKind(State, TokenCloseParen, ")")
        ParsePrimary = FinishNode(State, NodeParenthesis, 0, First, Mark)
    Case TokenDot, TokenBang
        ' .name and !name inside With.
        Flags = MemberOfWith
        If CurrentKind(State) = TokenBang Then Flags = Flags + MemberBang
        Advance State
        PushNone State
        Call ParseMemberName(State)
        ParsePrimary = FinishNode(State, NodeMember, Flags, First, Mark)
    Case TokenWord
        Select Case CurrentKeyword(State)
        Case KeywordTrue, KeywordFalse, KeywordNothing, KeywordNull, KeywordEmpty
            ParsePrimary = TakeLeaf(State, NodeLiteral, 0)
        Case KeywordNew
            Advance State
            Call ParseTypeName(State)
            ParsePrimary = FinishNode(State, NodeNew, 0, First, Mark)
        Case KeywordTypeOf
            Advance State
            Call ParseValue(State, ValueFull)
            Call ExpectKeyword(State, KeywordIs, "Is")
            Call ParseTypeName(State)
            ParsePrimary = FinishNode(State, NodeTypeOf, 0, First, Mark)
        Case KeywordAddressOf
            Advance State
            Call ParseTypeName(State)
            ParsePrimary = FinishNode(State, NodeAddressOf, 0, First, Mark)
        Case KeywordCallNew
            ' CallNew value gives the new thread's identifier; followed by no
            ' word, CallNew is a program's own name (6.3).
            If KindAhead(State, 1) = TokenWord Then
                Advance State
                Call ParseValue(State, ValueFull)
                ParsePrimary = FinishNode(State, NodeCallNew, 0, First, Mark)
            Else
                ParsePrimary = TakeLeaf(State, NodeName, 0)
            End If
        Case KeywordThen, KeywordElse, KeywordElseIf, KeywordTo, KeywordStep, KeywordEach, KeywordIn, KeywordAs, _
             KeywordIs, KeywordLike, KeywordMod, KeywordAnd, KeywordOr, KeywordXor, KeywordEqv, KeywordImp, KeywordWend, _
             KeywordLoop, KeywordNext, KeywordGoTo, KeywordGoSub, KeywordCase
            AddProblemHere State, CodeExpected, "expression"
            ParsePrimary = EmptyNode(State, NodeError)
        Case Else
            ParsePrimary = TakeLeaf(State, NodeName, 0)
        End Select
    Case Else
        AddProblemHere State, CodeExpected, "expression"
        ParsePrimary = EmptyNode(State, NodeError)
    End Select
End Function

' Parses a member's name after . or !: any word, keywords included.
Private Function ParseMemberName(State As ParseState) As Long
    If CurrentKind(State) = TokenWord Then
        ParseMemberName = TakeLeaf(State, NodeName, 0)
    Else
        AddProblemHere State, CodeExpected, "identifier"
        ParseMemberName = EmptyNode(State, NodeError)
    End If
End Function

' Parses a declared name: any word (the binder decides which words a name
' may be, S4).
Public Function ParseNameLeaf(State As ParseState) As Long
    If CurrentKind(State) = TokenWord Then
        ParseNameLeaf = TakeLeaf(State, NodeName, 0)
    Else
        AddProblemHere State, CodeExpected, "identifier"
        ParseNameLeaf = EmptyNode(State, NodeError)
    End If
End Function

' Parses arguments after "(" up to and with ")": each an expression, a named
' argument (name:=value), ByVal value, or left out between commas.
Public Sub ParseArgumentsInParentheses(State As ParseState)
    If CurrentKind(State) = TokenCloseParen Then
        Advance State
        Exit Sub
    End If
    Do
        If CurrentKind(State) = TokenComma Or CurrentKind(State) = TokenCloseParen Then
            Call EmptyNode(State, NodeMissingArgument)
        Else
            Call ParseArgument(State)
        End If
        If CurrentKind(State) <> TokenComma Then Exit Do
        Advance State
    Loop
    Call ExpectKind(State, TokenCloseParen, ")")
End Sub

' Parses the arguments of a call statement written without parentheses, up to
' the end of the statement or an Else.
Public Sub ParseStatementArguments(State As ParseState)
    Do
        If CurrentKind(State) = TokenComma Then
            Call EmptyNode(State, NodeMissingArgument)
        Else
            Call ParseArgument(State)
        End If
        If CurrentKind(State) <> TokenComma Then Exit Do
        Advance State
        If AtStatementEnd(State) Then
            Call EmptyNode(State, NodeMissingArgument)
            Exit Do
        End If
    Loop
End Sub

' Parses one argument.
Private Function ParseArgument(State As ParseState) As Long
    Dim First As Long
    Dim Mark As Long
    Dim Flags As Long
    First = State.Position
    Mark = MarkChildren(State)
    If CurrentKind(State) = TokenWord And KindAhead(State, 1) = TokenColonEqual Then
        Call TakeLeaf(State, NodeName, 0)
        Advance State
        Flags = ArgumentNamed
    Else
        PushNone State
    End If
    If AtKeyword(State, KeywordByVal) Then
        Advance State
        Flags = Flags + ArgumentByVal
    End If
    Call ParseExpression(State)
    ParseArgument = FinishNode(State, NodeArgument, Flags, First, Mark)
End Function

' Parses a type's name: a word, or names joined by dots.
Public Function ParseTypeName(State As ParseState) As Long
    Dim First As Long
    Dim Mark As Long
    First = State.Position
    Mark = MarkChildren(State)
    If CurrentKind(State) <> TokenWord Then
        AddProblemHere State, CodeExpected, "type"
        ParseTypeName = EmptyNode(State, NodeError)
        Exit Function
    End If
    Advance State
    Do While CurrentKind(State) = TokenDot And KindAhead(State, 1) = TokenWord
        Advance State
        Advance State
    Loop
    ParseTypeName = FinishNode(State, NodeTypeName, 0, First, Mark)
End Function

' Parses "As [New] type [* length]".
Public Function ParseAsType(State As ParseState) As Long
    Dim First As Long
    Dim Mark As Long
    Dim Flags As Long
    First = State.Position
    Mark = MarkChildren(State)
    Advance State
    If AtKeyword(State, KeywordNew) Then
        Advance State
        Flags = AsNew
    End If
    Call ParseTypeName(State)
    If CurrentKind(State) = TokenStar Then
        Advance State
        Call ParseValue(State, ValueFull)
    Else
        PushNone State
    End If
    ' Of names the element type of a native type with Option Element (spec 3.5).
    If AtKeyword(State, KeywordOf) Then
        Advance State
        Call ParseTypeName(State)
    Else
        PushNone State
    End If
    ParseAsType = FinishNode(State, NodeAsType, Flags, First, Mark)
End Function

' Parses "As type" when it is there; otherwise pushes NoNode.
Public Sub ParseOptionalAsType(State As ParseState)
    If AtKeyword(State, KeywordAs) Then
        Call ParseAsType(State)
    Else
        PushNone State
    End If
End Sub

' Parses array bounds "(" [ [lower To] upper { , ... } ] ")".
Public Function ParseBounds(State As ParseState) As Long
    Dim First As Long
    Dim Mark As Long
    Dim BoundFirst As Long
    Dim BoundMark As Long
    First = State.Position
    Mark = MarkChildren(State)
    Advance State
    If CurrentKind(State) <> TokenCloseParen Then
        Do
            BoundFirst = State.Position
            BoundMark = MarkChildren(State)
            Call ParseExpression(State)
            If AtKeyword(State, KeywordTo) Then
                Advance State
                Call ParseExpression(State)
            Else
                InsertNoneBelowTop State
            End If
            Call FinishNode(State, NodeBound, 0, BoundFirst, BoundMark)
            If CurrentKind(State) <> TokenComma Then Exit Do
            Advance State
        Loop
    End If
    Call ExpectKind(State, TokenCloseParen, ")")
    ParseBounds = FinishNode(State, NodeBounds, 0, First, Mark)
End Function
