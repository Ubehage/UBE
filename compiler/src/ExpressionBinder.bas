Attribute VB_Name = "ExpressionBinder"
' Checks retained references, values and constants without assigning source primitive authority or native layouts.
Public Type BoundExpression
    SymbolIndex As Long
    ScopeSymbol As Long
    TypeCode As Long
    TypeSymbol As Long
    ArrayRank As Long
    ConvertedType As Long
    ConvertedTypeSymbol As Long
    ReferenceAssignment As Boolean
    ArgumentMode As Long
    Writable As Boolean
    ConstantKnown As Boolean
    ConstantValue As LongLong
    AccessKind As Long
    TrustedRole As Long
    HasBounds As Boolean
    LowerBound As LongLong
    UpperBound As LongLong
    ConstantTextStart As Long
    ConstantTextLength As Long
    IsIDEContextConstant As Boolean
    IsCurrentInstance As Boolean
    InstanceReceiver As Long
End Type

' What CallPlace finds at one place of a call.
Public Const GivenPlace As Long = 1
Public Const OmittedPlace As Long = 2
Public Const FlagPlace As Long = 3

' Reasons this module reports with each diagnostic code of DeclarationBinder.BindingDiagnostic. A cancelled
' request reports SourceScanner.Cancelled instead of one of these.
' The numbers are part of the compiler's output and tests assert them; do not renumber them.

' Reasons reported with DeclarationBinder.UnknownName: a name is not declared or not visible from here.
Private Const NameNotDeclared As Long = 10
Private Const MemberNotFound As Long = 11
Private Const MemberNotVisible As Long = 12

' Reasons reported with DeclarationBinder.InvalidUse: a declaration or expression is used where the language does not allow it.
Private Const ValueNotConvertible As Long = 10
Private Const InvalidMemberReceiver As Long = 11
Private Const MemberNotOnInstance As Long = 11
Private Const NotAReference As Long = 12
Private Const ArrayElementAsStatement As Long = 14
Private Const NotCallable As Long = 15
Private Const SubUsedAsValue As Long = 16
Private Const InvalidThreadStartTarget As Long = 17
Private Const IsOperandNotObject As Long = 17
Private Const InvalidRecordComparison As Long = 17
Private Const MeOutsideInstanceMember As Long = 18
Private Const InstanceMemberWithoutInstance As Long = 18
Private Const NameNotAValue As Long = 18
Private Const UnaryOperandAggregate As Long = 19
Private Const NewOfNonClass As Long = 20
Private Const NotAnExpression As Long = 20
Private Const InvalidLoopVariable As Long = 21
Private Const TargetNotWritable As Long = 21
Private Const ForEachSourceNotArray As Long = 21
Private Const SyncLockOperandNotObject As Long = 21
Private Const IncompatibleAssignment As Long = 22
Private Const ExitOutsideConstruct As Long = 23
Private Const LoopVariableInUse As Long = 23
Private Const NextVariableMismatch As Long = 23
Private Const TypeCharacterMismatch As Long = 24
Private Const InvalidOptionalType As Long = 25
Private Const ExpectedArray As Long = 26
Private Const ArrayAlreadyDimensioned As Long = 27
Private Const ElementTypeChanged As Long = 28
Private Const PropertyWithoutValue As Long = 29
Private Const PropertyMismatch As Long = 30
Private Const InvalidPropertyUse As Long = 31
Private Const PassedValueNotAllowed As Long = 32

' Reasons reported with DeclarationBinder.AmbiguousName: a name matches more than one declaration.
Private Const AmbiguousReference As Long = 10

' Reasons reported with DeclarationBinder.LimitExceeded: a size, depth or work limit was exceeded.
Private Const NestingTooDeep As Long = 10
Private Const LookupWorkLimit As Long = 11
Private Const ArrayTooLarge As Long = 12

' Reasons reported with DeclarationBinder.OutOfStorage: working storage could not be allocated; Err keeps its number.
Private Const WorkingStorage As Long = 1

' Reasons reported with DeclarationBinder.Unsupported: the source uses a feature the compiler does not support yet.
Private Const PackageQualifiedMember As Long = 10
Private Const AggregateFunctionResult As Long = 11
Private Const AggregateTemporaryArgument As Long = 11
Private Const ArrayField As Long = 11
Private Const CrossModuleConstant As Long = 12
Private Const ArrayOperand As Long = 13
Private Const OperatorNotApplicable As Long = 14
Private Const LoopVariableArrayElement As Long = 85
Private Const ForEachElementType As Long = 85
Private Const ObjectAsValue As Long = 86
Private Const SelectValueType As Long = 87
Private Const WithObjectType As Long = 88
Private Const WithOperandNotObject As Long = 89
' 90 was reported for Optional on a Variant until it was accepted; the number is not used again.
Private Const OptionalInThreadStart As Long = 91
' Reason 92 is reported by NativeEscapes: an Optional ByRef parameter is handed to a thread.
Private Const LibraryValueType As Long = 93
Private Const LibraryName As Long = 94
Private Const OperatorLibraryMissing As Long = 95

' The most bytes that the Types of one library procedure take together as the library lays them
' out. The procedure generated for it keeps them in its frame, which must stay below a page.
Private Const MaximumLibraryRecordBytes As Long = 2048

' Reasons reported with DeclarationBinder.InvalidArguments: a call or index has the wrong number or kind of arguments.
Private Const IndexCountMismatch As Long = 10
Private Const ArgumentCountMismatch As Long = 11
Private Const IncompatibleArgument As Long = 12

' Reasons reported with DeclarationBinder.InvalidConstant: a constant expression cannot be evaluated or is out of range.
Private Const ConstantNotConvertible As Long = 10
Private Const IndexOutOfBounds As Long = 11
Private Const NonConstantName As Long = 21
Private Const ForwardConstantReference As Long = 22
Private Const CircularConstant As Long = 23
Private Const InitializerNotConstant As Long = 24
Private Const InvalidLiteral As Long = 20
Private Const ConstantBinaryInvalid As Long = 25
Private Const ConstantUnaryInvalid As Long = 26
Private Const RuntimeValueInConstant As Long = 27
Private Const BoundsNotConstant As Long = 28
Private Const BoundsReversed As Long = 29
Private Const ConstantTypeNotScalar As Long = 30

' Reasons reported with DeclarationBinder.UnknownLabel: a GoTo or On Error names a label that is not declared.
Private Const LabelNotFound As Long = 10

Private Type ExpressionState
    Lookup As DeclarationBinder.BindingState
    Depth As Long
    ShapeMayChange As Boolean
    TextUsed As Long
    ' Set while the default value of an Optional parameter is bound: VB6 reads the names in it as
    ' the module sees them, so the procedure's own parameters and locals are not looked at.
    ModuleNamesOnly As Boolean
End Type

' Allocates one candidate fact for every retained node.
Private Intrinsic Function ResizeFacts(ByRef Values() As BoundExpression, ByVal Count As Long, ByVal Preserve As Boolean) As Boolean
Attribute ResizeFacts.UBE_Primitive = "Array.TryResize"
End Function

' Allocates per-declaration constant evaluation states.
Private Intrinsic Function ResizeStates(ByRef Values() As Long, ByVal Count As Long, ByVal Preserve As Boolean) As Boolean
Attribute ResizeStates.UBE_Primitive = "Array.TryResize"
End Function

' Final publication transfers private candidates without allocating or failing after commit.
Private Intrinsic Function MoveFacts(ByRef Destination() As BoundExpression, ByRef Source() As BoundExpression) As Boolean
Attribute MoveFacts.UBE_Primitive = "Array.Move"
End Function

Private Intrinsic Function MoveBytes(ByRef Destination() As Byte, ByRef Source() As Byte) As Boolean
Attribute MoveBytes.UBE_Primitive = "Array.Move"
End Function

' Formats only known scalar values into the same immutable arena used by quoted literals.
Private Function AsText(ByRef F() As BoundExpression, ByRef X() As Byte, ByRef S As ExpressionState, ByVal Node As Long, ByRef Start As Long, ByRef Length As Long) As Boolean
    If Not F(Node - 1).ConstantKnown Then Exit Function
    If F(Node - 1).TypeCode = SyntaxTokens.KwString Then
        Start = F(Node - 1).ConstantTextStart
        Length = F(Node - 1).ConstantTextLength
        AsText = True
        Exit Function
    End If
    AsText = ConstantText.TryAppendScalar(F(Node - 1).ConstantValue, F(Node - 1).TypeCode, X, S.TextUsed, Start, Length)
End Function

' Locates the source module through the already assigned lexical container.
Private Function ModuleOf(ByRef A() As DeclarationBinder.BoundSymbol, ByRef F() As BoundExpression, ByVal Node As Long) As Long
    On Error GoTo Failed
    If Node = 0 Then ModuleOf = -1: Exit Function
    If F(Node - 1).ScopeSymbol = 0 Then ModuleOf = -1: Exit Function
    ModuleOf = A(F(Node - 1).ScopeSymbol - 1).ModuleIndex
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Records one source-local diagnostic while retaining global node and token identities.
Private Function Reject(ByRef N() As SourceParser.SyntaxNode, ByRef M() As ProjectSyntax.ParsedModule, ByRef A() As DeclarationBinder.BoundSymbol, ByRef F() As BoundExpression, ByRef D As DeclarationBinder.BindingDiagnostic, ByVal Code As Long, ByVal Reason As Long, ByVal Node As Long) As Boolean
    Dim ModuleIndex As Long
    On Error GoTo Failed
    If D.Code <> 0 Then Exit Function
    ModuleIndex = ModuleOf(A, F, Node)
    D.Code = Code
    D.Reason = Reason
    D.ModuleIndex = ModuleIndex
    D.Node = Node
    If Node > 0 Then
        D.TokenIndex = N(Node - 1).FirstToken
        D.ByteOffset = N(Node - 1).ByteStart
        If ModuleIndex >= 0 Then D.ByteOffset = D.ByteOffset - M(ModuleIndex).ByteBase
        D.Utf16Offset = N(Node - 1).Utf16Start
        D.Line = N(Node - 1).Line
        D.Column = N(Node - 1).Column
    End If
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Bounds every recursive semantic descent before it can reach the native call-frame guard.
Private Function EnterBinding(ByRef N() As SourceParser.SyntaxNode, ByRef M() As ProjectSyntax.ParsedModule, ByRef A() As DeclarationBinder.BoundSymbol, ByRef F() As BoundExpression, ByRef S As ExpressionState, ByRef D As DeclarationBinder.BindingDiagnostic, ByVal Node As Long) As Boolean
    If Not DeclarationBinder.ContinueBinding(S.Lookup) Then EnterBinding = Reject(N, M, A, F, D, SourceScanner.Cancelled, 0, Node): Exit Function
    On Error GoTo Failed
    If S.Depth >= 64 Then EnterBinding = Reject(N, M, A, F, D, DeclarationBinder.LimitExceeded, NestingTooDeep, Node): Exit Function
    S.Depth = S.Depth + 1
    EnterBinding = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Copies value facts without changing lexical scope or surrounding argument metadata.
Private Sub CopyValue(ByRef F() As BoundExpression, ByVal Destination As Long, ByVal Source As Long)
    On Error GoTo Failed
    F(Destination - 1).SymbolIndex = F(Source - 1).SymbolIndex
    F(Destination - 1).TypeCode = F(Source - 1).TypeCode
    F(Destination - 1).TypeSymbol = F(Source - 1).TypeSymbol
    F(Destination - 1).ArrayRank = F(Source - 1).ArrayRank
    F(Destination - 1).Writable = F(Source - 1).Writable
    F(Destination - 1).ConstantKnown = F(Source - 1).ConstantKnown
    F(Destination - 1).IsIDEContextConstant = F(Source - 1).IsIDEContextConstant
    F(Destination - 1).IsCurrentInstance = F(Source - 1).IsCurrentInstance
    F(Destination - 1).InstanceReceiver = F(Source - 1).InstanceReceiver
    F(Destination - 1).ConstantValue = F(Source - 1).ConstantValue
    F(Destination - 1).ConstantTextStart = F(Source - 1).ConstantTextStart
    F(Destination - 1).ConstantTextLength = F(Source - 1).ConstantTextLength
    F(Destination - 1).AccessKind = F(Source - 1).AccessKind
    F(Destination - 1).TrustedRole = F(Source - 1).TrustedRole
    F(Destination - 1).HasBounds = F(Source - 1).HasBounds
    F(Destination - 1).LowerBound = F(Source - 1).LowerBound
    F(Destination - 1).UpperBound = F(Source - 1).UpperBound
    Exit Sub
Failed:
    Err.Raise Err.Number
End Sub

' Projects declaration identity and type without treating a variable's facts as constants.
Private Sub SymbolValue(ByRef A() As DeclarationBinder.BoundSymbol, ByRef F() As BoundExpression, ByRef S As ExpressionState, ByVal Node As Long, ByVal Symbol As Long)
    Dim Kind As Long
    Dim Declaration As Long
    On Error GoTo Failed
    Kind = A(Symbol - 1).Kind
    Declaration = A(Symbol - 1).DeclarationNode
    F(Node - 1).SymbolIndex = Symbol
    F(Node - 1).TypeCode = A(Symbol - 1).TypeCode
    F(Node - 1).TypeSymbol = A(Symbol - 1).TypeSymbol
    F(Node - 1).ArrayRank = A(Symbol - 1).ArrayRank
    F(Node - 1).Writable = Kind = SourceParser.VariableNode Or Kind = SourceParser.ParameterNode Or Kind = SourceParser.FieldNode Or Kind = DeclarationBinder.ResultSymbol
    F(Node - 1).ConstantKnown = False
    F(Node - 1).IsIDEContextConstant = False
    F(Node - 1).IsCurrentInstance = False
    F(Node - 1).InstanceReceiver = 0
    F(Node - 1).ConstantValue = 0
    F(Node - 1).ConstantTextStart = 0
    F(Node - 1).ConstantTextLength = 0
    F(Node - 1).TrustedRole = 0
    F(Node - 1).AccessKind = 0
    If Kind = SourceParser.VariableNode And DeclarationBinder.IsInstanceMember(A, Symbol) Then F(Node - 1).AccessKind = 4
    F(Node - 1).HasBounds = False
    If Node <> Declaration And S.ShapeMayChange = False Then
        F(Node - 1).HasBounds = F(Declaration - 1).HasBounds
        F(Node - 1).LowerBound = F(Declaration - 1).LowerBound
        F(Node - 1).UpperBound = F(Declaration - 1).UpperBound
    End If
    Exit Sub
Failed:
    Err.Raise Err.Number
End Sub

' Assigns lexical scopes in a nonrecursive walk over the validated ownership tree.
Private Sub AssignScopes(ByRef N() As SourceParser.SyntaxNode, ByRef M() As ProjectSyntax.ParsedModule, ByRef C As ProjectSyntax.ProjectCounts, ByRef A() As DeclarationBinder.BoundSymbol, ByRef I() As Long, ByRef F() As BoundExpression, ByRef S As ExpressionState)
    Dim ModuleIndex As Long
    Dim Root As Long
    Dim Node As Long
    Dim Child As Long
    Dim Scope As Long
    Dim Kind As Long
    On Error GoTo Failed
    Do While ModuleIndex < C.ModuleCount
        If Not DeclarationBinder.ContinueBinding(S.Lookup) Then Exit Sub
        Root = M(ModuleIndex).RootNode
        Node = Root
        Do
            If Not DeclarationBinder.ContinueBinding(S.Lookup) Then Exit Sub
            Scope = F(Node - 1).ScopeSymbol
            Kind = N(Node - 1).Kind
            If I(Node - 1) <> 0 Then SymbolValue A, F, S, Node, I(Node - 1)
            If Kind = SourceParser.ModuleNode Or Kind = SourceParser.ClassNode Or Kind = SourceParser.SubNode Or Kind = SourceParser.FunctionNode Or Kind = SourceParser.TypeNode Then Scope = I(Node - 1)
            Child = N(Node - 1).FirstChild
            If Child <> 0 Then
                F(Child - 1).ScopeSymbol = Scope
                Node = Child
            Else
                Do
                    If Node = Root Then Exit Do
                    Child = N(Node - 1).NextSibling
                    If Child <> 0 Then
                        F(Child - 1).ScopeSymbol = F(Node - 1).ScopeSymbol
                        Node = Child
                        Exit Do
                    End If
                    Node = N(Node - 1).Parent
                Loop
                If Node = Root Then Exit Do
            End If
        Loop
        ModuleIndex = ModuleIndex + 1
    Loop
    Exit Sub
Failed:
    Err.Raise Err.Number
End Sub

' Identifies the reviewed support receiver/member names only after normal declaration lookup.
Private Function SupportName(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByVal Token As Long, ByVal Count As Long) As Long
    Dim C0 As Long
    Dim C1 As Long
    Dim C2 As Long
    Dim C3 As Long
    Dim C4 As Long
    Dim C5 As Long
    On Error GoTo Failed
    C0 = SyntaxTokens.SpellingByte(B, T, Token, Count, 0)
    C1 = SyntaxTokens.SpellingByte(B, T, Token, Count, 1)
    C2 = SyntaxTokens.SpellingByte(B, T, Token, Count, 2)
    C3 = SyntaxTokens.SpellingByte(B, T, Token, Count, 3)
    C4 = SyntaxTokens.SpellingByte(B, T, Token, Count, 4)
    C5 = SyntaxTokens.SpellingByte(B, T, Token, Count, 5)
    If C0 = 101 And C1 = 114 And C2 = 114 And C3 = -1 Then SupportName = 1
    If C0 = 114 And C1 = 97 And C2 = 105 And C3 = 115 And C4 = 101 And C5 = -1 Then SupportName = 2
    If C0 = 99 And C1 = 108 And C2 = 101 And C3 = 97 And C4 = 114 And C5 = -1 Then SupportName = 3
    If C0 = 110 And C1 = 117 And C2 = 109 And C3 = 98 And C4 = 101 And C5 = 114 Then
        If SyntaxTokens.SpellingByte(B, T, Token, Count, 6) = -1 Then SupportName = 4
    End If
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Binds the current identity only inside an executing instance procedure.
Private Function BindCurrentInstance(ByRef N() As SourceParser.SyntaxNode, ByRef M() As ProjectSyntax.ParsedModule, ByRef A() As DeclarationBinder.BoundSymbol, ByRef F() As BoundExpression, ByRef D As DeclarationBinder.BindingDiagnostic, ByVal Node As Long, ByVal Scope As Long) As Boolean
    Dim Parent As Long
    If Not DeclarationBinder.IsInstanceMember(A, Scope) Then BindCurrentInstance = Reject(N, M, A, F, D, DeclarationBinder.InvalidUse, MeOutsideInstanceMember, Node): Exit Function
    If A(Scope - 1).Kind <> SourceParser.SubNode And A(Scope - 1).Kind <> SourceParser.FunctionNode Then BindCurrentInstance = Reject(N, M, A, F, D, DeclarationBinder.InvalidUse, MeOutsideInstanceMember, Node): Exit Function
    Parent = N(Node - 1).Parent
    Do While Parent <> 0
        If N(Parent - 1).Kind = SourceParser.VariableNode Or N(Parent - 1).Kind = SourceParser.ConstantNode Then BindCurrentInstance = Reject(N, M, A, F, D, DeclarationBinder.InvalidUse, MeOutsideInstanceMember, Node): Exit Function
        If N(Parent - 1).Kind = SourceParser.BodyNode Then Exit Do
        Parent = N(Parent - 1).Parent
    Loop
    F(Node - 1).IsCurrentInstance = True
    F(Node - 1).TypeCode = SyntaxTokens.KwObject
    F(Node - 1).TypeSymbol = A(Scope - 1).ScopeSymbol
    F(Node - 1).Writable = False
    BindCurrentInstance = True
End Function

' Selects the public standard-library fallback; -1 preserves ambiguity distinctly from absence.
Private Function FindStandardName(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef C As ProjectSyntax.ProjectCounts, ByRef A() As DeclarationBinder.BoundSymbol, ByRef H() As Long, ByRef L() As Long, ByRef U() As Long, ByRef Lookup As DeclarationBinder.BindingState, ByVal Token As Long) As Long
    Dim Index As Long
    Dim Candidate As Long
    Dim Selected As Long
    On Error GoTo Failed
    Do While Index < C.ModuleCount
        If Not DeclarationBinder.ContinueBinding(Lookup) Then Exit Function
        Candidate = 0
        If A(U(Index) - 1).LookupDomain = 2 And A(U(Index) - 1).Kind = SourceParser.ModuleNode Then Candidate = DeclarationBinder.FindSymbol(B, T, C.TokenCount, A, H, L, Lookup, U(Index), DeclarationBinder.ValueRegion, Token, 2)
        If Candidate <> 0 Then
            If A(Candidate - 1).Visibility = SyntaxTokens.KwPublic Then
                If Selected <> 0 Then FindStandardName = -1: Exit Function
                Selected = Candidate
            End If
        End If
        Index = Index + 1
    Loop
    If Selected = 0 Then Selected = DeclarationBinder.FindSymbol(B, T, C.TokenCount, A, H, L, Lookup, 0, DeclarationBinder.ModuleRegion, Token, 2)
    FindStandardName = Selected
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Finds a named member of a module or class. Where a value is assigned, a property that has no
' Property Get is found by its Property Let or Property Set.
Private Function FindMember(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByVal Count As Long, ByRef A() As DeclarationBinder.BoundSymbol, ByRef H() As Long, ByRef L() As Long, ByRef S As DeclarationBinder.BindingState, ByVal Scope As Long, ByVal Token As Long, ByVal LookupDomain As Long, ByVal Assignment As Boolean) As Long
    Dim Found As Long
    On Error GoTo Failed
    Found = DeclarationBinder.FindSymbol(B, T, Count, A, H, L, S, Scope, DeclarationBinder.ValueRegion, Token, LookupDomain)
    If Found = 0 And Assignment Then
        Found = DeclarationBinder.FindSymbol(B, T, Count, A, H, L, S, Scope, DeclarationBinder.PropertyLetRegion, Token, LookupDomain)
        If Found = 0 Then Found = DeclarationBinder.FindSymbol(B, T, Count, A, H, L, S, Scope, DeclarationBinder.PropertySetRegion, Token, LookupDomain)
    End If
    FindMember = Found
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' True when the folded spelling of a token is one text of the compiler's catalog.
Public Function TokenSpells(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByVal Count As Long, ByVal Token As Long, ByVal Text As Long) As Boolean
    Dim Position As Long
    Dim Expected As Long
    On Error GoTo Failed
    If Token < 0 Or Token >= Count Then Exit Function
    Do
        Expected = CompilerText.Character(Text, Position)
        If SyntaxTokens.SpellingByte(B, T, Token, Count, Position) <> Expected Then Exit Function
        If Expected < 0 Then TokenSpells = True: Exit Function
        Position = Position + 1
    Loop
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Finds the public Sub or Function of the library module NumberedFiles that a file statement calls, by
' the identity the parser kept in the statement's CallNode. Zero when the library has none.
Private Function FindStatementProcedure(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SourceParser.SyntaxNode, ByRef C As ProjectSyntax.ProjectCounts, ByRef A() As DeclarationBinder.BoundSymbol, ByRef H() As Long, ByRef L() As Long, ByRef U() As Long, ByRef Lookup As DeclarationBinder.BindingState, ByVal Identity As Long) As Long
    Dim Wanted As Long
    On Error GoTo Failed
    Wanted = CompilerText.SupportNameOpenInput
    If Identity = SourceParser.LibraryCloseNumber Then Wanted = CompilerText.SupportNameCloseNumber
    If Identity = SourceParser.LibraryCloseAll Then Wanted = CompilerText.SupportNameCloseAll
    If Identity = SourceParser.LibraryReadLine Then Wanted = CompilerText.SupportNameReadLine
    If Identity = SourceParser.LibraryOpenOutput Then Wanted = CompilerText.SupportNameOpenOutput
    If Identity = SourceParser.LibraryOpenAppend Then Wanted = CompilerText.SupportNameOpenAppend
    If Identity = SourceParser.LibraryPrintValue Then Wanted = CompilerText.SupportNamePrintValue
    If Identity = SourceParser.LibraryPrintZone Then Wanted = CompilerText.SupportNamePrintZone
    If Identity = SourceParser.LibraryPrintSpaces Then Wanted = CompilerText.SupportNamePrintSpaces
    If Identity = SourceParser.LibraryPrintColumn Then Wanted = CompilerText.SupportNamePrintColumn
    If Identity = SourceParser.LibraryPrintLineEnd Then Wanted = CompilerText.SupportNamePrintLineEnd
    If Identity = SourceParser.LibraryPrintNothing Then Wanted = CompilerText.SupportNamePrintNothing
    If Identity = SourceParser.LibraryWriteValue Then Wanted = CompilerText.SupportNameWriteValue
    If Identity = SourceParser.LibraryWriteComma Then Wanted = CompilerText.SupportNameWriteComma
    If Identity = SourceParser.LibraryInputValue Then Wanted = CompilerText.SupportNameInputValue
    If Identity = SourceParser.LibraryOpenBinary Then Wanted = CompilerText.SupportNameOpenBinary
    If Identity = SourceParser.LibraryOpenBinaryRead Then Wanted = CompilerText.SupportNameOpenBinaryRead
    If Identity = SourceParser.LibraryOpenBinaryWrite Then Wanted = CompilerText.SupportNameOpenBinaryWrite
    If Identity = SourceParser.LibraryOpenRandom Then Wanted = CompilerText.SupportNameOpenRandom
    If Identity = SourceParser.LibraryOpenRandomDefault Then Wanted = CompilerText.SupportNameOpenRandomDefault
    If Identity = SourceParser.LibraryGetNext Then Wanted = CompilerText.SupportNameGetNext
    If Identity = SourceParser.LibraryGetAt Then Wanted = CompilerText.SupportNameGetAt
    If Identity = SourceParser.LibraryPutNext Then Wanted = CompilerText.SupportNamePutNext
    If Identity = SourceParser.LibraryPutAt Then Wanted = CompilerText.SupportNamePutAt
    If Identity = SourceParser.LibrarySeekTo Then Wanted = CompilerText.SupportNameSeekTo
    If Identity = SourceParser.LibrarySeekPosition Then Wanted = CompilerText.SupportNameSeekPosition
    FindStatementProcedure = FindLibraryProcedure(B, T, N, C, A, H, L, U, Lookup, CompilerText.SupportNameNumberedFiles, Wanted)
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Finds a public Sub or Function of a module of the library by the spelling of the two names in
' CompilerText. Zero when the library that is built with the program has none.
Private Function FindLibraryProcedure(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SourceParser.SyntaxNode, ByRef C As ProjectSyntax.ProjectCounts, ByRef A() As DeclarationBinder.BoundSymbol, ByRef H() As Long, ByRef L() As Long, ByRef U() As Long, ByRef Lookup As DeclarationBinder.BindingState, ByVal ModuleName As Long, ByVal Wanted As Long) As Long
    Dim Index As Long
    Dim Node As Long
    Dim Found As Long
    On Error GoTo Failed
    Do While Index < C.ModuleCount
        If Not DeclarationBinder.ContinueBinding(Lookup) Then Exit Function
        Node = 0
        If A(U(Index) - 1).LookupDomain = 2 And A(U(Index) - 1).Kind = SourceParser.ModuleNode Then
            If TokenSpells(B, T, C.TokenCount, A(U(Index) - 1).NameToken, ModuleName) Then Node = N(A(U(Index) - 1).DeclarationNode - 1).FirstChild
        End If
        Do While Node <> 0
            If Not DeclarationBinder.ContinueBinding(Lookup) Then Exit Function
            If N(Node - 1).Kind = SourceParser.SubNode Or N(Node - 1).Kind = SourceParser.FunctionNode Then
                If TokenSpells(B, T, C.TokenCount, N(Node - 1).NameToken, Wanted) Then
                    Found = DeclarationBinder.FindSymbol(B, T, C.TokenCount, A, H, L, Lookup, U(Index), DeclarationBinder.ValueRegion, N(Node - 1).NameToken, 2)
                    If Found <> 0 Then
                        If A(Found - 1).Visibility = SyntaxTokens.KwPublic Then FindLibraryProcedure = Found
                    End If
                    Exit Function
                End If
            End If
            Node = N(Node - 1).NextSibling
        Loop
        Index = Index + 1
    Loop
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Binds the name that tells whether the program runs in the IDE: the package itself when it
' qualifies a member and is the package's name, otherwise a Boolean constant.
Private Sub BindIDEContextName(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SourceParser.SyntaxNode, ByRef C As ProjectSyntax.ProjectCounts, ByRef P() As Byte, ByRef F() As BoundExpression, ByVal Node As Long, ByVal IsInIDE As Boolean)
    Dim Parent As Long
    On Error GoTo Failed
    Parent = N(Node - 1).Parent
    If Parent <> 0 Then
        If N(Parent - 1).Kind = SourceParser.MemberNode And N(Parent - 1).FirstChild = Node Then
            If DeclarationBinder.PackageMatches(B, T, C.TokenCount, N(Node - 1).NameToken, P) Then
                F(Node - 1).AccessKind = 3
                Exit Sub
            End If
        End If
    End If
    F(Node - 1).TypeCode = SyntaxTokens.KwBoolean
    F(Node - 1).ConstantKnown = True
    F(Node - 1).IsIDEContextConstant = True
    F(Node - 1).ConstantValue = 0
    If IsInIDE Then F(Node - 1).ConstantValue = -1
    F(Node - 1).Writable = False
    Exit Sub
Failed:
    Err.Raise Err.Number
End Sub

' Finds the one Public or Friend member with this name among the standard modules of the project.
' Returns 0 when there is none, -1 when two modules have one, and -2 when the binding is cancelled.
Private Function FindInModules(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef C As ProjectSyntax.ProjectCounts, ByRef A() As DeclarationBinder.BoundSymbol, ByRef H() As Long, ByRef L() As Long, ByRef U() As Long, ByRef Lookup As DeclarationBinder.BindingState, ByVal Token As Long, ByVal LookupDomain As Long, ByVal Assignment As Boolean) As Long
    Dim Selected As Long
    Dim Candidate As Long
    Dim Index As Long
    On Error GoTo Failed
    Do While Index < C.ModuleCount
        If Not DeclarationBinder.ContinueBinding(Lookup) Then FindInModules = -2: Exit Function
        Candidate = 0
        If A(U(Index) - 1).Kind = SourceParser.ModuleNode Then Candidate = FindMember(B, T, C.TokenCount, A, H, L, Lookup, U(Index), Token, LookupDomain, Assignment)
        If Candidate <> 0 Then
            If A(Candidate - 1).Visibility = SyntaxTokens.KwPublic Or A(Candidate - 1).Visibility = SyntaxTokens.KwFriend Then
                If Selected <> 0 Then FindInModules = -1: Exit Function
                Selected = Candidate
            End If
        End If
        Index = Index + 1
    Loop
    FindInModules = Selected
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Selects one lexical namespace level; ambiguity and wrong kinds never trigger fallback.
Private Function LookupName(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SourceParser.SyntaxNode, ByRef M() As ProjectSyntax.ParsedModule, ByRef C As ProjectSyntax.ProjectCounts, ByRef P() As Byte, ByRef A() As DeclarationBinder.BoundSymbol, ByRef F() As BoundExpression, ByRef H() As Long, ByRef L() As Long, ByRef U() As Long, ByRef S As ExpressionState, ByRef D As DeclarationBinder.BindingDiagnostic, ByVal Node As Long, ByVal Assignment As Boolean) As Boolean
    Dim Scope As Long
    Dim ModuleIndex As Long
    Dim Token As Long
    Dim Selected As Long
    Dim Parent As Long
    Dim Callable As Boolean
    On Error GoTo Failed
    Scope = F(Node - 1).ScopeSymbol
    ModuleIndex = ModuleOf(A, F, Node)
    Token = N(Node - 1).NameToken
    Parent = N(Node - 1).Parent
    If SyntaxTokens.TokenCode(B, T, Token, C.TokenCount) = SyntaxTokens.KwMe Then
        LookupName = BindCurrentInstance(N, M, A, F, D, Node, Scope)
        Exit Function
    End If
    If SyntaxTokens.IsIDEContextName(B, T, Token, C.TokenCount) Then
        BindIDEContextName B, T, N, C, P, F, Node, M(ModuleIndex).IsInIDE
        LookupName = True
        Exit Function
    End If
    If Parent <> 0 Then
        If N(Parent - 1).FirstChild = Node Then Callable = N(Parent - 1).Kind = SourceParser.CallNode Or N(Parent - 1).Kind = SourceParser.ThreadStartNode
    End If
    If Callable Then
        If N(Parent - 1).Kind = SourceParser.CallNode And N(Parent - 1).Modifier <> 0 Then
            Selected = FindStatementProcedure(B, T, N, C, A, H, L, U, S.Lookup, N(Parent - 1).Modifier)
            GoTo Found
        End If
    End If
    If (A(Scope - 1).Kind = SourceParser.FunctionNode Or A(Scope - 1).Kind = SourceParser.SubNode) And Not S.ModuleNamesOnly Then
        Selected = DeclarationBinder.FindSymbol(B, T, C.TokenCount, A, H, L, S.Lookup, Scope, DeclarationBinder.ValueRegion, Token, M(ModuleIndex).LookupDomain)
        If Selected <> 0 Then GoTo Found
        If Not Callable Then
            Selected = DeclarationBinder.FindSymbol(B, T, C.TokenCount, A, H, L, S.Lookup, Scope, DeclarationBinder.ResultRegion, Token, M(ModuleIndex).LookupDomain)
            If Selected <> 0 Then GoTo Found
        End If
    End If
    Selected = FindMember(B, T, C.TokenCount, A, H, L, S.Lookup, U(ModuleIndex), Token, M(ModuleIndex).LookupDomain, Assignment)
    If Selected <> 0 Then GoTo Found
    Selected = FindInModules(B, T, C, A, H, L, U, S.Lookup, Token, M(ModuleIndex).LookupDomain, Assignment)
    If Selected = -1 Then LookupName = Reject(N, M, A, F, D, DeclarationBinder.AmbiguousName, AmbiguousReference, Node): Exit Function
    If Selected = -2 Then LookupName = Reject(N, M, A, F, D, SourceScanner.Cancelled, 0, Node): Exit Function
    If Selected <> 0 Then GoTo Found
    Selected = DeclarationBinder.FindSymbol(B, T, C.TokenCount, A, H, L, S.Lookup, 0, DeclarationBinder.ModuleRegion, Token, M(ModuleIndex).LookupDomain)
    If Selected <> 0 Then GoTo Found
    If S.Lookup.CancelledObserved Then LookupName = Reject(N, M, A, F, D, SourceScanner.Cancelled, 0, Node): Exit Function
    If S.Lookup.Work >= 4000000 Then LookupName = Reject(N, M, A, F, D, DeclarationBinder.LimitExceeded, LookupWorkLimit, Node): Exit Function
    If DeclarationBinder.PackageMatches(B, T, C.TokenCount, Token, P) Then F(Node - 1).AccessKind = 3: LookupName = True: Exit Function
    If M(ModuleIndex).LookupDomain <> 1 Then
        If DeclarationBinder.StandardPackageMatches(B, T, C.TokenCount, Token) Then F(Node - 1).AccessKind = 5: LookupName = True: Exit Function
    End If
    If M(ModuleIndex).LookupDomain = 0 Then
        Selected = FindStandardName(B, T, C, A, H, L, U, S.Lookup, Token)
        If Selected = -1 Then LookupName = Reject(N, M, A, F, D, DeclarationBinder.AmbiguousName, AmbiguousReference, Node): Exit Function
        If Selected <> 0 Then GoTo Found
    End If
    If SupportName(B, T, Token, C.TokenCount) = 1 Then F(Node - 1).TrustedRole = 1: LookupName = True: Exit Function
Found:
    If S.Lookup.CancelledObserved Then LookupName = Reject(N, M, A, F, D, SourceScanner.Cancelled, 0, Node): Exit Function
    If S.Lookup.Work >= 4000000 Then LookupName = Reject(N, M, A, F, D, DeclarationBinder.LimitExceeded, LookupWorkLimit, Node): Exit Function
    If Selected = 0 Then LookupName = Reject(N, M, A, F, D, DeclarationBinder.UnknownName, NameNotDeclared, Node): Exit Function
    If DeclarationBinder.IsInstanceMember(A, Selected) And Not DeclarationBinder.IsInstanceMember(A, Scope) Then LookupName = Reject(N, M, A, F, D, DeclarationBinder.InvalidUse, InstanceMemberWithoutInstance, Node): Exit Function
    SymbolValue A, F, S, Node, Selected
    LookupName = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Recognizes aggregate value facts independently of their nominal spelling.
Private Function Aggregate(ByRef F() As BoundExpression, ByVal Node As Long) As Boolean
    On Error GoTo Failed
    Aggregate = ManagedLayouts.IsRecordValue(F(Node - 1).TypeCode, F(Node - 1).TypeSymbol) Or F(Node - 1).ArrayRank <> 0
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Statically known reference compatibility; Nothing has no nominal identity.
Private Function ReferenceAssignable(ByRef F() As BoundExpression, ByVal Node As Long, ByVal DestinationSymbol As Long) As Boolean
    If F(Node - 1).TypeCode <> SyntaxTokens.KwObject Or F(Node - 1).ArrayRank <> 0 Then Exit Function
    If F(Node - 1).ConstantKnown And F(Node - 1).ConstantValue = 0 Then ReferenceAssignable = True: Exit Function
    ReferenceAssignable = DestinationSymbol = 0 Or DestinationSymbol = F(Node - 1).TypeSymbol
End Function

' Retains and validates a scalar boundary conversion without overwriting the expression value.
Private Function ConvertValue(ByRef N() As SourceParser.SyntaxNode, ByRef M() As ProjectSyntax.ParsedModule, ByRef A() As DeclarationBinder.BoundSymbol, ByRef F() As BoundExpression, ByRef X() As Byte, ByRef S As ExpressionState, ByRef D As DeclarationBinder.BindingDiagnostic, ByVal Node As Long, ByVal Destination As Long) As Boolean
    Dim Value As LongLong
    Dim Reason As Long
    On Error GoTo Failed
    If Destination = SyntaxTokens.KwVariant And F(Node - 1).ArrayRank = 0 And ManagedLayouts.IsRecordValue(F(Node - 1).TypeCode, F(Node - 1).TypeSymbol) Then
        F(Node - 1).ConvertedType = Destination
        ConvertValue = True: Exit Function
    End If
    If Aggregate(F, Node) Then ConvertValue = Reject(N, M, A, F, D, DeclarationBinder.InvalidUse, ValueNotConvertible, Node): Exit Function
    If F(Node - 1).TypeCode = SyntaxTokens.KwObject Or Destination = SyntaxTokens.KwObject Then
        If F(Node - 1).TypeCode <> Destination Then ConvertValue = Reject(N, M, A, F, D, DeclarationBinder.Unsupported, ObjectAsValue, Node): Exit Function
        F(Node - 1).ConvertedType = Destination
        ConvertValue = True: Exit Function
    End If
    If F(Node - 1).TypeCode = SyntaxTokens.KwVariant Or Destination = SyntaxTokens.KwVariant Then
        F(Node - 1).ConvertedType = Destination
        ConvertValue = True
        Exit Function
    End If
    If F(Node - 1).TypeCode <> SyntaxTokens.KwString And F(Node - 1).TypeCode <> SyntaxTokens.KwBoolean And Not ConstantValues.IsNumeric(F(Node - 1).TypeCode) Then ConvertValue = Reject(N, M, A, F, D, DeclarationBinder.InvalidUse, ValueNotConvertible, Node): Exit Function
    If Destination <> SyntaxTokens.KwString And Destination <> SyntaxTokens.KwBoolean And Not ConstantValues.IsNumeric(Destination) Then ConvertValue = Reject(N, M, A, F, D, DeclarationBinder.InvalidUse, ValueNotConvertible, Node): Exit Function
    F(Node - 1).ConvertedType = Destination
    ' A text that becomes a number is read while the program runs, because the regional settings
    ' of the machine it runs on say how a number is written.
    If F(Node - 1).ConstantKnown And Destination <> SyntaxTokens.KwString And F(Node - 1).TypeCode <> SyntaxTokens.KwString Then
        If ConstantValues.TryConvert(F(Node - 1).ConstantValue, F(Node - 1).TypeCode, Destination, Value, Reason) = False Then ConvertValue = Reject(N, M, A, F, D, DeclarationBinder.InvalidConstant, ConstantNotConvertible, Node): Exit Function
    End If
    ConvertValue = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Tells whether a symbol is a member of the given Enum.
Private Function IsEnumMember(ByRef N() As SourceParser.SyntaxNode, ByRef A() As DeclarationBinder.BoundSymbol, ByVal Member As Long, ByVal EnumSymbol As Long) As Boolean
    Dim Node As Long
    On Error GoTo Failed
    If A(Member - 1).Kind <> SourceParser.ConstantNode Then Exit Function
    Node = A(Member - 1).DeclarationNode
    If N(Node - 1).Value = 0 Then Exit Function
    IsEnumMember = Node - N(Node - 1).Value = A(EnumSymbol - 1).DeclarationNode
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Finds the member named after the point in what stands before it: a package, a module, an Enum, a
' record or an object. Selected is 0 when there is no such member; Field tells that the member
' belongs to a record or an object. Returns False when what stands before the point has no members.
Private Function SelectMember(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SourceParser.SyntaxNode, ByRef M() As ProjectSyntax.ParsedModule, ByRef C As ProjectSyntax.ProjectCounts, ByRef A() As DeclarationBinder.BoundSymbol, ByRef F() As BoundExpression, ByRef H() As Long, ByRef L() As Long, ByRef S As ExpressionState, ByRef D As DeclarationBinder.BindingDiagnostic, ByVal Node As Long, ByVal Receiver As Long, ByVal Assignment As Boolean, ByRef Selected As Long, ByRef Field As Boolean) As Boolean
    Dim Symbol As Long
    Dim Scope As Long
    On Error GoTo Failed
    Symbol = F(Receiver - 1).SymbolIndex
    If F(Receiver - 1).AccessKind = 5 Then
        Selected = DeclarationBinder.FindSymbol(B, T, C.TokenCount, A, H, L, S.Lookup, 0, DeclarationBinder.ModuleRegion, N(Node - 1).NameToken, 2)
    ElseIf F(Receiver - 1).AccessKind = 3 Then
        Selected = DeclarationBinder.FindSymbol(B, T, C.TokenCount, A, H, L, S.Lookup, 0, DeclarationBinder.ModuleRegion, N(Node - 1).NameToken, M(ModuleOf(A, F, Node)).LookupDomain)
    ElseIf F(Receiver - 1).TypeSymbol <> 0 Then
        If Symbol <> 0 Then
            If A(Symbol - 1).Kind = SourceParser.TypeNode Or A(Symbol - 1).Kind = SourceParser.ClassNode Then SelectMember = Reject(N, M, A, F, D, DeclarationBinder.InvalidUse, InvalidMemberReceiver, Node): Exit Function
        End If
        Field = True
        Selected = FindMember(B, T, C.TokenCount, A, H, L, S.Lookup, F(Receiver - 1).TypeSymbol, N(Node - 1).NameToken, M(A(F(Receiver - 1).TypeSymbol - 1).ModuleIndex).LookupDomain, Assignment)
    ElseIf Symbol <> 0 Then
        If A(Symbol - 1).Kind <> SourceParser.ModuleNode And A(Symbol - 1).Kind <> SourceParser.EnumNode Then SelectMember = Reject(N, M, A, F, D, DeclarationBinder.InvalidUse, InvalidMemberReceiver, Node): Exit Function
        ' The members of an Enum are constants of the Enum's module.
        Scope = Symbol
        If A(Symbol - 1).Kind = SourceParser.EnumNode Then Scope = A(Symbol - 1).ScopeSymbol
        Selected = FindMember(B, T, C.TokenCount, A, H, L, S.Lookup, Scope, N(Node - 1).NameToken, M(A(Symbol - 1).ModuleIndex).LookupDomain, Assignment)
        If Selected <> 0 And Scope <> Symbol Then
            If Not IsEnumMember(N, A, Selected, Symbol) Then Selected = 0
        End If
    Else
        SelectMember = Reject(N, M, A, F, D, DeclarationBinder.InvalidUse, InvalidMemberReceiver, Node): Exit Function
    End If
    SelectMember = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Selects a checked member after its receiver has been bound.
Private Function ResolveMemberValue(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SourceParser.SyntaxNode, ByRef M() As ProjectSyntax.ParsedModule, ByRef C As ProjectSyntax.ProjectCounts, ByRef A() As DeclarationBinder.BoundSymbol, ByRef F() As BoundExpression, ByRef H() As Long, ByRef L() As Long, ByRef S As ExpressionState, ByRef D As DeclarationBinder.BindingDiagnostic, ByVal Node As Long, ByVal Receiver As Long, ByVal Assignment As Boolean) As Boolean
    Dim Selected As Long
    Dim Role As Long
    Dim Field As Boolean
    On Error GoTo Failed
    If F(Receiver - 1).ArrayRank <> 0 Then ResolveMemberValue = Reject(N, M, A, F, D, DeclarationBinder.InvalidUse, InvalidMemberReceiver, Node): Exit Function
    If F(Receiver - 1).TrustedRole = 1 Then
        Role = SupportName(B, T, N(Node - 1).NameToken, C.TokenCount)
        If Role < 2 Then ResolveMemberValue = Reject(N, M, A, F, D, DeclarationBinder.UnknownName, MemberNotFound, Node): Exit Function
        F(Node - 1).TrustedRole = Role
        F(Node - 1).SymbolIndex = 0
        F(Node - 1).Writable = False
        If Role = 4 Then F(Node - 1).TypeCode = SyntaxTokens.KwLong
    Else
        If Not SelectMember(B, T, N, M, C, A, F, H, L, S, D, Node, Receiver, Assignment, Selected, Field) Then Exit Function
        If S.Lookup.CancelledObserved Then ResolveMemberValue = Reject(N, M, A, F, D, SourceScanner.Cancelled, 0, Node): Exit Function
        If S.Lookup.Work >= 4000000 Then ResolveMemberValue = Reject(N, M, A, F, D, DeclarationBinder.LimitExceeded, LookupWorkLimit, Node): Exit Function
        If Selected = 0 Then ResolveMemberValue = Reject(N, M, A, F, D, DeclarationBinder.UnknownName, MemberNotFound, Node): Exit Function
        If M(A(Selected - 1).ModuleIndex).LookupDomain <> M(ModuleOf(A, F, Node)).LookupDomain Then
            If A(Selected - 1).Kind <> SourceParser.ModuleNode And A(Selected - 1).Visibility <> SyntaxTokens.KwPublic Then ResolveMemberValue = Reject(N, M, A, F, D, DeclarationBinder.UnknownName, MemberNotVisible, Node): Exit Function
        End If
        If A(Selected - 1).Visibility = SyntaxTokens.KwPrivate And A(Selected - 1).ModuleIndex <> ModuleOf(A, F, Node) Then ResolveMemberValue = Reject(N, M, A, F, D, DeclarationBinder.UnknownName, MemberNotVisible, Node): Exit Function
        SymbolValue A, F, S, Node, Selected
        If Field Then
            If F(Receiver - 1).TypeCode = SyntaxTokens.KwObject Then
                If Not DeclarationBinder.IsInstanceMember(A, Selected) Then ResolveMemberValue = Reject(N, M, A, F, D, DeclarationBinder.InvalidUse, MemberNotOnInstance, Node): Exit Function
                F(Node - 1).InstanceReceiver = Receiver
            Else
                F(Node - 1).AccessKind = 1
                F(Node - 1).Writable = F(Receiver - 1).Writable
            End If
        End If
    End If
    ResolveMemberValue = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' As in VB6, a type-declaration character written on a used name must agree with the declared type.
' Kept apart from ResolveReference so that procedure's frame stays small enough to need no stack probe.
Private Function TypeCharacterAgrees(ByRef N() As SourceParser.SyntaxNode, ByRef M() As ProjectSyntax.ParsedModule, ByRef A() As DeclarationBinder.BoundSymbol, ByRef F() As BoundExpression, ByRef D As DeclarationBinder.BindingDiagnostic, ByVal Node As Long) As Boolean
    Dim Character As Long
    On Error GoTo Failed
    Character = N(Node - 1).Modifier
    If Character <> 0 Then
        If F(Node - 1).TypeCode <> SyntaxTokens.TypeCharacterType(Character) Then TypeCharacterAgrees = Reject(N, M, A, F, D, DeclarationBinder.InvalidUse, TypeCharacterMismatch, Node): Exit Function
    End If
    TypeCharacterAgrees = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Resolves ordinary receivers, fields and the separately reviewed error-support receiver.
Private Function ResolveReference(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SourceParser.SyntaxNode, ByRef M() As ProjectSyntax.ParsedModule, ByRef C As ProjectSyntax.ProjectCounts, ByRef P() As Byte, ByRef A() As DeclarationBinder.BoundSymbol, ByRef F() As BoundExpression, ByRef H() As Long, ByRef L() As Long, ByRef U() As Long, ByRef K() As Long, ByRef X() As Byte, ByRef S As ExpressionState, ByRef D As DeclarationBinder.BindingDiagnostic, ByVal Node As Long, ByVal Assignment As Boolean) As Boolean
    Dim Receiver As Long
    Dim Root As Long
    Dim Symbol As Long
    On Error GoTo Failed
    If EnterBinding(N, M, A, F, S, D, Node) = False Then Exit Function
    If N(Node - 1).Kind = SourceParser.NameNode And N(Node - 1).Value <> 0 Then
        ' The tested value of a Select Case or the object of a With: the parser recorded which variable holds it.
        SymbolValue A, F, S, Node, F(Node - N(Node - 1).Value - 1).SymbolIndex
    ElseIf N(Node - 1).Kind = SourceParser.NameNode Then
        If LookupName(B, T, N, M, C, P, A, F, H, L, U, S, D, Node, Assignment) = False Then Exit Function
    ElseIf N(Node - 1).Kind = SourceParser.MemberNode Then
        Receiver = N(Node - 1).FirstChild
        If N(Receiver - 1).Kind = SourceParser.MemberNode Then
            Root = N(Receiver - 1).FirstChild
            If N(Root - 1).Kind = SourceParser.NameNode Then
                If DeclarationBinder.PackageMatches(B, T, C.TokenCount, N(Root - 1).NameToken, P) Then
                    If LookupName(B, T, N, M, C, P, A, F, H, L, U, S, D, Root, False) = False Then Exit Function
                    Symbol = F(Root - 1).SymbolIndex
                    If Symbol <> 0 Then
                        If A(Symbol - 1).Kind = SourceParser.ModuleNode Then ResolveReference = Reject(N, M, A, F, D, DeclarationBinder.Unsupported, PackageQualifiedMember, Node): Exit Function
                    End If
                End If
            End If
        End If
        If N(Receiver - 1).Kind = SourceParser.CallNode Or N(Receiver - 1).Kind = SourceParser.GroupNode Then
            If BindExpression(B, T, N, M, C, P, A, F, H, L, U, K, X, S, D, Receiver, 0, 0) = False Then Exit Function
        Else
            If ResolveReference(B, T, N, M, C, P, A, F, H, L, U, K, X, S, D, Receiver, False) = False Then Exit Function
            ' A Function or Property Get written without parentheses is called for what it returns.
            Symbol = F(Receiver - 1).SymbolIndex
            If Symbol <> 0 Then
                If A(Symbol - 1).Kind = SourceParser.FunctionNode Then
                    If Not BindArguments(B, T, N, M, C, P, A, F, H, L, U, K, X, S, D, Receiver, A(Symbol - 1).FirstParameter, A(Symbol - 1).ParameterCount, 0) Then Exit Function
                End If
            End If
        End If
        If Not ResolveMemberValue(B, T, N, M, C, A, F, H, L, S, D, Node, Receiver, Assignment) Then Exit Function
    Else
        ResolveReference = Reject(N, M, A, F, D, DeclarationBinder.InvalidUse, NotAReference, Node): Exit Function
    End If
    If Not TypeCharacterAgrees(N, M, A, F, D, Node) Then Exit Function
    S.Depth = S.Depth - 1
    ResolveReference = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Checks rank-one indexing and rejects a known invalid index only under stable shape facts.
Private Function BindIndex(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SourceParser.SyntaxNode, ByRef M() As ProjectSyntax.ParsedModule, ByRef C As ProjectSyntax.ProjectCounts, ByRef P() As Byte, ByRef A() As DeclarationBinder.BoundSymbol, ByRef F() As BoundExpression, ByRef H() As Long, ByRef L() As Long, ByRef U() As Long, ByRef K() As Long, ByRef X() As Byte, ByRef S As ExpressionState, ByRef D As DeclarationBinder.BindingDiagnostic, ByVal Node As Long, ByVal Receiver As Long) As Boolean
    Dim Index As Long
    Dim Value As LongLong
    Dim Reason As Long
    On Error GoTo Failed
    Index = N(Receiver - 1).NextSibling
    If Index = 0 Then BindIndex = Reject(N, M, A, F, D, DeclarationBinder.InvalidArguments, IndexCountMismatch, Node): Exit Function
    If N(Index - 1).NextSibling <> 0 Then BindIndex = Reject(N, M, A, F, D, DeclarationBinder.InvalidArguments, IndexCountMismatch, Node): Exit Function
    If BindExpression(B, T, N, M, C, P, A, F, H, L, U, K, X, S, D, Index, 0, SyntaxTokens.KwLongLong) = False Then Exit Function
    If ConvertValue(N, M, A, F, X, S, D, Index, SyntaxTokens.KwLongLong) = False Then Exit Function
    If F(Index - 1).ConstantKnown And F(Receiver - 1).HasBounds Then
        If ConstantValues.TryConvert(F(Index - 1).ConstantValue, F(Index - 1).TypeCode, SyntaxTokens.KwLongLong, Value, Reason) = False Then BindIndex = Reject(N, M, A, F, D, DeclarationBinder.InvalidConstant, ConstantNotConvertible, Index): Exit Function
        If Value < F(Receiver - 1).LowerBound Or Value > F(Receiver - 1).UpperBound Then BindIndex = Reject(N, M, A, F, D, DeclarationBinder.InvalidConstant, IndexOutOfBounds, Index): Exit Function
    End If
    F(Node - 1).TypeCode = F(Receiver - 1).TypeCode
    F(Node - 1).TypeSymbol = F(Receiver - 1).TypeSymbol
    F(Node - 1).ArrayRank = 0
    F(Node - 1).SymbolIndex = 0
    F(Node - 1).Writable = F(Receiver - 1).Writable
    F(Node - 1).AccessKind = 2
    F(Node - 1).HasBounds = False
    BindIndex = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Matches declaration type identity and rank independently of an array's current bounds.
Private Function SameType(ByRef A() As DeclarationBinder.BoundSymbol, ByRef F() As BoundExpression, ByVal Node As Long, ByVal Symbol As Long) As Boolean
    On Error GoTo Failed
    SameType = F(Node - 1).TypeCode = A(Symbol - 1).TypeCode And F(Node - 1).TypeSymbol = A(Symbol - 1).TypeSymbol And F(Node - 1).ArrayRank = A(Symbol - 1).ArrayRank
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Tells whether an argument reaches a ByRef parameter as a value of its own: one written in
' parentheses, and the value assigned to a property, which VB6 passes so.
Private Function PassedAsTemporary(ByRef N() As SourceParser.SyntaxNode, ByVal Argument As Long) As Boolean
    Dim Parent As Long
    On Error GoTo Failed
    If N(Argument - 1).Kind = SourceParser.GroupNode Then PassedAsTemporary = True: Exit Function
    Parent = N(Argument - 1).Parent
    If Parent <> 0 Then PassedAsTemporary = N(Parent - 1).Kind = SourceParser.AssignmentNode
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Tells whether an argument is a value that is not a variable: a number, a text, a constant or the
' result of an expression. As in VB6 it reaches a ByRef parameter as a copy. Where a statement stands
' for the call of a library procedure (Line Input #1, Target) the place wants a variable, and such a
' value is refused there as before.
Private Function IsPlainValue(ByRef N() As SourceParser.SyntaxNode, ByRef F() As BoundExpression, ByVal Argument As Long) As Boolean
    Dim Parent As Long
    On Error GoTo Failed
    If F(Argument - 1).Writable Then Exit Function
    Parent = N(Argument - 1).Parent
    If Parent <> 0 Then
        If N(Parent - 1).Kind = SourceParser.CallNode And N(Parent - 1).Modifier <> 0 Then Exit Function
    End If
    IsPlainValue = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Tells whether an argument is a variable of a declared type, written by its name, that is handed to
' a ByRef parameter that is a Variant. VB6 lets the procedure change such a variable. Here the
' procedure gets a Variant with a copy of the value, and the variable is given what that Variant
' holds when the call has returned (GivesBack).
Private Function CopiedToVariant(ByRef N() As SourceParser.SyntaxNode, ByRef A() As DeclarationBinder.BoundSymbol, ByRef F() As BoundExpression, ByVal Argument As Long, ByVal Parameter As Long) As Boolean
    Dim Code As Long
    On Error GoTo Failed
    If A(Parameter - 1).TypeCode <> SyntaxTokens.KwVariant Or A(Parameter - 1).ArrayRank <> 0 Then Exit Function
    Code = F(Argument - 1).TypeCode
    If Not ConstantValues.IsNumeric(Code) And Code <> SyntaxTokens.KwBoolean And Code <> SyntaxTokens.KwString Then Exit Function
    If F(Argument - 1).ArrayRank <> 0 Or F(Argument - 1).AccessKind <> 0 Then Exit Function
    CopiedToVariant = IsStoredVariable(N, A, F, Argument)
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Tells whether the variable written as an argument is given, after the call, what the Variant that
' was handed over in its place then holds. Only CopiedToVariant lets a variable that can be written,
' and is not passed as a value of its own, reach a Variant as a copy; this tells it from the facts
' that leaves on the argument.
Public Function GivesBack(ByRef N() As SourceParser.SyntaxNode, ByRef F() As BoundExpression, ByVal Argument As Long) As Boolean
    On Error GoTo Failed
    If F(Argument - 1).ArgumentMode <> 3 Or F(Argument - 1).ConvertedType <> SyntaxTokens.KwVariant Then Exit Function
    If F(Argument - 1).TypeCode = SyntaxTokens.KwVariant Or F(Argument - 1).TypeSymbol <> 0 Then Exit Function
    If F(Argument - 1).ArrayRank <> 0 Or F(Argument - 1).AccessKind <> 0 Or Not F(Argument - 1).Writable Then Exit Function
    GivesBack = Not PassedAsTemporary(N, Argument)
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Validates object identity compatibility and exact ByRef reference storage.
Private Function BindReferenceArgument(ByRef N() As SourceParser.SyntaxNode, ByRef M() As ProjectSyntax.ParsedModule, ByRef A() As DeclarationBinder.BoundSymbol, ByRef F() As BoundExpression, ByRef D As DeclarationBinder.BindingDiagnostic, ByVal Argument As Long, ByVal Parameter As Long, ByVal Destination As Long) As Boolean
    On Error GoTo Failed
    If F(Argument - 1).ArrayRank <> 0 Then BindReferenceArgument = Reject(N, M, A, F, D, DeclarationBinder.InvalidArguments, IncompatibleArgument, Argument): Exit Function
    If A(Parameter - 1).PassingMode = SyntaxTokens.KwByVal Or PassedAsTemporary(N, Argument) Then
        If F(Argument - 1).TypeCode <> SyntaxTokens.KwVariant Then
            If Not ReferenceAssignable(F, Argument, A(Parameter - 1).TypeSymbol) Then BindReferenceArgument = Reject(N, M, A, F, D, DeclarationBinder.InvalidArguments, IncompatibleArgument, Argument): Exit Function
        End If
        F(Argument - 1).ArgumentMode = 1
        If A(Parameter - 1).PassingMode <> SyntaxTokens.KwByVal Then F(Argument - 1).ArgumentMode = 3
    Else
        If Not F(Argument - 1).Writable Or Not SameType(A, F, Argument, Parameter) Then BindReferenceArgument = Reject(N, M, A, F, D, DeclarationBinder.InvalidArguments, IncompatibleArgument, Argument): Exit Function
        F(Argument - 1).ArgumentMode = 2
    End If
    F(Argument - 1).ConvertedType = Destination
    F(Argument - 1).ConvertedTypeSymbol = A(Parameter - 1).TypeSymbol
    BindReferenceArgument = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Validates one already-bound argument and records its passing conversion.
Private Function BindArgumentValue(ByRef N() As SourceParser.SyntaxNode, ByRef M() As ProjectSyntax.ParsedModule, ByRef A() As DeclarationBinder.BoundSymbol, ByRef F() As BoundExpression, ByRef X() As Byte, ByRef S As ExpressionState, ByRef D As DeclarationBinder.BindingDiagnostic, ByVal Argument As Long, ByVal Parameter As Long, ByVal Destination As Long, ByVal Role As Long) As Boolean
    Dim Symbol As Long
    On Error GoTo Failed
    If Role = 2 Then
        F(Argument - 1).ArgumentMode = 1
        If ConvertValue(N, M, A, F, X, S, D, Argument, Destination) = False Then Exit Function
    ElseIf A(Parameter - 1).TypeCode = SyntaxTokens.KwVariant And A(Parameter - 1).ArrayRank = 0 And ManagedLayouts.IsRecordValue(F(Argument - 1).TypeCode, F(Argument - 1).TypeSymbol) And F(Argument - 1).ArrayRank = 0 Then
        If A(Parameter - 1).PassingMode <> SyntaxTokens.KwByVal And Not PassedAsTemporary(N, Argument) And F(Argument - 1).Writable Then BindArgumentValue = Reject(N, M, A, F, D, DeclarationBinder.InvalidArguments, IncompatibleArgument, Argument): Exit Function
        F(Argument - 1).ArgumentMode = 1
        If A(Parameter - 1).PassingMode <> SyntaxTokens.KwByVal Then F(Argument - 1).ArgumentMode = 3
        If Not ConvertValue(N, M, A, F, X, S, D, Argument, SyntaxTokens.KwVariant) Then Exit Function
    ElseIf A(Parameter - 1).TypeCode = SyntaxTokens.KwObject And A(Parameter - 1).ArrayRank = 0 Then
        If Not BindReferenceArgument(N, M, A, F, D, Argument, Parameter, Destination) Then Exit Function
    ElseIf Aggregate(F, Argument) Or ManagedLayouts.IsRecordValue(A(Parameter - 1).TypeCode, A(Parameter - 1).TypeSymbol) Or A(Parameter - 1).ArrayRank <> 0 Then
        If SameType(A, F, Argument, Parameter) = False Then BindArgumentValue = Reject(N, M, A, F, D, DeclarationBinder.InvalidArguments, IncompatibleArgument, Argument): Exit Function
        If A(Parameter - 1).PassingMode = SyntaxTokens.KwByVal Then
            F(Argument - 1).ArgumentMode = 1
        Else
            If PassedAsTemporary(N, Argument) Then BindArgumentValue = Reject(N, M, A, F, D, DeclarationBinder.Unsupported, AggregateTemporaryArgument, Argument): Exit Function
            If F(Argument - 1).Writable = False Then BindArgumentValue = Reject(N, M, A, F, D, DeclarationBinder.InvalidArguments, IncompatibleArgument, Argument): Exit Function
            F(Argument - 1).ArgumentMode = 2
        End If
        F(Argument - 1).ConvertedType = Destination
    ElseIf A(Parameter - 1).PassingMode = SyntaxTokens.KwByVal Or PassedAsTemporary(N, Argument) Or IsPlainValue(N, F, Argument) Or CopiedToVariant(N, A, F, Argument, Parameter) Then
        F(Argument - 1).ArgumentMode = 1
        If A(Parameter - 1).PassingMode <> SyntaxTokens.KwByVal Then F(Argument - 1).ArgumentMode = 3
        If ConvertValue(N, M, A, F, X, S, D, Argument, Destination) = False Then Exit Function
    Else
        If F(Argument - 1).Writable = False Or SameType(A, F, Argument, Parameter) = False Then BindArgumentValue = Reject(N, M, A, F, D, DeclarationBinder.InvalidArguments, IncompatibleArgument, Argument): Exit Function
        If F(Argument - 1).AccessKind = 0 Then
            Symbol = F(Argument - 1).SymbolIndex
            If Symbol = 0 Then BindArgumentValue = Reject(N, M, A, F, D, DeclarationBinder.InvalidArguments, IncompatibleArgument, Argument): Exit Function
            If A(Symbol - 1).Kind <> SourceParser.VariableNode And A(Symbol - 1).Kind <> SourceParser.ParameterNode And A(Symbol - 1).Kind <> DeclarationBinder.ResultSymbol Then BindArgumentValue = Reject(N, M, A, F, D, DeclarationBinder.InvalidArguments, IncompatibleArgument, Argument): Exit Function
        End If
        F(Argument - 1).ArgumentMode = 2
        F(Argument - 1).ConvertedType = Destination
    End If
    BindArgumentValue = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Tells what stands at the next place of a call, given the next parameter of the procedure and the
' next argument written (zero when there is none): GivenPlace for an argument, OmittedPlace for an
' argument that was left out, FlagPlace for the hidden parameter that tells whether the argument
' before it was given, and zero at the end. An argument belongs to GivenPlace, and to OmittedPlace
' when the gap was written between two commas; a parameter belongs to every place when the procedure
' is known.
Public Function CallPlace(ByRef N() As SourceParser.SyntaxNode, ByRef A() As DeclarationBinder.BoundSymbol, ByVal Parameter As Long, ByVal Argument As Long) As Long
    On Error GoTo Failed
    If Parameter <> 0 Then
        If N(A(Parameter - 1).DeclarationNode - 1).Value = SourceParser.GivenFlag Then CallPlace = FlagPlace: Exit Function
    End If
    If Argument = 0 Then
        If Parameter <> 0 Then CallPlace = OmittedPlace
        Exit Function
    End If
    CallPlace = GivenPlace
    If N(Argument - 1).Kind = SourceParser.OmittedNode Then
        CallPlace = OmittedPlace
    ElseIf Parameter <> 0 Then
        ' The value assigned to a property belongs to the last parameter: Optional ones before it were left out.
        If N(N(Argument - 1).Parent - 1).Kind = SourceParser.AssignmentNode Then
            If WrittenParameter(N, A, A(Parameter - 1).NextParameter) <> 0 Then CallPlace = OmittedPlace
        End If
    End If
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' The first argument written at a call, or zero. A call is a CallNode or ThreadStartNode (the
' procedure, then the arguments), a name or member that is read by calling a Function or Property Get
' (no arguments), or an assignment to a property: the arguments written at the property, then the
' assigned value.
Public Function FirstArgument(ByRef N() As SourceParser.SyntaxNode, ByVal Node As Long) As Long
    Dim Kind As Long
    Dim Callee As Long
    Dim First As Long
    On Error GoTo Failed
    Kind = N(Node - 1).Kind
    If Kind = SourceParser.NameNode Or Kind = SourceParser.MemberNode Then Exit Function
    Callee = N(Node - 1).FirstChild
    If Kind = SourceParser.AssignmentNode And N(Callee - 1).Kind = SourceParser.CallNode Then First = N(N(Callee - 1).FirstChild - 1).NextSibling
    If First = 0 Then First = N(Callee - 1).NextSibling
    FirstArgument = First
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' The argument written after Argument, or zero. In an assignment to a property the assigned value
' follows the arguments written at the property (Item(1) = 5).
Private Function ArgumentAfter(ByRef N() As SourceParser.SyntaxNode, ByVal Argument As Long) As Long
    Dim Following As Long
    Dim Parent As Long
    Dim Outer As Long
    On Error GoTo Failed
    Following = N(Argument - 1).NextSibling
    Parent = N(Argument - 1).Parent
    If Following = 0 And Parent <> 0 Then
        If N(Parent - 1).Kind = SourceParser.CallNode Then
            Outer = N(Parent - 1).Parent
            If Outer <> 0 Then
                If N(Outer - 1).Kind = SourceParser.AssignmentNode And N(Outer - 1).FirstChild = Parent Then Following = N(Parent - 1).NextSibling
            End If
        End If
    End If
    ArgumentAfter = Following
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Tells whether an assignment stores to a property. It is bound, and emitted, as a call of the
' Property Let or Property Set with the assigned value as the last argument.
Public Function StoresProperty(ByRef N() As SourceParser.SyntaxNode, ByRef A() As DeclarationBinder.BoundSymbol, ByRef E() As BoundExpression, ByVal Node As Long) As Boolean
    Dim Symbol As Long
    On Error GoTo Failed
    If N(Node - 1).Kind <> SourceParser.AssignmentNode Then Exit Function
    Symbol = E(Node - 1).SymbolIndex
    If Symbol < 1 Then Exit Function
    StoresProperty = A(Symbol - 1).Kind = SourceParser.SubNode
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Tells whether a name or member is read by calling a Function or Property Get without arguments.
Public Function ReadsByCall(ByRef N() As SourceParser.SyntaxNode, ByRef A() As DeclarationBinder.BoundSymbol, ByRef E() As BoundExpression, ByVal Node As Long) As Boolean
    Dim Symbol As Long
    On Error GoTo Failed
    If N(Node - 1).Kind <> SourceParser.NameNode And N(Node - 1).Kind <> SourceParser.MemberNode Then Exit Function
    Symbol = E(Node - 1).SymbolIndex
    If Symbol < 1 Then Exit Function
    ReadsByCall = A(Symbol - 1).Kind = SourceParser.FunctionNode
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Moves to the place after the one CallPlace reported.
Public Sub NextCallPlace(ByRef N() As SourceParser.SyntaxNode, ByRef A() As DeclarationBinder.BoundSymbol, ByVal Place As Long, ByRef Parameter As Long, ByRef Argument As Long)
    On Error GoTo Failed
    If Argument <> 0 Then
        ' An argument is passed over once it was given, or when it stands for one that was left out.
        ' The hidden parameter of FlagPlace has no argument of its own.
        If Place = GivenPlace Then
            Argument = ArgumentAfter(N, Argument)
        ElseIf Place = OmittedPlace Then
            If N(Argument - 1).Kind = SourceParser.OmittedNode Then Argument = ArgumentAfter(N, Argument)
        End If
    End If
    If Parameter <> 0 Then Parameter = A(Parameter - 1).NextParameter
    Exit Sub
Failed:
    Err.Raise Err.Number
End Sub

' Tells whether a value of this type can be handed to a procedure of a library, or come back from one.
Private Function IsLibraryValue(ByVal TypeCode As Long) As Boolean
    IsLibraryValue = TypeCode = SyntaxTokens.KwBoolean Or TypeCode = SyntaxTokens.KwByte Or TypeCode = SyntaxTokens.KwInteger Or TypeCode = SyntaxTokens.KwLong Or TypeCode = SyntaxTokens.KwLongLong Or TypeCode = SyntaxTokens.KwSingle Or TypeCode = SyntaxTokens.KwDouble
End Function

' Tells whether an argument follows the rules of a library procedure instead of the ordinary ones:
' it is written "ByVal value", or its parameter is declared As Any.
Private Function IsLibraryArgument(ByRef N() As SourceParser.SyntaxNode, ByRef A() As DeclarationBinder.BoundSymbol, ByVal Argument As Long, ByVal Parameter As Long) As Boolean
    On Error GoTo Failed
    If N(Argument - 1).Kind = SourceParser.UnaryNode And N(Argument - 1).Value = SyntaxTokens.KwByVal Then IsLibraryArgument = True: Exit Function
    If Parameter = 0 Then Exit Function
    IsLibraryArgument = A(Parameter - 1).TypeCode = SyntaxTokens.KwAny
    If A(Parameter - 1).TypeCode = SyntaxTokens.KwString And A(Parameter - 1).PassingMode = SyntaxTokens.KwByVal Then IsLibraryArgument = DeclarationBinder.IsLibraryProcedure(N, A, A(Parameter - 1).ScopeSymbol)
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Tells whether an argument is a variable whose own storage can be handed over, and not a value that
' is passed as a copy.
Private Function IsStoredVariable(ByRef N() As SourceParser.SyntaxNode, ByRef A() As DeclarationBinder.BoundSymbol, ByRef F() As BoundExpression, ByVal Node As Long) As Boolean
    Dim Symbol As Long
    On Error GoTo Failed
    If Not F(Node - 1).Writable Or PassedAsTemporary(N, Node) Then Exit Function
    If F(Node - 1).AccessKind <> 0 Then IsStoredVariable = True: Exit Function
    Symbol = F(Node - 1).SymbolIndex
    If Symbol <> 0 Then IsStoredVariable = A(Symbol - 1).Kind = SourceParser.VariableNode Or A(Symbol - 1).Kind = SourceParser.ParameterNode Or A(Symbol - 1).Kind = DeclarationBinder.ResultSymbol
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Binds an argument written "ByVal value", or one whose parameter is declared As Any or ByVal As
' String in a library procedure.
' "ByVal value" is allowed only where the parameter of a library procedure is ByRef, as in VB6: a
' number is then handed over where the address would be (ArgumentMode 4). An argument for As Any is
' passed by its address when it is a variable, and as a value of its own otherwise.
' Text is handed over as bytes that the call makes from it (NativeExpressions.PassLibraryText). The
' argument is bound as the address of its String: that of the variable (ArgumentMode 2), which gets
' the text back after the call as in VB6, or that of a copy (ArgumentMode 3).
Private Function BindLibraryArgument(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SourceParser.SyntaxNode, ByRef M() As ProjectSyntax.ParsedModule, ByRef C As ProjectSyntax.ProjectCounts, ByRef P() As Byte, ByRef A() As DeclarationBinder.BoundSymbol, ByRef F() As BoundExpression, ByRef H() As Long, ByRef L() As Long, ByRef U() As Long, ByRef K() As Long, ByRef X() As Byte, ByRef S As ExpressionState, ByRef D As DeclarationBinder.BindingDiagnostic, ByVal Argument As Long, ByVal Parameter As Long) As Boolean
    Dim Value As Long
    Dim Allowed As Boolean
    Dim Variable As Boolean
    On Error GoTo Failed
    If N(Argument - 1).Kind = SourceParser.UnaryNode Then
        If Parameter <> 0 Then
            If A(Parameter - 1).PassingMode = SyntaxTokens.KwByRef Then Allowed = DeclarationBinder.IsLibraryProcedure(N, A, A(Parameter - 1).ScopeSymbol)
        End If
        If Not Allowed Then BindLibraryArgument = Reject(N, M, A, F, D, DeclarationBinder.InvalidUse, PassedValueNotAllowed, Argument): Exit Function
        Value = N(Argument - 1).FirstChild
        If BindExpression(B, T, N, M, C, P, A, F, H, L, U, K, X, S, D, Value, 0, SyntaxTokens.KwLongLong) = False Then Exit Function
        If F(Value - 1).ArrayRank = 0 And F(Value - 1).TypeCode = SyntaxTokens.KwString And A(Parameter - 1).TypeCode = SyntaxTokens.KwAny Then
            ' "ByVal text" for As Any. The text of an element or a field could not be given back to
            ' it afterwards, so only a variable of its own or a value is taken.
            F(Argument - 1).TypeCode = SyntaxTokens.KwString
            F(Argument - 1).ConvertedType = SyntaxTokens.KwString
            F(Argument - 1).ArgumentMode = 3
            If IsStoredVariable(N, A, F, Value) Then
                If F(Value - 1).AccessKind <> 0 Then BindLibraryArgument = Reject(N, M, A, F, D, DeclarationBinder.Unsupported, LibraryValueType, Value): Exit Function
                F(Argument - 1).ArgumentMode = 2
                F(Argument - 1).SymbolIndex = F(Value - 1).SymbolIndex
            End If
            BindLibraryArgument = True
            Exit Function
        End If
        If F(Value - 1).ArrayRank <> 0 Or Not IsLibraryValue(F(Value - 1).TypeCode) Then BindLibraryArgument = Reject(N, M, A, F, D, DeclarationBinder.Unsupported, LibraryValueType, Value): Exit Function
        If ConvertValue(N, M, A, F, X, S, D, Value, SyntaxTokens.KwLongLong) = False Then Exit Function
        F(Argument - 1).TypeCode = SyntaxTokens.KwLongLong
        F(Argument - 1).ConvertedType = SyntaxTokens.KwLongLong
        F(Argument - 1).ArgumentMode = 4
        BindLibraryArgument = True
        Exit Function
    End If
    If A(Parameter - 1).TypeCode = SyntaxTokens.KwString Then
        If BindExpression(B, T, N, M, C, P, A, F, H, L, U, K, X, S, D, Argument, 0, SyntaxTokens.KwString) = False Then Exit Function
        If F(Argument - 1).ArrayRank = 0 And F(Argument - 1).TypeCode = SyntaxTokens.KwString And IsStoredVariable(N, A, F, Argument) Then
            F(Argument - 1).ArgumentMode = 2
            F(Argument - 1).ConvertedType = SyntaxTokens.KwString
        Else
            F(Argument - 1).ArgumentMode = 3
            If ConvertValue(N, M, A, F, X, S, D, Argument, SyntaxTokens.KwString) = False Then Exit Function
        End If
        BindLibraryArgument = True
        Exit Function
    End If
    If BindExpression(B, T, N, M, C, P, A, F, H, L, U, K, X, S, D, Argument, 0, 0) = False Then Exit Function
    If F(Argument - 1).ArrayRank <> 0 Or Not IsLibraryValue(F(Argument - 1).TypeCode) Then BindLibraryArgument = Reject(N, M, A, F, D, DeclarationBinder.Unsupported, LibraryValueType, Argument): Exit Function
    Variable = IsStoredVariable(N, A, F, Argument)
    If Variable Then
        F(Argument - 1).ArgumentMode = 2
        F(Argument - 1).ConvertedType = F(Argument - 1).TypeCode
    Else
        F(Argument - 1).ArgumentMode = 3
        If ConvertValue(N, M, A, F, X, S, D, Argument, F(Argument - 1).TypeCode) = False Then Exit Function
    End If
    BindLibraryArgument = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Checks a procedure of a library and keeps the two names the call needs: the library and the
' procedure in it. A parameter is a number, As Any, ByVal As String, or ByRef a Type whose values are
' all numbers; the result is a number. The Types of one procedure together take at most
' MaximumLibraryRecordBytes as the library lays them out.
Private Function CheckLibraryProcedure(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SourceParser.SyntaxNode, ByRef M() As ProjectSyntax.ParsedModule, ByRef A() As DeclarationBinder.BoundSymbol, ByRef F() As BoundExpression, ByRef X() As Byte, ByRef S As ExpressionState, ByRef D As DeclarationBinder.BindingDiagnostic, ByVal Symbol As Long) As Boolean
    Dim Node As Long
    Dim Child As Long
    Dim Parameter As Long
    Dim Start As Long
    Dim Length As Long
    Dim Index As Long
    Dim Stored As Boolean
    Dim RecordBytes As Long
    On Error GoTo Failed
    If Not DeclarationBinder.IsLibraryProcedure(N, A, Symbol) Then CheckLibraryProcedure = True: Exit Function
    Node = A(Symbol - 1).DeclarationNode
    Child = N(Node - 1).FirstChild
    Do While Child <> 0
        If N(Child - 1).Kind = SourceParser.LibraryNode Then
            If N(Child - 1).Value = SourceParser.LibraryOwnName Then
                Start = T(N(Child - 1).NameToken).ByteStart
                Length = T(N(Child - 1).NameToken).ByteLength
                ' A name written in brackets is the text between them.
                If Length > 2 And B(Start) = 91 Then Start = Start + 1: Length = Length - 2
                Stored = ConstantText.TryAppendBytes(B, Start, Length, X, S.TextUsed, F(Child - 1).ConstantTextStart, F(Child - 1).ConstantTextLength)
            Else
                Stored = ConstantText.TryAppendLiteral(B, N(Child - 1).ByteStart, N(Child - 1).ByteLength, X, S.TextUsed, F(Child - 1).ConstantTextStart, F(Child - 1).ConstantTextLength)
            End If
            If Not Stored Then CheckLibraryProcedure = Reject(N, M, A, F, D, DeclarationBinder.OutOfStorage, WorkingStorage, Child): Exit Function
            ' The names are handed to the operating system as they stand: plain characters only, and
            ' no procedure given by its number ("#3").
            Start = F(Child - 1).ConstantTextStart
            Length = F(Child - 1).ConstantTextLength
            If Length < 1 Or Length > 259 Then CheckLibraryProcedure = Reject(N, M, A, F, D, DeclarationBinder.Unsupported, LibraryName, Child): Exit Function
            If N(Child - 1).Value <> 0 And X(Start) = 35 Then CheckLibraryProcedure = Reject(N, M, A, F, D, DeclarationBinder.Unsupported, LibraryName, Child): Exit Function
            Index = 0
            Do While Index < Length
                If X(Start + Index) < 32 Or X(Start + Index) > 126 Then CheckLibraryProcedure = Reject(N, M, A, F, D, DeclarationBinder.Unsupported, LibraryName, Child): Exit Function
                Index = Index + 1
            Loop
        End If
        Child = N(Child - 1).NextSibling
    Loop
    If A(Symbol - 1).Kind = SourceParser.FunctionNode Then
        If A(Symbol - 1).ArrayRank <> 0 Or Not IsLibraryValue(A(Symbol - 1).TypeCode) Then CheckLibraryProcedure = Reject(N, M, A, F, D, DeclarationBinder.Unsupported, LibraryValueType, Node): Exit Function
    End If
    Parameter = A(Symbol - 1).FirstParameter
    Do While Parameter <> 0
        Stored = IsLibraryValue(A(Parameter - 1).TypeCode)
        If A(Parameter - 1).TypeCode = SyntaxTokens.KwAny Then Stored = A(Parameter - 1).PassingMode = SyntaxTokens.KwByRef
        If A(Parameter - 1).TypeCode = SyntaxTokens.KwString Then Stored = A(Parameter - 1).PassingMode = SyntaxTokens.KwByVal
        If ManagedLayouts.IsRecordValue(A(Parameter - 1).TypeCode, A(Parameter - 1).TypeSymbol) And A(Parameter - 1).PassingMode = SyntaxTokens.KwByRef Then
            ' The generated procedure keeps the records as the library lays them out in its own frame.
            Length = ManagedLayouts.LibraryRecordBytes(A, A(Parameter - 1).TypeSymbol, Index)
            RecordBytes = RecordBytes + Length
            Stored = Length <> 0 And RecordBytes <= MaximumLibraryRecordBytes
        End If
        If A(Parameter - 1).ArrayRank <> 0 Or Not Stored Then CheckLibraryProcedure = Reject(N, M, A, F, D, DeclarationBinder.Unsupported, LibraryValueType, A(Parameter - 1).DeclarationNode): Exit Function
        Parameter = A(Parameter - 1).NextParameter
    Loop
    CheckLibraryProcedure = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Binds the arguments of a call against the parameters of its procedure. An argument may be left
' out only where the parameter is Optional. A call without a procedure of its own (Parameter is zero)
' takes exactly Expected arguments.
Private Function BindArguments(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SourceParser.SyntaxNode, ByRef M() As ProjectSyntax.ParsedModule, ByRef C As ProjectSyntax.ProjectCounts, ByRef P() As Byte, ByRef A() As DeclarationBinder.BoundSymbol, ByRef F() As BoundExpression, ByRef H() As Long, ByRef L() As Long, ByRef U() As Long, ByRef K() As Long, ByRef X() As Byte, ByRef S As ExpressionState, ByRef D As DeclarationBinder.BindingDiagnostic, ByVal Node As Long, ByVal Parameter As Long, ByVal Expected As Long, ByVal Role As Long) As Boolean
    Dim Argument As Long
    Dim Count As Long
    Dim Place As Long
    Dim Destination As Long
    Dim Blamed As Long
    Dim HasParameters As Boolean
    On Error GoTo Failed
    HasParameters = Parameter <> 0
    Argument = FirstArgument(N, Node)
    Do
        If Not DeclarationBinder.ContinueBinding(S.Lookup) Then BindArguments = Reject(N, M, A, F, D, SourceScanner.Cancelled, 0, Node): Exit Function
        Place = CallPlace(N, A, Parameter, Argument)
        If Place = 0 Then Exit Do
        If Place <> FlagPlace And Parameter <> 0 Then
            If N(Node - 1).Kind = SourceParser.ThreadStartNode And N(A(Parameter - 1).DeclarationNode - 1).Value = SourceParser.OptionalParameter Then BindArguments = Reject(N, M, A, F, D, DeclarationBinder.Unsupported, OptionalInThreadStart, Node): Exit Function
        End If
        If Place = OmittedPlace Then
            Blamed = Node
            If Argument <> 0 Then Blamed = Argument
            If Parameter = 0 Then BindArguments = Reject(N, M, A, F, D, DeclarationBinder.InvalidArguments, ArgumentCountMismatch, Blamed): Exit Function
            If N(A(Parameter - 1).DeclarationNode - 1).Value <> SourceParser.OptionalParameter Then BindArguments = Reject(N, M, A, F, D, DeclarationBinder.InvalidArguments, ArgumentCountMismatch, Blamed): Exit Function
        ElseIf Place = GivenPlace Then
            Count = Count + 1
            If (HasParameters And Parameter = 0) Or (Not HasParameters And Count > Expected) Then BindArguments = Reject(N, M, A, F, D, DeclarationBinder.InvalidArguments, ArgumentCountMismatch, Node): Exit Function
            Destination = SyntaxTokens.KwLong
            If Parameter <> 0 Then Destination = A(Parameter - 1).TypeCode
            If IsLibraryArgument(N, A, Argument, Parameter) Then
                If Not BindLibraryArgument(B, T, N, M, C, P, A, F, H, L, U, K, X, S, D, Argument, Parameter) Then Exit Function
            Else
                If BindExpression(B, T, N, M, C, P, A, F, H, L, U, K, X, S, D, Argument, 0, Destination) = False Then Exit Function
                If Not BindArgumentValue(N, M, A, F, X, S, D, Argument, Parameter, Destination, Role) Then Exit Function
            End If
        End If
        NextCallPlace N, A, Place, Parameter, Argument
    Loop
    If Not HasParameters And Count <> Expected Then BindArguments = Reject(N, M, A, F, D, DeclarationBinder.InvalidArguments, ArgumentCountMismatch, Node): Exit Function
    BindArguments = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Checks one selected procedure signature and retains exact argument value/alias/temporary treatment.
Private Function BindCall(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SourceParser.SyntaxNode, ByRef M() As ProjectSyntax.ParsedModule, ByRef C As ProjectSyntax.ProjectCounts, ByRef P() As Byte, ByRef A() As DeclarationBinder.BoundSymbol, ByRef F() As BoundExpression, ByRef H() As Long, ByRef L() As Long, ByRef U() As Long, ByRef K() As Long, ByRef X() As Byte, ByRef S As ExpressionState, ByRef D As DeclarationBinder.BindingDiagnostic, ByVal Node As Long, ByVal ValueContext As Boolean) As Boolean
    Dim Callee As Long
    Dim Symbol As Long
    Dim Parameter As Long
    Dim Expected As Long
    Dim Kind As Long
    Dim Role As Long
    Dim ThreadStart As Boolean
    Dim Stored As Boolean
    On Error GoTo Failed
    ThreadStart = N(Node - 1).Kind = SourceParser.ThreadStartNode
    Callee = N(Node - 1).FirstChild
    ' The target of an assignment: Item(1) = 5 stores to an array element or to a property.
    Symbol = N(Node - 1).Parent
    If Symbol <> 0 Then Stored = N(Symbol - 1).Kind = SourceParser.AssignmentNode And N(Symbol - 1).FirstChild = Node
    If N(Callee - 1).Kind = SourceParser.CallNode Then
        If BindExpression(B, T, N, M, C, P, A, F, H, L, U, K, X, S, D, Callee, 0, 0) = False Then Exit Function
    Else
        If ResolveReference(B, T, N, M, C, P, A, F, H, L, U, K, X, S, D, Callee, Stored) = False Then Exit Function
    End If
    If F(Callee - 1).ArrayRank <> 0 Then
        If ThreadStart Then BindCall = Reject(N, M, A, F, D, DeclarationBinder.InvalidUse, InvalidThreadStartTarget, Node): Exit Function
        If ValueContext = False Then BindCall = Reject(N, M, A, F, D, DeclarationBinder.InvalidUse, ArrayElementAsStatement, Node): Exit Function
        BindCall = BindIndex(B, T, N, M, C, P, A, F, H, L, U, K, X, S, D, Node, Callee): Exit Function
    End If
    Symbol = F(Callee - 1).SymbolIndex
    Role = F(Callee - 1).TrustedRole
    If Role = 0 And DeclarationBinder.PropertyAccessor(N, A, Symbol) <> 0 Then
        If Stored Then
            ' BindAssignment binds the whole assignment as a call of the Property Let or Property Set.
            F(Node - 1).SymbolIndex = Symbol
            F(Node - 1).Writable = False
            BindCall = True
            Exit Function
        End If
        If Not ValueContext Then BindCall = Reject(N, M, A, F, D, DeclarationBinder.InvalidUse, InvalidPropertyUse, Node): Exit Function
    End If
    If Role = 2 Or Role = 3 Then
        Kind = SourceParser.SubNode
        If Role = 2 Then Expected = 1
        F(Node - 1).TrustedRole = Role
    Else
        If Symbol = 0 Then BindCall = Reject(N, M, A, F, D, DeclarationBinder.InvalidUse, NotCallable, Node): Exit Function
        Kind = A(Symbol - 1).Kind
        If Kind <> SourceParser.SubNode And Kind <> SourceParser.FunctionNode Then BindCall = Reject(N, M, A, F, D, DeclarationBinder.InvalidUse, NotCallable, Node): Exit Function
        If ThreadStart And DeclarationBinder.IsLibraryProcedure(N, A, Symbol) Then BindCall = Reject(N, M, A, F, D, DeclarationBinder.InvalidUse, InvalidThreadStartTarget, Node): Exit Function
        Expected = A(Symbol - 1).ParameterCount
        Parameter = A(Symbol - 1).FirstParameter
        SymbolValue A, F, S, Node, Symbol
        F(Node - 1).InstanceReceiver = F(Callee - 1).InstanceReceiver
        If ThreadStart And DeclarationBinder.IsInstanceMember(A, Symbol) Then BindCall = Reject(N, M, A, F, D, DeclarationBinder.InvalidUse, InvalidThreadStartTarget, Node): Exit Function
        F(Node - 1).Writable = False
    End If
    If ThreadStart Then
        F(Node - 1).TypeCode = SyntaxTokens.KwLongLong
        F(Node - 1).TypeSymbol = 0
        F(Node - 1).ArrayRank = 0
    ElseIf ValueContext And Kind = SourceParser.SubNode Then
        BindCall = Reject(N, M, A, F, D, DeclarationBinder.InvalidUse, SubUsedAsValue, Node): Exit Function
    End If
    BindCall = BindArguments(B, T, N, M, C, P, A, F, H, L, U, K, X, S, D, Node, Parameter, Expected, Role)
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Binds a decimal literal with authoritative suffix and directly attached sign semantics.
Private Function BindNumber(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SourceParser.SyntaxNode, ByRef M() As ProjectSyntax.ParsedModule, ByRef A() As DeclarationBinder.BoundSymbol, ByRef F() As BoundExpression, ByRef D As DeclarationBinder.BindingDiagnostic, ByVal Node As Long, ByVal Negated As Boolean, ByVal Destination As Long) As Boolean
    Dim Value As LongLong
    Dim TypeCode As Long
    Dim Reason As Long
    Dim Code As Long
    On Error GoTo Failed
    If N(Node - 1).NameToken = -1 Then
        TypeCode = Destination
        If Not ConstantValues.IsNumeric(TypeCode) Then TypeCode = SyntaxTokens.KwLong
    Else
        If ConstantValues.TryLiteral(B, T(N(Node - 1).NameToken), Negated, Value, TypeCode, Reason) = False Then
            Code = DeclarationBinder.InvalidConstant
            If Reason = 1 Then Code = DeclarationBinder.Unsupported
            BindNumber = Reject(N, M, A, F, D, Code, InvalidLiteral, Node): Exit Function
        End If
    End If
    F(Node - 1).TypeCode = TypeCode
    F(Node - 1).ConstantKnown = True
    F(Node - 1).ConstantValue = Value
    BindNumber = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Applies the declared earlier-constant rule without inventing cross-module declaration ordering.
Private Function ConstantDependency(ByRef N() As SourceParser.SyntaxNode, ByRef M() As ProjectSyntax.ParsedModule, ByRef A() As DeclarationBinder.BoundSymbol, ByRef F() As BoundExpression, ByRef D As DeclarationBinder.BindingDiagnostic, ByVal Node As Long, ByVal Symbol As Long, ByVal Required As Long) As Boolean
    On Error GoTo Failed
    If F(Node - 1).IsIDEContextConstant Then ConstantDependency = True: Exit Function
    If Symbol = 0 Then ConstantDependency = Reject(N, M, A, F, D, DeclarationBinder.InvalidConstant, NonConstantName, Node): Exit Function
    If A(Symbol - 1).Kind <> SourceParser.ConstantNode Then ConstantDependency = Reject(N, M, A, F, D, DeclarationBinder.InvalidConstant, NonConstantName, Node): Exit Function
    If A(Symbol - 1).ModuleIndex <> A(Required - 1).ModuleIndex Then ConstantDependency = Reject(N, M, A, F, D, DeclarationBinder.Unsupported, CrossModuleConstant, Node): Exit Function
    If N(A(Symbol - 1).DeclarationNode - 1).ByteStart >= N(A(Required - 1).DeclarationNode - 1).ByteStart Then ConstantDependency = Reject(N, M, A, F, D, DeclarationBinder.InvalidConstant, ForwardConstantReference, Node): Exit Function
    ConstantDependency = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Gives an Enum member written without a value its value: zero for the first member of its Enum,
' otherwise one more than the member before it. As in VB6, the member after 2147483647 is -2147483648.
' The member before it is the symbol before it, because the members of an Enum are declared in a row.
Private Function FollowEnumMember(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SourceParser.SyntaxNode, ByRef M() As ProjectSyntax.ParsedModule, ByRef C As ProjectSyntax.ProjectCounts, ByRef P() As Byte, ByRef A() As DeclarationBinder.BoundSymbol, ByRef F() As BoundExpression, ByRef H() As Long, ByRef L() As Long, ByRef U() As Long, ByRef K() As Long, ByRef X() As Byte, ByRef S As ExpressionState, ByRef D As DeclarationBinder.BindingDiagnostic, ByVal Symbol As Long) As Boolean
    Dim Node As Long
    Dim Previous As Long
    Dim Value As LongLong
    On Error GoTo Failed
    Node = A(Symbol - 1).DeclarationNode
    If N(Node - 1).Value = 0 Or Symbol < 2 Then FollowEnumMember = Reject(N, M, A, F, D, DeclarationBinder.InvalidConstant, InitializerNotConstant, Node): Exit Function
    Previous = A(Symbol - 2).DeclarationNode
    If Previous <> Node - N(Node - 1).Value Then
        If A(Symbol - 2).Kind <> SourceParser.ConstantNode Or N(Previous - 1).Value = 0 Or Previous - N(Previous - 1).Value <> Node - N(Node - 1).Value Then FollowEnumMember = Reject(N, M, A, F, D, DeclarationBinder.InvalidConstant, InitializerNotConstant, Node): Exit Function
        If Not EvaluateConstant(B, T, N, M, C, P, A, F, H, L, U, K, X, S, D, Symbol - 1) Then Exit Function
        Value = F(Previous - 1).ConstantValue
        If Value = 2147483647 Then
            Value = -2147483647
            Value = Value - 1
        Else
            Value = Value + 1
        End If
    End If
    F(Node - 1).ConstantKnown = True
    F(Node - 1).ConstantValue = Value
    FollowEnumMember = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Evaluates a required constant once using its declared destination type.
Private Function EvaluateConstant(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SourceParser.SyntaxNode, ByRef M() As ProjectSyntax.ParsedModule, ByRef C As ProjectSyntax.ProjectCounts, ByRef P() As Byte, ByRef A() As DeclarationBinder.BoundSymbol, ByRef F() As BoundExpression, ByRef H() As Long, ByRef L() As Long, ByRef U() As Long, ByRef K() As Long, ByRef X() As Byte, ByRef S As ExpressionState, ByRef D As DeclarationBinder.BindingDiagnostic, ByVal Symbol As Long) As Boolean
    Dim Node As Long
    Dim Initializer As Long
    Dim Value As LongLong
    Dim Reason As Long
    Dim ValueType As Long
    On Error GoTo Failed
    Node = A(Symbol - 1).DeclarationNode
    If K(Symbol - 1) = 2 Then EvaluateConstant = True: Exit Function
    If EnterBinding(N, M, A, F, S, D, Node) = False Then Exit Function
    If K(Symbol - 1) = 1 Then EvaluateConstant = Reject(N, M, A, F, D, DeclarationBinder.InvalidConstant, CircularConstant, Node): Exit Function
    K(Symbol - 1) = 1
    Initializer = N(Node - 1).FirstChild
    If Initializer = 0 Then
        If Not FollowEnumMember(B, T, N, M, C, P, A, F, H, L, U, K, X, S, D, Symbol) Then Exit Function
        K(Symbol - 1) = 2
        S.Depth = S.Depth - 1
        EvaluateConstant = True
        Exit Function
    End If
    If BindExpression(B, T, N, M, C, P, A, F, H, L, U, K, X, S, D, Initializer, Symbol, A(Symbol - 1).TypeCode) = False Then Exit Function
    If F(Initializer - 1).ConstantKnown = False Then EvaluateConstant = Reject(N, M, A, F, D, DeclarationBinder.InvalidConstant, InitializerNotConstant, Node): Exit Function
    If A(Symbol - 1).TypeCode = 0 Then
        ' A constant written without a type takes the type of its value; the declaration's facts keep it for later stages.
        ValueType = F(Initializer - 1).TypeCode
        If ValueType <> SyntaxTokens.KwString And ValueType <> SyntaxTokens.KwBoolean And Not ConstantValues.IsNumeric(ValueType) Then EvaluateConstant = Reject(N, M, A, F, D, DeclarationBinder.InvalidConstant, ConstantTypeNotScalar, Node): Exit Function
        A(Symbol - 1).TypeCode = ValueType
        F(Node - 1).TypeCode = ValueType
    End If
    If ConvertValue(N, M, A, F, X, S, D, Initializer, A(Symbol - 1).TypeCode) = False Then Exit Function
    If A(Symbol - 1).TypeCode = SyntaxTokens.KwString Then
        If Not AsText(F, X, S, Initializer, F(Node - 1).ConstantTextStart, F(Node - 1).ConstantTextLength) Then EvaluateConstant = Reject(N, M, A, F, D, DeclarationBinder.OutOfStorage, WorkingStorage, Node): Exit Function
    ElseIf F(Initializer - 1).TypeCode = SyntaxTokens.KwString Then
        If Not ConstantValues.TryTextValue(X, F(Initializer - 1).ConstantTextStart, F(Initializer - 1).ConstantTextLength, A(Symbol - 1).TypeCode, Value) Then EvaluateConstant = Reject(N, M, A, F, D, DeclarationBinder.InvalidConstant, ConstantNotConvertible, Node): Exit Function
    Else
        If ConstantValues.TryConvert(F(Initializer - 1).ConstantValue, F(Initializer - 1).TypeCode, A(Symbol - 1).TypeCode, Value, Reason) = False Then EvaluateConstant = Reject(N, M, A, F, D, DeclarationBinder.InvalidConstant, ConstantNotConvertible, Node): Exit Function
    End If
    F(Node - 1).ConstantKnown = True
    F(Node - 1).ConstantValue = Value
    K(Symbol - 1) = 2
    S.Depth = S.Depth - 1
    EvaluateConstant = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Gives a name that refers to a constant the constant's type and value, evaluating the constant first if needed.
' The type is copied after evaluation because a constant written without a type has none before it.
' Kept apart from BindExpression so that procedure's frame stays small enough to need no stack probe.
Private Function BindConstantUse(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SourceParser.SyntaxNode, ByRef M() As ProjectSyntax.ParsedModule, ByRef C As ProjectSyntax.ProjectCounts, ByRef P() As Byte, ByRef A() As DeclarationBinder.BoundSymbol, ByRef F() As BoundExpression, ByRef H() As Long, ByRef L() As Long, ByRef U() As Long, ByRef K() As Long, ByRef X() As Byte, ByRef S As ExpressionState, ByRef D As DeclarationBinder.BindingDiagnostic, ByVal Node As Long, ByVal Symbol As Long) As Boolean
    Dim Declaration As Long
    On Error GoTo Failed
    If EvaluateConstant(B, T, N, M, C, P, A, F, H, L, U, K, X, S, D, Symbol) = False Then Exit Function
    Declaration = A(Symbol - 1).DeclarationNode
    F(Node - 1).TypeCode = A(Symbol - 1).TypeCode
    F(Node - 1).ConstantKnown = True
    F(Node - 1).ConstantValue = F(Declaration - 1).ConstantValue
    F(Node - 1).ConstantTextStart = F(Declaration - 1).ConstantTextStart
    F(Node - 1).ConstantTextLength = F(Declaration - 1).ConstantTextLength
    BindConstantUse = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Folds text operations in their own value domain, never treating a text span as an integer.
Private Function BindTextBinary(ByRef N() As SourceParser.SyntaxNode, ByRef M() As ProjectSyntax.ParsedModule, ByRef A() As DeclarationBinder.BoundSymbol, ByRef F() As BoundExpression, ByRef X() As Byte, ByRef S As ExpressionState, ByRef D As DeclarationBinder.BindingDiagnostic, ByVal Node As Long, ByVal LeftNode As Long, ByVal RightNode As Long) As Boolean
    Dim Operator As Long
    Dim LeftStart As Long
    Dim LeftLength As Long
    Dim RightStart As Long
    Dim RightLength As Long
    Dim Order As Long
    Dim Value As LongLong
    Dim ResultType As Long
    Dim Reason As Long
    On Error GoTo Failed
    Operator = N(Node - 1).Value
    ' The plus sign between two texts joins them, as & does.
    If Operator = SyntaxTokens.SymPlus Then Operator = SyntaxTokens.SymAmpersand
    If Operator = SyntaxTokens.SymAmpersand Then
        If Not ConvertValue(N, M, A, F, X, S, D, LeftNode, SyntaxTokens.KwString) Then Exit Function
        If Not ConvertValue(N, M, A, F, X, S, D, RightNode, SyntaxTokens.KwString) Then Exit Function
        F(Node - 1).TypeCode = SyntaxTokens.KwString
    Else
        If F(LeftNode - 1).TypeCode <> SyntaxTokens.KwString Or F(RightNode - 1).TypeCode <> SyntaxTokens.KwString Then BindTextBinary = Reject(N, M, A, F, D, DeclarationBinder.Unsupported, OperatorNotApplicable, Node): Exit Function
        If Operator <> SyntaxTokens.SymEqual And Operator <> SyntaxTokens.SymNotEqual And Operator <> SyntaxTokens.SymLess And Operator <> SyntaxTokens.SymGreater And Operator <> SyntaxTokens.SymLessEqual And Operator <> SyntaxTokens.SymGreaterEqual Then BindTextBinary = Reject(N, M, A, F, D, DeclarationBinder.Unsupported, OperatorNotApplicable, Node): Exit Function
        F(LeftNode - 1).ConvertedType = SyntaxTokens.KwString
        F(RightNode - 1).ConvertedType = SyntaxTokens.KwString
        F(Node - 1).TypeCode = SyntaxTokens.KwBoolean
    End If
    If F(LeftNode - 1).ConstantKnown And F(RightNode - 1).ConstantKnown Then
        If Not AsText(F, X, S, LeftNode, LeftStart, LeftLength) Then BindTextBinary = Reject(N, M, A, F, D, DeclarationBinder.OutOfStorage, WorkingStorage, Node): Exit Function
        If Not AsText(F, X, S, RightNode, RightStart, RightLength) Then BindTextBinary = Reject(N, M, A, F, D, DeclarationBinder.OutOfStorage, WorkingStorage, Node): Exit Function
        If Operator = SyntaxTokens.SymAmpersand Then
            If Not ConstantText.TryConcatenate(X, S.TextUsed, LeftStart, LeftLength, RightStart, RightLength, F(Node - 1).ConstantTextStart, F(Node - 1).ConstantTextLength) Then BindTextBinary = Reject(N, M, A, F, D, DeclarationBinder.OutOfStorage, WorkingStorage, Node): Exit Function
        Else
            If Not ConstantText.TryCompare(X, S.TextUsed, LeftStart, LeftLength, RightStart, RightLength, Order) Then BindTextBinary = Reject(N, M, A, F, D, DeclarationBinder.OutOfStorage, WorkingStorage, Node): Exit Function
            If Not ConstantValues.TryBinary(Operator, Order, SyntaxTokens.KwLong, 0, SyntaxTokens.KwLong, Value, ResultType, Reason) Then BindTextBinary = Reject(N, M, A, F, D, DeclarationBinder.InvalidConstant, ConstantBinaryInvalid, Node): Exit Function
            F(Node - 1).ConstantValue = Value
        End If
        F(Node - 1).ConstantKnown = True
    End If
    BindTextBinary = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Selects the kind in which an operator works on two numbers or two Booleans, and works the result
' out when both are written in the program.
Private Function BindNumericBinary(ByRef N() As SourceParser.SyntaxNode, ByRef M() As ProjectSyntax.ParsedModule, ByRef A() As DeclarationBinder.BoundSymbol, ByRef F() As BoundExpression, ByRef D As DeclarationBinder.BindingDiagnostic, ByVal Node As Long, ByVal LeftNode As Long, ByVal RightNode As Long, ByVal Operator As Long) As Boolean
    Dim Selected As Long
    Dim ResultType As Long
    Dim Value As LongLong
    Dim Reason As Long
    Dim Code As Long
    Dim Comparison As Boolean
    Dim LeftType As Long
    Dim RightType As Long
    Dim Textual As Boolean
    On Error GoTo Failed
    Comparison = Operator = SyntaxTokens.SymEqual Or Operator = SyntaxTokens.SymNotEqual Or Operator = SyntaxTokens.SymLess Or Operator = SyntaxTokens.SymGreater Or Operator = SyntaxTokens.SymLessEqual Or Operator = SyntaxTokens.SymGreaterEqual
    LeftType = F(LeftNode - 1).TypeCode
    RightType = F(RightNode - 1).TypeCode
    Textual = LeftType = SyntaxTokens.KwString Or RightType = SyntaxTokens.KwString
    If Textual Then
        ' As in Visual Basic 6, a text beside a number is read as a number when the statement runs: as
        ' a Double, and as a Boolean when it is compared with a Boolean.
        If Comparison And (LeftType = SyntaxTokens.KwBoolean Or RightType = SyntaxTokens.KwBoolean) Then
            LeftType = SyntaxTokens.KwBoolean
            RightType = SyntaxTokens.KwBoolean
        Else
            If LeftType = SyntaxTokens.KwString Then LeftType = SyntaxTokens.KwDouble
            If RightType = SyntaxTokens.KwString Then RightType = SyntaxTokens.KwDouble
        End If
    End If
    Selected = ConstantValues.BinaryDomain(Operator, LeftType, RightType)
    If Selected = 0 Then BindNumericBinary = Reject(N, M, A, F, D, DeclarationBinder.Unsupported, OperatorNotApplicable, Node): Exit Function
    If Operator = SyntaxTokens.SymSlash Or Operator = SyntaxTokens.SymBackslash Or Operator = SyntaxTokens.KwMod Then
        If F(RightNode - 1).ConstantKnown And F(RightNode - 1).TypeCode <> SyntaxTokens.KwString Then
            ResultType = Selected
            ' With a number on the left too, a divisor too large for a Long is made a LongLong.
            If Selected = SyntaxTokens.KwLong And F(LeftNode - 1).ConstantKnown Then
                If Not ConstantValues.TryConvert(F(RightNode - 1).ConstantValue, F(RightNode - 1).TypeCode, Selected, Value, Reason) Then ResultType = SyntaxTokens.KwLongLong
            End If
            If Not ConstantValues.TryConvert(F(RightNode - 1).ConstantValue, F(RightNode - 1).TypeCode, ResultType, Value, Reason) Then BindNumericBinary = Reject(N, M, A, F, D, DeclarationBinder.InvalidConstant, ConstantBinaryInvalid, Node): Exit Function
            ' A zero with a minus sign is a zero too: the sign is the highest bit of the number.
            If Selected = SyntaxTokens.KwDouble Then Value = Value And 9223372036854775807&&
            If Selected = SyntaxTokens.KwSingle Then Value = Value And 2147483647&&
            If Value = 0 Then BindNumericBinary = Reject(N, M, A, F, D, DeclarationBinder.InvalidConstant, ConstantBinaryInvalid, Node): Exit Function
        End If
    End If
    F(Node - 1).TypeCode = Selected
    If Comparison Then F(Node - 1).TypeCode = SyntaxTokens.KwBoolean
    F(LeftNode - 1).ConvertedType = Selected
    F(RightNode - 1).ConvertedType = Selected
    If F(LeftNode - 1).ConstantKnown And F(RightNode - 1).ConstantKnown And Not Textual Then
        If ConstantValues.TryBinary(Operator, F(LeftNode - 1).ConstantValue, F(LeftNode - 1).TypeCode, F(RightNode - 1).ConstantValue, F(RightNode - 1).TypeCode, Value, ResultType, Reason) = False Then
            Code = DeclarationBinder.InvalidConstant
            If Reason = 1 Then Code = DeclarationBinder.Unsupported
            BindNumericBinary = Reject(N, M, A, F, D, Code, ConstantBinaryInvalid, Node): Exit Function
        End If
        F(Node - 1).ConstantKnown = True
        F(Node - 1).ConstantValue = Value
        ' A result that did not fit the kind of its numbers has a wider one.
        F(Node - 1).TypeCode = ResultType
    End If
    BindNumericBinary = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Tells whether an operator works on two texts as texts: the plus sign joins them and a comparison
' compares them. Every other operator, and every operator on a text and a number, reads the text
' as a number.
Private Function JoinsOrComparesTexts(ByRef F() As BoundExpression, ByVal LeftNode As Long, ByVal RightNode As Long, ByVal Operator As Long) As Boolean
    If F(LeftNode - 1).TypeCode <> SyntaxTokens.KwString Or F(RightNode - 1).TypeCode <> SyntaxTokens.KwString Then Exit Function
    JoinsOrComparesTexts = Operator = SyntaxTokens.SymPlus Or Operator = SyntaxTokens.SymEqual Or Operator = SyntaxTokens.SymNotEqual Or Operator = SyntaxTokens.SymLess Or Operator = SyntaxTokens.SymGreater Or Operator = SyntaxTokens.SymLessEqual Or Operator = SyntaxTokens.SymGreaterEqual
End Function

' The number by which the library module VariantOperators knows an operator: one between two values,
' or one before a value when BeforeOne is set. Zero for an operator a Variant does not have.
Public Function VariantOperatorCode(ByVal Operator As Long, ByVal BeforeOne As Boolean) As Long
    If BeforeOne Then
        If Operator = SyntaxTokens.SymMinus Then VariantOperatorCode = 1
        If Operator = SyntaxTokens.KwNot Then VariantOperatorCode = 2
        Exit Function
    End If
    If Operator = SyntaxTokens.SymPlus Then VariantOperatorCode = 1
    If Operator = SyntaxTokens.SymMinus Then VariantOperatorCode = 2
    If Operator = SyntaxTokens.SymStar Then VariantOperatorCode = 3
    If Operator = SyntaxTokens.SymSlash Then VariantOperatorCode = 4
    If Operator = SyntaxTokens.SymBackslash Then VariantOperatorCode = 5
    If Operator = SyntaxTokens.KwMod Then VariantOperatorCode = 6
    If Operator = SyntaxTokens.SymCaret Then VariantOperatorCode = 7
    If Operator = SyntaxTokens.SymAmpersand Then VariantOperatorCode = 8
    If Operator = SyntaxTokens.SymEqual Then VariantOperatorCode = 9
    If Operator = SyntaxTokens.SymNotEqual Then VariantOperatorCode = 10
    If Operator = SyntaxTokens.SymLess Then VariantOperatorCode = 11
    If Operator = SyntaxTokens.SymGreater Then VariantOperatorCode = 12
    If Operator = SyntaxTokens.SymLessEqual Then VariantOperatorCode = 13
    If Operator = SyntaxTokens.SymGreaterEqual Then VariantOperatorCode = 14
    If Operator = SyntaxTokens.KwAnd Then VariantOperatorCode = 15
    If Operator = SyntaxTokens.KwOr Then VariantOperatorCode = 16
    If Operator = SyntaxTokens.KwXor Then VariantOperatorCode = 17
    If Operator = SyntaxTokens.KwEqv Then VariantOperatorCode = 18
    If Operator = SyntaxTokens.KwImp Then VariantOperatorCode = 19
End Function

' Binds an operator that has a Variant on one side at least. What a Variant holds is known only
' when the statement runs, so the library works the result out: every value is handed to it as a
' Variant, the node keeps the Function of the library that is called, and the result is a Variant.
' RightNode is zero for an operator before one value.
Private Function BindVariantOperator(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SourceParser.SyntaxNode, ByRef M() As ProjectSyntax.ParsedModule, ByRef C As ProjectSyntax.ProjectCounts, ByRef A() As DeclarationBinder.BoundSymbol, ByRef F() As BoundExpression, ByRef H() As Long, ByRef L() As Long, ByRef U() As Long, ByRef X() As Byte, ByRef S As ExpressionState, ByRef D As DeclarationBinder.BindingDiagnostic, ByVal Node As Long, ByVal LeftNode As Long, ByVal RightNode As Long) As Boolean
    Dim Wanted As Long
    Dim Symbol As Long
    Dim Expected As Long
    On Error GoTo Failed
    If VariantOperatorCode(N(Node - 1).Value, RightNode = 0) = 0 Then BindVariantOperator = Reject(N, M, A, F, D, DeclarationBinder.Unsupported, OperatorNotApplicable, Node): Exit Function
    If Not ConvertValue(N, M, A, F, X, S, D, LeftNode, SyntaxTokens.KwVariant) Then Exit Function
    Wanted = CompilerText.SupportNameUnary
    Expected = 2
    If RightNode <> 0 Then
        If Not ConvertValue(N, M, A, F, X, S, D, RightNode, SyntaxTokens.KwVariant) Then Exit Function
        Wanted = CompilerText.SupportNameBinary
        Expected = 3
    End If
    Symbol = FindLibraryProcedure(B, T, N, C, A, H, L, U, S.Lookup, CompilerText.SupportNameVariantOperators, Wanted)
    If Symbol <> 0 Then
        If A(Symbol - 1).Kind <> SourceParser.FunctionNode Or A(Symbol - 1).TypeCode <> SyntaxTokens.KwVariant Or A(Symbol - 1).ArrayRank <> 0 Or A(Symbol - 1).ParameterCount <> Expected Then Symbol = 0
    End If
    If Symbol = 0 Then BindVariantOperator = Reject(N, M, A, F, D, DeclarationBinder.Unsupported, OperatorLibraryMissing, Node): Exit Function
    F(Node - 1).SymbolIndex = Symbol
    F(Node - 1).TypeCode = SyntaxTokens.KwVariant
    F(Node - 1).Writable = False
    F(Node - 1).ConstantKnown = False
    BindVariantOperator = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Selects scalar operator domains and folds only independently proven typed operands.
Private Function BindBinary(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SourceParser.SyntaxNode, ByRef M() As ProjectSyntax.ParsedModule, ByRef C As ProjectSyntax.ProjectCounts, ByRef P() As Byte, ByRef A() As DeclarationBinder.BoundSymbol, ByRef F() As BoundExpression, ByRef H() As Long, ByRef L() As Long, ByRef U() As Long, ByRef K() As Long, ByRef X() As Byte, ByRef S As ExpressionState, ByRef D As DeclarationBinder.BindingDiagnostic, ByVal Node As Long, ByVal Required As Long, ByVal Destination As Long) As Boolean
    Dim LeftNode As Long
    Dim RightNode As Long
    Dim Operator As Long
    Dim Context As Long
    On Error GoTo Failed
    LeftNode = N(Node - 1).FirstChild
    RightNode = N(LeftNode - 1).NextSibling
    Operator = N(Node - 1).Value
    If Operator = SyntaxTokens.SymPlus Or Operator = SyntaxTokens.SymMinus Or Operator = SyntaxTokens.SymStar Or Operator = SyntaxTokens.SymBackslash Or Operator = SyntaxTokens.KwMod Or Operator = SyntaxTokens.KwAnd Or Operator = SyntaxTokens.KwOr Then Context = Destination
    If BindExpression(B, T, N, M, C, P, A, F, H, L, U, K, X, S, D, LeftNode, Required, Context) = False Then Exit Function
    If BindExpression(B, T, N, M, C, P, A, F, H, L, U, K, X, S, D, RightNode, Required, Context) = False Then Exit Function
    If Operator = SyntaxTokens.KwIs Then
        If F(LeftNode - 1).ArrayRank <> 0 Or F(RightNode - 1).ArrayRank <> 0 Or F(LeftNode - 1).TypeCode <> SyntaxTokens.KwObject Or F(RightNode - 1).TypeCode <> SyntaxTokens.KwObject Then BindBinary = Reject(N, M, A, F, D, DeclarationBinder.InvalidUse, IsOperandNotObject, Node): Exit Function
        F(Node - 1).TypeCode = SyntaxTokens.KwBoolean
        BindBinary = True: Exit Function
    End If
    If F(LeftNode - 1).TypeCode = SyntaxTokens.KwObject Or F(RightNode - 1).TypeCode = SyntaxTokens.KwObject Then BindBinary = Reject(N, M, A, F, D, DeclarationBinder.Unsupported, ObjectAsValue, Node): Exit Function
    If Aggregate(F, LeftNode) Or Aggregate(F, RightNode) Then
        If F(LeftNode - 1).ArrayRank <> 0 Or F(RightNode - 1).ArrayRank <> 0 Then BindBinary = Reject(N, M, A, F, D, DeclarationBinder.Unsupported, ArrayOperand, Node): Exit Function
        If F(LeftNode - 1).TypeSymbol = 0 Or F(LeftNode - 1).TypeSymbol <> F(RightNode - 1).TypeSymbol Then BindBinary = Reject(N, M, A, F, D, DeclarationBinder.InvalidUse, InvalidRecordComparison, Node): Exit Function
        If Operator <> SyntaxTokens.SymEqual And Operator <> SyntaxTokens.SymNotEqual Then BindBinary = Reject(N, M, A, F, D, DeclarationBinder.InvalidUse, InvalidRecordComparison, Node): Exit Function
        ' Signature admission excludes array fields; all remaining fields are comparable scalars or nominal records, including recursive edges.
        F(Node - 1).TypeCode = SyntaxTokens.KwBoolean
        BindBinary = True: Exit Function
    End If
    If F(LeftNode - 1).TypeCode = SyntaxTokens.KwVariant Or F(RightNode - 1).TypeCode = SyntaxTokens.KwVariant Then
        BindBinary = BindVariantOperator(B, T, N, M, C, A, F, H, L, U, X, S, D, Node, LeftNode, RightNode): Exit Function
    End If
    If Operator = SyntaxTokens.SymAmpersand Or JoinsOrComparesTexts(F, LeftNode, RightNode, Operator) Then
        BindBinary = BindTextBinary(N, M, A, F, X, S, D, Node, LeftNode, RightNode): Exit Function
    End If
    If Not BindNumericBinary(N, M, A, F, D, Node, LeftNode, RightNode, Operator) Then Exit Function
    BindBinary = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' The kind of the result of an operator before one value, as in Visual Basic 6. The plus sign leaves
' the value as it is, a text and a Boolean too. Not keeps a whole number and a Boolean and makes a
' Long of a value with a fraction and of a text. The minus sign keeps a value with a fraction and
' makes a Double of a text; the opposite of a whole number and of a Boolean is worked out as a Long
' at least, as arithmetic is.
Private Function UnaryType(ByVal Operator As Long, ByVal TypeCode As Long) As Long
    Dim Selected As Long
    Selected = TypeCode
    If Operator = SyntaxTokens.KwNot Then
        If TypeCode = SyntaxTokens.KwString Or ConstantValues.IsFloating(TypeCode) Then Selected = SyntaxTokens.KwLong
    ElseIf Operator = SyntaxTokens.SymMinus Then
        If TypeCode = SyntaxTokens.KwString Then Selected = SyntaxTokens.KwDouble
        If TypeCode = SyntaxTokens.KwBoolean Or TypeCode = SyntaxTokens.KwByte Or TypeCode = SyntaxTokens.KwInteger Then Selected = SyntaxTokens.KwLong
    End If
    UnaryType = Selected
End Function

' Binds one typed expression and keeps pre-conversion constants separate from boundary conversions.
Private Function BindUnary(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SourceParser.SyntaxNode, ByRef M() As ProjectSyntax.ParsedModule, ByRef C As ProjectSyntax.ProjectCounts, ByRef P() As Byte, ByRef A() As DeclarationBinder.BoundSymbol, ByRef F() As BoundExpression, ByRef H() As Long, ByRef L() As Long, ByRef U() As Long, ByRef K() As Long, ByRef X() As Byte, ByRef S As ExpressionState, ByRef D As DeclarationBinder.BindingDiagnostic, ByVal Node As Long, ByVal Required As Long, ByVal Destination As Long) As Boolean
    Dim Child As Long
    Dim Value As LongLong
    Dim TypeCode As Long
    Dim Reason As Long
    Dim Code As Long
    On Error GoTo Failed
        Child = N(Node - 1).FirstChild
        If N(Node - 1).Value <> SyntaxTokens.SymPlus And N(Node - 1).Value <> SyntaxTokens.SymMinus And N(Node - 1).Value <> SyntaxTokens.KwNot Then BindUnary = Reject(N, M, A, F, D, DeclarationBinder.Unsupported, OperatorNotApplicable, Node): Exit Function
        If N(Node - 1).Value = SyntaxTokens.SymMinus And N(Child - 1).Kind = SourceParser.NumberNode Then
            If BindNumber(B, T, N, M, A, F, D, Child, True, Destination) = False Then Exit Function
            CopyValue F, Node, Child
            F(Node - 1).TypeCode = ConstantValues.PromotedType(F(Node - 1).TypeCode)
            F(Child - 1).ConvertedType = F(Node - 1).TypeCode
            F(Child - 1).ConstantKnown = False
            F(Child - 1).ConstantValue = 0
        Else
            If BindExpression(B, T, N, M, C, P, A, F, H, L, U, K, X, S, D, Child, Required, Destination) = False Then Exit Function
            If Aggregate(F, Child) Then BindUnary = Reject(N, M, A, F, D, DeclarationBinder.InvalidUse, UnaryOperandAggregate, Node): Exit Function
            If F(Child - 1).TypeCode = SyntaxTokens.KwVariant Then
                ' The plus sign leaves a Variant as it is; the library works out the minus sign and Not.
                If N(Node - 1).Value <> SyntaxTokens.SymPlus Then
                    BindUnary = BindVariantOperator(B, T, N, M, C, A, F, H, L, U, X, S, D, Node, Child, 0): Exit Function
                End If
            ElseIf F(Child - 1).TypeCode <> SyntaxTokens.KwString And F(Child - 1).TypeCode <> SyntaxTokens.KwBoolean And Not ConstantValues.IsNumeric(F(Child - 1).TypeCode) Then
                BindUnary = Reject(N, M, A, F, D, DeclarationBinder.Unsupported, OperatorNotApplicable, Node): Exit Function
            End If
            CopyValue F, Node, Child
            F(Node - 1).TypeCode = UnaryType(N(Node - 1).Value, F(Child - 1).TypeCode)
            F(Child - 1).ConvertedType = F(Node - 1).TypeCode
            If F(Child - 1).TypeCode = SyntaxTokens.KwString Then
                ' A text is read as a number when the statement runs; the plus sign leaves it a text.
                If N(Node - 1).Value <> SyntaxTokens.SymPlus Then F(Node - 1).ConstantKnown = False
            ElseIf F(Child - 1).ConstantKnown Then
                If ConstantValues.TryUnary(N(Node - 1).Value, F(Child - 1).ConstantValue, F(Child - 1).TypeCode, Value, TypeCode, Reason) = False Then
                    Code = DeclarationBinder.InvalidConstant
                    If Reason = 1 Then Code = DeclarationBinder.Unsupported
                    BindUnary = Reject(N, M, A, F, D, Code, ConstantUnaryInvalid, Node): Exit Function
                End If
                F(Node - 1).ConstantValue = Value
                If TypeCode <> SyntaxTokens.KwInteger Or N(Node - 1).Value <> SyntaxTokens.SymMinus Then F(Node - 1).TypeCode = TypeCode
            End If
        End If
        F(Node - 1).Writable = False
        F(Node - 1).SymbolIndex = 0
        F(Node - 1).AccessKind = 0
        F(Node - 1).TrustedRole = 0
    BindUnary = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Binds New and the name of a class: the value is an object of that class.
Private Function BindNewObject(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SourceParser.SyntaxNode, ByRef M() As ProjectSyntax.ParsedModule, ByRef C As ProjectSyntax.ProjectCounts, ByRef P() As Byte, ByRef A() As DeclarationBinder.BoundSymbol, ByRef F() As BoundExpression, ByRef H() As Long, ByRef L() As Long, ByRef U() As Long, ByRef S As ExpressionState, ByRef D As DeclarationBinder.BindingDiagnostic, ByVal Node As Long) As Boolean
    Dim Symbol As Long
    Dim ModuleIndex As Long
    On Error GoTo Failed
    ModuleIndex = ModuleOf(A, F, Node)
    Symbol = DeclarationBinder.ResolveTypeNode(B, T, N, C, P, A, H, L, U, S.Lookup, D, Node, ModuleIndex, A(F(Node - 1).ScopeSymbol - 1).LookupDomain)
    If Symbol = 0 Then
        If D.ModuleIndex >= 0 Then D.ByteOffset = D.ByteOffset - M(D.ModuleIndex).ByteBase
        Exit Function
    End If
    If A(Symbol - 1).Kind <> SourceParser.ClassNode Then BindNewObject = Reject(N, M, A, F, D, DeclarationBinder.InvalidUse, NewOfNonClass, Node): Exit Function
    F(Node - 1).TypeCode = SyntaxTokens.KwObject
    F(Node - 1).TypeSymbol = Symbol
    BindNewObject = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Binds LBound or UBound. As in VB6 its first value must be an array, the number of the dimension is
' an ordinary value, and the result is a Long.
Private Function BindArrayBound(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SourceParser.SyntaxNode, ByRef M() As ProjectSyntax.ParsedModule, ByRef C As ProjectSyntax.ProjectCounts, ByRef P() As Byte, ByRef A() As DeclarationBinder.BoundSymbol, ByRef F() As BoundExpression, ByRef H() As Long, ByRef L() As Long, ByRef U() As Long, ByRef K() As Long, ByRef X() As Byte, ByRef S As ExpressionState, ByRef D As DeclarationBinder.BindingDiagnostic, ByVal Node As Long) As Boolean
    Dim Source As Long
    Dim Dimension As Long
    On Error GoTo Failed
    Source = N(Node - 1).FirstChild
    If N(Source - 1).Kind <> SourceParser.NameNode And N(Source - 1).Kind <> SourceParser.MemberNode Then BindArrayBound = Reject(N, M, A, F, D, DeclarationBinder.InvalidUse, ExpectedArray, Source): Exit Function
    If Not BindExpression(B, T, N, M, C, P, A, F, H, L, U, K, X, S, D, Source, 0, 0) Then Exit Function
    If F(Source - 1).ArrayRank <> 1 Then BindArrayBound = Reject(N, M, A, F, D, DeclarationBinder.InvalidUse, ExpectedArray, Source): Exit Function
    Dimension = N(Source - 1).NextSibling
    If Dimension <> 0 Then
        If Not BindExpression(B, T, N, M, C, P, A, F, H, L, U, K, X, S, D, Dimension, 0, SyntaxTokens.KwLong) Then Exit Function
        If Not ConvertValue(N, M, A, F, X, S, D, Dimension, SyntaxTokens.KwLong) Then Exit Function
    End If
    F(Node - 1).TypeCode = SyntaxTokens.KwLong
    BindArrayBound = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Binds a name or a member that stands where a value is wanted: a variable, a constant, or a
' Function or Property Get called without arguments.
Private Function BindNamedValue(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SourceParser.SyntaxNode, ByRef M() As ProjectSyntax.ParsedModule, ByRef C As ProjectSyntax.ProjectCounts, ByRef P() As Byte, ByRef A() As DeclarationBinder.BoundSymbol, ByRef F() As BoundExpression, ByRef H() As Long, ByRef L() As Long, ByRef U() As Long, ByRef K() As Long, ByRef X() As Byte, ByRef S As ExpressionState, ByRef D As DeclarationBinder.BindingDiagnostic, ByVal Node As Long, ByVal Required As Long) As Boolean
    Dim Symbol As Long
    Dim Kind As Long
    On Error GoTo Failed
    If ResolveReference(B, T, N, M, C, P, A, F, H, L, U, K, X, S, D, Node, False) = False Then Exit Function
    Symbol = F(Node - 1).SymbolIndex
    If Required <> 0 Then
        If ConstantDependency(N, M, A, F, D, Node, Symbol, Required) = False Then Exit Function
    End If
    If F(Node - 1).TrustedRole <> 4 And Not F(Node - 1).IsIDEContextConstant And Not F(Node - 1).IsCurrentInstance Then
        If Symbol = 0 Then BindNamedValue = Reject(N, M, A, F, D, DeclarationBinder.InvalidUse, NameNotAValue, Node): Exit Function
        Kind = A(Symbol - 1).Kind
        If Kind = SourceParser.ConstantNode Then
            If Not BindConstantUse(B, T, N, M, C, P, A, F, H, L, U, K, X, S, D, Node, Symbol) Then Exit Function
        ElseIf Kind = SourceParser.FunctionNode Then
            ' A Function or Property Get written without parentheses is called without arguments.
            If Not BindArguments(B, T, N, M, C, P, A, F, H, L, U, K, X, S, D, Node, A(Symbol - 1).FirstParameter, A(Symbol - 1).ParameterCount, 0) Then Exit Function
        ElseIf Kind <> SourceParser.VariableNode And Kind <> SourceParser.ParameterNode And Kind <> SourceParser.FieldNode And Kind <> DeclarationBinder.ResultSymbol Then
            BindNamedValue = Reject(N, M, A, F, D, DeclarationBinder.InvalidUse, NameNotAValue, Node): Exit Function
        End If
    End If
    BindNamedValue = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Binds Empty or Null written as a value. They are what a Variant holds, so they are made when the
' statement runs and a constant cannot be one of them.
Private Function BindValueless(ByRef N() As SourceParser.SyntaxNode, ByRef M() As ProjectSyntax.ParsedModule, ByRef A() As DeclarationBinder.BoundSymbol, ByRef F() As BoundExpression, ByRef D As DeclarationBinder.BindingDiagnostic, ByVal Node As Long, ByVal Required As Long) As Boolean
    On Error GoTo Failed
    If Required <> 0 Then BindValueless = Reject(N, M, A, F, D, DeclarationBinder.InvalidConstant, RuntimeValueInConstant, Node): Exit Function
    F(Node - 1).TypeCode = SyntaxTokens.KwVariant
    BindValueless = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

Private Function BindExpression(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SourceParser.SyntaxNode, ByRef M() As ProjectSyntax.ParsedModule, ByRef C As ProjectSyntax.ProjectCounts, ByRef P() As Byte, ByRef A() As DeclarationBinder.BoundSymbol, ByRef F() As BoundExpression, ByRef H() As Long, ByRef L() As Long, ByRef U() As Long, ByRef K() As Long, ByRef X() As Byte, ByRef S As ExpressionState, ByRef D As DeclarationBinder.BindingDiagnostic, ByVal Node As Long, ByVal Required As Long, ByVal Destination As Long) As Boolean
    Dim Kind As Long
    Dim Child As Long
    On Error GoTo Failed
    If EnterBinding(N, M, A, F, S, D, Node) = False Then Exit Function
    Kind = N(Node - 1).Kind
    If Kind = SourceParser.NumberNode Then
        If BindNumber(B, T, N, M, A, F, D, Node, False, Destination) = False Then Exit Function
    ElseIf Kind = SourceParser.BooleanNode Then
        F(Node - 1).TypeCode = SyntaxTokens.KwBoolean
        F(Node - 1).ConstantKnown = True
        F(Node - 1).ConstantValue = 0
        If N(Node - 1).Value = SyntaxTokens.KwTrue Then F(Node - 1).ConstantValue = -1
    ElseIf Kind = SourceParser.StringNode Then
        If Not ConstantText.TryAppendLiteral(B, N(Node - 1).ByteStart, N(Node - 1).ByteLength, X, S.TextUsed, F(Node - 1).ConstantTextStart, F(Node - 1).ConstantTextLength) Then BindExpression = Reject(N, M, A, F, D, DeclarationBinder.OutOfStorage, WorkingStorage, Node): Exit Function
        F(Node - 1).TypeCode = SyntaxTokens.KwString
        F(Node - 1).ConstantKnown = True
    ElseIf Kind = SourceParser.NothingNode Then
        If Required <> 0 Then BindExpression = Reject(N, M, A, F, D, DeclarationBinder.InvalidConstant, RuntimeValueInConstant, Node): Exit Function
        F(Node - 1).TypeCode = SyntaxTokens.KwObject
        F(Node - 1).ConstantKnown = True
        F(Node - 1).ConstantValue = 0
    ElseIf Kind = SourceParser.ValuelessNode Then
        If Not BindValueless(N, M, A, F, D, Node, Required) Then Exit Function
    ElseIf Kind = SourceParser.NewObjectNode Then
        If Required <> 0 Then BindExpression = Reject(N, M, A, F, D, DeclarationBinder.InvalidConstant, RuntimeValueInConstant, Node): Exit Function
        If Not BindNewObject(B, T, N, M, C, P, A, F, H, L, U, S, D, Node) Then Exit Function
    ElseIf Kind = SourceParser.NameNode Or Kind = SourceParser.MemberNode Then
        If Not BindNamedValue(B, T, N, M, C, P, A, F, H, L, U, K, X, S, D, Node, Required) Then Exit Function
    ElseIf Kind = SourceParser.GroupNode Then
        Child = N(Node - 1).FirstChild
        If BindExpression(B, T, N, M, C, P, A, F, H, L, U, K, X, S, D, Child, Required, Destination) = False Then Exit Function
        CopyValue F, Node, Child
        F(Node - 1).Writable = False
    ElseIf Kind = SourceParser.UnaryNode Then
        If Not BindUnary(B, T, N, M, C, P, A, F, H, L, U, K, X, S, D, Node, Required, Destination) Then Exit Function
    ElseIf Kind = SourceParser.BinaryNode Then
        If BindBinary(B, T, N, M, C, P, A, F, H, L, U, K, X, S, D, Node, Required, Destination) = False Then Exit Function
    ElseIf Kind = SourceParser.CallNode Or Kind = SourceParser.ThreadStartNode Then
        If Required <> 0 Then BindExpression = Reject(N, M, A, F, D, DeclarationBinder.InvalidConstant, RuntimeValueInConstant, Node): Exit Function
        If BindCall(B, T, N, M, C, P, A, F, H, L, U, K, X, S, D, Node, True) = False Then Exit Function
    ElseIf Kind = SourceParser.ArrayBoundNode Then
        If Required <> 0 Then BindExpression = Reject(N, M, A, F, D, DeclarationBinder.InvalidConstant, RuntimeValueInConstant, Node): Exit Function
        If Not BindArrayBound(B, T, N, M, C, P, A, F, H, L, U, K, X, S, D, Node) Then Exit Function
    Else
        BindExpression = Reject(N, M, A, F, D, DeclarationBinder.InvalidUse, NotAnExpression, Node): Exit Function
    End If
    S.Depth = S.Depth - 1
    BindExpression = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Binds Set after its target and source expressions have been resolved.
Private Function BindReferenceAssignment(ByRef N() As SourceParser.SyntaxNode, ByRef M() As ProjectSyntax.ParsedModule, ByRef A() As DeclarationBinder.BoundSymbol, ByRef F() As BoundExpression, ByRef D As DeclarationBinder.BindingDiagnostic, ByVal Node As Long, ByVal Target As Long, ByVal ValueNode As Long) As Boolean
    On Error GoTo Failed
    If F(ValueNode - 1).ArrayRank <> 0 Then BindReferenceAssignment = Reject(N, M, A, F, D, DeclarationBinder.InvalidUse, IncompatibleAssignment, Node): Exit Function
    If N(Node - 1).Kind <> SourceParser.AssignmentNode Or N(Node - 1).Value <> SyntaxTokens.KwSet Then BindReferenceAssignment = Reject(N, M, A, F, D, DeclarationBinder.InvalidUse, IncompatibleAssignment, Node): Exit Function
    If F(Target - 1).TypeCode = SyntaxTokens.KwVariant Then
        If F(ValueNode - 1).TypeCode <> SyntaxTokens.KwObject And F(ValueNode - 1).TypeCode <> SyntaxTokens.KwVariant Then BindReferenceAssignment = Reject(N, M, A, F, D, DeclarationBinder.InvalidUse, IncompatibleAssignment, Node): Exit Function
    ElseIf F(Target - 1).TypeCode = SyntaxTokens.KwObject Then
        If F(ValueNode - 1).TypeCode <> SyntaxTokens.KwVariant Then
            If Not ReferenceAssignable(F, ValueNode, F(Target - 1).TypeSymbol) Then BindReferenceAssignment = Reject(N, M, A, F, D, DeclarationBinder.InvalidUse, IncompatibleAssignment, Node): Exit Function
        End If
    Else
        BindReferenceAssignment = Reject(N, M, A, F, D, DeclarationBinder.InvalidUse, IncompatibleAssignment, Node): Exit Function
    End If
    If Node <> Target Then CopyValue F, Node, Target
    F(Node - 1).ConstantKnown = False
    F(ValueNode - 1).ConvertedType = F(Target - 1).TypeCode
    F(ValueNode - 1).ConvertedTypeSymbol = F(Target - 1).TypeSymbol
    F(ValueNode - 1).ReferenceAssignment = True
    BindReferenceAssignment = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Converts a bound scalar assignment and retains its checked constant value.
Private Function BindScalarAssignment(ByRef N() As SourceParser.SyntaxNode, ByRef M() As ProjectSyntax.ParsedModule, ByRef A() As DeclarationBinder.BoundSymbol, ByRef F() As BoundExpression, ByRef X() As Byte, ByRef S As ExpressionState, ByRef D As DeclarationBinder.BindingDiagnostic, ByVal Node As Long, ByVal Target As Long, ByVal ValueNode As Long) As Boolean
    Dim Value As LongLong
    Dim Reason As Long
    On Error GoTo Failed
    If ConvertValue(N, M, A, F, X, S, D, ValueNode, F(Target - 1).TypeCode) = False Then Exit Function
    F(Node - 1).TypeCode = F(Target - 1).TypeCode
    F(Node - 1).SymbolIndex = F(Target - 1).SymbolIndex
    ' The value of a text given to a number is not known here; see ConvertValue.
    If F(ValueNode - 1).TypeCode = SyntaxTokens.KwString And F(Target - 1).TypeCode <> SyntaxTokens.KwString Then BindScalarAssignment = True: Exit Function
    If F(ValueNode - 1).ConstantKnown And F(Target - 1).TypeCode <> SyntaxTokens.KwVariant Then
        If F(Target - 1).TypeCode = SyntaxTokens.KwString Then
            If Not AsText(F, X, S, ValueNode, F(Node - 1).ConstantTextStart, F(Node - 1).ConstantTextLength) Then BindScalarAssignment = Reject(N, M, A, F, D, DeclarationBinder.OutOfStorage, WorkingStorage, Node): Exit Function
        Else
            If ConstantValues.TryConvert(F(ValueNode - 1).ConstantValue, F(ValueNode - 1).TypeCode, F(Target - 1).TypeCode, Value, Reason) = False Then BindScalarAssignment = Reject(N, M, A, F, D, DeclarationBinder.InvalidConstant, ConstantNotConvertible, Node): Exit Function
        End If
        F(Node - 1).ConstantKnown = True
        F(Node - 1).ConstantValue = Value
    End If
    BindScalarAssignment = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Applies assignment conversions after both expressions have been bound in order.
Private Function BindAssignedValue(ByRef N() As SourceParser.SyntaxNode, ByRef M() As ProjectSyntax.ParsedModule, ByRef A() As DeclarationBinder.BoundSymbol, ByRef F() As BoundExpression, ByRef X() As Byte, ByRef S As ExpressionState, ByRef D As DeclarationBinder.BindingDiagnostic, ByVal Node As Long, ByVal Target As Long, ByVal ValueNode As Long) As Boolean
    On Error GoTo Failed
    If F(Target - 1).ArrayRank = 0 And (F(Target - 1).TypeCode = SyntaxTokens.KwObject Or F(ValueNode - 1).TypeCode = SyntaxTokens.KwObject Or N(Node - 1).Value = SyntaxTokens.KwSet) Then
        BindAssignedValue = BindReferenceAssignment(N, M, A, F, D, Node, Target, ValueNode): Exit Function
    End If
    If N(Node - 1).Kind = SourceParser.AssignmentNode And N(Node - 1).Value = SyntaxTokens.KwSet Then BindAssignedValue = Reject(N, M, A, F, D, DeclarationBinder.InvalidUse, IncompatibleAssignment, Node): Exit Function
    If F(Target - 1).ArrayRank = 0 And F(ValueNode - 1).ArrayRank = 0 Then
        If F(Target - 1).TypeCode = SyntaxTokens.KwVariant And ManagedLayouts.IsRecordValue(F(ValueNode - 1).TypeCode, F(ValueNode - 1).TypeSymbol) Then
            If Not ConvertValue(N, M, A, F, X, S, D, ValueNode, SyntaxTokens.KwVariant) Then Exit Function
            If Node <> Target Then CopyValue F, Node, Target
            F(Node - 1).ConstantKnown = False
            BindAssignedValue = True: Exit Function
        ElseIf ManagedLayouts.IsRecordValue(F(Target - 1).TypeCode, F(Target - 1).TypeSymbol) And F(ValueNode - 1).TypeCode = SyntaxTokens.KwVariant Then
            F(ValueNode - 1).ConvertedType = 0
            If Node <> Target Then CopyValue F, Node, Target
            F(Node - 1).ConstantKnown = False
            BindAssignedValue = True: Exit Function
        End If
    End If
    If Aggregate(F, Target) Or Aggregate(F, ValueNode) Then
        If F(Target - 1).TypeCode <> F(ValueNode - 1).TypeCode Or F(Target - 1).TypeSymbol <> F(ValueNode - 1).TypeSymbol Or F(Target - 1).ArrayRank <> F(ValueNode - 1).ArrayRank Then BindAssignedValue = Reject(N, M, A, F, D, DeclarationBinder.InvalidUse, IncompatibleAssignment, Node): Exit Function
        If Node <> Target Then CopyValue F, Node, Target
        F(Node - 1).ConstantKnown = False
        F(ValueNode - 1).ConvertedType = F(Target - 1).TypeCode
    Else
        If Not BindScalarAssignment(N, M, A, F, X, S, D, Node, Target, ValueNode) Then Exit Function
    End If
    BindAssignedValue = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Binds the first assignment to a hidden variable: the tested value of a Select Case or the object of a With.
' The variable takes the type of the value, so the value is bound first and stored unconverted.
' A With holds an object of a known class. A Type value would have to be held by reference and an
' Object or Variant needs late binding; neither is supported yet.
Private Function BindHeldValue(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SourceParser.SyntaxNode, ByRef M() As ProjectSyntax.ParsedModule, ByRef C As ProjectSyntax.ProjectCounts, ByRef P() As Byte, ByRef A() As DeclarationBinder.BoundSymbol, ByRef F() As BoundExpression, ByRef H() As Long, ByRef L() As Long, ByRef U() As Long, ByRef K() As Long, ByRef X() As Byte, ByRef S As ExpressionState, ByRef D As DeclarationBinder.BindingDiagnostic, ByVal Node As Long, ByVal Target As Long, ByVal ValueNode As Long) As Boolean
    Dim Declaration As Long
    Dim Symbol As Long
    Dim TypeCode As Long
    On Error GoTo Failed
    If Not BindExpression(B, T, N, M, C, P, A, F, H, L, U, K, X, S, D, ValueNode, 0, 0) Then Exit Function
    TypeCode = F(ValueNode - 1).TypeCode
    Declaration = Target - N(Target - 1).Value
    If N(Declaration - 1).Value = SourceParser.WithObject Then
        If F(ValueNode - 1).ArrayRank <> 0 Or (TypeCode <> SyntaxTokens.KwObject And TypeCode <> SyntaxTokens.KwVariant And Not ManagedLayouts.IsRecordValue(TypeCode, F(ValueNode - 1).TypeSymbol)) Then
            BindHeldValue = Reject(N, M, A, F, D, DeclarationBinder.InvalidUse, WithOperandNotObject, ValueNode): Exit Function
        End If
        If TypeCode <> SyntaxTokens.KwObject Or F(ValueNode - 1).TypeSymbol = 0 Then
            BindHeldValue = Reject(N, M, A, F, D, DeclarationBinder.Unsupported, WithObjectType, ValueNode): Exit Function
        End If
    ElseIf TypeCode = 0 Or TypeCode = SyntaxTokens.KwObject Or F(ValueNode - 1).ArrayRank <> 0 Or F(ValueNode - 1).TypeSymbol <> 0 Then
        BindHeldValue = Reject(N, M, A, F, D, DeclarationBinder.Unsupported, SelectValueType, ValueNode): Exit Function
    End If
    Symbol = F(Declaration - 1).SymbolIndex
    A(Symbol - 1).TypeCode = TypeCode
    A(Symbol - 1).TypeSymbol = F(ValueNode - 1).TypeSymbol
    F(Declaration - 1).TypeCode = TypeCode
    F(Declaration - 1).TypeSymbol = F(ValueNode - 1).TypeSymbol
    If Not ResolveReference(B, T, N, M, C, P, A, F, H, L, U, K, X, S, D, Target, True) Then Exit Function
    BindHeldValue = BindAssignedValue(N, M, A, F, X, S, D, Node, Target, ValueNode)
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Binds the statement that stores the default value of an Optional parameter. The value must be a
' constant, as for a Const: it may use earlier constants of its module and no name of the procedure.
' Nothing is the one default that is not a constant; it is stored with Set.
Private Function BindDefaultValue(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SourceParser.SyntaxNode, ByRef M() As ProjectSyntax.ParsedModule, ByRef C As ProjectSyntax.ProjectCounts, ByRef P() As Byte, ByRef A() As DeclarationBinder.BoundSymbol, ByRef F() As BoundExpression, ByRef H() As Long, ByRef L() As Long, ByRef U() As Long, ByRef K() As Long, ByRef X() As Byte, ByRef S As ExpressionState, ByRef D As DeclarationBinder.BindingDiagnostic, ByVal Node As Long, ByVal Target As Long, ByVal ValueNode As Long) As Boolean
    Dim Parameter As Long
    Dim Bound As Boolean
    Dim Value As LongLong
    On Error GoTo Failed
    Parameter = F(Target - N(Target - 1).Value - 1).SymbolIndex
    If Not ResolveReference(B, T, N, M, C, P, A, F, H, L, U, K, X, S, D, Target, True) Then Exit Function
    If N(ValueNode - 1).Kind = SourceParser.ValuelessNode And F(Target - 1).TypeCode <> SyntaxTokens.KwVariant Then
        ' Empty and Null are defaults of a Variant only.
        BindDefaultValue = Reject(N, M, A, F, D, DeclarationBinder.InvalidConstant, ConstantNotConvertible, Node): Exit Function
    ElseIf N(ValueNode - 1).Kind = SourceParser.NothingNode Or N(ValueNode - 1).Kind = SourceParser.ValuelessNode Then
        If Not BindExpression(B, T, N, M, C, P, A, F, H, L, U, K, X, S, D, ValueNode, 0, F(Target - 1).TypeCode) Then Exit Function
    Else
        S.ModuleNamesOnly = True
        Bound = BindExpression(B, T, N, M, C, P, A, F, H, L, U, K, X, S, D, ValueNode, Parameter, F(Target - 1).TypeCode)
        S.ModuleNamesOnly = False
        If Not Bound Then Exit Function
        If Not F(ValueNode - 1).ConstantKnown Then BindDefaultValue = Reject(N, M, A, F, D, DeclarationBinder.InvalidConstant, InitializerNotConstant, ValueNode): Exit Function
        ' A text as the default of a number must be a number, as for a Const. Its value is still
        ' read when the default is stored, like any text given to a number.
        If F(ValueNode - 1).TypeCode = SyntaxTokens.KwString And F(Target - 1).TypeCode <> SyntaxTokens.KwString And F(Target - 1).TypeCode <> SyntaxTokens.KwVariant Then
            If Not ConstantValues.TryTextValue(X, F(ValueNode - 1).ConstantTextStart, F(ValueNode - 1).ConstantTextLength, F(Target - 1).TypeCode, Value) Then BindDefaultValue = Reject(N, M, A, F, D, DeclarationBinder.InvalidConstant, ConstantNotConvertible, Node): Exit Function
        End If
    End If
    BindDefaultValue = BindAssignedValue(N, M, A, F, X, S, D, Node, Target, ValueNode)
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Refuses an Optional parameter of a kind VB6 does not allow: an array or a Type value.
Private Function CheckOptionalParameter(ByRef N() As SourceParser.SyntaxNode, ByRef M() As ProjectSyntax.ParsedModule, ByRef A() As DeclarationBinder.BoundSymbol, ByRef F() As BoundExpression, ByRef D As DeclarationBinder.BindingDiagnostic, ByVal Symbol As Long) As Boolean
    Dim Node As Long
    On Error GoTo Failed
    Node = A(Symbol - 1).DeclarationNode
    If N(Node - 1).Value = SourceParser.OptionalParameter Then
        If A(Symbol - 1).ArrayRank <> 0 Or ManagedLayouts.IsRecordValue(A(Symbol - 1).TypeCode, A(Symbol - 1).TypeSymbol) Then CheckOptionalParameter = Reject(N, M, A, F, D, DeclarationBinder.InvalidUse, InvalidOptionalType, Node): Exit Function
    End If
    CheckOptionalParameter = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Binds an assignment to a property as a call of its Property Let, or of its Property Set when Set is
' written: the arguments written at the property, then the assigned value. The assignment node
' carries the call; the target was resolved to one of the procedures of the property.
Private Function BindPropertyStore(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SourceParser.SyntaxNode, ByRef M() As ProjectSyntax.ParsedModule, ByRef C As ProjectSyntax.ProjectCounts, ByRef P() As Byte, ByRef A() As DeclarationBinder.BoundSymbol, ByRef F() As BoundExpression, ByRef H() As Long, ByRef L() As Long, ByRef U() As Long, ByRef K() As Long, ByRef X() As Byte, ByRef S As ExpressionState, ByRef D As DeclarationBinder.BindingDiagnostic, ByVal Node As Long, ByVal Target As Long) As Boolean
    Dim Callee As Long
    Dim Found As Long
    Dim Accessor As Long
    Dim Other As Long
    Dim Region As Long
    Dim Receiver As Long
    On Error GoTo Failed
    Callee = Target
    If N(Target - 1).Kind = SourceParser.CallNode Then Callee = N(Target - 1).FirstChild
    Found = F(Target - 1).SymbolIndex
    Region = DeclarationBinder.PropertyLetRegion
    Other = DeclarationBinder.PropertySetRegion
    If N(Node - 1).Value = SyntaxTokens.KwSet Then
        Region = DeclarationBinder.PropertySetRegion
        Other = DeclarationBinder.PropertyLetRegion
    End If
    Accessor = DeclarationBinder.FindSymbol(B, T, C.TokenCount, A, H, L, S.Lookup, A(Found - 1).ScopeSymbol, Region, A(Found - 1).NameToken, A(Found - 1).LookupDomain)
    If Accessor = 0 Then Other = DeclarationBinder.FindSymbol(B, T, C.TokenCount, A, H, L, S.Lookup, A(Found - 1).ScopeSymbol, Other, A(Found - 1).NameToken, A(Found - 1).LookupDomain)
    If S.Lookup.CancelledObserved Then BindPropertyStore = Reject(N, M, A, F, D, SourceScanner.Cancelled, 0, Node): Exit Function
    If S.Lookup.Work >= 4000000 Then BindPropertyStore = Reject(N, M, A, F, D, DeclarationBinder.LimitExceeded, LookupWorkLimit, Node): Exit Function
    If Accessor = 0 Then
        ' A property with only a Property Get cannot be assigned; one with the other of Let and Set is misused.
        If Other = 0 Then BindPropertyStore = Reject(N, M, A, F, D, DeclarationBinder.InvalidUse, TargetNotWritable, Target): Exit Function
        BindPropertyStore = Reject(N, M, A, F, D, DeclarationBinder.InvalidUse, InvalidPropertyUse, Target): Exit Function
    End If
    If A(Accessor - 1).Visibility = SyntaxTokens.KwPrivate And A(Accessor - 1).ModuleIndex <> ModuleOf(A, F, Node) Then BindPropertyStore = Reject(N, M, A, F, D, DeclarationBinder.UnknownName, MemberNotVisible, Target): Exit Function
    If M(A(Accessor - 1).ModuleIndex).LookupDomain <> M(ModuleOf(A, F, Node)).LookupDomain And A(Accessor - 1).Visibility <> SyntaxTokens.KwPublic Then BindPropertyStore = Reject(N, M, A, F, D, DeclarationBinder.UnknownName, MemberNotVisible, Target): Exit Function
    Receiver = F(Callee - 1).InstanceReceiver
    SymbolValue A, F, S, Callee, Accessor
    F(Callee - 1).InstanceReceiver = Receiver
    If Callee <> Target Then F(Target - 1).SymbolIndex = 0
    SymbolValue A, F, S, Node, Accessor
    F(Node - 1).InstanceReceiver = Receiver
    BindPropertyStore = BindArguments(B, T, N, M, C, P, A, F, H, L, U, K, X, S, D, Node, A(Accessor - 1).FirstParameter, A(Accessor - 1).ParameterCount, 0)
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' The first parameter at or after Parameter that was written in the source: the hidden parameter that
' follows an Optional one is passed over.
Private Function WrittenParameter(ByRef N() As SourceParser.SyntaxNode, ByRef A() As DeclarationBinder.BoundSymbol, ByVal Parameter As Long) As Long
    On Error GoTo Failed
    Do While Parameter <> 0
        If N(A(Parameter - 1).DeclarationNode - 1).Value <> SourceParser.GivenFlag Then Exit Do
        Parameter = A(Parameter - 1).NextParameter
    Loop
    WrittenParameter = Parameter
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Checks the parameters of a Property Let or Property Set as VB6 does. The last one takes the assigned
' value: it must be there, may not be Optional, and for a Property Set is an object or a Variant. The
' parameters before it must be those of the Property Get of the same name, with the same types,
' passing modes and names, and the value of a Property Let has the type the Property Get returns.
Private Function CheckPropertyProcedure(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SourceParser.SyntaxNode, ByRef M() As ProjectSyntax.ParsedModule, ByRef C As ProjectSyntax.ProjectCounts, ByRef A() As DeclarationBinder.BoundSymbol, ByRef F() As BoundExpression, ByRef H() As Long, ByRef L() As Long, ByRef S As ExpressionState, ByRef D As DeclarationBinder.BindingDiagnostic, ByVal Symbol As Long) As Boolean
    Dim Accessor As Long
    Dim Node As Long
    Dim Parameter As Long
    Dim Last As Long
    Dim Getter As Long
    Dim Other As Long
    Dim Same As Boolean
    On Error GoTo Failed
    Accessor = DeclarationBinder.PropertyAccessor(N, A, Symbol)
    If Accessor <> SourceParser.PropertyLet And Accessor <> SourceParser.PropertySet Then CheckPropertyProcedure = True: Exit Function
    Node = A(Symbol - 1).DeclarationNode
    Parameter = WrittenParameter(N, A, A(Symbol - 1).FirstParameter)
    Do While Parameter <> 0
        Last = Parameter
        Parameter = WrittenParameter(N, A, A(Parameter - 1).NextParameter)
    Loop
    If Last = 0 Then CheckPropertyProcedure = Reject(N, M, A, F, D, DeclarationBinder.InvalidUse, PropertyWithoutValue, Node): Exit Function
    If N(A(Last - 1).DeclarationNode - 1).Value = SourceParser.OptionalParameter Then CheckPropertyProcedure = Reject(N, M, A, F, D, DeclarationBinder.InvalidUse, PropertyWithoutValue, A(Last - 1).DeclarationNode): Exit Function
    If Accessor = SourceParser.PropertySet Then
        If A(Last - 1).ArrayRank <> 0 Or (A(Last - 1).TypeCode <> SyntaxTokens.KwObject And A(Last - 1).TypeCode <> SyntaxTokens.KwVariant) Then CheckPropertyProcedure = Reject(N, M, A, F, D, DeclarationBinder.InvalidUse, PropertyMismatch, A(Last - 1).DeclarationNode): Exit Function
    End If
    Getter = DeclarationBinder.FindSymbol(B, T, C.TokenCount, A, H, L, S.Lookup, A(Symbol - 1).ScopeSymbol, DeclarationBinder.ValueRegion, A(Symbol - 1).NameToken, A(Symbol - 1).LookupDomain)
    If Getter <> 0 Then
        Other = WrittenParameter(N, A, A(Getter - 1).FirstParameter)
        Parameter = WrittenParameter(N, A, A(Symbol - 1).FirstParameter)
        Same = True
        Do While Parameter <> Last And Same
            If Not DeclarationBinder.ContinueBinding(S.Lookup) Then CheckPropertyProcedure = Reject(N, M, A, F, D, SourceScanner.Cancelled, 0, Node): Exit Function
            If Other = 0 Then
                Same = False
            Else
                If A(Parameter - 1).TypeCode <> A(Other - 1).TypeCode Or A(Parameter - 1).TypeSymbol <> A(Other - 1).TypeSymbol Or A(Parameter - 1).ArrayRank <> A(Other - 1).ArrayRank Or A(Parameter - 1).PassingMode <> A(Other - 1).PassingMode Then Same = False
                If DeclarationBinder.FindSymbol(B, T, C.TokenCount, A, H, L, S.Lookup, Symbol, DeclarationBinder.ValueRegion, A(Other - 1).NameToken, A(Symbol - 1).LookupDomain) <> Parameter Then Same = False
                Parameter = WrittenParameter(N, A, A(Parameter - 1).NextParameter)
                Other = WrittenParameter(N, A, A(Other - 1).NextParameter)
            End If
        Loop
        If Other <> 0 Then Same = False
        If Accessor = SourceParser.PropertyLet Then
            If A(Last - 1).TypeCode <> A(Getter - 1).TypeCode Or A(Last - 1).TypeSymbol <> A(Getter - 1).TypeSymbol Or A(Last - 1).ArrayRank <> A(Getter - 1).ArrayRank Then Same = False
        End If
        If Not Same Then CheckPropertyProcedure = Reject(N, M, A, F, D, DeclarationBinder.InvalidUse, PropertyMismatch, Node): Exit Function
    End If
    If S.Lookup.CancelledObserved Then CheckPropertyProcedure = Reject(N, M, A, F, D, SourceScanner.Cancelled, 0, Node): Exit Function
    If S.Lookup.Work >= 4000000 Then CheckPropertyProcedure = Reject(N, M, A, F, D, DeclarationBinder.LimitExceeded, LookupWorkLimit, Node): Exit Function
    CheckPropertyProcedure = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Checks destination identity and retains converted constant facts without making mutable storage constant.
Private Function BindAssignment(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SourceParser.SyntaxNode, ByRef M() As ProjectSyntax.ParsedModule, ByRef C As ProjectSyntax.ProjectCounts, ByRef P() As Byte, ByRef A() As DeclarationBinder.BoundSymbol, ByRef F() As BoundExpression, ByRef H() As Long, ByRef L() As Long, ByRef U() As Long, ByRef K() As Long, ByRef X() As Byte, ByRef S As ExpressionState, ByRef D As DeclarationBinder.BindingDiagnostic, ByVal Node As Long) As Boolean
    Dim Target As Long
    Dim ValueNode As Long
    On Error GoTo Failed
    Target = N(Node - 1).FirstChild
    ValueNode = N(Target - 1).NextSibling
    If N(Target - 1).Kind = SourceParser.NameNode And N(Target - 1).Value <> 0 Then
        ' A hidden variable has no type until its first assignment gives it one.
        If F(Target - N(Target - 1).Value - 1).TypeCode = 0 Then
            BindAssignment = BindHeldValue(B, T, N, M, C, P, A, F, H, L, U, K, X, S, D, Node, Target, ValueNode)
            Exit Function
        End If
        If N(Node - 1).Modifier = SourceParser.StoresDefault Then
            BindAssignment = BindDefaultValue(B, T, N, M, C, P, A, F, H, L, U, K, X, S, D, Node, Target, ValueNode)
            Exit Function
        End If
    End If
    If N(Target - 1).Kind = SourceParser.CallNode Then
        If BindCall(B, T, N, M, C, P, A, F, H, L, U, K, X, S, D, Target, True) = False Then Exit Function
    Else
        If ResolveReference(B, T, N, M, C, P, A, F, H, L, U, K, X, S, D, Target, True) = False Then Exit Function
    End If
    If DeclarationBinder.PropertyAccessor(N, A, F(Target - 1).SymbolIndex) <> 0 Then
        BindAssignment = BindPropertyStore(B, T, N, M, C, P, A, F, H, L, U, K, X, S, D, Node, Target)
        Exit Function
    End If
    If F(Target - 1).Writable = False Then BindAssignment = Reject(N, M, A, F, D, DeclarationBinder.InvalidUse, TargetNotWritable, Target): Exit Function
    If BindExpression(B, T, N, M, C, P, A, F, H, L, U, K, X, S, D, ValueNode, 0, F(Target - 1).TypeCode) = False Then Exit Function
    BindAssignment = BindAssignedValue(N, M, A, F, X, S, D, Node, Target, ValueNode)
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Finds the type written after As on a statement, as the type of a declaration is found.
Private Function WrittenType(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SourceParser.SyntaxNode, ByRef M() As ProjectSyntax.ParsedModule, ByRef C As ProjectSyntax.ProjectCounts, ByRef P() As Byte, ByRef A() As DeclarationBinder.BoundSymbol, ByRef F() As BoundExpression, ByRef H() As Long, ByRef L() As Long, ByRef U() As Long, ByRef S As ExpressionState, ByRef D As DeclarationBinder.BindingDiagnostic, ByVal Node As Long, ByRef TypeCode As Long, ByRef TypeSymbol As Long) As Boolean
    Dim Code As Long
    Dim Symbol As Long
    On Error GoTo Failed
    TypeCode = 0
    TypeSymbol = 0
    Code = SyntaxTokens.DeclaredTypeCode(B, T, N(Node - 1).TypeFirstToken, C.TokenCount)
    If ConstantValues.IsNumeric(Code) Or Code = SyntaxTokens.KwBoolean Or Code = SyntaxTokens.KwString Or Code = SyntaxTokens.KwVariant Or Code = SyntaxTokens.KwObject Then
        TypeCode = Code
        WrittenType = True
        Exit Function
    End If
    Symbol = DeclarationBinder.ResolveTypeNode(B, T, N, C, P, A, H, L, U, S.Lookup, D, Node, ModuleOf(A, F, Node), A(F(Node - 1).ScopeSymbol - 1).LookupDomain)
    If Symbol = 0 Then
        If D.ModuleIndex >= 0 Then D.ByteOffset = D.ByteOffset - M(D.ModuleIndex).ByteBase
        Exit Function
    End If
    If A(Symbol - 1).Kind = SourceParser.EnumNode Then
        TypeCode = SyntaxTokens.KwLong
    Else
        TypeSymbol = Symbol
        If A(Symbol - 1).Kind = SourceParser.ClassNode Then TypeCode = SyntaxTokens.KwObject
    End If
    WrittenType = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Binds ReDim or Erase of one array. As in VB6 the name must be an array, ReDim needs one whose size
' was not given where it was declared, a type written after ReDim must be the type of the elements,
' and each bound is a Long.
Private Function BindArrayStatement(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SourceParser.SyntaxNode, ByRef M() As ProjectSyntax.ParsedModule, ByRef C As ProjectSyntax.ProjectCounts, ByRef P() As Byte, ByRef A() As DeclarationBinder.BoundSymbol, ByRef F() As BoundExpression, ByRef H() As Long, ByRef L() As Long, ByRef U() As Long, ByRef K() As Long, ByRef X() As Byte, ByRef S As ExpressionState, ByRef D As DeclarationBinder.BindingDiagnostic, ByVal Node As Long) As Boolean
    Dim Target As Long
    Dim Bound As Long
    Dim Symbol As Long
    Dim Sized As Boolean
    Dim TypeCode As Long
    Dim TypeSymbol As Long
    On Error GoTo Failed
    Target = N(Node - 1).FirstChild
    If Not ResolveReference(B, T, N, M, C, P, A, F, H, L, U, K, X, S, D, Target, True) Then Exit Function
    Symbol = F(Target - 1).SymbolIndex
    If Symbol = 0 Or F(Target - 1).ArrayRank <> 1 Or Not F(Target - 1).Writable Then BindArrayStatement = Reject(N, M, A, F, D, DeclarationBinder.InvalidUse, ExpectedArray, Target): Exit Function
    Sized = F(A(Symbol - 1).DeclarationNode - 1).HasBounds
    If N(Node - 1).Kind = SourceParser.EraseNode Then
        ' An array declared with a size is emptied by its declaration, which only a variable named directly has.
        ' An array cannot be a member yet, so nothing else reaches this.
        If Sized And F(Target - 1).AccessKind <> 0 Then BindArrayStatement = Reject(N, M, A, F, D, DeclarationBinder.Unsupported, ArrayField, Target): Exit Function
        BindArrayStatement = True
        Exit Function
    End If
    If Sized Then BindArrayStatement = Reject(N, M, A, F, D, DeclarationBinder.InvalidUse, ArrayAlreadyDimensioned, Target): Exit Function
    If N(Node - 1).TypeFirstToken >= 0 Then
        If Not WrittenType(B, T, N, M, C, P, A, F, H, L, U, S, D, Node, TypeCode, TypeSymbol) Then Exit Function
        If TypeCode <> F(Target - 1).TypeCode Or TypeSymbol <> F(Target - 1).TypeSymbol Then BindArrayStatement = Reject(N, M, A, F, D, DeclarationBinder.InvalidUse, ElementTypeChanged, Node): Exit Function
    End If
    Bound = N(N(Target - 1).NextSibling - 1).FirstChild
    Do While Bound <> 0
        If Not DeclarationBinder.ContinueBinding(S.Lookup) Then BindArrayStatement = Reject(N, M, A, F, D, SourceScanner.Cancelled, 0, Node): Exit Function
        If Not BindExpression(B, T, N, M, C, P, A, F, H, L, U, K, X, S, D, Bound, 0, SyntaxTokens.KwLong) Then Exit Function
        If Not ConvertValue(N, M, A, F, X, S, D, Bound, SyntaxTokens.KwLong) Then Exit Function
        Bound = N(Bound - 1).NextSibling
    Loop
    BindArrayStatement = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Resolves branches in the containing procedure's separate label namespace.
Private Function BindBranch(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SourceParser.SyntaxNode, ByRef M() As ProjectSyntax.ParsedModule, ByRef C As ProjectSyntax.ProjectCounts, ByRef A() As DeclarationBinder.BoundSymbol, ByRef F() As BoundExpression, ByRef H() As Long, ByRef L() As Long, ByRef S As ExpressionState, ByRef D As DeclarationBinder.BindingDiagnostic, ByVal Node As Long) As Boolean
    Dim Symbol As Long
    On Error GoTo Failed
    If N(Node - 1).Kind = SourceParser.OnErrorNode And N(Node - 1).Value <> 2 Then BindBranch = True: Exit Function
    Symbol = DeclarationBinder.FindSymbol(B, T, C.TokenCount, A, H, L, S.Lookup, F(Node - 1).ScopeSymbol, DeclarationBinder.LabelRegion, N(Node - 1).NameToken, M(ModuleOf(A, F, Node)).LookupDomain)
    If S.Lookup.CancelledObserved Then BindBranch = Reject(N, M, A, F, D, SourceScanner.Cancelled, 0, Node): Exit Function
    If S.Lookup.Work >= 4000000 Then BindBranch = Reject(N, M, A, F, D, DeclarationBinder.LimitExceeded, LookupWorkLimit, Node): Exit Function
    If Symbol = 0 Then BindBranch = Reject(N, M, A, F, D, DeclarationBinder.UnknownLabel, LabelNotFound, Node): Exit Function
    F(Node - 1).SymbolIndex = Symbol
    BindBranch = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Validates declaration bounds independently of later shape-proof invalidation.
Private Function BindBounds(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SourceParser.SyntaxNode, ByRef M() As ProjectSyntax.ParsedModule, ByRef C As ProjectSyntax.ProjectCounts, ByRef P() As Byte, ByRef A() As DeclarationBinder.BoundSymbol, ByRef F() As BoundExpression, ByRef H() As Long, ByRef L() As Long, ByRef U() As Long, ByRef K() As Long, ByRef X() As Byte, ByRef S As ExpressionState, ByRef D As DeclarationBinder.BindingDiagnostic, ByVal Symbol As Long) As Boolean
    Dim Node As Long
    Dim Shape As Long
    Dim LowerNode As Long
    Dim UpperNode As Long
    Dim Lower As LongLong
    Dim Upper As LongLong
    Dim Difference As LongLong
    Dim TypeCode As Long
    Dim Reason As Long
    On Error GoTo Failed
    Node = A(Symbol - 1).DeclarationNode
    Shape = N(Node - 1).FirstChild
    If Shape = 0 Then BindBounds = True: Exit Function
    If N(Shape - 1).Kind <> SourceParser.ArrayShapeNode Or N(Shape - 1).Value = 2 Then BindBounds = True: Exit Function
    LowerNode = N(Shape - 1).FirstChild
    UpperNode = N(LowerNode - 1).NextSibling
    If BindExpression(B, T, N, M, C, P, A, F, H, L, U, K, X, S, D, LowerNode, Symbol, SyntaxTokens.KwLongLong) = False Then Exit Function
    If BindExpression(B, T, N, M, C, P, A, F, H, L, U, K, X, S, D, UpperNode, Symbol, SyntaxTokens.KwLongLong) = False Then Exit Function
    If F(LowerNode - 1).ConstantKnown = False Or F(UpperNode - 1).ConstantKnown = False Then BindBounds = Reject(N, M, A, F, D, DeclarationBinder.InvalidConstant, BoundsNotConstant, Node): Exit Function
    If ConvertValue(N, M, A, F, X, S, D, LowerNode, SyntaxTokens.KwLongLong) = False Then Exit Function
    If ConvertValue(N, M, A, F, X, S, D, UpperNode, SyntaxTokens.KwLongLong) = False Then Exit Function
    If ConstantValues.TryConvert(F(LowerNode - 1).ConstantValue, F(LowerNode - 1).TypeCode, SyntaxTokens.KwLongLong, Lower, Reason) = False Then BindBounds = Reject(N, M, A, F, D, DeclarationBinder.InvalidConstant, ConstantNotConvertible, Node): Exit Function
    If ConstantValues.TryConvert(F(UpperNode - 1).ConstantValue, F(UpperNode - 1).TypeCode, SyntaxTokens.KwLongLong, Upper, Reason) = False Then BindBounds = Reject(N, M, A, F, D, DeclarationBinder.InvalidConstant, ConstantNotConvertible, Node): Exit Function
    If Lower > Upper Then BindBounds = Reject(N, M, A, F, D, DeclarationBinder.InvalidConstant, BoundsReversed, Node): Exit Function
    If ConstantValues.TryBinary(SyntaxTokens.SymMinus, Upper, SyntaxTokens.KwLongLong, Lower, SyntaxTokens.KwLongLong, Difference, TypeCode, Reason) = False Then BindBounds = Reject(N, M, A, F, D, DeclarationBinder.LimitExceeded, ArrayTooLarge, Node): Exit Function
    If Difference >= 1048576 Then BindBounds = Reject(N, M, A, F, D, DeclarationBinder.LimitExceeded, ArrayTooLarge, Node): Exit Function
    F(Node - 1).HasBounds = True
    F(Node - 1).LowerBound = Lower
    F(Node - 1).UpperBound = Upper
    F(Shape - 1).HasBounds = True
    F(Shape - 1).LowerBound = Lower
    F(Shape - 1).UpperBound = Upper
    BindBounds = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Determines shape effects before ordinary expression binding, avoiding statement-order-dependent proofs.
Private Function ShapeEffects(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SourceParser.SyntaxNode, ByRef M() As ProjectSyntax.ParsedModule, ByRef C As ProjectSyntax.ProjectCounts, ByRef P() As Byte, ByRef A() As DeclarationBinder.BoundSymbol, ByRef F() As BoundExpression, ByRef H() As Long, ByRef L() As Long, ByRef U() As Long, ByRef K() As Long, ByRef X() As Byte, ByRef S As ExpressionState, ByRef D As DeclarationBinder.BindingDiagnostic) As Boolean
    Dim Node As Long
    Node = 1
    Dim Target As Long
    Dim Changed As Boolean
    On Error GoTo Failed
    S.ShapeMayChange = True
    Do While Node <= C.NodeCount
        If Not DeclarationBinder.ContinueBinding(S.Lookup) Then ShapeEffects = Reject(N, M, A, F, D, SourceScanner.Cancelled, 0, Node): Exit Function
        If N(Node - 1).IsIntrinsic Or N(Node - 1).Kind = SourceParser.ResizeNode Or N(Node - 1).Kind = SourceParser.EraseNode Then Changed = True: Exit Do
        Node = Node + 1
    Loop
    Node = 1
    If Changed = False Then
        Do While Node <= C.NodeCount
            If Not DeclarationBinder.ContinueBinding(S.Lookup) Then ShapeEffects = Reject(N, M, A, F, D, SourceScanner.Cancelled, 0, Node): Exit Function
            If N(Node - 1).Kind = SourceParser.AssignmentNode Then
                Target = N(Node - 1).FirstChild
                If N(Target - 1).Kind = SourceParser.NameNode Or N(Target - 1).Kind = SourceParser.MemberNode Then
                    If ResolveReference(B, T, N, M, C, P, A, F, H, L, U, K, X, S, D, Target, True) = False Then Exit Function
                    If F(Target - 1).ArrayRank <> 0 Then Changed = True: Exit Do
                End If
            End If
            Node = Node + 1
        Loop
    End If
    S.ShapeMayChange = Changed
    ShapeEffects = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Stable record paths retain their receiver identity without evaluating array-element aliases.
Private Function StableLoopVariable(ByRef N() As SourceParser.SyntaxNode, ByRef F() As BoundExpression, ByVal Node As Long) As Boolean
    Do While F(Node - 1).AccessKind = 1
        Node = N(Node - 1).FirstChild
    Loop
    StableLoopVariable = F(Node - 1).AccessKind = 0
End Function

Private Function SameLoopVariable(ByRef N() As SourceParser.SyntaxNode, ByRef F() As BoundExpression, ByVal LeftNode As Long, ByVal RightNode As Long) As Boolean
    Do
        If F(LeftNode - 1).AccessKind <> F(RightNode - 1).AccessKind Or F(LeftNode - 1).SymbolIndex <> F(RightNode - 1).SymbolIndex Then Exit Function
        If F(LeftNode - 1).AccessKind = 0 Then SameLoopVariable = True: Exit Function
        If F(LeftNode - 1).AccessKind <> 1 Then Exit Function
        LeftNode = N(LeftNode - 1).FirstChild
        RightNode = N(RightNode - 1).FirstChild
    Loop
End Function

' Resolves a counted-loop variable and converts each evaluated-once header operand.
Private Function BindFor(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SourceParser.SyntaxNode, ByRef M() As ProjectSyntax.ParsedModule, ByRef C As ProjectSyntax.ProjectCounts, ByRef P() As Byte, ByRef A() As DeclarationBinder.BoundSymbol, ByRef F() As BoundExpression, ByRef H() As Long, ByRef L() As Long, ByRef U() As Long, ByRef K() As Long, ByRef X() As Byte, ByRef S As ExpressionState, ByRef D As DeclarationBinder.BindingDiagnostic, ByVal Node As Long) As Boolean
    Dim Target As Long
    Dim Child As Long
    Dim Parent As Long
    Dim Other As Long
    On Error GoTo Failed
    Target = N(Node - 1).FirstChild
    If Not ResolveReference(B, T, N, M, C, P, A, F, H, L, U, K, X, S, D, Target, True) Then Exit Function
    If Not F(Target - 1).Writable Or Aggregate(F, Target) Then BindFor = Reject(N, M, A, F, D, DeclarationBinder.InvalidUse, InvalidLoopVariable, Target): Exit Function
    If N(Node - 1).Value = 2 Then
        If F(Target - 1).TypeCode <> SyntaxTokens.KwVariant Then BindFor = Reject(N, M, A, F, D, DeclarationBinder.InvalidUse, InvalidLoopVariable, Target): Exit Function
    Else
        If Not ConstantValues.IsNumeric(F(Target - 1).TypeCode) Then BindFor = Reject(N, M, A, F, D, DeclarationBinder.InvalidUse, InvalidLoopVariable, Target): Exit Function
    End If
    ' Stable scalar storage is admitted first; array-element aliases need retained ownership.
    If Not StableLoopVariable(N, F, Target) Then BindFor = Reject(N, M, A, F, D, DeclarationBinder.Unsupported, LoopVariableArrayElement, Target): Exit Function
    Parent = N(Node - 1).Parent
    Do While Parent <> 0
        If N(Parent - 1).Kind = SourceParser.SubNode Or N(Parent - 1).Kind = SourceParser.FunctionNode Then Exit Do
        If N(Parent - 1).Kind = SourceParser.ForNode Then
            Other = N(Parent - 1).FirstChild
            If SameLoopVariable(N, F, Other, Target) Then BindFor = Reject(N, M, A, F, D, DeclarationBinder.InvalidUse, LoopVariableInUse, Target): Exit Function
        End If
        Parent = N(Parent - 1).Parent
    Loop
    F(Node - 1).TypeCode = F(Target - 1).TypeCode
    Child = N(Target - 1).NextSibling
    If N(Node - 1).Value = 2 Then
        If Not BindExpression(B, T, N, M, C, P, A, F, H, L, U, K, X, S, D, Child, 0, 0) Then Exit Function
        If F(Child - 1).ArrayRank <> 1 Then BindFor = Reject(N, M, A, F, D, DeclarationBinder.InvalidUse, ForEachSourceNotArray, Child): Exit Function
        If F(Child - 1).TypeSymbol <> 0 And F(Child - 1).TypeCode <> SyntaxTokens.KwObject And Not ManagedLayouts.IsRecordValue(F(Child - 1).TypeCode, F(Child - 1).TypeSymbol) Then BindFor = Reject(N, M, A, F, D, DeclarationBinder.Unsupported, ForEachElementType, Child): Exit Function
        Child = N(Child - 1).NextSibling
    Else
        Do While N(Child - 1).Kind <> SourceParser.BodyNode
            If Not BindExpression(B, T, N, M, C, P, A, F, H, L, U, K, X, S, D, Child, 0, F(Target - 1).TypeCode) Then Exit Function
            If Not ConvertValue(N, M, A, F, X, S, D, Child, F(Target - 1).TypeCode) Then Exit Function
            Child = N(Child - 1).NextSibling
        Loop
    End If
    Child = N(Child - 1).NextSibling
    If Child <> 0 Then
        If Not ResolveReference(B, T, N, M, C, P, A, F, H, L, U, K, X, S, D, Child, True) Then Exit Function
        If Not SameLoopVariable(N, F, Child, Target) Then BindFor = Reject(N, M, A, F, D, DeclarationBinder.InvalidUse, NextVariableMismatch, Child): Exit Function
    End If
    BindFor = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Checks only executable semantic roots; nested expressions are handled with their actual destination context.
Private Function CheckRoots(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SourceParser.SyntaxNode, ByRef M() As ProjectSyntax.ParsedModule, ByRef C As ProjectSyntax.ProjectCounts, ByRef P() As Byte, ByRef A() As DeclarationBinder.BoundSymbol, ByRef F() As BoundExpression, ByRef H() As Long, ByRef L() As Long, ByRef U() As Long, ByRef K() As Long, ByRef X() As Byte, ByRef S As ExpressionState, ByRef D As DeclarationBinder.BindingDiagnostic) As Boolean
    Dim Node As Long
    Node = 1
    Dim Kind As Long
    Dim Child As Long
    Dim Parent As Long
    Dim Found As Boolean
    On Error GoTo Failed
    Do While Node <= C.NodeCount
        If Not DeclarationBinder.ContinueBinding(S.Lookup) Then CheckRoots = Reject(N, M, A, F, D, SourceScanner.Cancelled, 0, Node): Exit Function
        Kind = N(Node - 1).Kind
        If Kind = SourceParser.AssignmentNode Then
            If BindAssignment(B, T, N, M, C, P, A, F, H, L, U, K, X, S, D, Node) = False Then Exit Function
        ElseIf Kind = SourceParser.ResizeNode Or Kind = SourceParser.EraseNode Then
            If Not BindArrayStatement(B, T, N, M, C, P, A, F, H, L, U, K, X, S, D, Node) Then Exit Function
        ElseIf Kind = SourceParser.ForNode Then
            If Not BindFor(B, T, N, M, C, P, A, F, H, L, U, K, X, S, D, Node) Then Exit Function
        ElseIf Kind = SourceParser.SyncLockNode Then
            Child = N(Node - 1).FirstChild
            If Not BindExpression(B, T, N, M, C, P, A, F, H, L, U, K, X, S, D, Child, 0, 0) Then Exit Function
            If F(Child - 1).ArrayRank <> 0 Or F(Child - 1).TypeCode <> SyntaxTokens.KwObject Then CheckRoots = Reject(N, M, A, F, D, DeclarationBinder.InvalidUse, SyncLockOperandNotObject, Child): Exit Function
        ElseIf (Kind = SourceParser.CallNode Or Kind = SourceParser.ThreadStartNode) And N(Node - 1).Value <> 0 Then
            If BindCall(B, T, N, M, C, P, A, F, H, L, U, K, X, S, D, Node, False) = False Then Exit Function
        ElseIf Kind = SourceParser.IfNode Or Kind = SourceParser.WhileNode Or (Kind = SourceParser.DoNode And N(Node - 1).Value <> 0) Then
            ' An If made from a Case list has one condition for each item before its Then branch.
            Child = N(Node - 1).FirstChild
            Do
                If Not DeclarationBinder.ContinueBinding(S.Lookup) Then CheckRoots = Reject(N, M, A, F, D, SourceScanner.Cancelled, 0, Node): Exit Function
                If BindExpression(B, T, N, M, C, P, A, F, H, L, U, K, X, S, D, Child, 0, 0) = False Then Exit Function
                If ConvertValue(N, M, A, F, X, S, D, Child, SyntaxTokens.KwBoolean) = False Then Exit Function
                If Kind <> SourceParser.IfNode Then Exit Do
                Child = N(Child - 1).NextSibling
                If N(Child - 1).Kind = SourceParser.ThenNode Then Exit Do
            Loop
        ElseIf Kind = SourceParser.GoToNode Or Kind = SourceParser.GoSubNode Or Kind = SourceParser.OnErrorNode Then
            If BindBranch(B, T, N, M, C, A, F, H, L, S, D, Node) = False Then Exit Function
        ElseIf Kind = SourceParser.ComputedBranchNode Then
            ' The labels are nodes of their own and are bound as GoTo and GoSub are.
            Child = N(Node - 1).FirstChild
            If Not BindExpression(B, T, N, M, C, P, A, F, H, L, U, K, X, S, D, Child, 0, SyntaxTokens.KwInteger) Then Exit Function
            If Not ConvertValue(N, M, A, F, X, S, D, Child, SyntaxTokens.KwInteger) Then Exit Function
        ElseIf Kind = SourceParser.ExitNode Then
            If N(Node - 1).Value = SyntaxTokens.KwDo Or N(Node - 1).Value = SyntaxTokens.KwFor Then
                Parent = N(Node - 1).Parent
                Found = False
                Do While Parent <> 0
                    If Not DeclarationBinder.ContinueBinding(S.Lookup) Then CheckRoots = Reject(N, M, A, F, D, SourceScanner.Cancelled, 0, Node): Exit Function
                    If N(Parent - 1).Kind = SourceParser.SubNode Or N(Parent - 1).Kind = SourceParser.FunctionNode Then Exit Do
                    If N(Parent - 1).Kind = SourceParser.DoNode And N(Node - 1).Value = SyntaxTokens.KwDo Then Found = True: Exit Do
                    If N(Parent - 1).Kind = SourceParser.ForNode And N(Node - 1).Value = SyntaxTokens.KwFor Then Found = True: Exit Do
                    Parent = N(Parent - 1).Parent
                Loop
                If Found = False Then CheckRoots = Reject(N, M, A, F, D, DeclarationBinder.InvalidUse, ExitOutsideConstruct, Node): Exit Function
            Else
                Parent = A(F(Node - 1).ScopeSymbol - 1).Kind
                If (N(Node - 1).Value = SyntaxTokens.KwSub And Parent <> SourceParser.SubNode) Or (N(Node - 1).Value = SyntaxTokens.KwFunction And Parent <> SourceParser.FunctionNode) Then CheckRoots = Reject(N, M, A, F, D, DeclarationBinder.InvalidUse, ExitOutsideConstruct, Node): Exit Function
            End If
        End If
        Node = Node + 1
    Loop
    CheckRoots = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Gives each constant written without a type the type its value was bound with, and each variable
' that holds the tested value of a Select Case or the object of a With the type of that value.
' Declaration binding alone cannot know it, so callers that bind declarations and expressions separately call this afterwards.
Public Sub ApplyValueTypes(ByRef Symbols() As DeclarationBinder.BoundSymbol, ByVal SymbolCount As Long, ByRef Bindings() As BoundExpression)
    Dim Index As Long
    On Error GoTo Failed
    Do While Index < SymbolCount
        If (Symbols(Index).Kind = SourceParser.ConstantNode Or Symbols(Index).Region = DeclarationBinder.HeldValueRegion) And Symbols(Index).TypeCode = 0 Then
            Symbols(Index).TypeCode = Bindings(Symbols(Index).DeclarationNode - 1).TypeCode
            Symbols(Index).TypeSymbol = Bindings(Symbols(Index).DeclarationNode - 1).TypeSymbol
        End If
        Index = Index + 1
    Loop
    Exit Sub
Failed:
    Err.Raise Err.Number
End Sub

' Derives private declaration identities and publishes one complete independent expression-fact array.
Public Function TryBindExpressions(ByRef Bytes() As Byte, ByRef Tokens() As SourceScanner.SourceToken, ByRef Nodes() As SourceParser.SyntaxNode, ByRef Modules() As ProjectSyntax.ParsedModule, ByRef Counts As ProjectSyntax.ProjectCounts, ByRef PackageName() As Byte, ByVal IsExecutable As Boolean, ByRef Bindings() As BoundExpression, ByRef BindingCount As Long, ByRef TextArena() As Byte, ByRef TextUsed As Long, ByRef Diagnostic As DeclarationBinder.BindingDiagnostic) As Boolean
    Dim Symbols() As DeclarationBinder.BoundSymbol
    Dim Candidate() As BoundExpression
    Dim CandidateText() As Byte
    Dim Buckets() As Long
    Dim Links() As Long
    Dim NodeSymbols() As Long
    Dim ModuleSymbols() As Long
    Dim ConstantStates() As Long
    Dim State As ExpressionState
    Dim SymbolCount As Long
    Dim EntrySymbol As Long
    Dim Index As Long
    Dim Node As Long
    Dim Moved As Boolean
    On Error GoTo StorageFailure
    BindingCount = 0
    TextUsed = 0
    If DeclarationBinder.TryBindDeclarations(Bytes, Tokens, Nodes, Modules, Counts, PackageName, IsExecutable, Symbols, SymbolCount, EntrySymbol, Diagnostic) = False Then Exit Function
    If DeclarationBinder.TryBuildIndex(Bytes, Tokens, Nodes, Counts, Symbols, SymbolCount, Buckets, Links, NodeSymbols, ModuleSymbols, State.Lookup) = False Then GoTo StorageFailure
    If ResizeFacts(Candidate, Counts.NodeCount, False) = False Then GoTo StorageFailure
    If ResizeStates(ConstantStates, SymbolCount, False) = False Then GoTo StorageFailure
    AssignScopes Nodes, Modules, Counts, Symbols, NodeSymbols, Candidate, State
    If State.Lookup.CancelledObserved Then GoTo StorageFailure
    Do While Index < SymbolCount
        If Not DeclarationBinder.ContinueBinding(State.Lookup) Then GoTo StorageFailure
        Node = Symbols(Index).DeclarationNode
        If Symbols(Index).Kind = SourceParser.FunctionNode Or Symbols(Index).Kind = SourceParser.ParameterNode Then
            If ManagedLayouts.IsRecordValue(Symbols(Index).TypeCode, Symbols(Index).TypeSymbol) Or Symbols(Index).ArrayRank <> 0 Then
                If Symbols(Index).Kind = SourceParser.FunctionNode Then TryBindExpressions = Reject(Nodes, Modules, Symbols, Candidate, Diagnostic, DeclarationBinder.Unsupported, AggregateFunctionResult, Node): Exit Function
            End If
        End If
        If Symbols(Index).Kind = SourceParser.ParameterNode Then
            If Not CheckOptionalParameter(Nodes, Modules, Symbols, Candidate, Diagnostic, Index + 1) Then Exit Function
        End If
        If Symbols(Index).Kind = SourceParser.SubNode Or Symbols(Index).Kind = SourceParser.FunctionNode Then
            If Not CheckLibraryProcedure(Bytes, Tokens, Nodes, Modules, Symbols, Candidate, CandidateText, State, Diagnostic, Index + 1) Then Exit Function
        End If
        If Symbols(Index).Kind = SourceParser.SubNode Then
            If Not CheckPropertyProcedure(Bytes, Tokens, Nodes, Modules, Counts, Symbols, Candidate, Buckets, Links, State, Diagnostic, Index + 1) Then Exit Function
        End If
        If Symbols(Index).Kind = SourceParser.FieldNode And Symbols(Index).ArrayRank <> 0 Then TryBindExpressions = Reject(Nodes, Modules, Symbols, Candidate, Diagnostic, DeclarationBinder.Unsupported, ArrayField, Node): Exit Function
        If Symbols(Index).Kind = SourceParser.ConstantNode Then
            If EvaluateConstant(Bytes, Tokens, Nodes, Modules, Counts, PackageName, Symbols, Candidate, Buckets, Links, ModuleSymbols, ConstantStates, CandidateText, State, Diagnostic, Index + 1) = False Then Exit Function
        End If
        Index = Index + 1
    Loop
    If ShapeEffects(Bytes, Tokens, Nodes, Modules, Counts, PackageName, Symbols, Candidate, Buckets, Links, ModuleSymbols, ConstantStates, CandidateText, State, Diagnostic) = False Then Exit Function
    Index = 0
    Do While Index < SymbolCount
        If Not DeclarationBinder.ContinueBinding(State.Lookup) Then GoTo StorageFailure
        If Symbols(Index).ArrayRank <> 0 Then
            If BindBounds(Bytes, Tokens, Nodes, Modules, Counts, PackageName, Symbols, Candidate, Buckets, Links, ModuleSymbols, ConstantStates, CandidateText, State, Diagnostic, Index + 1) = False Then Exit Function
        End If
        Index = Index + 1
    Loop
    If CheckRoots(Bytes, Tokens, Nodes, Modules, Counts, PackageName, Symbols, Candidate, Buckets, Links, ModuleSymbols, ConstantStates, CandidateText, State, Diagnostic) = False Then Exit Function
    Moved = MoveFacts(Bindings, Candidate)
    Moved = MoveBytes(TextArena, CandidateText)
    BindingCount = Counts.NodeCount
    TextUsed = State.TextUsed
    TryBindExpressions = True
    Exit Function
StorageFailure:
    BindingCount = 0
    TextUsed = 0
    Diagnostic.Code = DeclarationBinder.OutOfStorage
    If State.Lookup.CancelledObserved Then Diagnostic.Code = SourceScanner.Cancelled
    Diagnostic.Reason = WorkingStorage
    Diagnostic.ModuleIndex = -1
    Diagnostic.Node = 0
    Diagnostic.TokenIndex = -1
    Diagnostic.ByteOffset = 0
    Diagnostic.Utf16Offset = 1
    Diagnostic.Line = 1
    Diagnostic.Column = 1
End Function
