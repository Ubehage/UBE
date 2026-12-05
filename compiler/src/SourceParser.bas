Attribute VB_Name = "SourceParser"
' Retains caller-owned syntax trees over immutable source bytes and scanner tokens.
Public Const ModuleNode As Long = 1
Public Const OptionNode As Long = 2
Public Const VariableNode As Long = 3
Public Const ConstantNode As Long = 4
Public Const TypeNode As Long = 5
Public Const FieldNode As Long = 6
Public Const SubNode As Long = 7
Public Const FunctionNode As Long = 8
Public Const ParameterNode As Long = 9
Public Const PrimitiveNode As Long = 10
Public Const BodyNode As Long = 11
Public Const ArrayShapeNode As Long = 12
Public Const NameNode As Long = 13
Public Const MemberNode As Long = 14
Public Const CallNode As Long = 15
Public Const NumberNode As Long = 16
Public Const BooleanNode As Long = 17
Public Const UnaryNode As Long = 18
Public Const BinaryNode As Long = 19
Public Const GroupNode As Long = 20
Public Const AssignmentNode As Long = 21
Public Const IfNode As Long = 22
Public Const ThenNode As Long = 23
Public Const ElseNode As Long = 24
Public Const DoNode As Long = 25
Public Const ExitNode As Long = 26
Public Const GoToNode As Long = 27
Public Const LabelNode As Long = 28
Public Const OnErrorNode As Long = 29
Public Const ThreadStartNode As Long = 30
Public Const StringNode As Long = 31
Public Const WhileNode As Long = 32
Public Const ForNode As Long = 33
Public Const ClassNode As Long = 34
Public Const NewObjectNode As Long = 35
Public Const NothingNode As Long = 36
Public Const SyncLockNode As Long = 37
' An Enum. Its members are not its children: each is a ConstantNode of the module that follows it,
' whose Value is the number of nodes back to this node.
Public Const EnumNode As Long = 38
' An argument left out of a call between two commas, as in "Show 1, , 3".
Public Const OmittedNode As Long = 39
' ReDim of one array. Its children are the name of the array and an ArrayShapeNode with the new
' bounds; a type written after As is kept as the node's type.
Public Const ResizeNode As Long = 40
' Erase of one array. Its child is the name of the array.
Public Const EraseNode As Long = 41
Public Const LibraryNode As Long = 42
' GoSub to a label; the label is the node's name, as for GoTo.
Public Const GoSubNode As Long = 43
' Return to the statement after the last GoSub that has not returned.
Public Const ReturnNode As Long = 44
' On expression GoTo or GoSub with a list of labels. Its first child is the expression; each other
' child is a GoToNode or a GoSubNode for one label, in the order written.
Public Const ComputedBranchNode As Long = 45
' LBound or UBound of an array; the node's Value is the word. Its first child is the array and its
' second, when written, the number of the dimension.
Public Const ArrayBoundNode As Long = 46
' Empty or Null written as a value; the node's Value is the word. With the word Optional it is the
' value a Variant parameter holds when its argument is left out; the parser makes that node itself.
Public Const ValuelessNode As Long = 47

' Value of a ResizeNode written with Preserve.
Public Const KeepsElements As Long = 1

' Value of a ParameterNode declared Optional.
Public Const OptionalParameter As Long = 1

' Value of the hidden ParameterNode that follows an Optional parameter with a default value. It is
' passed ByVal as a Boolean and tells the procedure whether the argument before it was given.
Public Const GivenFlag As Long = 2

' Value of the hidden VariableNode that an Optional ByRef parameter refers to when its argument is
' left out. Its NameToken is the parameter's.
Public Const OmittedStorage As Long = 3

' Value of the VariableNode that holds the tested value of a Select Case. Such a variable has no name
' of its own and takes its type from that value. A NameNode whose Value is not zero refers to the
' VariableNode that many nodes before it.
Public Const SelectValue As Long = 1

' Value of the VariableNode that holds the object of a With. It is a variable of the same hidden kind;
' a member written with a leading dot is read through it.
Public Const WithObject As Long = 2

' Modifier of an AssignmentNode whose failure also skips the statement after it: when the tested value
' of a Select Case cannot be evaluated, none of its Case clauses runs.
Public Const SkipsNextStatement As Long = 1

' Modifier of the AssignmentNode that stores the default value of an Optional parameter. Its value
' must be a constant.
Public Const StoresDefault As Long = 2

' Value of the node of a Property procedure: which of the three it is. A Property Get is a
' FunctionNode. A Property Let or Property Set is a SubNode whose last parameter takes the assigned
' value. The value of an ordinary Sub or Function is zero.
Public Const PropertyGet As Long = 1
Public Const PropertyLet As Long = 2
Public Const PropertySet As Long = 3
' Value of the node of a procedure of a library, written with Declare.
Public Const LibraryProcedure As Long = 4
' Value of a LibraryNode: the text after Lib (zero), the text after Alias, or the name token of the
' procedure where no Alias is written.
Public Const LibraryAlias As Long = 1
Public Const LibraryOwnName As Long = 2

' Diagnostic codes and reasons. Each code is followed by the reasons it is reported with.
' The numbers are part of the compiler's output and tests assert them; do not renumber them.
' Reasons are numbered across the whole module; the gaps are reasons that are no longer reported.

' Code: the source does not follow the grammar.
Private Const MalformedSyntax As Long = 2
Private Const UnexpectedToken As Long = 1
Private Const MissingSpace As Long = 2
Private Const ExpectedLineEnd As Long = 3
Private Const ExpectedAs As Long = 8
Private Const BlockInSingleLineIf As Long = 21
Private Const ExpectedRoleText As Long = 26
Private Const IntrinsicHasBody As Long = 27
Private Const UnterminatedRecord As Long = 29
Private Const FieldInitializer As Long = 30
Private Const EmptyRecord As Long = 31
Private Const InvalidSourceHeader As Long = 32
Private Const InvalidModuleName As Long = 33
Private Const MisplacedOption As Long = 34
Private Const IntrinsicNotProcedure As Long = 35
Private Const VisibilityWithDim As Long = 36
Private Const InvalidTokenStream As Long = 39
Private Const TypeCharacterWithAs As Long = 44
Private Const DeclarationInitializer As Long = 46
Private Const UnterminatedEnum As Long = 47
Private Const EmptyEnum As Long = 48
Private Const RequiredAfterOptional As Long = 49
Private Const ExpectedPropertyKind As Long = 51
Private Const ExpectedLibrary As Long = 52
Private Const ExpectedLibraryProcedure As Long = 53

' Code: the source uses a form the compiler does not support.
Private Const UnsupportedSyntax As Long = 3
Private Const UnknownAttribute As Long = 25
Private Const RecordRepresentation As Long = 28
Private Const ExpectedDeclaration As Long = 37
Private Const DottedTypeName As Long = 40
Private Const InvalidClassMember As Long = 42
Private Const CurrencyType As Long = 45
Private Const ParameterArray As Long = 50
Private Const OptionalInLibrary As Long = 54
Private Const FileMode As Long = 55

' The procedures of the library module NumberedFiles that a file statement calls. The number is
' kept in the Modifier of the statement's CallNode, where an ordinary call has zero.
Public Const LibraryOpenInput As Long = 1
Public Const LibraryCloseNumber As Long = 2
Public Const LibraryCloseAll As Long = 3
Public Const LibraryReadLine As Long = 4
Public Const LibraryOpenOutput As Long = 5
Public Const LibraryOpenAppend As Long = 6
Public Const LibraryPrintValue As Long = 7
Public Const LibraryPrintZone As Long = 8
Public Const LibraryPrintSpaces As Long = 9
Public Const LibraryPrintColumn As Long = 10
Public Const LibraryPrintLineEnd As Long = 11
Public Const LibraryPrintNothing As Long = 12
Public Const LibraryWriteValue As Long = 13
Public Const LibraryWriteComma As Long = 14
Public Const LibraryInputValue As Long = 15
Public Const LibraryOpenBinary As Long = 16
Public Const LibraryOpenBinaryRead As Long = 17
Public Const LibraryOpenBinaryWrite As Long = 18
Public Const LibraryOpenRandom As Long = 19
Public Const LibraryOpenRandomDefault As Long = 20
Public Const LibraryGetNext As Long = 21
Public Const LibraryGetAt As Long = 22
Public Const LibraryPutNext As Long = 23
Public Const LibraryPutAt As Long = 24
Public Const LibrarySeekTo As Long = 25
Public Const LibrarySeekPosition As Long = 26

' Code: a size or nesting limit was exceeded.
Private Const SyntaxLimit As Long = 4
Private Const NestingTooDeep As Long = 7
Private Const InvalidTokenCount As Long = 38

' Code: syntax node storage could not be allocated; Err keeps its number.
Private Const NodeStorageFailure As Long = 5
Private Const NodeStorage As Long = 6

' How tightly some operators bind; OperatorRank gives the whole order.
Private Const AndRank As Long = 5
Private Const NotRank As Long = 6
Private Const ComparisonRank As Long = 7
Private Const SignRank As Long = 13

Public Type SyntaxNode
    Kind As Long
    Value As Long
    Modifier As Long
    IsIntrinsic As Boolean
    NameToken As Long
    TypeFirstToken As Long
    TypeLastToken As Long
    FirstToken As Long
    LastToken As Long
    Parent As Long
    FirstChild As Long
    LastChild As Long
    NextSibling As Long
    ByteStart As Long
    ByteLength As Long
    Utf16Start As Long
    Utf16Length As Long
    [Line] As Long
    Column As Long
End Type

Public Type ParseDiagnostic
    Code As Long
    Reason As Long
    TokenIndex As Long
    ByteOffset As Long
    Utf16Offset As Long
    [Line] As Long
    Column As Long
End Type

Private Type ParserState
    Position As Long
    TokenCount As Long
    NodeCount As Long
    Capacity As Long
    Depth As Long
    ProcedureKind As Long
    DoDepth As Long
    ForDepth As Long
    NextPending As Boolean
    ' The VariableNode that holds the object of the innermost With being parsed, or zero.
    WithHolder As Long
    ' The nodes made while the parameters of a procedure were parsed that belong at the start of its
    ' body, chained by NextSibling until the body exists.
    PendingFirst As Long
    PendingLast As Long
    CancelRemaining As Long
End Type

' Grows candidate storage without publishing incomplete syntax.
Private Intrinsic Function ResizeNodes(ByRef Values() As SyntaxNode, ByVal Count As Long, ByVal Preserve As Boolean) As Boolean
Attribute ResizeNodes.UBE_Primitive = "Array.TryResize"
End Function

' Reads the actual retained token extent before indexing caller storage.
Private Intrinsic Function TokenLength(ByRef Values() As SourceScanner.SourceToken) As Long
Attribute TokenLength.UBE_Primitive = "Array.Length"
End Function

' Reads the actual immutable source extent before validating token spans.
Private Intrinsic Function SourceLength(ByRef Values() As Byte) As Long
Attribute SourceLength.UBE_Primitive = "Array.Length"
End Function

' Records the first located rejection; helper failures are propagated to the public boundary.
Private Function Reject(ByRef T() As SourceScanner.SourceToken, ByRef S As ParserState, ByRef D As ParseDiagnostic, ByVal Code As Long, ByVal Reason As Long) As Boolean
    Dim Index As Long
    On Error GoTo Failed
    If D.Code <> 0 Then Exit Function
    D.Code = Code
    D.Reason = Reason
    Index = S.Position
    If Index >= S.TokenCount Then Index = S.TokenCount - 1
    If Index < 0 Then Index = 0
    D.TokenIndex = Index
    If S.TokenCount > 0 Then
        D.ByteOffset = T(Index).ByteStart
        D.Utf16Offset = T(Index).Utf16Start
        D.Line = T(Index).Line
        D.Column = T(Index).Column
    End If
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Reads a bounded token classification with an EOF sentinel.
' Counts inspected tokens/nodes without exposing partial syntax or changing Err.
Private Function Checkpoint(ByRef T() As SourceScanner.SourceToken, ByRef S As ParserState, ByRef D As ParseDiagnostic) As Boolean
    If D.Code <> 0 Then Exit Function
    If S.CancelRemaining = 0 Then
        If ThreadPrimitives.StopRequested() Then Checkpoint = Reject(T, S, D, SourceScanner.Cancelled, 0): Exit Function
        S.CancelRemaining = 256
    End If
    S.CancelRemaining = S.CancelRemaining - 1
    Checkpoint = True
End Function

Private Function KindAt(ByRef T() As SourceScanner.SourceToken, ByRef S As ParserState, ByVal Ahead As Long) As Long
    Dim Index As Long
    On Error GoTo Failed
    Index = S.Position + Ahead
    If Index < 0 Or Index >= S.TokenCount Then KindAt = SourceScanner.EndToken: Exit Function
    KindAt = T(Index).Kind
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Classifies ordinary keyword and punctuation spellings through shared token helpers.
Private Function CodeAt(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef S As ParserState, ByVal Ahead As Long) As Long
    On Error GoTo Failed
    CodeAt = SyntaxTokens.TokenCode(B, T, S.Position + Ahead, S.TokenCount)
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Requires whitespace where the language grammar specifies spacing1.
Private Function RequireSpace(ByRef T() As SourceScanner.SourceToken, ByRef S As ParserState, ByRef D As ParseDiagnostic) As Boolean
    On Error GoTo Failed
    If S.Position > 0 And S.Position < S.TokenCount Then
        If T(S.Position - 1).ByteStart + T(S.Position - 1).ByteLength >= T(S.Position).ByteStart Then
            RequireSpace = Reject(T, S, D, MalformedSyntax, MissingSpace): Exit Function
        End If
    End If
    RequireSpace = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Requires one classified terminal and advances only on a match.
Private Function Expect(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef S As ParserState, ByRef D As ParseDiagnostic, ByVal Code As Long) As Boolean
    On Error GoTo Failed
    If CodeAt(B, T, S, 0) <> Code Then Expect = Reject(T, S, D, MalformedSyntax, UnexpectedToken): Exit Function
    S.Position = S.Position + 1
    Expect = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Consumes one logical newline without admitting trailing unsupported syntax.
Private Function EndLine(ByRef T() As SourceScanner.SourceToken, ByRef S As ParserState, ByRef D As ParseDiagnostic) As Boolean
    On Error GoTo Failed
    If KindAt(T, S, 0) <> SourceScanner.NewlineToken Then EndLine = Reject(T, S, D, MalformedSyntax, ExpectedLineEnd): Exit Function
    S.Position = S.Position + 1
    EndLine = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Skips empty logical lines without consuming the EOF token.
Private Function SkipLines(ByRef T() As SourceScanner.SourceToken, ByRef S As ParserState, ByRef D As ParseDiagnostic) As Boolean
    On Error GoTo Failed
    Do While KindAt(T, S, 0) = SourceScanner.NewlineToken
        If Not Checkpoint(T, S, D) Then Exit Function
        S.Position = S.Position + 1
    Loop
    SkipLines = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Retains an identifier token; member names may use ordinary reserved words.
Private Function ReadName(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef S As ParserState, ByRef D As ParseDiagnostic, ByVal Member As Boolean) As Long
    Dim Code As Long
    On Error GoTo Failed
    If SyntaxTokens.IsIdentifierToken(B, T, S.Position, S.TokenCount, Member) = False Then
        ReadName = -1
        Code = 3
        If Member Or KindAt(T, S, 0) = SourceScanner.NewlineToken Or KindAt(T, S, 0) = SourceScanner.EndToken Then Code = 2
        Reject T, S, D, Code, 4
        Exit Function
    End If
    ReadName = S.Position
    S.Position = S.Position + 1
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Allocates one durable one-based node ID inside a bounded candidate array.
Private Function NewNode(ByRef T() As SourceScanner.SourceToken, ByRef N() As SyntaxNode, ByRef S As ParserState, ByRef D As ParseDiagnostic, ByVal Kind As Long, ByVal Start As Long) As Long
    Dim Capacity As Long
    Dim Index As Long
    On Error GoTo Failed
    If Not Checkpoint(T, S, D) Then Exit Function
    If S.NodeCount = 2147483647 Then Reject T, S, D, 4, 5: Exit Function
    If S.NodeCount = S.Capacity Then
        If S.Capacity > 1073741823 Then
            Capacity = 2147483647
        Else
            Capacity = S.Capacity + S.Capacity
        End If
        If Capacity = 0 Then Capacity = 128

        If ResizeNodes(N, Capacity, True) = False Then Reject T, S, D, 5, 6: Exit Function
        S.Capacity = Capacity
    End If
    Index = S.NodeCount
    S.NodeCount = S.NodeCount + 1
    N(Index).Kind = Kind
    N(Index).NameToken = -1
    N(Index).TypeFirstToken = -1
    N(Index).TypeLastToken = -1
    N(Index).FirstToken = Start
    N(Index).LastToken = Start - 1
    N(Index).ByteStart = T(Start).ByteStart
    N(Index).Utf16Start = T(Start).Utf16Start
    N(Index).Line = T(Start).Line
    N(Index).Column = T(Start).Column
    NewNode = Index + 1
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Completes inclusive token and physical source spans; empty bodies remain zero length.
Private Sub FinishNode(ByRef T() As SourceScanner.SourceToken, ByRef N() As SyntaxNode, ByRef S As ParserState, ByVal Node As Long)
    Dim Index As Long
    Dim Last As Long
    On Error GoTo Failed
    Index = Node - 1
    Last = S.Position - 1
    N(Index).LastToken = Last
    If Last < N(Index).FirstToken Then Exit Sub
    N(Index).ByteLength = T(Last).ByteStart + T(Last).ByteLength - N(Index).ByteStart
    N(Index).Utf16Length = T(Last).Utf16Start + T(Last).Utf16Length - N(Index).Utf16Start
    Exit Sub
Failed:
    Err.Raise Err.Number
End Sub

' Attaches an existing subtree exactly once in source evaluation order.
Private Sub AddChild(ByRef N() As SyntaxNode, ByVal Parent As Long, ByVal Child As Long)
    Dim Tail As Long
    On Error GoTo Failed
    N(Child - 1).Parent = Parent
    Tail = N(Parent - 1).LastChild
    If Tail = 0 Then
        N(Parent - 1).FirstChild = Child
    Else
        N(Tail - 1).NextSibling = Child
    End If
    N(Parent - 1).LastChild = Child
    Exit Sub
Failed:
    Err.Raise Err.Number
End Sub

' Bounds recursive syntax before descent, independently of runtime call depth.
Private Function EnterSyntax(ByRef T() As SourceScanner.SourceToken, ByRef S As ParserState, ByRef D As ParseDiagnostic) As Boolean
    On Error GoTo Failed
    If S.Depth >= 48 Then EnterSyntax = Reject(T, S, D, SyntaxLimit, NestingTooDeep): Exit Function
    S.Depth = S.Depth + 1
    EnterSyntax = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Rejects dots embedded in decoded type-name components, which would erase qualification boundaries.
Private Function TypeComponent(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef S As ParserState, ByRef D As ParseDiagnostic, ByVal Index As Long) As Boolean
    Dim Position As Long
    Dim Finish As Long
    On Error GoTo Failed
    Position = T(Index).ByteStart
    Finish = Position + T(Index).ByteLength
    Do While Position < Finish
        If Not Checkpoint(T, S, D) Then Exit Function
        If B(Position) = 46 Then TypeComponent = Reject(T, S, D, UnsupportedSyntax, DottedTypeName): Exit Function
        Position = Position + 1
    Loop
    TypeComponent = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Recognizes a VB6 type-declaration character: one of % & ! # $ @ written directly after a name.
' A ! directly followed by another name is not one. Returns the token code, or zero.
Private Function TypeCharacterAt(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef S As ParserState, ByVal Ahead As Long) As Long
    Dim Index As Long
    Dim Code As Long
    Dim Kind As Long
    On Error GoTo Failed
    Index = S.Position + Ahead
    If Index < 1 Or Index >= S.TokenCount Then Exit Function
    Kind = T(Index - 1).Kind
    If Kind <> SourceScanner.WordToken And Kind <> SourceScanner.IdentifierToken Then Exit Function
    If T(Index - 1).ByteStart + T(Index - 1).ByteLength <> T(Index).ByteStart Then Exit Function
    Code = CodeAt(B, T, S, Ahead)
    If SyntaxTokens.TypeCharacterType(Code) = 0 And Code <> SyntaxTokens.SymAt Then Exit Function
    If Code = SyntaxTokens.SymBang And Index + 1 < S.TokenCount Then
        Kind = T(Index + 1).Kind
        If Kind = SourceScanner.WordToken Or Kind = SourceScanner.IdentifierToken Then
            If T(Index).ByteStart + T(Index).ByteLength = T(Index + 1).ByteStart Then Exit Function
        End If
    End If
    TypeCharacterAt = Code
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Reads the type-declaration character after a declared name, if there is one, as the declared type.
Private Function ReadTypeCharacter(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SyntaxNode, ByRef S As ParserState, ByRef D As ParseDiagnostic, ByVal Node As Long, ByRef Found As Boolean) As Boolean
    Dim Code As Long
    On Error GoTo Failed
    Found = False
    Code = TypeCharacterAt(B, T, S, 0)
    If Code = SyntaxTokens.SymAt Then ReadTypeCharacter = Reject(T, S, D, UnsupportedSyntax, CurrencyType): Exit Function
    If Code <> 0 Then
        N(Node - 1).TypeFirstToken = S.Position
        N(Node - 1).TypeLastToken = S.Position
        S.Position = S.Position + 1
        Found = True
    End If
    ReadTypeCharacter = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Reads the type of a declaration whose name may carry a type-declaration character.
' VB6 does not allow both the character and an As clause. With neither, the node keeps no type: a
' constant then takes the type of its value, and anything else is a Variant (HasNoWrittenType).
Private Function ReadDeclaredType(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SyntaxNode, ByRef S As ParserState, ByRef D As ParseDiagnostic, ByVal Node As Long, ByVal HasTypeCharacter As Boolean) As Boolean
    On Error GoTo Failed
    If CodeAt(B, T, S, 0) = SyntaxTokens.KwAs Then
        If HasTypeCharacter Then ReadDeclaredType = Reject(T, S, D, MalformedSyntax, TypeCharacterWithAs): Exit Function
        ReadDeclaredType = ReadType(B, T, N, S, D, Node)
        Exit Function
    End If
    ReadDeclaredType = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Tells whether a node is a variable, a parameter or a Function that was written without a type and is
' therefore a Variant, as in VB6. The hidden variable an Optional ByRef parameter refers to has the
' type of that parameter. The other hidden variables and parameters the parser adds have no written
' type either; they get theirs from what they hold.
Public Function HasNoWrittenType(ByRef N As SyntaxNode) As Boolean
    On Error GoTo Failed
    If N.TypeFirstToken >= 0 Then Exit Function
    If N.Kind = VariableNode Then
        HasNoWrittenType = N.Value = 0 Or N.Value = OmittedStorage
    ElseIf N.Kind = ParameterNode Then
        HasNoWrittenType = N.Value <> GivenFlag
    ElseIf N.Kind = FunctionNode Then
        HasNoWrittenType = True
    End If
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Records the type-declaration character written after a name in an expression, for the binder to check.
Private Function ReadNameTypeCharacter(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SyntaxNode, ByRef S As ParserState, ByRef D As ParseDiagnostic, ByVal Node As Long) As Boolean
    Dim Code As Long
    On Error GoTo Failed
    Code = TypeCharacterAt(B, T, S, 0)
    If Code = SyntaxTokens.SymAt Then ReadNameTypeCharacter = Reject(T, S, D, UnsupportedSyntax, CurrencyType): Exit Function
    If Code <> 0 Then
        N(Node - 1).Modifier = Code
        S.Position = S.Position + 1
    End If
    ReadNameTypeCharacter = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Retains one scalar or qualified nominal type spelling for declarations and construction.
Private Function ReadTypeName(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SyntaxNode, ByRef S As ParserState, ByRef D As ParseDiagnostic, ByVal Node As Long) As Boolean
    Dim Start As Long
    Dim Code As Long
    Dim NameIndex As Long
    On Error GoTo Failed
    Start = S.Position
    Code = CodeAt(B, T, S, 0)
    If Code = SyntaxTokens.KwBoolean Or Code = SyntaxTokens.KwByte Or Code = SyntaxTokens.KwInteger Or Code = SyntaxTokens.KwLong Or Code = SyntaxTokens.KwLongLong Or Code = SyntaxTokens.KwSingle Or Code = SyntaxTokens.KwDouble Or Code = SyntaxTokens.KwString Or Code = SyntaxTokens.KwVariant Or Code = SyntaxTokens.KwObject Then
        S.Position = S.Position + 1
    ElseIf Code = SyntaxTokens.KwAny And S.ProcedureKind = SyntaxTokens.KwDeclare And N(Node - 1).Kind = ParameterNode Then
        ' Any is a type only for a parameter of a library procedure, as in VB6.
        S.Position = S.Position + 1
    Else
        NameIndex = ReadName(B, T, S, D, False)
        If NameIndex < 0 Then Exit Function
        If TypeComponent(B, T, S, D, NameIndex) = False Then Exit Function
        Do While CodeAt(B, T, S, 0) = SyntaxTokens.SymDot
            If Not Checkpoint(T, S, D) Then Exit Function
            S.Position = S.Position + 1
            NameIndex = ReadName(B, T, S, D, True)
            If NameIndex < 0 Then Exit Function
            If TypeComponent(B, T, S, D, NameIndex) = False Then Exit Function
        Loop
    End If
    N(Node - 1).TypeFirstToken = Start
    N(Node - 1).TypeLastToken = S.Position - 1
    ReadTypeName = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Requires an explicit As clause before reading the shared type spelling.
Private Function ReadType(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SyntaxNode, ByRef S As ParserState, ByRef D As ParseDiagnostic, ByVal Node As Long) As Boolean
    On Error GoTo Failed
    If CodeAt(B, T, S, 0) <> SyntaxTokens.KwAs Then ReadType = Reject(T, S, D, MalformedSyntax, ExpectedAs): Exit Function
    If RequireSpace(T, S, D) = False Then Exit Function
    S.Position = S.Position + 1
    If RequireSpace(T, S, D) = False Then Exit Function
    ReadType = ReadTypeName(B, T, N, S, D, Node)
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Tells whether the token Ahead is a dot that continues the name before it. Inside a With, a dot with
' space before it begins a member of the With object instead, as in "Show .Name".
Private Function MemberDotAt(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef S As ParserState, ByVal Ahead As Long) As Boolean
    Dim Index As Long
    On Error GoTo Failed
    If CodeAt(B, T, S, Ahead) <> SyntaxTokens.SymDot Then Exit Function
    Index = S.Position + Ahead
    If S.WithHolder <> 0 And Index > 0 Then
        If T(Index - 1).ByteStart + T(Index - 1).ByteLength <> T(Index).ByteStart Then Exit Function
    End If
    MemberDotAt = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Builds ordinary qualified names without assigning runtime meaning to any spelling.
' Inside a With, a name may begin with a dot; it then begins at the object the With holds.
Private Function ParseName(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SyntaxNode, ByRef S As ParserState, ByRef D As ParseDiagnostic) As Long
    Dim Start As Long
    Dim NameIndex As Long
    Dim Node As Long
    Dim Member As Long
    Dim Leading As Boolean
    On Error GoTo Failed
    Start = S.Position
    Leading = S.WithHolder <> 0 And CodeAt(B, T, S, 0) = SyntaxTokens.SymDot
    If Leading Then
        Node = HeldValueReference(B, T, N, S, D, S.WithHolder, Start)
        If Node = 0 Then Exit Function
    Else
        If CodeAt(B, T, S, 0) = SyntaxTokens.KwMe Then
            NameIndex = S.Position
            S.Position = S.Position + 1
        Else
            NameIndex = ReadName(B, T, S, D, False)
        End If
        If NameIndex < 0 Then Exit Function
        Node = NewNode(T, N, S, D, NameNode, Start)
        If Node = 0 Then Exit Function
        N(Node - 1).NameToken = NameIndex
        If Not ReadNameTypeCharacter(B, T, N, S, D, Node) Then Exit Function
        FinishNode T, N, S, Node
    End If
    Do While Leading Or MemberDotAt(B, T, S, 0)
        Leading = False
        If Not Checkpoint(T, S, D) Then Exit Function
        S.Position = S.Position + 1
        NameIndex = ReadName(B, T, S, D, True)
        If NameIndex < 0 Then Exit Function
        Member = NewNode(T, N, S, D, MemberNode, Start)
        If Member = 0 Then Exit Function
        N(Member - 1).NameToken = NameIndex
        If Not ReadNameTypeCharacter(B, T, N, S, D, Member) Then Exit Function
        AddChild N, Member, Node
        Node = Member
        FinishNode T, N, S, Node
    Loop
    ParseName = Node
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Parses an argument written "ByVal value": the value itself is passed where the parameter of a library
' procedure is ByRef. It is kept as a UnaryNode whose operator is ByVal.
Private Function ParsePassedValue(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SyntaxNode, ByRef S As ParserState, ByRef D As ParseDiagnostic) As Long
    Dim Node As Long
    Dim Value As Long
    On Error GoTo Failed
    Node = NewNode(T, N, S, D, UnaryNode, S.Position)
    If Node = 0 Then Exit Function
    N(Node - 1).Value = SyntaxTokens.KwByVal
    S.Position = S.Position + 1
    If RequireSpace(T, S, D) = False Then Exit Function
    Value = ParseExpression(B, T, N, S, D, 1)
    If Value = 0 Then Exit Function
    AddChild N, Node, Value
    FinishNode T, N, S, Node
    ParsePassedValue = Node
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Parses one argument of a call. Where a comma stands instead of a value the argument is left out,
' and an OmittedNode keeps its place.
Private Function ParseArgument(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SyntaxNode, ByRef S As ParserState, ByRef D As ParseDiagnostic) As Long
    On Error GoTo Failed
    If CodeAt(B, T, S, 0) = SyntaxTokens.SymComma Then
        ParseArgument = NewNode(T, N, S, D, OmittedNode, S.Position)
    ElseIf CodeAt(B, T, S, 0) = SyntaxTokens.KwByVal Then
        ParseArgument = ParsePassedValue(B, T, N, S, D)
    Else
        ParseArgument = ParseExpression(B, T, N, S, D, 1)
    End If
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Parses positional parenthesized arguments into an existing call node.
Private Function CallArguments(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SyntaxNode, ByRef S As ParserState, ByRef D As ParseDiagnostic, ByVal Node As Long) As Boolean
    Dim Argument As Long
    On Error GoTo Failed
    If Expect(B, T, S, D, SyntaxTokens.SymOpen) = False Then Exit Function
    If CodeAt(B, T, S, 0) <> SyntaxTokens.SymClose Then
        Do
            If Not Checkpoint(T, S, D) Then Exit Function
            Argument = ParseArgument(B, T, N, S, D)
            If Argument = 0 Then Exit Function
            AddChild N, Node, Argument
            If CodeAt(B, T, S, 0) <> SyntaxTokens.SymComma Then Exit Do
            S.Position = S.Position + 1
        Loop
    End If
    CallArguments = Expect(B, T, S, D, SyntaxTokens.SymClose)
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Parses a thread target using the explicit Call target and argument syntax.
Private Function ParseThreadStart(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SyntaxNode, ByRef S As ParserState, ByRef D As ParseDiagnostic) As Long
    Dim Start As Long
    Dim Target As Long
    Dim Node As Long
    On Error GoTo Failed
    Start = S.Position
    S.Position = S.Position + 1
    If RequireSpace(T, S, D) = False Then Exit Function
    Target = ParseName(B, T, N, S, D)
    If Target = 0 Then Exit Function
    Node = NewNode(T, N, S, D, ThreadStartNode, Start)
    If Node = 0 Then Exit Function
    AddChild N, Node, Target
    If CodeAt(B, T, S, 0) = SyntaxTokens.SymOpen Then
        If CallArguments(B, T, N, S, D, Node) = False Then Exit Function
    End If
    FinishNode T, N, S, Node
    ParseThreadStart = Node
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Retains call, index and field postfix syntax for later declaration-based binding.
Private Function ParsePostfix(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SyntaxNode, ByRef S As ParserState, ByRef D As ParseDiagnostic) As Long
    Dim Start As Long
    Dim Node As Long
    Dim Child As Long
    Dim NameIndex As Long
    Dim Code As Long
    On Error GoTo Failed
    Start = S.Position
    Node = ParseName(B, T, N, S, D)
    If Node = 0 Then Exit Function
    Do
        If Not Checkpoint(T, S, D) Then Exit Function
        Code = CodeAt(B, T, S, 0)
        If Code = SyntaxTokens.SymOpen Then
            Child = Node
            Node = NewNode(T, N, S, D, CallNode, Start)
            If Node = 0 Then Exit Function
            AddChild N, Node, Child
            If CallArguments(B, T, N, S, D, Node) = False Then Exit Function
        ElseIf MemberDotAt(B, T, S, 0) Then
            S.Position = S.Position + 1
            NameIndex = ReadName(B, T, S, D, True)
            If NameIndex < 0 Then Exit Function
            Child = Node
            Node = NewNode(T, N, S, D, MemberNode, Start)
            If Node = 0 Then Exit Function
            N(Node - 1).NameToken = NameIndex
            If Not ReadNameTypeCharacter(B, T, N, S, D, Node) Then ParsePostfix = 0: Exit Function
            AddChild N, Node, Child
        Else
            Exit Do
        End If
        FinishNode T, N, S, Node
    Loop
    ParsePostfix = Node
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' How tightly an operator between two values binds, as in Visual Basic 6, or zero for a token that
' is no such operator. From the loosest: Imp, Eqv, Xor, Or, And, Not (NotRank), the comparisons,
' &, + and -, Mod, \, * and /, a sign before a value (SignRank), and ^.
Private Function OperatorRank(ByVal Code As Long) As Long
    If Code = SyntaxTokens.KwImp Then OperatorRank = 1
    If Code = SyntaxTokens.KwEqv Then OperatorRank = 2
    If Code = SyntaxTokens.KwXor Then OperatorRank = 3
    If Code = SyntaxTokens.KwOr Then OperatorRank = 4
    If Code = SyntaxTokens.KwAnd Then OperatorRank = AndRank
    If Code = SyntaxTokens.SymEqual Or Code = SyntaxTokens.SymNotEqual Or Code = SyntaxTokens.SymLess Or Code = SyntaxTokens.SymGreater Or Code = SyntaxTokens.SymLessEqual Or Code = SyntaxTokens.SymGreaterEqual Then OperatorRank = ComparisonRank
    If Code = SyntaxTokens.KwIs Then OperatorRank = ComparisonRank
    If Code = SyntaxTokens.SymAmpersand Then OperatorRank = 8
    If Code = SyntaxTokens.SymPlus Or Code = SyntaxTokens.SymMinus Then OperatorRank = 9
    If Code = SyntaxTokens.SymStar Or Code = SyntaxTokens.SymSlash Then OperatorRank = 12
    If Code = SyntaxTokens.SymBackslash Then OperatorRank = 11
    If Code = SyntaxTokens.KwMod Then OperatorRank = 10
    If Code = SyntaxTokens.SymCaret Then OperatorRank = 14
End Function

' Parses LBound or UBound with its array and, when written, the number of the dimension.
Private Function ParseArrayBound(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SyntaxNode, ByRef S As ParserState, ByRef D As ParseDiagnostic) As Long
    Dim Start As Long
    Dim Node As Long
    Dim Child As Long
    Dim Code As Long
    On Error GoTo Failed
    Start = S.Position
    Code = CodeAt(B, T, S, 0)
    S.Position = S.Position + 1
    If Not Expect(B, T, S, D, SyntaxTokens.SymOpen) Then Exit Function
    Node = NewNode(T, N, S, D, ArrayBoundNode, Start)
    If Node = 0 Then Exit Function
    N(Node - 1).Value = Code
    Child = ParseExpression(B, T, N, S, D, 1)
    If Child = 0 Then Exit Function
    AddChild N, Node, Child
    If CodeAt(B, T, S, 0) = SyntaxTokens.SymComma Then
        S.Position = S.Position + 1
        Child = ParseExpression(B, T, N, S, D, 1)
        If Child = 0 Then Exit Function
        AddChild N, Node, Child
    End If
    If Not Expect(B, T, S, D, SyntaxTokens.SymClose) Then Exit Function
    ParseArrayBound = Node
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Parses literal, grouped and unary primaries with retained source spelling.
Private Function ParsePrimary(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SyntaxNode, ByRef S As ParserState, ByRef D As ParseDiagnostic, ByVal OperandMinimum As Long) As Long
    Dim Start As Long
    Dim Node As Long
    Dim Child As Long
    Dim Code As Long
    Dim Minimum As Long
    Dim Kind As Long
    On Error GoTo Failed
    Start = S.Position
    Code = CodeAt(B, T, S, 0)
    Kind = KindAt(T, S, 0)
    If Code = SyntaxTokens.KwCallNew Then
        Node = ParseThreadStart(B, T, N, S, D)
        If Node = 0 Then Exit Function
    ElseIf Code = SyntaxTokens.KwNew Then
        S.Position = S.Position + 1
        If Not RequireSpace(T, S, D) Then Exit Function
        Node = NewNode(T, N, S, D, NewObjectNode, Start)
        If Node = 0 Then Exit Function
        If Not ReadTypeName(B, T, N, S, D, Node) Then Exit Function
    ElseIf Code = SyntaxTokens.KwNothing Then
        S.Position = S.Position + 1
        Node = NewNode(T, N, S, D, NothingNode, Start)
        If Node = 0 Then Exit Function
    ElseIf Code = SyntaxTokens.KwNull Or Code = SyntaxTokens.KwEmpty Then
        S.Position = S.Position + 1
        Node = NewNode(T, N, S, D, ValuelessNode, Start)
        If Node = 0 Then Exit Function
        N(Node - 1).Value = Code
    ElseIf Code = SyntaxTokens.KwSeek And CodeAt(B, T, S, 1) = SyntaxTokens.SymOpen Then
        Node = ParseSeekFunction(B, T, N, S, D)
        If Node = 0 Then Exit Function
    ElseIf Code = SyntaxTokens.KwLbound Or Code = SyntaxTokens.KwUbound Then
        Node = ParseArrayBound(B, T, N, S, D)
        If Node = 0 Then Exit Function
    ElseIf Code = SyntaxTokens.SymPlus Or Code = SyntaxTokens.SymMinus Or Code = SyntaxTokens.KwNot Then
        S.Position = S.Position + 1
        Node = NewNode(T, N, S, D, UnaryNode, Start)
        If Node = 0 Then Exit Function
        N(Node - 1).Value = Code
        Minimum = SignRank
        ' A signed exponent must not absorb the next left-associative power.
        If OperandMinimum > Minimum Then Minimum = OperandMinimum
        If Code = SyntaxTokens.KwNot Then
            Minimum = NotRank
            If RequireSpace(T, S, D) = False Then Exit Function
        End If
        Child = ParseExpression(B, T, N, S, D, Minimum)
        If Child = 0 Then Exit Function
        AddChild N, Node, Child
    ElseIf Code = SyntaxTokens.SymOpen Then
        S.Position = S.Position + 1
        Node = NewNode(T, N, S, D, GroupNode, Start)
        If Node = 0 Then Exit Function
        Child = ParseExpression(B, T, N, S, D, 1)
        If Child = 0 Then Exit Function
        AddChild N, Node, Child
        If Expect(B, T, S, D, SyntaxTokens.SymClose) = False Then Exit Function
    ElseIf Kind = SourceScanner.NumberToken Then
        S.Position = S.Position + 1
        Node = NewNode(T, N, S, D, NumberNode, Start)
        If Node = 0 Then Exit Function
        N(Node - 1).NameToken = Start
    ElseIf Kind = SourceScanner.StringToken Then
        S.Position = S.Position + 1
        Node = NewNode(T, N, S, D, StringNode, Start)
        If Node = 0 Then Exit Function
        N(Node - 1).NameToken = Start
    ElseIf Code = SyntaxTokens.KwTrue Or Code = SyntaxTokens.KwFalse Then
        S.Position = S.Position + 1
        Node = NewNode(T, N, S, D, BooleanNode, Start)
        If Node = 0 Then Exit Function
        N(Node - 1).Value = Code
        N(Node - 1).NameToken = Start
    ElseIf Code = SyntaxTokens.KwMe Or (Code = SyntaxTokens.SymDot And S.WithHolder <> 0) Or SyntaxTokens.IsIdentifierToken(B, T, S.Position, S.TokenCount, False) Then
        Node = ParsePostfix(B, T, N, S, D)
        If Node = 0 Then Exit Function
    Else
        If Kind = SourceScanner.NewlineToken Or Kind = SourceScanner.EndToken Or Code = SyntaxTokens.SymClose Or Code = SyntaxTokens.SymComma Or Code = SyntaxTokens.KwThen Or Code = SyntaxTokens.KwElse Then
            Reject T, S, D, 2, 11
        Else
            Reject T, S, D, 3, 11
        End If
        Exit Function
    End If
    FinishNode T, N, S, Node
    ParsePrimary = Node
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Builds precedence-climbing expression trees without folding away checked operations.
Private Function ParseExpression(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SyntaxNode, ByRef S As ParserState, ByRef D As ParseDiagnostic, ByVal Minimum As Long) As Long
    Dim LeftNode As Long
    Dim RightNode As Long
    Dim Node As Long
    Dim Rank As Long
    Dim Code As Long
    Dim ComparisonSeen As Boolean
    On Error GoTo Failed
    If EnterSyntax(T, S, D) = False Then Exit Function
    If Minimum > NotRank And CodeAt(B, T, S, 0) = SyntaxTokens.KwNot Then Reject T, S, D, 2, 12: Exit Function
    LeftNode = ParsePrimary(B, T, N, S, D, Minimum)
    If LeftNode = 0 Then Exit Function
    Do
        If Not Checkpoint(T, S, D) Then Exit Function
        Code = CodeAt(B, T, S, 0)
        Rank = OperatorRank(Code)
        If Rank = 0 Or Rank < Minimum Then Exit Do
        If Rank = ComparisonRank Then
            If ComparisonSeen Then Reject T, S, D, 2, 13: Exit Function
            ComparisonSeen = True
        End If
        If Rank <= AndRank Or Code = SyntaxTokens.KwMod Then
            If RequireSpace(T, S, D) = False Then Exit Function
        End If
        S.Position = S.Position + 1
        If Rank <= AndRank Or Code = SyntaxTokens.KwMod Then
            If RequireSpace(T, S, D) = False Then Exit Function
        End If
        RightNode = ParseExpression(B, T, N, S, D, Rank + 1)
        If RightNode = 0 Then Exit Function
        Node = NewNode(T, N, S, D, BinaryNode, N(LeftNode - 1).FirstToken)
        If Node = 0 Then Exit Function
        N(Node - 1).Value = Code
        AddChild N, Node, LeftNode
        AddChild N, Node, RightNode
        FinishNode T, N, S, Node
        LeftNode = Node
    Loop
    S.Depth = S.Depth - 1
    ParseExpression = LeftNode
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Retains rank-one bounds, including an explicit synthetic zero for omitted lower bounds.
Private Function ParseArrayShape(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SyntaxNode, ByRef S As ParserState, ByRef D As ParseDiagnostic) As Long
    Dim Start As Long
    Dim Node As Long
    Dim First As Long
    Dim Lower As Long
    Dim Upper As Long
    On Error GoTo Failed
    Start = S.Position
    Node = NewNode(T, N, S, D, ArrayShapeNode, Start)
    If Node = 0 Then Exit Function
    N(Node - 1).Value = 1
    S.Position = S.Position + 1
    If CodeAt(B, T, S, 0) = SyntaxTokens.SymComma Then Reject T, S, D, 3, 14: Exit Function
    If CodeAt(B, T, S, 0) = SyntaxTokens.SymClose Then
        N(Node - 1).Value = 2
    Else
        First = ParseExpression(B, T, N, S, D, 1)
        If First = 0 Then Exit Function
        If CodeAt(B, T, S, 0) = SyntaxTokens.KwTo Then
            S.Position = S.Position + 1
            Lower = First
            Upper = ParseExpression(B, T, N, S, D, 1)
            If Upper = 0 Then Exit Function
        Else
            Upper = First
            Lower = NewNode(T, N, S, D, NumberNode, Start)
            If Lower = 0 Then Exit Function
        End If
        AddChild N, Node, Lower
        AddChild N, Node, Upper
        If CodeAt(B, T, S, 0) = SyntaxTokens.SymComma Then Reject T, S, D, 3, 14: Exit Function
    End If
    If Expect(B, T, S, D, SyntaxTokens.SymClose) = False Then Exit Function
    FinishNode T, N, S, Node
    ParseArrayShape = Node
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Parses independent explicitly typed items in a module or local declaration.
Private Function ParseVariables(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SyntaxNode, ByRef S As ParserState, ByRef D As ParseDiagnostic, ByVal Parent As Long, ByVal Visibility As Long, ByVal Constant As Boolean) As Boolean
    Dim Start As Long
    Dim Node As Long
    Dim Value As Long
    Dim NameIndex As Long
    Dim Kind As Long
    Dim Shape As Long
    Dim HasTypeCharacter As Boolean
    On Error GoTo Failed
    Kind = VariableNode
    If Constant Then Kind = ConstantNode
    Do
        If Not Checkpoint(T, S, D) Then Exit Function
        Start = S.Position
        If CodeAt(B, T, S, -1) <> SyntaxTokens.SymComma Then
            If RequireSpace(T, S, D) = False Then Exit Function
        End If
        NameIndex = ReadName(B, T, S, D, False)
        If NameIndex < 0 Then Exit Function
        Node = NewNode(T, N, S, D, Kind, Start)
        If Node = 0 Then Exit Function
        N(Node - 1).NameToken = NameIndex
        N(Node - 1).Modifier = Visibility
        If Not ReadTypeCharacter(B, T, N, S, D, Node, HasTypeCharacter) Then Exit Function
        If CodeAt(B, T, S, 0) = SyntaxTokens.SymOpen Then
            If Constant Then Reject T, S, D, 2, 15: Exit Function
            Shape = ParseArrayShape(B, T, N, S, D)
            If Shape = 0 Then Exit Function
            AddChild N, Node, Shape
        End If
        If Not ReadDeclaredType(B, T, N, S, D, Node, HasTypeCharacter) Then Exit Function
        ' Only a constant has a value in its declaration; VB6 has no "Dim x As T = value".
        If Constant Then
            If CodeAt(B, T, S, 0) <> SyntaxTokens.SymEqual Then Reject T, S, D, 2, 16: Exit Function
            S.Position = S.Position + 1
            Value = ParseExpression(B, T, N, S, D, 1)
            If Value = 0 Then Exit Function
            AddChild N, Node, Value
        ElseIf CodeAt(B, T, S, 0) = SyntaxTokens.SymEqual Then
            Reject T, S, D, MalformedSyntax, DeclarationInitializer: Exit Function
        End If
        FinishNode T, N, S, Node
        AddChild N, Parent, Node
        If CodeAt(B, T, S, 0) <> SyntaxTokens.SymComma Then Exit Do
        S.Position = S.Position + 1
    Loop
    ParseVariables = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Determines whether a statement argument list has reached a logical separator.
Private Function StatementEnd(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef S As ParserState) As Boolean
    Dim Kind As Long
    Dim Code As Long
    On Error GoTo Failed
    Kind = KindAt(T, S, 0)
    Code = CodeAt(B, T, S, 0)
    StatementEnd = Kind = SourceScanner.NewlineToken Or Kind = SourceScanner.EndToken Or Code = SyntaxTokens.SymColon Or Code = SyntaxTokens.KwElse
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Looks for an adjacent indexed assignment while preserving grouped no-Call arguments.
Private Function AssignmentAhead(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef S As ParserState, ByVal ExplicitLet As Boolean, ByRef D As ParseDiagnostic) As Boolean
    Dim Ahead As Long
    Dim Depth As Long
    Dim Code As Long
    Dim Kind As Long
    On Error GoTo Failed
    Ahead = 1
    If S.WithHolder <> 0 And CodeAt(B, T, S, 0) = SyntaxTokens.SymDot Then
        ' A member of the With object: the first name follows the leading dot.
        Kind = KindAt(T, S, 1)
        If Kind <> SourceScanner.WordToken And Kind <> SourceScanner.IdentifierToken Then Exit Function
        Ahead = 2
    ElseIf CodeAt(B, T, S, 0) <> SyntaxTokens.KwMe And SyntaxTokens.IsIdentifierToken(B, T, S.Position, S.TokenCount, False) = False Then
        Exit Function
    End If
    Do
        If Not Checkpoint(T, S, D) Then Exit Function
        If TypeCharacterAt(B, T, S, Ahead) <> 0 Then Ahead = Ahead + 1
        Code = CodeAt(B, T, S, Ahead)
        If MemberDotAt(B, T, S, Ahead) Then
            Kind = KindAt(T, S, Ahead + 1)
            If Kind <> SourceScanner.WordToken And Kind <> SourceScanner.IdentifierToken Then Exit Function
            Ahead = Ahead + 2
        ElseIf Code = SyntaxTokens.SymOpen Then
            If ExplicitLet = False Then
                If T(S.Position + Ahead - 1).ByteStart + T(S.Position + Ahead - 1).ByteLength <> T(S.Position + Ahead).ByteStart Then Exit Function
            End If
            Depth = 0
            Do
                If Not Checkpoint(T, S, D) Then Exit Function
                Kind = KindAt(T, S, Ahead)
                If Kind = SourceScanner.NewlineToken Or Kind = SourceScanner.EndToken Then Exit Function
                Code = CodeAt(B, T, S, Ahead)
                If Code = SyntaxTokens.SymOpen Then Depth = Depth + 1
                If Code = SyntaxTokens.SymClose Then Depth = Depth - 1
                Ahead = Ahead + 1
                If Depth = 0 Then Exit Do
            Loop
        Else
            AssignmentAhead = Code = SyntaxTokens.SymEqual
            Exit Function
        End If
    Loop
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Retains named and plain decimal labels independently of value-name lookup.
Private Function ReadLabel(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef S As ParserState, ByRef D As ParseDiagnostic) As Long
    On Error GoTo Failed
    If KindAt(T, S, 0) <> SourceScanner.NumberToken Then
        ReadLabel = ReadName(B, T, S, D, False): Exit Function
    End If
    If SyntaxTokens.IsDecimalLabelToken(B, T, S.Position, S.TokenCount) = False Then
        Reject T, S, D, 2, 17
        ReadLabel = -1
        Exit Function
    End If
    ReadLabel = S.Position
    S.Position = S.Position + 1
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Retains the three supported On Error modes and any source label token.
Private Function ParseOnError(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SyntaxNode, ByRef S As ParserState, ByRef D As ParseDiagnostic) As Long
    Dim Start As Long
    Dim Node As Long
    Dim Mode As Long
    Dim NameIndex As Long
    On Error GoTo Failed
    Start = S.Position
    NameIndex = -1
    S.Position = S.Position + 1
    If Expect(B, T, S, D, SyntaxTokens.KwError) = False Then Exit Function
    If CodeAt(B, T, S, 0) = SyntaxTokens.KwResume Then
        S.Position = S.Position + 1
        If Expect(B, T, S, D, SyntaxTokens.KwNext) = False Then Exit Function
        Mode = 1
    Else
        If Expect(B, T, S, D, SyntaxTokens.KwGoTo) = False Then Exit Function
        If RequireSpace(T, S, D) = False Then Exit Function
        NameIndex = ReadLabel(B, T, S, D)
        If NameIndex < 0 Then Exit Function
        Mode = 2
        If T(NameIndex).Kind = SourceScanner.NumberToken Then
            If T(NameIndex).ByteLength = 1 Then
                If B(T(NameIndex).ByteStart) = 48 Then Mode = 0
            End If
        End If
    End If
    Node = NewNode(T, N, S, D, OnErrorNode, Start)
    If Node = 0 Then Exit Function
    N(Node - 1).Value = Mode
    N(Node - 1).NameToken = NameIndex
    FinishNode T, N, S, Node
    ParseOnError = Node
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Parses On expression GoTo labels and On expression GoSub labels. Each label becomes a GoToNode or
' a GoSubNode of its own, so that it is found and emitted as the plain statement is.
Private Function ParseComputedBranch(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SyntaxNode, ByRef S As ParserState, ByRef D As ParseDiagnostic) As Long
    Dim Start As Long
    Dim Node As Long
    Dim Child As Long
    Dim Kind As Long
    Dim NameIndex As Long
    On Error GoTo Failed
    Start = S.Position
    S.Position = S.Position + 1
    If Not RequireSpace(T, S, D) Then Exit Function
    Node = NewNode(T, N, S, D, ComputedBranchNode, Start)
    If Node = 0 Then Exit Function
    Child = ParseExpression(B, T, N, S, D, 1)
    If Child = 0 Then Exit Function
    AddChild N, Node, Child
    Kind = GoToNode
    If CodeAt(B, T, S, 0) = SyntaxTokens.KwGoSub Then
        Kind = GoSubNode
        S.Position = S.Position + 1
    Else
        If Not Expect(B, T, S, D, SyntaxTokens.KwGoTo) Then Exit Function
    End If
    If Not RequireSpace(T, S, D) Then Exit Function
    Do
        If Not Checkpoint(T, S, D) Then Exit Function
        Start = S.Position
        NameIndex = ReadLabel(B, T, S, D)
        If NameIndex < 0 Then Exit Function
        Child = NewNode(T, N, S, D, Kind, Start)
        If Child = 0 Then Exit Function
        N(Child - 1).NameToken = NameIndex
        FinishNode T, N, S, Child
        AddChild N, Node, Child
        If CodeAt(B, T, S, 0) <> SyntaxTokens.SymComma Then Exit Do
        S.Position = S.Position + 1
    Loop
    FinishNode T, N, S, Node
    ParseComputedBranch = Node
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Parses one executable statement, preserving explicit calls and assignment evaluation order.
Private Function ParseStatement(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SyntaxNode, ByRef S As ParserState, ByRef D As ParseDiagnostic) As Long
    Dim Start As Long
    Dim Code As Long
    Dim Node As Long
    Dim Target As Long
    Dim Value As Long
    Dim NameIndex As Long
    Dim ExplicitCall As Boolean
    Dim ExplicitLet As Boolean
    On Error GoTo Failed
    Start = S.Position
    Code = CodeAt(B, T, S, 0)
    If Code = SyntaxTokens.KwDo Or Code = SyntaxTokens.KwWhile Then ParseStatement = ParseLoop(B, T, N, S, D): Exit Function
    If Code = SyntaxTokens.KwFor Then ParseStatement = ParseFor(B, T, N, S, D): Exit Function
    If Code = SyntaxTokens.KwSyncLock Then ParseStatement = ParseSyncLock(B, T, N, S, D): Exit Function
    If Code = SyntaxTokens.KwIf Then ParseStatement = ParseIf(B, T, N, S, D): Exit Function
    If Code = SyntaxTokens.KwOn Then
        If CodeAt(B, T, S, 1) = SyntaxTokens.KwError Then
            ParseStatement = ParseOnError(B, T, N, S, D)
        Else
            ParseStatement = ParseComputedBranch(B, T, N, S, D)
        End If
        Exit Function
    End If
    If Code = SyntaxTokens.KwCallNew Then
        Node = ParseThreadStart(B, T, N, S, D)
        If Node = 0 Then Exit Function
        N(Node - 1).Value = 1
        ParseStatement = Node
        Exit Function
    End If
    If Code = SyntaxTokens.KwGoTo Or Code = SyntaxTokens.KwGoSub Then
        S.Position = S.Position + 1
        If RequireSpace(T, S, D) = False Then Exit Function
        NameIndex = ReadLabel(B, T, S, D)
        If NameIndex < 0 Then Exit Function
        Value = GoToNode
        If Code = SyntaxTokens.KwGoSub Then Value = GoSubNode
        Node = NewNode(T, N, S, D, Value, Start)
        If Node = 0 Then Exit Function
        N(Node - 1).NameToken = NameIndex
    ElseIf Code = SyntaxTokens.KwReturn Then
        S.Position = S.Position + 1
        Node = NewNode(T, N, S, D, ReturnNode, Start)
        If Node = 0 Then Exit Function
    ElseIf Code = SyntaxTokens.KwExit Then
        S.Position = S.Position + 1
        Code = CodeAt(B, T, S, 0)
        If Code = SyntaxTokens.KwDo Then
            If S.DoDepth = 0 Then Reject T, S, D, 2, 18: Exit Function
        ElseIf Code = SyntaxTokens.KwFor Then
            If S.ForDepth = 0 Then Reject T, S, D, 2, 18: Exit Function
        ElseIf Code <> S.ProcedureKind Then
            Reject T, S, D, 2, 19: Exit Function
        End If
        If RequireSpace(T, S, D) = False Then Exit Function
        S.Position = S.Position + 1
        Node = NewNode(T, N, S, D, ExitNode, Start)
        If Node = 0 Then Exit Function
        N(Node - 1).Value = Code
    Else
        ExplicitCall = Code = SyntaxTokens.KwCall
        ExplicitLet = Code = SyntaxTokens.KwLet Or Code = SyntaxTokens.KwSet
        If ExplicitCall Or ExplicitLet Then
            S.Position = S.Position + 1
            If RequireSpace(T, S, D) = False Then Exit Function
        End If
        If ExplicitCall = False And AssignmentAhead(B, T, S, ExplicitLet, D) Then
            Target = ParsePostfix(B, T, N, S, D)
        Else
            Target = ParseName(B, T, N, S, D)
        End If
        If Target = 0 Then Exit Function
        If CodeAt(B, T, S, 0) = SyntaxTokens.SymEqual And ExplicitCall = False Then
            S.Position = S.Position + 1
            Node = NewNode(T, N, S, D, AssignmentNode, Start)
            If Node = 0 Then Exit Function
            If ExplicitLet Then N(Node - 1).Value = Code
            AddChild N, Node, Target
            Value = ParseExpression(B, T, N, S, D, 1)
            If Value = 0 Then Exit Function
            AddChild N, Node, Value
        Else
            If ExplicitLet Then Reject T, S, D, 2, 20: Exit Function
            Node = NewNode(T, N, S, D, CallNode, Start)
            If Node = 0 Then Exit Function
            N(Node - 1).Value = 1
            If ExplicitCall Then N(Node - 1).Value = 2
            AddChild N, Node, Target
            If ExplicitCall Then
                If CodeAt(B, T, S, 0) = SyntaxTokens.SymOpen Then
                    If CallArguments(B, T, N, S, D, Node) = False Then Exit Function
                End If
            ElseIf StatementEnd(B, T, S) = False Then
                If RequireSpace(T, S, D) = False Then Exit Function
                Do
                    If Not Checkpoint(T, S, D) Then Exit Function
                    Value = ParseArgument(B, T, N, S, D)
                    If Value = 0 Then Exit Function
                    AddChild N, Node, Value
                    If CodeAt(B, T, S, 0) <> SyntaxTokens.SymComma Then Exit Do
                    S.Position = S.Position + 1
                Loop
            End If
        End If
    End If
    FinishNode T, N, S, Node
    ParseStatement = Node
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Parses ReDim or Erase as one statement for each array it names, in the order written. All but the
' last are added to Parent; the result is the last.
Private Function ParseArrayStatement(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SyntaxNode, ByRef S As ParserState, ByRef D As ParseDiagnostic, ByVal Parent As Long) As Long
    Dim Kind As Long
    Dim Keeps As Long
    Dim Node As Long
    Dim Target As Long
    Dim Shape As Long
    On Error GoTo Failed
    Kind = EraseNode
    If CodeAt(B, T, S, 0) = SyntaxTokens.KwRedim Then Kind = ResizeNode
    S.Position = S.Position + 1
    If RequireSpace(T, S, D) = False Then Exit Function
    ' Preserve is an ordinary name elsewhere; an array may be called so.
    If Kind = ResizeNode And CodeAt(B, T, S, 0) = SyntaxTokens.KwPreserve And CodeAt(B, T, S, 1) <> SyntaxTokens.SymOpen Then
        Keeps = KeepsElements
        S.Position = S.Position + 1
    End If
    Do
        If Not Checkpoint(T, S, D) Then Exit Function
        If Node <> 0 Then AddChild N, Parent, Node
        Node = NewNode(T, N, S, D, Kind, S.Position)
        If Node = 0 Then Exit Function
        N(Node - 1).Value = Keeps
        Target = ParseName(B, T, N, S, D)
        If Target = 0 Then Exit Function
        AddChild N, Node, Target
        If Kind = ResizeNode Then
            If CodeAt(B, T, S, 0) <> SyntaxTokens.SymOpen Or CodeAt(B, T, S, 1) = SyntaxTokens.SymClose Then Reject T, S, D, MalformedSyntax, UnexpectedToken: Exit Function
            Shape = ParseArrayShape(B, T, N, S, D)
            If Shape = 0 Then Exit Function
            AddChild N, Node, Shape
            If CodeAt(B, T, S, 0) = SyntaxTokens.KwAs Then
                If Not ReadType(B, T, N, S, D, Node) Then Exit Function
            End If
        End If
        FinishNode T, N, S, Node
        If CodeAt(B, T, S, 0) <> SyntaxTokens.SymComma Then Exit Do
        S.Position = S.Position + 1
    Loop
    ParseArrayStatement = Node
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Starts the call of a library procedure that a statement stands for. The word at Word, a word of
' the statement, stands where the name of the procedure would; the binder finds the procedure by
' Identity. The caller adds the arguments and finishes the node.
Private Function NewLibraryCall(ByRef T() As SourceScanner.SourceToken, ByRef N() As SyntaxNode, ByRef S As ParserState, ByRef D As ParseDiagnostic, ByVal Identity As Long, ByVal Start As Long, ByVal Word As Long) As Long
    Dim Node As Long
    Dim Target As Long
    On Error GoTo Failed
    Node = NewNode(T, N, S, D, CallNode, Start)
    If Node = 0 Then Exit Function
    N(Node - 1).Value = 1
    N(Node - 1).Modifier = Identity
    Target = NewNode(T, N, S, D, NameNode, Word)
    If Target = 0 Then Exit Function
    N(Target - 1).NameToken = Word
    N(Target - 1).LastToken = Word
    N(Target - 1).ByteLength = T(Word).ByteLength
    N(Target - 1).Utf16Length = T(Word).Utf16Length
    AddChild N, Node, Target
    NewLibraryCall = Node
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Parses a file number, with or without the # before it, as the next argument of a library call.
Private Function ParseFileNumber(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SyntaxNode, ByRef S As ParserState, ByRef D As ParseDiagnostic, ByVal Node As Long) As Boolean
    Dim Value As Long
    On Error GoTo Failed
    If CodeAt(B, T, S, 0) = SyntaxTokens.SymHash Then S.Position = S.Position + 1
    Value = ParseExpression(B, T, N, S, D, 1)
    If Value = 0 Then Exit Function
    AddChild N, Node, Value
    ParseFileNumber = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Tells which part of a Print # list stands at the current token, as the library procedure that
' writes it. Zero at the end of the statement. A comma and Tab without a column go to the next zone.
Private Function PrintPart(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef S As ParserState) As Long
    On Error GoTo Failed
    If StatementEnd(B, T, S) Then Exit Function
    PrintPart = LibraryPrintValue
    If CodeAt(B, T, S, 0) = SyntaxTokens.SymComma Then PrintPart = LibraryPrintZone
    If WordIs(B, T, S, CompilerText.FileWordSpc) Then
        If CodeAt(B, T, S, 1) = SyntaxTokens.SymOpen Then PrintPart = LibraryPrintSpaces
    End If
    If WordIs(B, T, S, CompilerText.FileWordTab) Then
        PrintPart = LibraryPrintZone
        If CodeAt(B, T, S, 1) = SyntaxTokens.SymOpen Then PrintPart = LibraryPrintColumn
    End If
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Moves past the # and the file number of a statement with a list, and past the comma after it. The
' number ends at the first comma outside parentheses. NumberAt receives where the number starts, so
' that it can be parsed for each call the statement becomes. The comma is required, also when
' nothing follows it; a missing number is left to be reported where the number is parsed.
Private Function SkipFileNumber(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef S As ParserState, ByRef D As ParseDiagnostic, ByRef NumberAt As Long) As Boolean
    Dim Depth As Long
    Dim Code As Long
    On Error GoTo Failed
    If Not Expect(B, T, S, D, SyntaxTokens.SymHash) Then Exit Function
    NumberAt = S.Position
    Do While Not StatementEnd(B, T, S)
        If Not Checkpoint(T, S, D) Then Exit Function
        Code = CodeAt(B, T, S, 0)
        If Code = SyntaxTokens.SymComma And Depth = 0 Then Exit Do
        If Code = SyntaxTokens.SymOpen Then Depth = Depth + 1
        If Code = SyntaxTokens.SymClose Then Depth = Depth - 1
        S.Position = S.Position + 1
    Loop
    If S.Position <> NumberAt Then
        If Not Expect(B, T, S, D, SyntaxTokens.SymComma) Then Exit Function
    End If
    SkipFileNumber = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Parses Input #number, variable, variable after the word Input. Each variable becomes the
' assignment variable = InputValue(number, variable): the library function sees what kind of
' variable it is given, reads one field the way that kind is read, and the assignment converts the
' result. The number and the variable are parsed again from the same tokens for the call. All
' assignments but the last are added to Parent, and the result is the last.
Private Function ParseInput(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SyntaxNode, ByRef S As ParserState, ByRef D As ParseDiagnostic, ByVal Parent As Long, ByVal Start As Long) As Long
    Dim NumberAt As Long
    Dim VariableAt As Long
    Dim After As Long
    Dim Node As Long
    Dim Target As Long
    Dim Asked As Long
    On Error GoTo Failed
    If Not SkipFileNumber(B, T, S, D, NumberAt) Then Exit Function
    Do
        If Not Checkpoint(T, S, D) Then Exit Function
        If Node <> 0 Then AddChild N, Parent, Node
        VariableAt = S.Position
        Node = NewNode(T, N, S, D, AssignmentNode, VariableAt)
        If Node = 0 Then Exit Function
        Target = ParsePostfix(B, T, N, S, D)
        If Target = 0 Then Exit Function
        AddChild N, Node, Target
        After = S.Position
        Asked = NewLibraryCall(T, N, S, D, LibraryInputValue, VariableAt, Start)
        If Asked = 0 Then Exit Function
        ' The call is an expression, not a statement.
        N(Asked - 1).Value = 0
        S.Position = NumberAt
        If Not ParseFileNumber(B, T, N, S, D, Asked) Then Exit Function
        S.Position = VariableAt
        Target = ParsePostfix(B, T, N, S, D)
        If Target = 0 Then Exit Function
        AddChild N, Asked, Target
        S.Position = After
        FinishNode T, N, S, Asked
        AddChild N, Node, Asked
        FinishNode T, N, S, Node
        If CodeAt(B, T, S, 0) <> SyntaxTokens.SymComma Then Exit Do
        S.Position = S.Position + 1
    Loop
    ParseInput = Node
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Parses Print #number, list or, when Listed, Write #number, list, after the word. Each part of the
' list is one call of a library procedure, and each call is given the file number, which is parsed
' again for it from the same tokens. The line end is a call too, left out when the list ends with a
' semicolon or a comma. In Write # every value but the last is followed by a call that writes a
' comma, whatever separates the values, and a comma with no value before it is an empty value. All
' calls but the last are added to Parent, and the result is the last.
Private Function ParsePrint(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SyntaxNode, ByRef S As ParserState, ByRef D As ParseDiagnostic, ByVal Parent As Long, ByVal Start As Long, ByVal Listed As Boolean) As Long
    Dim NumberAt As Long
    Dim PartAt As Long
    Dim Part As Long
    Dim Node As Long
    Dim Value As Long
    Dim EndsLine As Boolean
    Dim CommaDue As Boolean
    Dim Written As Boolean
    On Error GoTo Failed
    If Not SkipFileNumber(B, T, S, D, NumberAt) Then Exit Function
    PartAt = S.Position
    EndsLine = True
    Do
        If Not Checkpoint(T, S, D) Then Exit Function
        S.Position = PartAt
        Written = True
        If CommaDue Then
            ' The comma after a value of Write #; nothing in the source stands for it here.
            Part = LibraryWriteComma
            CommaDue = False
            Written = False
            EndsLine = False
        Else
            Do While CodeAt(B, T, S, 0) = SyntaxTokens.SymSemicolon
                EndsLine = False
                S.Position = S.Position + 1
            Loop
            PartAt = S.Position
            Part = PrintPart(B, T, S)
            If Listed And Part = LibraryPrintValue Then Part = LibraryWriteValue
            If Listed And Part = LibraryPrintZone Then Part = LibraryWriteComma
        End If
        If Part = 0 Then
            If EndsLine Then Part = LibraryPrintLineEnd
            If Not EndsLine And Node = 0 Then Part = LibraryPrintNothing
            If Part = 0 Then Exit Do
        End If
        If Node <> 0 Then AddChild N, Parent, Node
        S.Position = NumberAt
        Node = NewLibraryCall(T, N, S, D, Part, NumberAt, Start)
        If Node = 0 Then Exit Function
        If Not ParseFileNumber(B, T, N, S, D, Node) Then Exit Function
        S.Position = PartAt
        If Part = LibraryPrintZone Or Part = LibraryWriteComma Then
            If Written Then S.Position = S.Position + 1
            EndsLine = False
        ElseIf Part = LibraryPrintValue Or Part = LibraryWriteValue Then
            Value = ParseExpression(B, T, N, S, D, 1)
            If Value = 0 Then Exit Function
            AddChild N, Node, Value
            EndsLine = True
            If Part = LibraryWriteValue And Not StatementEnd(B, T, S) Then
                CommaDue = True
                If CodeAt(B, T, S, 0) = SyntaxTokens.SymSemicolon Or CodeAt(B, T, S, 0) = SyntaxTokens.SymComma Then S.Position = S.Position + 1
            End If
        ElseIf Part = LibraryPrintSpaces Or Part = LibraryPrintColumn Then
            S.Position = S.Position + 2
            Value = ParseExpression(B, T, N, S, D, 1)
            If Value = 0 Then Exit Function
            AddChild N, Node, Value
            If Not Expect(B, T, S, D, SyntaxTokens.SymClose) Then Exit Function
            EndsLine = True
        End If
        FinishNode T, N, S, Node
        PartAt = S.Position
        If Part = LibraryPrintLineEnd Or Part = LibraryPrintNothing Then Exit Do
    Loop
    ParsePrint = Node
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Parses the Access clause of Open ... For Binary or For Random, when there is one, and returns the
' library procedure that opens the file: Selected as it is for Access Read Write or no clause, and
' for a Binary file the procedure for Access Read or Access Write. Zero when the clause is refused,
' which Access Read and Access Write of a Random file are.
Private Function ParseFileAccess(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef S As ParserState, ByRef D As ParseDiagnostic, ByVal Selected As Long) As Long
    Dim Reads As Boolean
    Dim Writes As Boolean
    Dim Chosen As Long
    On Error GoTo Failed
    ParseFileAccess = Selected
    If Not WordIs(B, T, S, CompilerText.FileWordAccess) Then Exit Function
    S.Position = S.Position + 1
    If WordIs(B, T, S, CompilerText.FileWordRead) Then
        Reads = True
        S.Position = S.Position + 1
    End If
    If CodeAt(B, T, S, 0) = SyntaxTokens.KwWrite Then
        Writes = True
        S.Position = S.Position + 1
    End If
    If Reads And Writes Then Exit Function
    If Reads And Selected = LibraryOpenBinary Then Chosen = LibraryOpenBinaryRead
    If Writes And Selected = LibraryOpenBinary Then Chosen = LibraryOpenBinaryWrite
    If Chosen = 0 Then Reject T, S, D, UnsupportedSyntax, FileMode
    ParseFileAccess = Chosen
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Parses Get #number, position, variable and, when Putting, Put #number, position, value, after
' the word. The position may be left out. Put is a call of the library procedure PutAt or PutNext.
' Get is the assignment variable = GetAt(number, position, variable) or GetNext(number, variable),
' as Input # is an assignment: the library sees what kind of variable it is given and how much to
' read. The number, and for Get the variable, are parsed again from the same tokens for the call.
Private Function ParseGetPut(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SyntaxNode, ByRef S As ParserState, ByRef D As ParseDiagnostic, ByVal Start As Long, ByVal Putting As Boolean) As Long
    Dim NumberAt As Long
    Dim PlaceAt As Long
    Dim ValueAt As Long
    Dim After As Long
    Dim Depth As Long
    Dim Code As Long
    Dim Node As Long
    Dim Asked As Long
    Dim Value As Long
    Dim Placed As Boolean
    On Error GoTo Failed
    If Not SkipFileNumber(B, T, S, D, NumberAt) Then Exit Function
    PlaceAt = S.Position
    ' The position ends at the next comma outside parentheses.
    Do While Not StatementEnd(B, T, S)
        If Not Checkpoint(T, S, D) Then Exit Function
        Code = CodeAt(B, T, S, 0)
        If Code = SyntaxTokens.SymComma And Depth = 0 Then Exit Do
        If Code = SyntaxTokens.SymOpen Then Depth = Depth + 1
        If Code = SyntaxTokens.SymClose Then Depth = Depth - 1
        S.Position = S.Position + 1
    Loop
    Placed = S.Position <> PlaceAt
    If Not Expect(B, T, S, D, SyntaxTokens.SymComma) Then Exit Function
    ValueAt = S.Position
    If Putting Then
        Code = LibraryPutNext
        If Placed Then Code = LibraryPutAt
        Asked = NewLibraryCall(T, N, S, D, Code, Start, Start)
        If Asked = 0 Then Exit Function
        Node = Asked
    Else
        Node = NewNode(T, N, S, D, AssignmentNode, ValueAt)
        If Node = 0 Then Exit Function
        Value = ParsePostfix(B, T, N, S, D)
        If Value = 0 Then Exit Function
        AddChild N, Node, Value
        After = S.Position
        Code = LibraryGetNext
        If Placed Then Code = LibraryGetAt
        Asked = NewLibraryCall(T, N, S, D, Code, ValueAt, Start)
        If Asked = 0 Then Exit Function
        ' The call is an expression, not a statement.
        N(Asked - 1).Value = 0
    End If
    S.Position = NumberAt
    If Not ParseFileNumber(B, T, N, S, D, Asked) Then Exit Function
    If Placed Then
        S.Position = PlaceAt
        Value = ParseExpression(B, T, N, S, D, 1)
        If Value = 0 Then Exit Function
        AddChild N, Asked, Value
    End If
    S.Position = ValueAt
    If Putting Then
        Value = ParseExpression(B, T, N, S, D, 1)
    Else
        Value = ParsePostfix(B, T, N, S, D)
    End If
    If Value = 0 Then Exit Function
    AddChild N, Asked, Value
    If Not Putting Then
        S.Position = After
        FinishNode T, N, S, Asked
        AddChild N, Node, Asked
    End If
    ParseGetPut = Node
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Parses Seek(number) in an expression, at the word Seek, as a call of the library function that
' tells where the file stands. Seek is a reserved word, so the function cannot be found by its name.
Private Function ParseSeekFunction(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SyntaxNode, ByRef S As ParserState, ByRef D As ParseDiagnostic) As Long
    Dim Start As Long
    Dim Node As Long
    Dim Value As Long
    On Error GoTo Failed
    Start = S.Position
    S.Position = S.Position + 2
    Node = NewLibraryCall(T, N, S, D, LibrarySeekPosition, Start, Start)
    If Node = 0 Then Exit Function
    N(Node - 1).Value = 0
    Value = ParseExpression(B, T, N, S, D, 1)
    If Value = 0 Then Exit Function
    AddChild N, Node, Value
    If Not Expect(B, T, S, D, SyntaxTokens.SymClose) Then Exit Function
    FinishNode T, N, S, Node
    ParseSeekFunction = Node
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Tells whether the statement at the current token is one that ParseFileStatement parses.
Private Function IsFileStatement(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef S As ParserState) As Boolean
    Dim Code As Long
    On Error GoTo Failed
    Code = CodeAt(B, T, S, 0)
    IsFileStatement = Code = SyntaxTokens.KwOpen Or Code = SyntaxTokens.KwClose Or Code = SyntaxTokens.KwPrint Or Code = SyntaxTokens.KwWrite Or Code = SyntaxTokens.KwInput
    If Code = SyntaxTokens.KwGet Or Code = SyntaxTokens.KwPut Or Code = SyntaxTokens.KwSeek Then IsFileStatement = CodeAt(B, T, S, 1) = SyntaxTokens.SymHash
    If Code = SyntaxTokens.KwLine Then IsFileStatement = CodeAt(B, T, S, 1) = SyntaxTokens.KwInput
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Parses Open, Close, Line Input #, Print #, Write #, Input #, Get, Put and Seek as calls of the
' library module NumberedFiles. Close with several numbers and the statements with
' a list are several statements; all but the last are added to Parent, and the result is the last.
Private Function ParseFileStatement(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SyntaxNode, ByRef S As ParserState, ByRef D As ParseDiagnostic, ByVal Parent As Long) As Long
    Dim Start As Long
    Dim Code As Long
    Dim Node As Long
    Dim Value As Long
    On Error GoTo Failed
    Start = S.Position
    Code = CodeAt(B, T, S, 0)
    S.Position = S.Position + 1
    If Code = SyntaxTokens.KwOpen Then
        If RequireSpace(T, S, D) = False Then Exit Function
        Value = ParseExpression(B, T, N, S, D, 1)
        If Value = 0 Then Exit Function
        If Not Expect(B, T, S, D, SyntaxTokens.KwFor) Then Exit Function
        Code = 0
        If CodeAt(B, T, S, 0) = SyntaxTokens.KwInput Then Code = LibraryOpenInput
        If WordIs(B, T, S, CompilerText.FileWordOutput) Then Code = LibraryOpenOutput
        If WordIs(B, T, S, CompilerText.FileWordAppend) Then Code = LibraryOpenAppend
        If WordIs(B, T, S, CompilerText.FileWordBinary) Then Code = LibraryOpenBinary
        If WordIs(B, T, S, CompilerText.FileWordRandom) Then Code = LibraryOpenRandomDefault
        If Code = 0 Then Reject T, S, D, UnsupportedSyntax, FileMode: Exit Function
        S.Position = S.Position + 1
        If Code = LibraryOpenBinary Or Code = LibraryOpenRandomDefault Then
            Code = ParseFileAccess(B, T, S, D, Code)
            If Code = 0 Then Exit Function
        End If
        If Not Expect(B, T, S, D, SyntaxTokens.KwAs) Then Exit Function
        Node = NewLibraryCall(T, N, S, D, Code, Start, Start)
        If Node = 0 Then Exit Function
        AddChild N, Node, Value
        If Not ParseFileNumber(B, T, N, S, D, Node) Then Exit Function
        If Code = LibraryOpenRandomDefault And WordIs(B, T, S, CompilerText.FileWordLen) Then
            ' Len = length: the length of a record.
            S.Position = S.Position + 1
            If Not Expect(B, T, S, D, SyntaxTokens.SymEqual) Then Exit Function
            Value = ParseExpression(B, T, N, S, D, 1)
            If Value = 0 Then Exit Function
            AddChild N, Node, Value
            N(Node - 1).Modifier = LibraryOpenRandom
        End If
    ElseIf Code = SyntaxTokens.KwClose Then
        If StatementEnd(B, T, S) Then
            Node = NewLibraryCall(T, N, S, D, LibraryCloseAll, Start, Start)
            If Node = 0 Then Exit Function
        Else
            If RequireSpace(T, S, D) = False Then Exit Function
            Do
                If Not Checkpoint(T, S, D) Then Exit Function
                If Node <> 0 Then AddChild N, Parent, Node
                Node = NewLibraryCall(T, N, S, D, LibraryCloseNumber, S.Position, Start)
                If Node = 0 Then Exit Function
                If Not ParseFileNumber(B, T, N, S, D, Node) Then Exit Function
                FinishNode T, N, S, Node
                If CodeAt(B, T, S, 0) <> SyntaxTokens.SymComma Then Exit Do
                S.Position = S.Position + 1
            Loop
        End If
    ElseIf Code = SyntaxTokens.KwPrint Or Code = SyntaxTokens.KwWrite Then
        Node = ParsePrint(B, T, N, S, D, Parent, Start, Code = SyntaxTokens.KwWrite)
        If Node = 0 Then Exit Function
    ElseIf Code = SyntaxTokens.KwInput Then
        Node = ParseInput(B, T, N, S, D, Parent, Start)
        If Node = 0 Then Exit Function
    ElseIf Code = SyntaxTokens.KwGet Or Code = SyntaxTokens.KwPut Then
        Node = ParseGetPut(B, T, N, S, D, Start, Code = SyntaxTokens.KwPut)
        If Node = 0 Then Exit Function
    ElseIf Code = SyntaxTokens.KwSeek Then
        If Not SkipFileNumber(B, T, S, D, Value) Then Exit Function
        Node = NewLibraryCall(T, N, S, D, LibrarySeekTo, Start, Start)
        If Node = 0 Then Exit Function
        Code = S.Position
        S.Position = Value
        If Not ParseFileNumber(B, T, N, S, D, Node) Then Exit Function
        S.Position = Code
        Value = ParseExpression(B, T, N, S, D, 1)
        If Value = 0 Then Exit Function
        AddChild N, Node, Value
    Else
        S.Position = S.Position + 1
        If Not Expect(B, T, S, D, SyntaxTokens.SymHash) Then Exit Function
        Node = NewLibraryCall(T, N, S, D, LibraryReadLine, Start, Start)
        If Node = 0 Then Exit Function
        If Not ParseFileNumber(B, T, N, S, D, Node) Then Exit Function
        If Not Expect(B, T, S, D, SyntaxTokens.SymComma) Then Exit Function
        Value = ParseExpression(B, T, N, S, D, 1)
        If Value = 0 Then Exit Function
        AddChild N, Node, Value
    End If
    FinishNode T, N, S, Node
    ParseFileStatement = Node
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Parses a colon-separated logical line while leaving the nearest inline Else untouched.
Private Function ParseStatementLine(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SyntaxNode, ByRef S As ParserState, ByRef D As ParseDiagnostic, ByVal Parent As Long, ByVal Inline As Boolean) As Boolean
    Dim Node As Long
    On Error GoTo Failed
    Do
        If Not Checkpoint(T, S, D) Then Exit Function
        If Inline And (CodeAt(B, T, S, 0) = SyntaxTokens.KwDo Or CodeAt(B, T, S, 0) = SyntaxTokens.KwWhile Or CodeAt(B, T, S, 0) = SyntaxTokens.KwFor Or CodeAt(B, T, S, 0) = SyntaxTokens.KwSyncLock) Then ParseStatementLine = Reject(T, S, D, MalformedSyntax, BlockInSingleLineIf): Exit Function
        If CodeAt(B, T, S, 0) = SyntaxTokens.KwSelect Then
            If Inline Then ParseStatementLine = Reject(T, S, D, MalformedSyntax, BlockInSingleLineIf): Exit Function
            Node = ParseSelect(B, T, N, S, D, Parent)
        ElseIf CodeAt(B, T, S, 0) = SyntaxTokens.KwWith Then
            If Inline Then ParseStatementLine = Reject(T, S, D, MalformedSyntax, BlockInSingleLineIf): Exit Function
            Node = ParseWith(B, T, N, S, D, Parent)
        ElseIf CodeAt(B, T, S, 0) = SyntaxTokens.KwRedim Or CodeAt(B, T, S, 0) = SyntaxTokens.KwErase Then
            Node = ParseArrayStatement(B, T, N, S, D, Parent)
        ElseIf IsFileStatement(B, T, S) Then
            Node = ParseFileStatement(B, T, N, S, D, Parent)
        Else
            Node = ParseStatement(B, T, N, S, D)
        End If
        If Node = 0 Then Exit Function
        AddChild N, Parent, Node
        If S.NextPending Then ParseStatementLine = True: Exit Function
        If CodeAt(B, T, S, 0) <> SyntaxTokens.SymColon Then Exit Do
        S.Position = S.Position + 1
        If KindAt(T, S, 0) = SourceScanner.NewlineToken Then Exit Do
    Loop
    If Inline And CodeAt(B, T, S, 0) = SyntaxTokens.KwElse Then ParseStatementLine = True: Exit Function
    If KindAt(T, S, 0) <> SourceScanner.NewlineToken Then ParseStatementLine = Reject(T, S, D, MalformedSyntax, ExpectedLineEnd): Exit Function
    ParseStatementLine = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Reads a declaration-and-statement body up to its nearest structural terminator.
Private Function ParseBody(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SyntaxNode, ByRef S As ParserState, ByRef D As ParseDiagnostic, ByVal Parent As Long) As Boolean
    Dim Node As Long
    Dim Start As Long
    Dim NameIndex As Long
    Dim Code As Long
    Dim IsLabel As Boolean
    Dim Constant As Boolean
    Dim SameLine As Boolean
    On Error GoTo Failed
    If EnterSyntax(T, S, D) = False Then Exit Function
    Do
        If Not Checkpoint(T, S, D) Then Exit Function
        If Not SkipLines(T, S, D) Then Exit Function
        Code = CodeAt(B, T, S, 0)
        If KindAt(T, S, 0) = SourceScanner.EndToken Or Code = SyntaxTokens.KwEnd Or Code = SyntaxTokens.KwElse Or Code = SyntaxTokens.KwElseIf Or Code = SyntaxTokens.KwLoop Or Code = SyntaxTokens.KwWend Or Code = SyntaxTokens.KwNext Or Code = SyntaxTokens.KwCase Then Exit Do
        IsLabel = KindAt(T, S, 0) = SourceScanner.NumberToken
        If SyntaxTokens.IsIdentifierToken(B, T, S.Position, S.TokenCount, False) And CodeAt(B, T, S, 1) = SyntaxTokens.SymColon Then IsLabel = True
        If IsLabel Then
            Start = S.Position
            NameIndex = ReadLabel(B, T, S, D)
            If NameIndex < 0 Then Exit Function
            If CodeAt(B, T, S, 0) = SyntaxTokens.SymColon Then S.Position = S.Position + 1
            Node = NewNode(T, N, S, D, LabelNode, Start)
            If Node = 0 Then Exit Function
            N(Node - 1).NameToken = NameIndex
            FinishNode T, N, S, Node
            AddChild N, Parent, Node
            If KindAt(T, S, 0) = SourceScanner.NewlineToken Then GoTo NextLine
        End If
        Code = CodeAt(B, T, S, 0)
        ' A declaration may be followed by more on the same line, as in VB6: "Dim n As Long: n = 1".
        SameLine = True
        Do While SameLine And (Code = SyntaxTokens.KwDim Or Code = SyntaxTokens.KwConst)
            Constant = Code = SyntaxTokens.KwConst
            S.Position = S.Position + 1
            If ParseVariables(B, T, N, S, D, Parent, 0, Constant) = False Then Exit Function
            SameLine = False
            If CodeAt(B, T, S, 0) = SyntaxTokens.SymColon Then
                S.Position = S.Position + 1
                If KindAt(T, S, 0) <> SourceScanner.NewlineToken Then SameLine = True
            End If
            Code = CodeAt(B, T, S, 0)
        Loop
        If SameLine Then
            If ParseStatementLine(B, T, N, S, D, Parent, False) = False Then Exit Function
        End If
NextLine:
        If S.NextPending Then Exit Do
        If EndLine(T, S, D) = False Then Exit Function
    Loop
    S.Depth = S.Depth - 1
    ParseBody = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Retains the evaluate-once monitor target followed by its lexical body.
Private Function ParseSyncLock(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SyntaxNode, ByRef S As ParserState, ByRef D As ParseDiagnostic) As Long
    Dim Node As Long
    Dim Child As Long
    Dim Body As Long
    Dim Start As Long
    On Error GoTo Failed
    Start = S.Position
    If Not EnterSyntax(T, S, D) Then Exit Function
    S.Position = S.Position + 1
    If Not RequireSpace(T, S, D) Then Exit Function
    Node = NewNode(T, N, S, D, SyncLockNode, Start)
    If Node = 0 Then Exit Function
    Child = ParseExpression(B, T, N, S, D, 1)
    If Child = 0 Then Exit Function
    AddChild N, Node, Child
    If Not EndLine(T, S, D) Then Exit Function
    Body = NewNode(T, N, S, D, BodyNode, S.Position)
    If Body = 0 Then Exit Function
    AddChild N, Node, Body
    If Not ParseBody(B, T, N, S, D, Body) Then Exit Function
    FinishNode T, N, S, Body
    If S.NextPending Then Reject T, S, D, 2, 18: Exit Function
    If Not Expect(B, T, S, D, SyntaxTokens.KwEnd) Then Exit Function
    If Not RequireSpace(T, S, D) Then Exit Function
    If Not Expect(B, T, S, D, SyntaxTokens.KwSyncLock) Then Exit Function
    FinishNode T, N, S, Node
    S.Depth = S.Depth - 1
    ParseSyncLock = Node
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Counted-loop children preserve source evaluation order, followed by body and optional Next target.
Private Function ParseFor(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SyntaxNode, ByRef S As ParserState, ByRef D As ParseDiagnostic) As Long
    Dim Node As Long
    Dim Child As Long
    Dim Body As Long
    Dim Start As Long
    Dim SharedNext As Boolean
    On Error GoTo Failed
    Start = S.Position
    If Not EnterSyntax(T, S, D) Then Exit Function
    S.Position = S.Position + 1
    If Not RequireSpace(T, S, D) Then Exit Function
    Node = NewNode(T, N, S, D, ForNode, Start)
    If Node = 0 Then Exit Function
    If CodeAt(B, T, S, 0) = SyntaxTokens.KwEach Then
        N(Node - 1).Value = 2
        S.Position = S.Position + 1
        If Not RequireSpace(T, S, D) Then Exit Function
    End If
    Child = ParsePostfix(B, T, N, S, D)
    If Child = 0 Then Exit Function
    AddChild N, Node, Child
    If N(Node - 1).Value = 2 Then
        If Not RequireSpace(T, S, D) Then Exit Function
        If Not Expect(B, T, S, D, SyntaxTokens.KwIn) Then Exit Function
        If Not RequireSpace(T, S, D) Then Exit Function
    Else
        If Not Expect(B, T, S, D, SyntaxTokens.SymEqual) Then Exit Function
    End If
    Child = ParseExpression(B, T, N, S, D, 1)
    If Child = 0 Then Exit Function
    AddChild N, Node, Child
    If N(Node - 1).Value <> 2 Then
        If Not RequireSpace(T, S, D) Then Exit Function
        If Not Expect(B, T, S, D, SyntaxTokens.KwTo) Then Exit Function
        If Not RequireSpace(T, S, D) Then Exit Function
        Child = ParseExpression(B, T, N, S, D, 1)
        If Child = 0 Then Exit Function
        AddChild N, Node, Child
        If CodeAt(B, T, S, 0) = SyntaxTokens.KwStep Then
            If Not RequireSpace(T, S, D) Then Exit Function
            S.Position = S.Position + 1
            If Not RequireSpace(T, S, D) Then Exit Function
            Child = ParseExpression(B, T, N, S, D, 1)
            If Child = 0 Then Exit Function
            AddChild N, Node, Child
            N(Node - 1).Value = 1
        End If
    End If
    If Not EndLine(T, S, D) Then Exit Function
    Body = NewNode(T, N, S, D, BodyNode, S.Position)
    If Body = 0 Then Exit Function
    S.ForDepth = S.ForDepth + 1
    If Not ParseBody(B, T, N, S, D, Body) Then Exit Function
    S.ForDepth = S.ForDepth - 1
    FinishNode T, N, S, Body
    AddChild N, Node, Body
    SharedNext = S.NextPending
    S.NextPending = False
    If SharedNext Then
        If Not Expect(B, T, S, D, SyntaxTokens.SymComma) Then Exit Function
    Else
        If Not Expect(B, T, S, D, SyntaxTokens.KwNext) Then Exit Function
    End If
    If SharedNext Or Not StatementEnd(B, T, S) Then
        If Not SharedNext Then
            If Not RequireSpace(T, S, D) Then Exit Function
        End If
        Child = ParsePostfix(B, T, N, S, D)
        If Child = 0 Then Exit Function
        AddChild N, Node, Child
    End If
    If CodeAt(B, T, S, 0) = SyntaxTokens.SymComma Then
        If S.ForDepth = 0 Then Reject T, S, D, 2, 18: Exit Function
        S.NextPending = True
    End If
    FinishNode T, N, S, Node
    S.Depth = S.Depth - 1
    ParseFor = Node
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Retains conditional loops with condition before body, preserving the named loop kind.
Private Function ParseLoop(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SyntaxNode, ByRef S As ParserState, ByRef D As ParseDiagnostic) As Long
    Dim Start As Long
    Dim Node As Long
    Dim Body As Long
    Dim Condition As Long
    Dim Mode As Long
    Dim Code As Long
    Dim IsWhile As Boolean
    On Error GoTo Failed
    Start = S.Position
    If EnterSyntax(T, S, D) = False Then Exit Function
    IsWhile = CodeAt(B, T, S, 0) = SyntaxTokens.KwWhile
    S.Position = S.Position + 1
    Node = NewNode(T, N, S, D, DoNode, Start)
    If Node = 0 Then Exit Function
    If IsWhile Then N(Node - 1).Kind = WhileNode
    Code = CodeAt(B, T, S, 0)
    If IsWhile Or Code = SyntaxTokens.KwWhile Or Code = SyntaxTokens.KwUntil Then
        If RequireSpace(T, S, D) = False Then Exit Function
        Mode = 1
        If Not IsWhile Then
            If Code = SyntaxTokens.KwUntil Then Mode = 2
            S.Position = S.Position + 1
        End If
        If RequireSpace(T, S, D) = False Then Exit Function
        Condition = ParseExpression(B, T, N, S, D, 1)
        If Condition = 0 Then Exit Function
    End If
    If EndLine(T, S, D) = False Then Exit Function
    Body = NewNode(T, N, S, D, BodyNode, S.Position)
    If Body = 0 Then Exit Function
    ' Exit Do leaves a Do loop only; While ... Wend has no exit statement, as in VB6.
    If Not IsWhile Then S.DoDepth = S.DoDepth + 1
    If ParseBody(B, T, N, S, D, Body) = False Then Exit Function
    If Not IsWhile Then S.DoDepth = S.DoDepth - 1
    FinishNode T, N, S, Body
    If IsWhile Then
        If Expect(B, T, S, D, SyntaxTokens.KwWend) = False Then Exit Function
    Else
        If Expect(B, T, S, D, SyntaxTokens.KwLoop) = False Then Exit Function
    End If
    Code = CodeAt(B, T, S, 0)
    If Not IsWhile And (Code = SyntaxTokens.KwWhile Or Code = SyntaxTokens.KwUntil) Then
        If Condition <> 0 Then Reject T, S, D, 2, 22: Exit Function
        If RequireSpace(T, S, D) = False Then Exit Function
        Mode = 3
        If Code = SyntaxTokens.KwUntil Then Mode = 4
        S.Position = S.Position + 1
        If RequireSpace(T, S, D) = False Then Exit Function
        Condition = ParseExpression(B, T, N, S, D, 1)
        If Condition = 0 Then Exit Function
    End If
    N(Node - 1).Value = Mode
    If Condition <> 0 Then AddChild N, Node, Condition
    AddChild N, Node, Body
    FinishNode T, N, S, Node
    S.Depth = S.Depth - 1
    ParseLoop = Node
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Retains both If forms and nests each ElseIf inside the preceding Else branch.
' An If node holds its condition, then its Then branch, then its Else branch if it has one.
' Select Case makes If nodes with several conditions before the Then branch: they are tested in
' order and the first that holds selects the Then branch.
Private Function ParseIf(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SyntaxNode, ByRef S As ParserState, ByRef D As ParseDiagnostic) As Long
    Dim Start As Long
    Dim Node As Long
    Dim Condition As Long
    Dim Branch As Long
    Dim Nested As Long
    Dim IsElseIf As Boolean
    On Error GoTo Failed
    Start = S.Position
    IsElseIf = CodeAt(B, T, S, 0) = SyntaxTokens.KwElseIf
    S.Position = S.Position + 1
    If EnterSyntax(T, S, D) = False Then Exit Function
    If RequireSpace(T, S, D) = False Then Exit Function
    Node = NewNode(T, N, S, D, IfNode, Start)
    If Node = 0 Then Exit Function
    Condition = ParseExpression(B, T, N, S, D, 1)
    If Condition = 0 Then Exit Function
    AddChild N, Node, Condition
    If RequireSpace(T, S, D) = False Then Exit Function
    If Expect(B, T, S, D, SyntaxTokens.KwThen) = False Then Exit Function
    Branch = NewNode(T, N, S, D, ThenNode, S.Position)
    If Branch = 0 Then Exit Function
    AddChild N, Node, Branch
    If KindAt(T, S, 0) = SourceScanner.NewlineToken Then
        N(Node - 1).Value = 1
        S.Position = S.Position + 1
        If ParseBody(B, T, N, S, D, Branch) = False Then Exit Function
        FinishNode T, N, S, Branch
        If CodeAt(B, T, S, 0) = SyntaxTokens.KwElseIf Then
            Branch = NewNode(T, N, S, D, ElseNode, S.Position)
            If Branch = 0 Then Exit Function
            AddChild N, Node, Branch
            Nested = ParseIf(B, T, N, S, D)
            If Nested = 0 Then Exit Function
            AddChild N, Branch, Nested
            FinishNode T, N, S, Branch
        Else
            If CodeAt(B, T, S, 0) = SyntaxTokens.KwElse Then
                Branch = NewNode(T, N, S, D, ElseNode, S.Position)
                If Branch = 0 Then Exit Function
                AddChild N, Node, Branch
                S.Position = S.Position + 1
                If EndLine(T, S, D) = False Then Exit Function
                If ParseBody(B, T, N, S, D, Branch) = False Then Exit Function
                FinishNode T, N, S, Branch
            End If
            If Expect(B, T, S, D, SyntaxTokens.KwEnd) = False Then Exit Function
            If Expect(B, T, S, D, SyntaxTokens.KwIf) = False Then Exit Function
        End If
    Else
        If IsElseIf Then Reject T, S, D, 2, 23: Exit Function
        N(Node - 1).Value = 2
        If RequireSpace(T, S, D) = False Then Exit Function
        If ParseStatementLine(B, T, N, S, D, Branch, True) = False Then Exit Function
        FinishNode T, N, S, Branch
        If CodeAt(B, T, S, 0) = SyntaxTokens.KwElse Then
            Branch = NewNode(T, N, S, D, ElseNode, S.Position)
            If Branch = 0 Then Exit Function
            AddChild N, Node, Branch
            S.Position = S.Position + 1
            If RequireSpace(T, S, D) = False Then Exit Function
            If ParseStatementLine(B, T, N, S, D, Branch, True) = False Then Exit Function
            FinishNode T, N, S, Branch
        End If
    End If
    FinishNode T, N, S, Node
    S.Depth = S.Depth - 1
    ParseIf = Node
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Makes a reference to a hidden variable: the one that holds the tested value of a Select Case or
' the object of a With.
Private Function HeldValueReference(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SyntaxNode, ByRef S As ParserState, ByRef D As ParseDiagnostic, ByVal Holder As Long, ByVal Start As Long) As Long
    Dim Node As Long
    On Error GoTo Failed
    Node = NewNode(T, N, S, D, NameNode, Start)
    If Node = 0 Then Exit Function
    N(Node - 1).NameToken = N(Holder - 1).NameToken
    N(Node - 1).Value = Node - Holder
    FinishNode T, N, S, Node
    HeldValueReference = Node
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Joins two parsed operands under one operator, as the expression parser does.
Private Function JoinOperands(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SyntaxNode, ByRef S As ParserState, ByRef D As ParseDiagnostic, ByVal Operator As Long, ByVal LeftNode As Long, ByVal RightNode As Long) As Long
    Dim Node As Long
    On Error GoTo Failed
    Node = NewNode(T, N, S, D, BinaryNode, N(LeftNode - 1).FirstToken)
    If Node = 0 Then Exit Function
    N(Node - 1).Value = Operator
    AddChild N, Node, LeftNode
    AddChild N, Node, RightNode
    FinishNode T, N, S, Node
    JoinOperands = Node
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Compares the tested value of a Select Case with one parsed operand.
Private Function CompareSelectValue(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SyntaxNode, ByRef S As ParserState, ByRef D As ParseDiagnostic, ByVal Holder As Long, ByVal Operator As Long, ByVal Operand As Long, ByVal Start As Long) As Long
    Dim Reference As Long
    On Error GoTo Failed
    Reference = HeldValueReference(B, T, N, S, D, Holder, Start)
    If Reference = 0 Then Exit Function
    CompareSelectValue = JoinOperands(B, T, N, S, D, Operator, Reference, Operand)
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Parses one item of a Case list as a condition on the tested value: "value", "low To high",
' or a comparison operator and a value. VB6 writes "Is" before the operator and also reads it without.
Private Function ParseCaseItem(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SyntaxNode, ByRef S As ParserState, ByRef D As ParseDiagnostic, ByVal Holder As Long) As Long
    Dim Start As Long
    Dim Code As Long
    Dim Operand As Long
    Dim Lower As Long
    Dim Upper As Long
    On Error GoTo Failed
    Start = S.Position
    Code = CodeAt(B, T, S, 0)
    If Code = SyntaxTokens.KwIs Then
        S.Position = S.Position + 1
        Code = CodeAt(B, T, S, 0)
        If OperatorRank(Code) <> ComparisonRank Or Code = SyntaxTokens.KwIs Then Reject T, S, D, MalformedSyntax, UnexpectedToken: Exit Function
    End If
    If OperatorRank(Code) = ComparisonRank And Code <> SyntaxTokens.KwIs Then
        S.Position = S.Position + 1
        Operand = ParseExpression(B, T, N, S, D, ComparisonRank + 1)
        If Operand = 0 Then Exit Function
        ParseCaseItem = CompareSelectValue(B, T, N, S, D, Holder, Code, Operand, Start)
        Exit Function
    End If
    Operand = ParseExpression(B, T, N, S, D, 1)
    If Operand = 0 Then Exit Function
    If CodeAt(B, T, S, 0) <> SyntaxTokens.KwTo Then
        ParseCaseItem = CompareSelectValue(B, T, N, S, D, Holder, SyntaxTokens.SymEqual, Operand, Start)
        Exit Function
    End If
    If Not RequireSpace(T, S, D) Then Exit Function
    S.Position = S.Position + 1
    If Not RequireSpace(T, S, D) Then Exit Function
    Lower = CompareSelectValue(B, T, N, S, D, Holder, SyntaxTokens.SymGreaterEqual, Operand, Start)
    If Lower = 0 Then Exit Function
    Operand = ParseExpression(B, T, N, S, D, 1)
    If Operand = 0 Then Exit Function
    Upper = CompareSelectValue(B, T, N, S, D, Holder, SyntaxTokens.SymLessEqual, Operand, Start)
    If Upper = 0 Then Exit Function
    ParseCaseItem = JoinOperands(B, T, N, S, D, SyntaxTokens.KwAnd, Lower, Upper)
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Parses the comma-separated list after Case. Each item becomes one condition of the If node, tested
' in order until one matches; as in VB6, the items after the first match are not evaluated.
Private Function ParseCaseList(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SyntaxNode, ByRef S As ParserState, ByRef D As ParseDiagnostic, ByVal Holder As Long, ByVal Test As Long) As Boolean
    Dim Item As Long
    On Error GoTo Failed
    Do
        If Not Checkpoint(T, S, D) Then Exit Function
        Item = ParseCaseItem(B, T, N, S, D, Holder)
        If Item = 0 Then Exit Function
        AddChild N, Test, Item
        If CodeAt(B, T, S, 0) <> SyntaxTokens.SymComma Then Exit Do
        S.Position = S.Position + 1
    Loop
    ParseCaseList = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Parses the statements of one Case into a branch. They may begin on the Case line after a colon.
Private Function ParseCaseBody(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SyntaxNode, ByRef S As ParserState, ByRef D As ParseDiagnostic, ByVal Branch As Long) As Boolean
    On Error GoTo Failed
    If CodeAt(B, T, S, 0) = SyntaxTokens.SymColon Then
        S.Position = S.Position + 1
    ElseIf KindAt(T, S, 0) <> SourceScanner.NewlineToken Then
        ParseCaseBody = Reject(T, S, D, MalformedSyntax, ExpectedLineEnd): Exit Function
    End If
    If Not ParseBody(B, T, N, S, D, Branch) Then Exit Function
    FinishNode T, N, S, Branch
    If S.NextPending Then ParseCaseBody = Reject(T, S, D, 2, 18): Exit Function
    ParseCaseBody = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Parses Select Case as the statements that define it. The tested value is evaluated once into a
' hidden variable, and the Case clauses become one If chain that compares that variable, so the
' first Case that matches runs and Case Else is the final Else. An If node of the chain has one
' condition for each item of its Case list. The hidden variable and its assignment are added to
' Parent; the result is the If chain, or the assignment when no Case follows.
Private Function ParseSelect(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SyntaxNode, ByRef S As ParserState, ByRef D As ParseDiagnostic, ByVal Parent As Long) As Long
    Dim Start As Long
    Dim ClauseStart As Long
    Dim Holder As Long
    Dim Assignment As Long
    Dim Node As Long
    Dim FirstIf As Long
    Dim LastIf As Long
    Dim Branch As Long
    Dim Rest As Long
    Dim IsElse As Boolean
    On Error GoTo Failed
    Start = S.Position
    If Not EnterSyntax(T, S, D) Then Exit Function
    S.Position = S.Position + 1
    If Not RequireSpace(T, S, D) Then Exit Function
    If Not Expect(B, T, S, D, SyntaxTokens.KwCase) Then Exit Function
    If Not RequireSpace(T, S, D) Then Exit Function
    Holder = NewNode(T, N, S, D, VariableNode, Start)
    If Holder = 0 Then Exit Function
    N(Holder - 1).NameToken = Start
    N(Holder - 1).Value = SelectValue
    FinishNode T, N, S, Holder
    AddChild N, Parent, Holder
    Assignment = NewNode(T, N, S, D, AssignmentNode, Start)
    If Assignment = 0 Then Exit Function
    Node = HeldValueReference(B, T, N, S, D, Holder, Start)
    If Node = 0 Then Exit Function
    AddChild N, Assignment, Node
    Node = ParseExpression(B, T, N, S, D, 1)
    If Node = 0 Then Exit Function
    AddChild N, Assignment, Node
    FinishNode T, N, S, Assignment
    If Not EndLine(T, S, D) Then Exit Function
    If Not SkipLines(T, S, D) Then Exit Function
    Do While CodeAt(B, T, S, 0) = SyntaxTokens.KwCase And Not IsElse
        If Not Checkpoint(T, S, D) Then Exit Function
        ClauseStart = S.Position
        S.Position = S.Position + 1
        If Not RequireSpace(T, S, D) Then Exit Function
        IsElse = CodeAt(B, T, S, 0) = SyntaxTokens.KwElse
        Rest = 0
        If LastIf <> 0 Then
            Rest = NewNode(T, N, S, D, ElseNode, ClauseStart)
            If Rest = 0 Then Exit Function
            AddChild N, LastIf, Rest
        End If
        If IsElse And Rest <> 0 Then
            S.Position = S.Position + 1
            If Not ParseCaseBody(B, T, N, S, D, Rest) Then Exit Function
        Else
            Node = NewNode(T, N, S, D, IfNode, ClauseStart)
            If Node = 0 Then Exit Function
            N(Node - 1).Value = 1
            If IsElse Then
                ' Case Else with no Case before it always runs.
                Branch = NewNode(T, N, S, D, BooleanNode, S.Position)
                If Branch = 0 Then Exit Function
                N(Branch - 1).Value = SyntaxTokens.KwTrue
                S.Position = S.Position + 1
                FinishNode T, N, S, Branch
                AddChild N, Node, Branch
            Else
                If Not ParseCaseList(B, T, N, S, D, Holder, Node) Then Exit Function
            End If
            Branch = NewNode(T, N, S, D, ThenNode, S.Position)
            If Branch = 0 Then Exit Function
            AddChild N, Node, Branch
            If Not ParseCaseBody(B, T, N, S, D, Branch) Then Exit Function
            If Rest <> 0 Then AddChild N, Rest, Node
            If FirstIf = 0 Then FirstIf = Node
            LastIf = Node
        End If
    Loop
    If Not Expect(B, T, S, D, SyntaxTokens.KwEnd) Then Exit Function
    If Not RequireSpace(T, S, D) Then Exit Function
    If Not Expect(B, T, S, D, SyntaxTokens.KwSelect) Then Exit Function
    ' Every If and Else of the chain ends where the Select Case ends.
    Node = LastIf
    Do While Node <> 0
        If Not Checkpoint(T, S, D) Then Exit Function
        FinishNode T, N, S, Node
        If Node = FirstIf Then Exit Do
        Node = N(Node - 1).Parent
    Loop
    S.Depth = S.Depth - 1
    If FirstIf = 0 Then
        ParseSelect = Assignment
    Else
        N(Assignment - 1).Modifier = SkipsNextStatement
        AddChild N, Parent, Assignment
        ParseSelect = FirstIf
    End If
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Makes the statement that assigns Nothing or an object to the hidden variable of a With.
' Value is the parsed object, or zero for Nothing.
Private Function HoldWithObject(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SyntaxNode, ByRef S As ParserState, ByRef D As ParseDiagnostic, ByVal Holder As Long, ByVal Value As Long, ByVal Start As Long) As Long
    Dim Node As Long
    Dim Target As Long
    On Error GoTo Failed
    Node = NewNode(T, N, S, D, AssignmentNode, Start)
    If Node = 0 Then Exit Function
    N(Node - 1).Value = SyntaxTokens.KwSet
    Target = HeldValueReference(B, T, N, S, D, Holder, Start)
    If Target = 0 Then Exit Function
    AddChild N, Node, Target
    If Value = 0 Then
        Value = NewNode(T, N, S, D, NothingNode, Start)
        If Value = 0 Then Exit Function
        FinishNode T, N, S, Value
    End If
    AddChild N, Node, Value
    FinishNode T, N, S, Node
    HoldWithObject = Node
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Parses With as the statements that define it. The object is evaluated once into a hidden variable,
' the statements of the block follow in the same body, and a member written with a leading dot is read
' through that variable. End With sets the variable to Nothing, which releases the object there, as in
' VB6. The hidden variable, its assignment and the statements are added to Parent; the result is the
' releasing assignment.
Private Function ParseWith(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SyntaxNode, ByRef S As ParserState, ByRef D As ParseDiagnostic, ByVal Parent As Long) As Long
    Dim Start As Long
    Dim Holder As Long
    Dim Node As Long
    Dim Outer As Long
    On Error GoTo Failed
    Start = S.Position
    If Not EnterSyntax(T, S, D) Then Exit Function
    S.Position = S.Position + 1
    If Not RequireSpace(T, S, D) Then Exit Function
    Holder = NewNode(T, N, S, D, VariableNode, Start)
    If Holder = 0 Then Exit Function
    N(Holder - 1).NameToken = Start
    N(Holder - 1).Value = WithObject
    FinishNode T, N, S, Holder
    AddChild N, Parent, Holder
    ' The object is parsed before this With takes effect: a leading dot in it belongs to the With around.
    Node = ParseExpression(B, T, N, S, D, 1)
    If Node = 0 Then Exit Function
    Node = HoldWithObject(B, T, N, S, D, Holder, Node, Start)
    If Node = 0 Then Exit Function
    AddChild N, Parent, Node
    If KindAt(T, S, 0) <> SourceScanner.NewlineToken Then Reject T, S, D, MalformedSyntax, ExpectedLineEnd: Exit Function
    Outer = S.WithHolder
    S.WithHolder = Holder
    If Not ParseBody(B, T, N, S, D, Parent) Then Exit Function
    S.WithHolder = Outer
    If S.NextPending Then Reject T, S, D, 2, 18: Exit Function
    Start = S.Position
    If Not Expect(B, T, S, D, SyntaxTokens.KwEnd) Then Exit Function
    If Not RequireSpace(T, S, D) Then Exit Function
    If Not Expect(B, T, S, D, SyntaxTokens.KwWith) Then Exit Function
    S.Depth = S.Depth - 1
    ParseWith = HoldWithObject(B, T, N, S, D, Holder, 0, Start)
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Adds a node to those that wait for the body of the procedure whose parameters are being parsed.
Private Sub AddPending(ByRef N() As SyntaxNode, ByRef S As ParserState, ByVal Node As Long)
    On Error GoTo Failed
    If S.PendingLast = 0 Then
        S.PendingFirst = Node
    Else
        N(S.PendingLast - 1).NextSibling = Node
    End If
    S.PendingLast = Node
    Exit Sub
Failed:
    Err.Raise Err.Number
End Sub

' Moves the nodes that waited for the body of a procedure to the start of that body.
Private Function TakePending(ByRef T() As SourceScanner.SourceToken, ByRef N() As SyntaxNode, ByRef S As ParserState, ByRef D As ParseDiagnostic, ByVal Body As Long) As Boolean
    Dim Node As Long
    Dim Following As Long
    On Error GoTo Failed
    Node = S.PendingFirst
    S.PendingFirst = 0
    S.PendingLast = 0
    Do While Node <> 0
        If Not Checkpoint(T, S, D) Then Exit Function
        Following = N(Node - 1).NextSibling
        N(Node - 1).NextSibling = 0
        AddChild N, Body, Node
        Node = Following
    Loop
    TakePending = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Tells whether an Optional parameter is a Variant that is not an array: one written As Variant or
' without a type. As in VB6 it holds a value of its own when its argument is left out, which
' IsMissing tells.
Private Function TakesMissing(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SyntaxNode, ByRef S As ParserState, ByVal Parameter As Long) As Boolean
    On Error GoTo Failed
    If N(Parameter - 1).FirstChild <> 0 Then Exit Function
    If N(Parameter - 1).TypeFirstToken < 0 Then TakesMissing = True: Exit Function
    If N(Parameter - 1).TypeFirstToken <> N(Parameter - 1).TypeLastToken Then Exit Function
    TakesMissing = SyntaxTokens.DeclaredTypeCode(B, T, N(Parameter - 1).TypeFirstToken, S.TokenCount) = SyntaxTokens.KwVariant
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Completes an Optional parameter whose name and type have been read.
' One passed ByRef gets a hidden variable of its type, which the procedure refers to when the
' argument is left out. A default value becomes a hidden parameter that tells whether the argument
' was given, and the statement "If Not given Then parameter = default" at the start of the body, so
' the default is stored by the procedure that declares it.
Private Function CompleteOptional(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SyntaxNode, ByRef S As ParserState, ByRef D As ParseDiagnostic, ByVal Procedure As Long, ByVal Parameter As Long) As Boolean
    Dim Start As Long
    Dim Holder As Long
    Dim Given As Long
    Dim Test As Long
    Dim Condition As Long
    Dim Branch As Long
    Dim Assignment As Long
    Dim Node As Long
    Dim HasDefault As Boolean
    On Error GoTo Failed
    Start = N(Parameter - 1).FirstToken
    N(Parameter - 1).Value = OptionalParameter
    If N(Parameter - 1).Modifier = SyntaxTokens.KwByRef Then
        Holder = NewNode(T, N, S, D, VariableNode, Start)
        If Holder = 0 Then Exit Function
        N(Holder - 1).NameToken = N(Parameter - 1).NameToken
        N(Holder - 1).TypeFirstToken = N(Parameter - 1).TypeFirstToken
        N(Holder - 1).TypeLastToken = N(Parameter - 1).TypeLastToken
        N(Holder - 1).Value = OmittedStorage
        FinishNode T, N, S, Holder
        AddPending N, S, Holder
    End If
    HasDefault = CodeAt(B, T, S, 0) = SyntaxTokens.SymEqual
    If Not HasDefault And Not TakesMissing(B, T, N, S, Parameter) Then CompleteOptional = True: Exit Function
    If HasDefault Then S.Position = S.Position + 1
    Given = NewNode(T, N, S, D, ParameterNode, Start)
    If Given = 0 Then Exit Function
    N(Given - 1).NameToken = N(Parameter - 1).NameToken
    N(Given - 1).Modifier = SyntaxTokens.KwByVal
    N(Given - 1).Value = GivenFlag
    FinishNode T, N, S, Given
    AddChild N, Procedure, Given
    Test = NewNode(T, N, S, D, IfNode, Start)
    If Test = 0 Then Exit Function
    N(Test - 1).Value = 1
    Condition = NewNode(T, N, S, D, UnaryNode, Start)
    If Condition = 0 Then Exit Function
    N(Condition - 1).Value = SyntaxTokens.KwNot
    Node = HeldValueReference(B, T, N, S, D, Given, Start)
    If Node = 0 Then Exit Function
    AddChild N, Condition, Node
    AddChild N, Test, Condition
    Branch = NewNode(T, N, S, D, ThenNode, Start)
    If Branch = 0 Then Exit Function
    AddChild N, Test, Branch
    Assignment = NewNode(T, N, S, D, AssignmentNode, Start)
    If Assignment = 0 Then Exit Function
    N(Assignment - 1).Modifier = StoresDefault
    Node = HeldValueReference(B, T, N, S, D, Parameter, Start)
    If Node = 0 Then Exit Function
    AddChild N, Assignment, Node
    If HasDefault Then
        Node = ParseExpression(B, T, N, S, D, 1)
        If Node = 0 Then Exit Function
    Else
        ' A Variant without a default holds the value that IsMissing tells when it is left out.
        Node = NewNode(T, N, S, D, ValuelessNode, Start)
        If Node = 0 Then Exit Function
        N(Node - 1).Value = SyntaxTokens.KwOptional
        FinishNode T, N, S, Node
    End If
    If N(Node - 1).Kind = NothingNode Then N(Assignment - 1).Value = SyntaxTokens.KwSet
    AddChild N, Assignment, Node
    FinishNode T, N, S, Condition
    FinishNode T, N, S, Assignment
    AddChild N, Branch, Assignment
    FinishNode T, N, S, Branch
    FinishNode T, N, S, Test
    AddPending N, S, Test
    CompleteOptional = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Retains positional parameters with explicit scalar or qualified record types.
' Optional may stand before or after ByVal or ByRef, as in VB6, and no required parameter may follow one.
Private Function ParseParameters(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SyntaxNode, ByRef S As ParserState, ByRef D As ParseDiagnostic, ByVal Parent As Long) As Boolean
    Dim Start As Long
    Dim Node As Long
    Dim NameIndex As Long
    Dim Mode As Long
    Dim Shape As Long
    Dim Code As Long
    Dim HasTypeCharacter As Boolean
    Dim IsOptional As Boolean
    Dim AnyOptional As Boolean
    Dim ValueSeen As Boolean
    On Error GoTo Failed
    S.Position = S.Position + 1
    If CodeAt(B, T, S, 0) <> SyntaxTokens.SymClose Then
        Do
            If Not Checkpoint(T, S, D) Then Exit Function
            Start = S.Position
            Mode = SyntaxTokens.KwByRef
            IsOptional = False
            Code = CodeAt(B, T, S, 0)
            If Code = SyntaxTokens.KwParamarray And Not N(Parent - 1).IsIntrinsic Then Reject T, S, D, UnsupportedSyntax, ParameterArray: Exit Function
            If Code = SyntaxTokens.KwOptional And Not N(Parent - 1).IsIntrinsic Then
                IsOptional = True
                S.Position = S.Position + 1
                If RequireSpace(T, S, D) = False Then Exit Function
                Code = CodeAt(B, T, S, 0)
            End If
            If Code = SyntaxTokens.KwByVal Or Code = SyntaxTokens.KwByRef Then
                Mode = Code
                S.Position = S.Position + 1
                If RequireSpace(T, S, D) = False Then Exit Function
                If CodeAt(B, T, S, 0) = SyntaxTokens.KwOptional And Not IsOptional And Not N(Parent - 1).IsIntrinsic Then
                    IsOptional = True
                    S.Position = S.Position + 1
                    If RequireSpace(T, S, D) = False Then Exit Function
                End If
            End If
            If IsOptional And S.ProcedureKind = SyntaxTokens.KwDeclare Then Reject T, S, D, UnsupportedSyntax, OptionalInLibrary: Exit Function
            If ValueSeen Then Reject T, S, D, MalformedSyntax, RequiredAfterOptional: Exit Function
            If AnyOptional And Not IsOptional Then
                ' The last parameter of a Property Let or Property Set takes the assigned value; it follows any Optional ones.
                If N(Parent - 1).Value <> PropertyLet And N(Parent - 1).Value <> PropertySet Then Reject T, S, D, MalformedSyntax, RequiredAfterOptional: Exit Function
                ValueSeen = True
            End If
            If IsOptional Then AnyOptional = True
            NameIndex = ReadName(B, T, S, D, False)
            If NameIndex < 0 Then Exit Function
            Node = NewNode(T, N, S, D, ParameterNode, Start)
            If Node = 0 Then Exit Function
            N(Node - 1).NameToken = NameIndex
            N(Node - 1).Modifier = Mode
            If Not ReadTypeCharacter(B, T, N, S, D, Node, HasTypeCharacter) Then Exit Function
            If CodeAt(B, T, S, 0) = SyntaxTokens.SymOpen Then
                Shape = ParseArrayShape(B, T, N, S, D)
                If Shape = 0 Then Exit Function
                If N(Shape - 1).Value <> 2 Then Reject T, S, D, 2, 24: Exit Function
                AddChild N, Node, Shape
            End If
            If Not ReadDeclaredType(B, T, N, S, D, Node, HasTypeCharacter) Then Exit Function
            FinishNode T, N, S, Node
            AddChild N, Parent, Node
            If IsOptional Then
                If Not CompleteOptional(B, T, N, S, D, Parent, Node) Then Exit Function
            End If
            If CodeAt(B, T, S, 0) <> SyntaxTokens.SymComma Then Exit Do
            S.Position = S.Position + 1
        Loop
    End If
    ParseParameters = Expect(B, T, S, D, SyntaxTokens.SymClose)
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Retains primitive role and declaration-target token spans without granting intrinsic authority.
Private Function ParsePrimitiveAttribute(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SyntaxNode, ByRef S As ParserState, ByRef D As ParseDiagnostic, ByVal Parent As Long) As Boolean
    Dim Start As Long
    Dim Node As Long
    Dim Target As Long
    On Error GoTo Failed
    Start = S.Position
    S.Position = S.Position + 1
    If RequireSpace(T, S, D) = False Then Exit Function
    Target = ReadName(B, T, S, D, False)
    If Target < 0 Then Exit Function
    If Expect(B, T, S, D, SyntaxTokens.SymDot) = False Then Exit Function
    If SyntaxTokens.DecodedIdentifierCode(B, T, S.Position, S.TokenCount) <> SyntaxTokens.KwUbePrimitive Then ParsePrimitiveAttribute = Reject(T, S, D, UnsupportedSyntax, UnknownAttribute): Exit Function
    S.Position = S.Position + 1
    If Expect(B, T, S, D, SyntaxTokens.SymEqual) = False Then Exit Function
    If KindAt(T, S, 0) <> SourceScanner.StringToken Then ParsePrimitiveAttribute = Reject(T, S, D, MalformedSyntax, ExpectedRoleText): Exit Function
    Node = NewNode(T, N, S, D, PrimitiveNode, Start)
    If Node = 0 Then Exit Function
    N(Node - 1).NameToken = S.Position
    N(Node - 1).TypeFirstToken = Target
    N(Node - 1).TypeLastToken = Target
    S.Position = S.Position + 1
    FinishNode T, N, S, Node
    AddChild N, Parent, Node
    ParsePrimitiveAttribute = EndLine(T, S, D)
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Retains a procedure signature, metadata and body with no spelling-based runtime special cases.
' A Property procedure is kept as a Function (Get) or a Sub (Let, Set) whose value tells which it is;
' Exit and End are written with Property for all three.
Private Function ParseProcedure(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SyntaxNode, ByRef S As ParserState, ByRef D As ParseDiagnostic, ByVal Parent As Long, ByVal Visibility As Long, ByVal IsIntrinsic As Boolean) As Boolean
    Dim Start As Long
    Dim NameIndex As Long
    Dim Kind As Long
    Dim Node As Long
    Dim Body As Long
    Dim HasTypeCharacter As Boolean
    Dim Accessor As Long
    Dim Code As Long
    On Error GoTo Failed
    Start = S.Position
    If IsIntrinsic Then Start = Start - 1
    S.ProcedureKind = CodeAt(B, T, S, 0)
    Kind = SubNode
    If S.ProcedureKind = SyntaxTokens.KwFunction Then Kind = FunctionNode
    If S.ProcedureKind = SyntaxTokens.KwProperty Then
        S.Position = S.Position + 1
        If RequireSpace(T, S, D) = False Then Exit Function
        Code = CodeAt(B, T, S, 0)
        If Code = SyntaxTokens.KwGet Then
            Accessor = PropertyGet
            Kind = FunctionNode
        ElseIf Code = SyntaxTokens.KwLet Then
            Accessor = PropertyLet
        ElseIf Code = SyntaxTokens.KwSet Then
            Accessor = PropertySet
        Else
            ParseProcedure = Reject(T, S, D, MalformedSyntax, ExpectedPropertyKind): Exit Function
        End If
    End If
    S.Position = S.Position + 1
    If RequireSpace(T, S, D) = False Then Exit Function
    NameIndex = ReadName(B, T, S, D, False)
    If NameIndex < 0 Then Exit Function
    Node = NewNode(T, N, S, D, Kind, Start)
    If Node = 0 Then Exit Function
    N(Node - 1).NameToken = NameIndex
    N(Node - 1).Modifier = Visibility
    N(Node - 1).Value = Accessor
    N(Node - 1).IsIntrinsic = IsIntrinsic
    If Kind = FunctionNode Then
        If Not ReadTypeCharacter(B, T, N, S, D, Node, HasTypeCharacter) Then Exit Function
    End If
    S.PendingFirst = 0
    S.PendingLast = 0
    If CodeAt(B, T, S, 0) = SyntaxTokens.SymOpen Then
        If ParseParameters(B, T, N, S, D, Node) = False Then Exit Function
    End If
    If Kind = FunctionNode Then
        If Not ReadDeclaredType(B, T, N, S, D, Node, HasTypeCharacter) Then Exit Function
    End If
    If EndLine(T, S, D) = False Then Exit Function
    If Not SkipLines(T, S, D) Then Exit Function
    Do While CodeAt(B, T, S, 0) = SyntaxTokens.KwAttribute
        If Not Checkpoint(T, S, D) Then Exit Function
        If ParsePrimitiveAttribute(B, T, N, S, D, Node) = False Then Exit Function
        If Not SkipLines(T, S, D) Then Exit Function
    Loop
    Body = NewNode(T, N, S, D, BodyNode, S.Position)
    If Body = 0 Then Exit Function
    AddChild N, Node, Body
    If Not TakePending(T, N, S, D, Body) Then Exit Function
    If IsIntrinsic Then
        If CodeAt(B, T, S, 0) <> SyntaxTokens.KwEnd Then ParseProcedure = Reject(T, S, D, MalformedSyntax, IntrinsicHasBody): Exit Function
    Else
        If ParseBody(B, T, N, S, D, Body) = False Then Exit Function
    End If
    FinishNode T, N, S, Body
    If Expect(B, T, S, D, SyntaxTokens.KwEnd) = False Then Exit Function
    If Expect(B, T, S, D, S.ProcedureKind) = False Then Exit Function
    FinishNode T, N, S, Node
    If EndLine(T, S, D) = False Then Exit Function
    AddChild N, Parent, Node
    S.ProcedureKind = 0
    ParseProcedure = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Parses "Declare Sub|Function Name Lib "library" [Alias "name"] [(parameters)] [As type]", a procedure
' of a library. It is kept as a Sub or Function whose value is LibraryProcedure and whose body is empty.
' Its first two children are LibraryNodes: the text of the library, then the name of the procedure in
' it, which is the Alias text (LibraryAlias) or the declared name (LibraryOwnName).
Private Function ParseDeclare(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SyntaxNode, ByRef S As ParserState, ByRef D As ParseDiagnostic, ByVal Parent As Long, ByVal Visibility As Long) As Boolean
    Dim Start As Long
    Dim NameIndex As Long
    Dim Kind As Long
    Dim Node As Long
    Dim Library As Long
    Dim Body As Long
    Dim Code As Long
    Dim HasTypeCharacter As Boolean
    On Error GoTo Failed
    Start = S.Position
    S.Position = S.Position + 1
    If RequireSpace(T, S, D) = False Then Exit Function
    Code = CodeAt(B, T, S, 0)
    If Code <> SyntaxTokens.KwSub And Code <> SyntaxTokens.KwFunction Then ParseDeclare = Reject(T, S, D, MalformedSyntax, ExpectedLibraryProcedure): Exit Function
    Kind = SubNode
    If Code = SyntaxTokens.KwFunction Then Kind = FunctionNode
    S.ProcedureKind = SyntaxTokens.KwDeclare
    S.Position = S.Position + 1
    If RequireSpace(T, S, D) = False Then Exit Function
    NameIndex = ReadName(B, T, S, D, False)
    If NameIndex < 0 Then Exit Function
    Node = NewNode(T, N, S, D, Kind, Start)
    If Node = 0 Then Exit Function
    N(Node - 1).NameToken = NameIndex
    N(Node - 1).Modifier = Visibility
    N(Node - 1).Value = LibraryProcedure
    If Kind = FunctionNode Then
        If Not ReadTypeCharacter(B, T, N, S, D, Node, HasTypeCharacter) Then Exit Function
    End If
    If CodeAt(B, T, S, 0) <> SyntaxTokens.KwLib Then ParseDeclare = Reject(T, S, D, MalformedSyntax, ExpectedLibrary): Exit Function
    S.Position = S.Position + 1
    If KindAt(T, S, 0) <> SourceScanner.StringToken Then ParseDeclare = Reject(T, S, D, MalformedSyntax, ExpectedLibrary): Exit Function
    Library = NewNode(T, N, S, D, LibraryNode, S.Position)
    If Library = 0 Then Exit Function
    S.Position = S.Position + 1
    FinishNode T, N, S, Library
    AddChild N, Node, Library
    If CodeAt(B, T, S, 0) = SyntaxTokens.KwAlias Then
        S.Position = S.Position + 1
        If KindAt(T, S, 0) <> SourceScanner.StringToken Then ParseDeclare = Reject(T, S, D, MalformedSyntax, ExpectedLibrary): Exit Function
        Library = NewNode(T, N, S, D, LibraryNode, S.Position)
        If Library = 0 Then Exit Function
        N(Library - 1).Value = LibraryAlias
        S.Position = S.Position + 1
    Else
        ' A node ends at the last token read, so this one begins at the name it stands for.
        Library = NewNode(T, N, S, D, LibraryNode, NameIndex)
        If Library = 0 Then Exit Function
        N(Library - 1).Value = LibraryOwnName
        N(Library - 1).NameToken = NameIndex
    End If
    FinishNode T, N, S, Library
    AddChild N, Node, Library
    If CodeAt(B, T, S, 0) = SyntaxTokens.SymOpen Then
        If ParseParameters(B, T, N, S, D, Node) = False Then Exit Function
    End If
    If Kind = FunctionNode Then
        If Not ReadDeclaredType(B, T, N, S, D, Node, HasTypeCharacter) Then Exit Function
    End If
    Body = NewNode(T, N, S, D, BodyNode, S.Position)
    If Body = 0 Then Exit Function
    FinishNode T, N, S, Body
    AddChild N, Node, Body
    FinishNode T, N, S, Node
    If EndLine(T, S, D) = False Then Exit Function
    AddChild N, Parent, Node
    S.ProcedureKind = 0
    ParseDeclare = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Retains field-only nominal record syntax without fixing layout or resolving type identities.
Private Function ParseRecord(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SyntaxNode, ByRef S As ParserState, ByRef D As ParseDiagnostic, ByVal Parent As Long, ByVal Visibility As Long) As Boolean
    Dim Start As Long
    Dim Node As Long
    Dim Field As Long
    Dim Shape As Long
    Dim FieldCount As Long
    Dim NameIndex As Long
    On Error GoTo Failed
    Start = S.Position
    S.Position = S.Position + 1
    If RequireSpace(T, S, D) = False Then Exit Function
    NameIndex = ReadName(B, T, S, D, False)
    If NameIndex < 0 Then Exit Function
    Node = NewNode(T, N, S, D, TypeNode, Start)
    If Node = 0 Then Exit Function
    N(Node - 1).NameToken = NameIndex
    N(Node - 1).Modifier = Visibility
    If CodeAt(B, T, S, 0) = SyntaxTokens.KwAs Then ParseRecord = Reject(T, S, D, UnsupportedSyntax, RecordRepresentation): Exit Function
    If EndLine(T, S, D) = False Then Exit Function
    Do
        If Not Checkpoint(T, S, D) Then Exit Function
        If Not SkipLines(T, S, D) Then Exit Function
        If CodeAt(B, T, S, 0) = SyntaxTokens.KwEnd Then Exit Do
        If KindAt(T, S, 0) = SourceScanner.EndToken Then ParseRecord = Reject(T, S, D, MalformedSyntax, UnterminatedRecord): Exit Function
        Start = S.Position
        NameIndex = ReadName(B, T, S, D, False)
        If NameIndex < 0 Then Exit Function
        Field = NewNode(T, N, S, D, FieldNode, Start)
        If Field = 0 Then Exit Function
        N(Field - 1).NameToken = NameIndex
        If CodeAt(B, T, S, 0) = SyntaxTokens.SymOpen Then
            Shape = ParseArrayShape(B, T, N, S, D)
            If Shape = 0 Then Exit Function
            AddChild N, Field, Shape
        End If
        If ReadType(B, T, N, S, D, Field) = False Then Exit Function
        If CodeAt(B, T, S, 0) = SyntaxTokens.SymEqual Then ParseRecord = Reject(T, S, D, MalformedSyntax, FieldInitializer): Exit Function
        FinishNode T, N, S, Field
        AddChild N, Node, Field
        FieldCount = FieldCount + 1
        If EndLine(T, S, D) = False Then Exit Function
    Loop
    If FieldCount = 0 Then ParseRecord = Reject(T, S, D, MalformedSyntax, EmptyRecord): Exit Function
    S.Position = S.Position + 1
    If Expect(B, T, S, D, SyntaxTokens.KwType) = False Then Exit Function
    FinishNode T, N, S, Node
    If EndLine(T, S, D) = False Then Exit Function
    AddChild N, Parent, Node
    ParseRecord = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Parses an Enum. Each member becomes a constant of the module, so that it is found by its bare name
' as VB6 finds it; the member keeps the distance back to its Enum so that Enum.Member can be checked.
' A member is Public unless the Enum is Private. A member without a value is left without a child:
' its value follows from the member before it when constants are evaluated.
Private Function ParseEnum(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SyntaxNode, ByRef S As ParserState, ByRef D As ParseDiagnostic, ByVal Parent As Long, ByVal Visibility As Long) As Boolean
    Dim Start As Long
    Dim Node As Long
    Dim Member As Long
    Dim Value As Long
    Dim MemberCount As Long
    Dim NameIndex As Long
    Dim MemberVisibility As Long
    On Error GoTo Failed
    If Visibility = SyntaxTokens.KwFriend Or Visibility = SyntaxTokens.KwGlobal Then ParseEnum = Reject(T, S, D, MalformedSyntax, UnexpectedToken): Exit Function
    MemberVisibility = SyntaxTokens.KwPublic
    If Visibility = SyntaxTokens.KwPrivate Then MemberVisibility = SyntaxTokens.KwPrivate
    Start = S.Position
    S.Position = S.Position + 1
    If RequireSpace(T, S, D) = False Then Exit Function
    NameIndex = ReadName(B, T, S, D, False)
    If NameIndex < 0 Then Exit Function
    Node = NewNode(T, N, S, D, EnumNode, Start)
    If Node = 0 Then Exit Function
    N(Node - 1).NameToken = NameIndex
    N(Node - 1).Modifier = Visibility
    FinishNode T, N, S, Node
    If EndLine(T, S, D) = False Then Exit Function
    AddChild N, Parent, Node
    Do
        If Not Checkpoint(T, S, D) Then Exit Function
        If Not SkipLines(T, S, D) Then Exit Function
        If CodeAt(B, T, S, 0) = SyntaxTokens.KwEnd Then Exit Do
        If KindAt(T, S, 0) = SourceScanner.EndToken Then ParseEnum = Reject(T, S, D, MalformedSyntax, UnterminatedEnum): Exit Function
        Start = S.Position
        NameIndex = ReadName(B, T, S, D, False)
        If NameIndex < 0 Then Exit Function
        Member = NewNode(T, N, S, D, ConstantNode, Start)
        If Member = 0 Then Exit Function
        N(Member - 1).NameToken = NameIndex
        N(Member - 1).Modifier = MemberVisibility
        N(Member - 1).Value = Member - Node
        If CodeAt(B, T, S, 0) = SyntaxTokens.SymEqual Then
            S.Position = S.Position + 1
            Value = ParseExpression(B, T, N, S, D, 1)
            If Value = 0 Then Exit Function
            AddChild N, Member, Value
        End If
        FinishNode T, N, S, Member
        AddChild N, Parent, Member
        MemberCount = MemberCount + 1
        If EndLine(T, S, D) = False Then Exit Function
    Loop
    If MemberCount = 0 Then ParseEnum = Reject(T, S, D, MalformedSyntax, EmptyEnum): Exit Function
    S.Position = S.Position + 1
    If Expect(B, T, S, D, SyntaxTokens.KwEnum) = False Then Exit Function
    If EndLine(T, S, D) = False Then Exit Function
    ParseEnum = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Tells whether the current token is a word spelled as the given catalog text, ignoring case.
Private Function WordIs(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef S As ParserState, ByVal Text As Long) As Boolean
    Dim Position As Long
    Dim Expected As Long
    If KindAt(T, S, 0) <> SourceScanner.WordToken Then Exit Function
    Do
        Expected = CompilerText.Character(Text, Position)
        If SyntaxTokens.SpellingByte(B, T, S.Position, S.TokenCount, Position) <> Expected Then Exit Function
        If Expected = -1 Then WordIs = True: Exit Function
        Position = Position + 1
    Loop
End Function

' Moves to the end of the current line without interpreting what is on it.
Private Function SkipRestOfLine(ByRef T() As SourceScanner.SourceToken, ByRef S As ParserState, ByRef D As ParseDiagnostic) As Boolean
    On Error GoTo Failed
    Do While KindAt(T, S, 0) <> SourceScanner.NewlineToken And KindAt(T, S, 0) <> SourceScanner.EndToken
        If Not Checkpoint(T, S, D) Then Exit Function
        S.Position = S.Position + 1
    Loop
    SkipRestOfLine = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Reads the start of a class file as VB6 writes it: "VERSION 1.0 CLASS", then a BEGIN ... END block.
' The block holds designer settings that the compiler does not use.
Private Function ParseClassPreamble(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SyntaxNode, ByRef S As ParserState, ByRef D As ParseDiagnostic, ByVal Root As Long) As Boolean
    On Error GoTo Failed
    S.Position = S.Position + 1
    If KindAt(T, S, 0) <> SourceScanner.NumberToken Then ParseClassPreamble = Reject(T, S, D, MalformedSyntax, InvalidSourceHeader): Exit Function
    S.Position = S.Position + 1
    If WordIs(B, T, S, CompilerText.SourceHeaderClass) Then
        N(Root - 1).Kind = ClassNode
        S.Position = S.Position + 1
    End If
    If EndLine(T, S, D) = False Then Exit Function
    If Not SkipLines(T, S, D) Then Exit Function
    If Not WordIs(B, T, S, CompilerText.SourceHeaderBegin) Then ParseClassPreamble = True: Exit Function
    Do
        If Not SkipRestOfLine(T, S, D) Then Exit Function
        If KindAt(T, S, 0) = SourceScanner.EndToken Then ParseClassPreamble = Reject(T, S, D, MalformedSyntax, InvalidSourceHeader): Exit Function
        If Not SkipLines(T, S, D) Then Exit Function
    Loop Until CodeAt(B, T, S, 0) = SyntaxTokens.KwEnd
    If Not SkipRestOfLine(T, S, D) Then Exit Function
    ParseClassPreamble = EndLine(T, S, D)
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Reads the head of a source file and retains its quoted name.
' A file starts as VB6 writes it: nothing for a standard module, "VERSION 1.0 CLASS" for a class,
' then "Attribute VB_Name = ...". Other VB_ attributes are accepted and ignored.
Private Function ParseEnvelope(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SyntaxNode, ByRef S As ParserState, ByRef D As ParseDiagnostic, ByVal Root As Long) As Boolean
    Dim HeaderLine As Long
    Dim Named As Boolean
    On Error GoTo Failed
    If Not SkipLines(T, S, D) Then Exit Function
    If WordIs(B, T, S, CompilerText.SourceHeaderVersion) Then
        If Not ParseClassPreamble(B, T, N, S, D, Root) Then Exit Function
    End If
    If Not SkipLines(T, S, D) Then Exit Function
    Do While CodeAt(B, T, S, 0) = SyntaxTokens.KwAttribute
        HeaderLine = T(S.Position).Line
        S.Position = S.Position + 1
        If RequireSpace(T, S, D) = False Then Exit Function
        If WordIs(B, T, S, CompilerText.SourceHeaderVbName) Then
            If Named Then ParseEnvelope = Reject(T, S, D, MalformedSyntax, InvalidModuleName): Exit Function
            S.Position = S.Position + 1
            If Expect(B, T, S, D, SyntaxTokens.SymEqual) = False Then Exit Function
            If SyntaxTokens.IsModuleNameToken(B, T, S.Position, S.TokenCount) = False Then ParseEnvelope = Reject(T, S, D, MalformedSyntax, InvalidModuleName): Exit Function
            If T(S.Position).Line <> HeaderLine Then ParseEnvelope = Reject(T, S, D, MalformedSyntax, InvalidModuleName): Exit Function
            N(Root - 1).NameToken = S.Position
            S.Position = S.Position + 1
            Named = True
        Else
            If Not SkipRestOfLine(T, S, D) Then Exit Function
        End If
        If EndLine(T, S, D) = False Then Exit Function
        If Not SkipLines(T, S, D) Then Exit Function
    Loop
    If Not Named Then ParseEnvelope = Reject(T, S, D, MalformedSyntax, InvalidModuleName): Exit Function
    ParseEnvelope = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Parses module declarations and the single optional initial Option Explicit directive.
Private Function ParseModule(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SyntaxNode, ByRef S As ParserState, ByRef D As ParseDiagnostic) As Boolean
    Dim Root As Long
    Dim Node As Long
    Dim Start As Long
    Dim Visibility As Long
    Dim Code As Long
    Dim Constant As Boolean
    Dim OptionsClosed As Boolean
    Dim ExplicitSeen As Boolean
    On Error GoTo Failed
    Root = NewNode(T, N, S, D, ModuleNode, 0)
    If Root = 0 Then Exit Function
    If ParseEnvelope(B, T, N, S, D, Root) = False Then Exit Function
    Do
        If Not Checkpoint(T, S, D) Then Exit Function
        If Not SkipLines(T, S, D) Then Exit Function
        If KindAt(T, S, 0) = SourceScanner.EndToken Then Exit Do
        Start = S.Position
        Code = CodeAt(B, T, S, 0)
        If Code = SyntaxTokens.KwOption Then
            If OptionsClosed Or ExplicitSeen Then ParseModule = Reject(T, S, D, MalformedSyntax, MisplacedOption): Exit Function
            S.Position = S.Position + 1
            If Expect(B, T, S, D, SyntaxTokens.KwExplicit) = False Then Exit Function
            If CodeAt(B, T, S, 0) = SyntaxTokens.KwOn Then S.Position = S.Position + 1
            Node = NewNode(T, N, S, D, OptionNode, Start)
            If Node = 0 Then Exit Function
            FinishNode T, N, S, Node
            AddChild N, Root, Node
            ExplicitSeen = True
            If EndLine(T, S, D) = False Then Exit Function
        Else
            OptionsClosed = True
            Visibility = 0
            If Code = SyntaxTokens.KwPublic Or Code = SyntaxTokens.KwPrivate Or Code = SyntaxTokens.KwFriend Or Code = SyntaxTokens.KwGlobal Then
                Visibility = Code
                S.Position = S.Position + 1
                If RequireSpace(T, S, D) = False Then Exit Function
            End If
            Code = CodeAt(B, T, S, 0)
            If N(Root - 1).Kind = ClassNode Then
                If Visibility = SyntaxTokens.KwGlobal Then ParseModule = Reject(T, S, D, UnsupportedSyntax, InvalidClassMember): Exit Function
                ' A Declare of a class must be Private, as in VB6.
                If Code = SyntaxTokens.KwDeclare Then
                    If Visibility <> SyntaxTokens.KwPrivate Then ParseModule = Reject(T, S, D, UnsupportedSyntax, InvalidClassMember): Exit Function
                ElseIf Code <> SyntaxTokens.KwSub And Code <> SyntaxTokens.KwFunction And Code <> SyntaxTokens.KwProperty And Code <> SyntaxTokens.KwDim Then
                    If Visibility = 0 Or Not SyntaxTokens.IsIdentifierToken(B, T, S.Position, S.TokenCount, False) Then ParseModule = Reject(T, S, D, UnsupportedSyntax, InvalidClassMember): Exit Function
                End If
            End If
            If Code = SyntaxTokens.KwIntrinsic Then
                S.Position = S.Position + 1
                If RequireSpace(T, S, D) = False Then Exit Function
                Code = CodeAt(B, T, S, 0)
                If Code <> SyntaxTokens.KwSub And Code <> SyntaxTokens.KwFunction Then ParseModule = Reject(T, S, D, MalformedSyntax, IntrinsicNotProcedure): Exit Function
                If ParseProcedure(B, T, N, S, D, Root, Visibility, True) = False Then Exit Function
            ElseIf Code = SyntaxTokens.KwSub Or Code = SyntaxTokens.KwFunction Or Code = SyntaxTokens.KwProperty Then
                If ParseProcedure(B, T, N, S, D, Root, Visibility, False) = False Then Exit Function
            ElseIf Code = SyntaxTokens.KwDeclare Then
                If ParseDeclare(B, T, N, S, D, Root, Visibility) = False Then Exit Function
            ElseIf Code = SyntaxTokens.KwType Then
                If ParseRecord(B, T, N, S, D, Root, Visibility) = False Then Exit Function
            ElseIf Code = SyntaxTokens.KwEnum Then
                If ParseEnum(B, T, N, S, D, Root, Visibility) = False Then Exit Function
            Else
                Constant = Code = SyntaxTokens.KwConst
                If Visibility <> 0 And Code = SyntaxTokens.KwDim Then ParseModule = Reject(T, S, D, MalformedSyntax, VisibilityWithDim): Exit Function
                If Code = SyntaxTokens.KwDim Or Constant Then
                    S.Position = S.Position + 1
                ElseIf Visibility = 0 Then
                    ParseModule = Reject(T, S, D, UnsupportedSyntax, ExpectedDeclaration): Exit Function
                End If
                If ParseVariables(B, T, N, S, D, Root, Visibility, Constant) = False Then Exit Function
                If EndLine(T, S, D) = False Then Exit Function
            End If
        End If
    Loop
    FinishNode T, N, S, Root
    ParseModule = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Validates zero-based caller buffers and bounded monotonic scanner metadata before parsing.
Private Function ValidateTokens(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef S As ParserState, ByRef D As ParseDiagnostic) As Boolean
    Dim Length As Long
    Dim Actual As Long
    Dim Index As Long
    Dim LastEnd As Long
    Dim LastUtf16 As Long
    Dim Probe As Long
    On Error GoTo Failed
    Length = SourceLength(B)
    Actual = TokenLength(T)
    If Length = 2147483647 Or S.TokenCount < 2 Or S.TokenCount > Actual Then ValidateTokens = Reject(T, S, D, SyntaxLimit, InvalidTokenCount): Exit Function
    If Length > 0 Then
        Probe = B(0)
        Probe = B(Length - 1)
    End If
    Probe = T(0).Kind
    Probe = T(Actual - 1).Kind
    Index = 0
    Do While Index < S.TokenCount
        If Not Checkpoint(T, S, D) Then Exit Function
        S.Position = Index
        If T(Index).Kind < SourceScanner.WordToken Or T(Index).Kind > SourceScanner.EndToken Then ValidateTokens = Reject(T, S, D, MalformedSyntax, InvalidTokenStream): Exit Function
        If T(Index).ByteStart < LastEnd Or T(Index).ByteLength < 0 Or T(Index).ByteStart > Length Then ValidateTokens = Reject(T, S, D, MalformedSyntax, InvalidTokenStream): Exit Function
        If T(Index).ByteLength > Length - T(Index).ByteStart Then ValidateTokens = Reject(T, S, D, MalformedSyntax, InvalidTokenStream): Exit Function
        If T(Index).Utf16Start < 1 Or T(Index).Utf16Start < LastUtf16 Or T(Index).Utf16Start > Length + 1 Or T(Index).Utf16Length < 0 Then ValidateTokens = Reject(T, S, D, MalformedSyntax, InvalidTokenStream): Exit Function
        If T(Index).Utf16Length > Length + 1 - T(Index).Utf16Start Then ValidateTokens = Reject(T, S, D, MalformedSyntax, InvalidTokenStream): Exit Function
        If T(Index).Line < 1 Or T(Index).Line > Length + 1 Or T(Index).Column < 1 Or T(Index).Column > Length + 1 Then ValidateTokens = Reject(T, S, D, MalformedSyntax, InvalidTokenStream): Exit Function
        If T(Index).Kind = SourceScanner.EndToken And Index <> S.TokenCount - 1 Then ValidateTokens = Reject(T, S, D, MalformedSyntax, InvalidTokenStream): Exit Function
        LastEnd = T(Index).ByteStart + T(Index).ByteLength
        LastUtf16 = T(Index).Utf16Start + T(Index).Utf16Length
        Index = Index + 1
    Loop
    If T(S.TokenCount - 1).Kind <> SourceScanner.EndToken Or T(S.TokenCount - 1).ByteStart <> Length Or T(S.TokenCount - 1).ByteLength <> 0 Then ValidateTokens = Reject(T, S, D, MalformedSyntax, InvalidTokenStream): Exit Function
    If T(S.TokenCount - 2).Kind <> SourceScanner.NewlineToken Then ValidateTokens = Reject(T, S, D, MalformedSyntax, InvalidTokenStream): Exit Function
    S.Position = 0
    ValidateTokens = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Publishes one independent module tree only after complete parsing; prior nodes survive every failure.
Public Function TryParseModule(ByRef Source() As Byte, ByRef Tokens() As SourceScanner.SourceToken, ByVal TokenCount As Long, ByRef Nodes() As SyntaxNode, ByRef NodeCount As Long, ByRef RootNode As Long, ByRef Diagnostic As ParseDiagnostic) As Boolean
    Dim Candidate() As SyntaxNode
    Dim State As ParserState
    On Error GoTo StorageFailure
    NodeCount = 0
    RootNode = 0
    Diagnostic.Code = 0
    Diagnostic.Reason = 0
    Diagnostic.TokenIndex = 0
    Diagnostic.ByteOffset = 0
    Diagnostic.Utf16Offset = 1
    Diagnostic.Line = 1
    Diagnostic.Column = 1
    State.TokenCount = TokenCount
    If ValidateTokens(Source, Tokens, State, Diagnostic) = False Then Exit Function
    If ParseModule(Source, Tokens, Candidate, State, Diagnostic) = False Then Exit Function
    If Diagnostic.Code <> 0 Then Exit Function
    Nodes = Candidate
    NodeCount = State.NodeCount
    RootNode = 1
    TryParseModule = True
    Exit Function
StorageFailure:
    NodeCount = 0
    RootNode = 0
    Diagnostic.Code = NodeStorageFailure
    Diagnostic.Reason = NodeStorage
    Diagnostic.TokenIndex = State.Position
End Function
