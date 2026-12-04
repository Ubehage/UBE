Attribute VB_Name = "DeclarationBinder"
' Collects declaration identities and resolves signatures without checking executable expressions or layouts.
Public Const ModuleRegion As Long = 1
Public Const ValueRegion As Long = 2
Public Const LabelRegion As Long = 3
Public Const ResultRegion As Long = 4
' Holds the unnamed variables that keep the tested value of a Select Case or the object of a With.
' Nothing is looked up here by name, and a procedure may hold any number of them.
Public Const HeldValueRegion As Long = 5
' Hold the Property Let and the Property Set procedures of a module or class, so that the Get, the Let
' and the Set of one property can share its name. A Property Get is declared in ValueRegion as a
' Function is. A name is looked up here only where a value is assigned to it.
Public Const PropertyLetRegion As Long = 6
Public Const PropertySetRegion As Long = 7
Public Const ResultSymbol As Long = 30

' Diagnostic codes of BindingDiagnostic, shared by every module that reports one, and the reasons this
' module reports with each. A cancelled request reports SourceScanner.Cancelled instead of one of these.
' The numbers are part of the compiler's output and tests assert them; do not renumber them.

' Code: a name is declared twice or is reserved.
Public Const DuplicateName As Long = 1
Private Const AlreadyDeclared As Long = 1
Private Const ReservedContextName As Long = 2

' Code: a name is not declared or not visible from here.
Public Const UnknownName As Long = 2
Private Const TypeNotFound As Long = 1
Private Const PackageNotFound As Long = 2
Private Const TypeNotVisible As Long = 3

' Code: a declaration or expression is used where the language does not allow it.
Public Const InvalidUse As Long = 3
Private Const MisplacedGlobal As Long = 1
Private Const ConstantArray As Long = 2
Private Const EmptyType As Long = 3
Private Const MissingPassingMode As Long = 4
Private Const InvalidDeclaredType As Long = 5
Private Const IntrinsicEntry As Long = 6

' Code: a name matches more than one declaration.
Public Const AmbiguousName As Long = 4
Private Const AmbiguousType As Long = 1

' Code: the project's start procedure is missing or unsuitable.
Public Const InvalidEntry As Long = 5
Private Const EntryMissing As Long = 1
Private Const EntrySignature As Long = 2
Private Const EntryRepeated As Long = 3

' Code: a size, depth or work limit was exceeded.
Public Const LimitExceeded As Long = 6
Private Const TooManySymbols As Long = 1
Private Const BindingWorkLimit As Long = 2

' Code: working storage could not be allocated; Err keeps its number.
Public Const OutOfStorage As Long = 7
Private Const SymbolStorage As Long = 1

' Code: the source uses a feature the compiler does not support yet.
Public Const Unsupported As Long = 8
Private Const PackageQualifiedModule As Long = 1
Private Const ClassFieldForm As Long = 11
Private Const LifecycleProcedure As Long = 50

' Code: the syntax handed over by an earlier stage is inconsistent.
Public Const InvalidFacts As Long = 9
Private Const InvalidProject As Long = 1
Private Const LocalOutsideProcedure As Long = 2
Private Const InvalidPackageName As Long = 3
Private Const InvalidTree As Long = 4

' Code: a call or index has the wrong number or kind of arguments.
Public Const InvalidArguments As Long = 10

' Code: a constant expression cannot be evaluated or is out of range.
Public Const InvalidConstant As Long = 11

' Code: a GoTo or On Error names a label that is not declared.
Public Const UnknownLabel As Long = 12

Public Type BoundSymbol
    ModuleIndex As Long
    ScopeSymbol As Long
    DeclarationNode As Long
    NameToken As Long
    Kind As Long
    Region As Long
    Visibility As Long
    TypeCode As Long
    TypeSymbol As Long
    ArrayRank As Long
    PassingMode As Long
    FirstParameter As Long
    NextParameter As Long
    ParameterCount As Long
    FirstField As Long
    NextField As Long
    LookupDomain As Long
End Type

Public Type BindingDiagnostic
    Code As Long
    Reason As Long
    ModuleIndex As Long
    Node As Long
    TokenIndex As Long
    ByteOffset As Long
    Utf16Offset As Long
    [Line] As Long
    Column As Long
End Type

Public Type BindingState
    Count As Long
    Capacity As Long
    Work As Long
    CancelRemaining As Long
    CancelledObserved As Boolean
End Type

' Allocates independent candidate symbol storage through the ordinary typed primitive.
Private Intrinsic Function ResizeSymbols(ByRef Values() As BoundSymbol, ByVal Count As Long, ByVal Preserve As Boolean) As Boolean
Attribute ResizeSymbols.UBE_Primitive = "Array.TryResize"
End Function

' Allocates bounded numeric lookup indexes owned by one binding request.
Private Intrinsic Function ResizeIndex(ByRef Values() As Long, ByVal Count As Long, ByVal Preserve As Boolean) As Boolean
Attribute ResizeIndex.UBE_Primitive = "Array.TryResize"
End Function

' Reads the extent of the retained source-byte pool.
Private Intrinsic Function ByteLength(ByRef Values() As Byte) As Long
Attribute ByteLength.UBE_Primitive = "Array.Length"
End Function

' Publishes the first located declaration diagnostic, retaining global pool identities.
Private Function Reject(ByRef T() As SourceScanner.SourceToken, ByRef N() As SourceParser.SyntaxNode, ByRef D As BindingDiagnostic, ByVal Code As Long, ByVal Reason As Long, ByVal ModuleIndex As Long, ByVal Node As Long) As Boolean
    On Error GoTo Failed
    If D.Code <> 0 Then Exit Function
    D.Code = Code
    D.Reason = Reason
    D.ModuleIndex = ModuleIndex
    D.Node = Node
    If Node > 0 Then
        D.TokenIndex = N(Node - 1).FirstToken
        D.ByteOffset = N(Node - 1).ByteStart
        D.Utf16Offset = N(Node - 1).Utf16Start
        D.Line = N(Node - 1).Line
        D.Column = N(Node - 1).Column
    End If
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Charges bounded declaration and lookup work before each candidate inspection.
Public Function ContinueBinding(ByRef S As BindingState) As Boolean
    If S.CancelledObserved Then Exit Function
    If S.CancelRemaining = 0 Then
        If ThreadPrimitives.StopRequested() Then
            S.CancelledObserved = True
            S.Work = 4000000
            Exit Function
        End If
        S.CancelRemaining = 256
    End If
    S.CancelRemaining = S.CancelRemaining - 1
    ContinueBinding = True
End Function

Private Function Charge(ByRef S As BindingState) As Boolean
    On Error GoTo Failed
    If S.Work >= 4000000 Then Exit Function
    If Not ContinueBinding(S) Then Exit Function
    S.Work = S.Work + 1
    Charge = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Finds the canonical leading-zero offset only for all-digit label spellings.
Private Function LabelStart(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByVal Token As Long, ByVal Count As Long, ByVal Region As Long, ByRef S As BindingState) As Long
    Dim Position As Long
    Dim First As Long
    Dim Character As Long
    On Error GoTo Failed
    If Region <> LabelRegion Then Exit Function
    Character = SyntaxTokens.SpellingByte(B, T, Token, Count, Position)
    If Character < 48 Or Character > 57 Then Exit Function
    Do While Character >= 0
        If Not ContinueBinding(S) Then Exit Function
        If Character < 48 Or Character > 57 Then Exit Function
        If Character = 48 And Position = First Then First = First + 1
        Position = Position + 1
        Character = SyntaxTokens.SpellingByte(B, T, Token, Count, Position)
    Loop
    If First = Position Then First = First - 1
    LabelStart = First
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Hashes decoded ASCII names together with scope and namespace using bounded integer arithmetic.
Private Function NameHash(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByVal Count As Long, ByVal Token As Long, ByVal Scope As Long, ByVal Region As Long, ByVal LookupDomain As Long, ByRef S As BindingState) As Long
    Dim Hash As Long
    Dim Position As Long
    Dim Character As Long
    On Error GoTo Failed
    Hash = Scope Mod 32749
    Hash = Hash + Region + LookupDomain
    Position = LabelStart(B, T, Token, Count, Region, S)
    Character = SyntaxTokens.SpellingByte(B, T, Token, Count, Position)
    Do While Character >= 0
        If Not ContinueBinding(S) Then Exit Function
        Hash = Hash + Hash + Character
        Do While Hash >= 32749
            If Not ContinueBinding(S) Then Exit Function
            Hash = Hash - 32749
        Loop
        Position = Position + 1
        Character = SyntaxTokens.SpellingByte(B, T, Token, Count, Position)
    Loop
    NameHash = Hash
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Compares decoded names, including canonical procedure-local decimal labels.
Private Function EqualName(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByVal Count As Long, ByVal First As Long, ByVal Second As Long, ByVal Region As Long, ByRef S As BindingState) As Boolean
    Dim LeftPosition As Long
    Dim RightPosition As Long
    Dim LeftByte As Long
    Dim RightByte As Long
    On Error GoTo Failed
    LeftPosition = LabelStart(B, T, First, Count, Region, S)
    RightPosition = LabelStart(B, T, Second, Count, Region, S)
    Do
        If Not ContinueBinding(S) Then Exit Function
        LeftByte = SyntaxTokens.SpellingByte(B, T, First, Count, LeftPosition)
        RightByte = SyntaxTokens.SpellingByte(B, T, Second, Count, RightPosition)
        If LeftByte <> RightByte Then Exit Function
        If LeftByte < 0 Then EqualName = True: Exit Function
        LeftPosition = LeftPosition + 1
        RightPosition = RightPosition + 1
    Loop
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Searches one selected declaration region without retrying another namespace on a wrong kind.
Public Function FindSymbol(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByVal Count As Long, ByRef A() As BoundSymbol, ByRef Buckets() As Long, ByRef Links() As Long, ByRef S As BindingState, ByVal Scope As Long, ByVal Region As Long, ByVal Token As Long, ByVal LookupDomain As Long) As Long
    Dim Index As Long
    On Error GoTo Failed
    If Charge(S) = False Then Exit Function
    Index = Buckets(NameHash(B, T, Count, Token, Scope, Region, LookupDomain, S))
    Do While Index <> 0
        If Charge(S) = False Then Exit Function
        If A(Index - 1).ScopeSymbol = Scope And A(Index - 1).Region = Region And A(Index - 1).LookupDomain = LookupDomain Then
            If EqualName(B, T, Count, A(Index - 1).NameToken, Token, Region, S) Then FindSymbol = Index: Exit Function
        End If
        Index = Links(Index - 1)
    Loop
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Adds a stable symbol identity after duplicate, quota and allocation checks.
Private Function DeclareSymbol(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SourceParser.SyntaxNode, ByVal TokenCount As Long, ByRef A() As BoundSymbol, ByRef Buckets() As Long, ByRef Links() As Long, ByRef S As BindingState, ByRef D As BindingDiagnostic, ByRef Item As BoundSymbol) As Long
    Dim Existing As Long
    Dim Capacity As Long
    Dim Bucket As Long
    Dim Index As Long
    On Error GoTo Failed
    Existing = FindSymbol(B, T, TokenCount, A, Buckets, Links, S, Item.ScopeSymbol, Item.Region, Item.NameToken, Item.LookupDomain)
    If S.Work >= 4000000 Then Reject T, N, D, LimitExceeded, BindingWorkLimit, Item.ModuleIndex, Item.DeclarationNode: Exit Function
    If Item.Region = HeldValueRegion Then Existing = 0
    If Existing <> 0 Then Reject T, N, D, DuplicateName, AlreadyDeclared, Item.ModuleIndex, Item.DeclarationNode: Exit Function
    If S.Count = 2147483647 Then Reject T, N, D, LimitExceeded, TooManySymbols, Item.ModuleIndex, Item.DeclarationNode: Exit Function
    If S.Count = S.Capacity Then
        If S.Capacity > 1073741823 Then
            Capacity = 2147483647
        Else
            Capacity = S.Capacity + S.Capacity
        End If
        If Capacity = 0 Then Capacity = 128

        If ResizeSymbols(A, Capacity, True) = False Then Reject T, N, D, OutOfStorage, SymbolStorage, Item.ModuleIndex, Item.DeclarationNode: Exit Function
        If ResizeIndex(Links, Capacity, True) = False Then Reject T, N, D, OutOfStorage, SymbolStorage, Item.ModuleIndex, Item.DeclarationNode: Exit Function
        S.Capacity = Capacity
    End If
    Index = S.Count
    A(Index) = Item
    S.Count = S.Count + 1
    Bucket = NameHash(B, T, TokenCount, Item.NameToken, Item.ScopeSymbol, Item.Region, Item.LookupDomain, S)
    Links(Index) = Buckets(Bucket)
    Buckets(Bucket) = Index + 1
    DeclareSymbol = Index + 1
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Tells whether a region holds the named members of a module or class.
Private Function IsMemberRegion(ByVal Region As Long) As Boolean
    IsMemberRegion = Region = ValueRegion Or Region = PropertyLetRegion Or Region = PropertySetRegion
End Function

' Tells which Property procedure a symbol is (SourceParser.PropertyGet, PropertyLet or PropertySet),
' or zero for anything else.
Public Function PropertyAccessor(ByRef N() As SourceParser.SyntaxNode, ByRef A() As BoundSymbol, ByVal Symbol As Long) As Long
    On Error GoTo Failed
    If Symbol < 1 Then Exit Function
    If A(Symbol - 1).Kind <> SourceParser.SubNode And A(Symbol - 1).Kind <> SourceParser.FunctionNode Then Exit Function
    If N(A(Symbol - 1).DeclarationNode - 1).Value <> SourceParser.LibraryProcedure Then PropertyAccessor = N(A(Symbol - 1).DeclarationNode - 1).Value
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Tells whether a symbol is a procedure of a library, written with Declare.
Public Function IsLibraryProcedure(ByRef N() As SourceParser.SyntaxNode, ByRef A() As BoundSymbol, ByVal Symbol As Long) As Boolean
    On Error GoTo Failed
    If Symbol < 1 Then Exit Function
    If A(Symbol - 1).Kind <> SourceParser.SubNode And A(Symbol - 1).Kind <> SourceParser.FunctionNode Then Exit Function
    IsLibraryProcedure = N(A(Symbol - 1).DeclarationNode - 1).Value = SourceParser.LibraryProcedure
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Derives declaration facts from retained syntax without evaluating constant values or array bounds.
Private Function DeclarationFacts(ByRef N() As SourceParser.SyntaxNode, ByRef Item As BoundSymbol) As Boolean
    Dim Child As Long
    Dim Kind As Long
    On Error GoTo Failed
    Kind = Item.Kind
    Item.NameToken = N(Item.DeclarationNode - 1).NameToken
    Item.Visibility = N(Item.DeclarationNode - 1).Modifier
    If Not IsMemberRegion(Item.Region) Or Kind = SourceParser.FieldNode Or Kind = SourceParser.ParameterNode Then Item.Visibility = 0
    If Kind = SourceParser.ParameterNode Then Item.PassingMode = N(Item.DeclarationNode - 1).Modifier
    Child = N(Item.DeclarationNode - 1).FirstChild
    If Child <> 0 Then
        If N(Child - 1).Kind = SourceParser.ArrayShapeNode Then Item.ArrayRank = 1
    End If
    DeclarationFacts = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Finds an enclosing declared container iteratively, with the same global work guard.
Private Function ContainerScope(ByRef N() As SourceParser.SyntaxNode, ByRef NodeSymbols() As Long, ByRef S As BindingState, ByVal Node As Long) As Long
    Dim Parent As Long
    On Error GoTo Failed
    Parent = N(Node - 1).Parent
    Do While Parent <> 0
        If Charge(S) = False Then Exit Function
        If NodeSymbols(Parent - 1) <> 0 Then
            If N(Parent - 1).Kind = SourceParser.ModuleNode Or N(Parent - 1).Kind = SourceParser.TypeNode Or N(Parent - 1).Kind = SourceParser.SubNode Or N(Parent - 1).Kind = SourceParser.FunctionNode Then
                ContainerScope = NodeSymbols(Parent - 1): Exit Function
            End If
        End If
        Parent = N(Parent - 1).Parent
    Loop
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Declares a syntax-backed symbol in its explicit namespace and records source visibility.
Private Function AddDeclaration(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SourceParser.SyntaxNode, ByVal TokenCount As Long, ByRef A() As BoundSymbol, ByRef Buckets() As Long, ByRef Links() As Long, ByRef S As BindingState, ByRef D As BindingDiagnostic, ByVal ModuleIndex As Long, ByVal Node As Long, ByVal Scope As Long, ByVal Region As Long, ByVal Kind As Long, ByVal ModuleDomain As Long) As Long
    Dim Item As BoundSymbol
    Dim ParentKind As Long
    On Error GoTo Failed
    Item.ModuleIndex = ModuleIndex
    Item.DeclarationNode = Node
    Item.ScopeSymbol = Scope
    Item.Region = Region
    Item.Kind = Kind
    Item.LookupDomain = ModuleDomain
    If Scope <> 0 Then Item.LookupDomain = A(Scope - 1).LookupDomain
    If DeclarationFacts(N, Item) = False Then Exit Function
    If Item.NameToken < 0 Or Item.NameToken >= TokenCount Then Reject T, N, D, InvalidFacts, InvalidProject, ModuleIndex, Node: Exit Function
    If Region = ModuleRegion Or (IsMemberRegion(Region) And Kind <> SourceParser.FieldNode) Then
        If SyntaxTokens.IsIDEContextName(B, T, Item.NameToken, TokenCount) Then Reject T, N, D, DuplicateName, ReservedContextName, ModuleIndex, Node: Exit Function
    End If
    If Kind = SourceParser.ModuleNode Or Kind = SourceParser.ClassNode Then
        Item.Visibility = SyntaxTokens.KwPublic
    ElseIf IsMemberRegion(Region) Then
        ParentKind = A(Scope - 1).Kind
        If ParentKind = SourceParser.ModuleNode Or ParentKind = SourceParser.ClassNode Then
            If Item.Visibility = SyntaxTokens.KwGlobal Then
                If ParentKind = SourceParser.ClassNode Then Reject T, N, D, InvalidUse, MisplacedGlobal, ModuleIndex, Node: Exit Function
                If Kind <> SourceParser.VariableNode Then Reject T, N, D, InvalidUse, MisplacedGlobal, ModuleIndex, Node: Exit Function
                Item.Visibility = SyntaxTokens.KwPublic
            ElseIf Item.Visibility = 0 Then
                Item.Visibility = SyntaxTokens.KwPrivate
                If Kind = SourceParser.TypeNode Or Kind = SourceParser.EnumNode Or Kind = SourceParser.FunctionNode Or Kind = SourceParser.SubNode Then Item.Visibility = SyntaxTokens.KwPublic
            End If
        Else
            Item.Visibility = 0
        End If
    End If
    If Item.Kind = SourceParser.ConstantNode And Item.ArrayRank <> 0 Then Reject T, N, D, InvalidUse, ConstantArray, ModuleIndex, Node: Exit Function
    If ParentKind = SourceParser.ClassNode And (Kind = SourceParser.SubNode Or Kind = SourceParser.FunctionNode) Then
        If SyntaxTokens.IsLifecycleName(B, T, TokenCount, Item.NameToken, True) Then Reject T, N, D, Unsupported, LifecycleProcedure, ModuleIndex, Node: Exit Function
    End If
    If ParentKind = SourceParser.ClassNode And Kind = SourceParser.VariableNode Then
        If Item.ArrayRank <> 0 Then Reject T, N, D, Unsupported, ClassFieldForm, ModuleIndex, Node: Exit Function
    End If
    AddDeclaration = DeclareSymbol(B, T, N, TokenCount, A, Buckets, Links, S, D, Item)
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Identifies members which require an instance identity rather than module storage.
Public Function IsInstanceMember(ByRef A() As BoundSymbol, ByVal Symbol As Long) As Boolean
    Dim Kind As Long
    Dim Scope As Long
    If Symbol < 1 Then Exit Function
    Kind = A(Symbol - 1).Kind
    If Kind <> SourceParser.VariableNode And Kind <> SourceParser.SubNode And Kind <> SourceParser.FunctionNode Then Exit Function
    Scope = A(Symbol - 1).ScopeSymbol
    If Scope < 1 Then Exit Function
    IsInstanceMember = A(Scope - 1).Kind = SourceParser.ClassNode
End Function

' Collects module and top-level identities before any forward type reference is resolved.
Private Function CollectTop(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SourceParser.SyntaxNode, ByRef M() As ProjectSyntax.ParsedModule, ByRef C As ProjectSyntax.ProjectCounts, ByRef A() As BoundSymbol, ByRef Buckets() As Long, ByRef Links() As Long, ByRef NodeSymbols() As Long, ByRef ModuleSymbols() As Long, ByRef S As BindingState, ByRef D As BindingDiagnostic) As Boolean
    Dim Index As Long
    Dim Node As Long
    Dim Symbol As Long
    Dim Kind As Long
    Dim PreviousField As Long
    Dim Region As Long
    On Error GoTo Failed
    Do While Index < C.ModuleCount
        If Not ContinueBinding(S) Then CollectTop = Reject(T, N, D, LimitExceeded, BindingWorkLimit, -1, 0): Exit Function
        Node = M(Index).RootNode
        Symbol = AddDeclaration(B, T, N, C.TokenCount, A, Buckets, Links, S, D, Index, Node, 0, ModuleRegion, N(Node - 1).Kind, M(Index).LookupDomain)
        If Symbol = 0 Then Exit Function
        ModuleSymbols(Index) = Symbol
        NodeSymbols(Node - 1) = Symbol
        Index = Index + 1
    Loop
    Index = 0
    Do While Index < C.ModuleCount
        If Not ContinueBinding(S) Then CollectTop = Reject(T, N, D, LimitExceeded, BindingWorkLimit, -1, 0): Exit Function
        PreviousField = 0
        Node = N(M(Index).RootNode - 1).FirstChild
        Do While Node <> 0
            If Not ContinueBinding(S) Then CollectTop = Reject(T, N, D, LimitExceeded, BindingWorkLimit, -1, 0): Exit Function
            If Charge(S) = False Then CollectTop = Reject(T, N, D, LimitExceeded, BindingWorkLimit, Index, Node): Exit Function
            Kind = N(Node - 1).Kind
            If Kind = SourceParser.SubNode Or Kind = SourceParser.FunctionNode Or Kind = SourceParser.TypeNode Or Kind = SourceParser.EnumNode Or Kind = SourceParser.VariableNode Or Kind = SourceParser.ConstantNode Then
                Region = ValueRegion
                If Kind = SourceParser.SubNode Then
                    If N(Node - 1).Value = SourceParser.PropertyLet Then Region = PropertyLetRegion
                    If N(Node - 1).Value = SourceParser.PropertySet Then Region = PropertySetRegion
                End If
                Symbol = AddDeclaration(B, T, N, C.TokenCount, A, Buckets, Links, S, D, Index, Node, ModuleSymbols(Index), Region, Kind, 0)
                If Symbol = 0 Then Exit Function
                NodeSymbols(Node - 1) = Symbol
                If Kind = SourceParser.VariableNode And A(ModuleSymbols(Index) - 1).Kind = SourceParser.ClassNode Then
                    If PreviousField = 0 Then A(ModuleSymbols(Index) - 1).FirstField = Symbol Else A(PreviousField - 1).NextField = Symbol
                    PreviousField = Symbol
                End If
            End If
            Node = N(Node - 1).NextSibling
        Loop
        Index = Index + 1
    Loop
    CollectTop = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' A Property Let or Property Set may share its name with the other two procedures of its property
' and with nothing else in its module, as in VB6 ("Ambiguous name detected").
Private Function CheckPropertyNames(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SourceParser.SyntaxNode, ByRef C As ProjectSyntax.ProjectCounts, ByRef A() As BoundSymbol, ByRef Buckets() As Long, ByRef Links() As Long, ByRef S As BindingState, ByRef D As BindingDiagnostic) As Boolean
    Dim Index As Long
    Dim Other As Long
    On Error GoTo Failed
    Do While Index < S.Count
        If Not ContinueBinding(S) Then CheckPropertyNames = Reject(T, N, D, LimitExceeded, BindingWorkLimit, -1, 0): Exit Function
        If A(Index).Region = PropertyLetRegion Or A(Index).Region = PropertySetRegion Then
            Other = FindSymbol(B, T, C.TokenCount, A, Buckets, Links, S, A(Index).ScopeSymbol, ValueRegion, A(Index).NameToken, A(Index).LookupDomain)
            If S.Work >= 4000000 Then CheckPropertyNames = Reject(T, N, D, LimitExceeded, BindingWorkLimit, A(Index).ModuleIndex, A(Index).DeclarationNode): Exit Function
            If Other <> 0 Then
                If PropertyAccessor(N, A, Other) <> SourceParser.PropertyGet Then CheckPropertyNames = Reject(T, N, D, DuplicateName, AlreadyDeclared, A(Index).ModuleIndex, A(Index).DeclarationNode): Exit Function
            End If
        End If
        Index = Index + 1
    Loop
    CheckPropertyNames = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Collects ordered parameters, result identities and record fields after their containers exist.
Private Function CollectMembers(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SourceParser.SyntaxNode, ByRef C As ProjectSyntax.ProjectCounts, ByRef A() As BoundSymbol, ByRef Buckets() As Long, ByRef Links() As Long, ByRef NodeSymbols() As Long, ByRef S As BindingState, ByRef D As BindingDiagnostic) As Boolean
    Dim Index As Long
    Dim TopCount As Long
    Dim Kind As Long
    Dim Node As Long
    Dim Child As Long
    Dim Symbol As Long
    Dim Previous As Long
    Dim ModuleIndex As Long
    Dim Region As Long
    On Error GoTo Failed
    TopCount = S.Count
    Do While Index < TopCount
        If Not ContinueBinding(S) Then CollectMembers = Reject(T, N, D, LimitExceeded, BindingWorkLimit, -1, 0): Exit Function
        Kind = A(Index).Kind
        Node = A(Index).DeclarationNode
        ModuleIndex = A(Index).ModuleIndex
        If Kind = SourceParser.FunctionNode Then
            Symbol = AddDeclaration(B, T, N, C.TokenCount, A, Buckets, Links, S, D, ModuleIndex, Node, Index + 1, ResultRegion, ResultSymbol, 0)
            If Symbol = 0 Then Exit Function
        End If
        If Kind = SourceParser.SubNode Or Kind = SourceParser.FunctionNode Or Kind = SourceParser.TypeNode Then
            Previous = 0
            Child = N(Node - 1).FirstChild
            Do While Child <> 0
                If Not ContinueBinding(S) Then CollectMembers = Reject(T, N, D, LimitExceeded, BindingWorkLimit, -1, 0): Exit Function
                If Charge(S) = False Then CollectMembers = Reject(T, N, D, LimitExceeded, BindingWorkLimit, ModuleIndex, Child): Exit Function
                If N(Child - 1).Kind = SourceParser.ParameterNode Or N(Child - 1).Kind = SourceParser.FieldNode Then
                    Region = ValueRegion
                    ' The hidden parameter that tells whether an Optional argument was given has no name of its own.
                    If N(Child - 1).Kind = SourceParser.ParameterNode And N(Child - 1).Value = SourceParser.GivenFlag Then Region = HeldValueRegion
                    Symbol = AddDeclaration(B, T, N, C.TokenCount, A, Buckets, Links, S, D, ModuleIndex, Child, Index + 1, Region, N(Child - 1).Kind, 0)
                    If Symbol = 0 Then Exit Function
                    NodeSymbols(Child - 1) = Symbol
                    If Kind = SourceParser.TypeNode Then
                        If Previous = 0 Then A(Index).FirstField = Symbol Else A(Previous - 1).NextField = Symbol
                    Else
                        If Previous = 0 Then A(Index).FirstParameter = Symbol Else A(Previous - 1).NextParameter = Symbol
                        A(Index).ParameterCount = A(Index).ParameterCount + 1
                    End If
                    Previous = Symbol
                End If
                Child = N(Child - 1).NextSibling
            Loop
            If Kind = SourceParser.TypeNode And Previous = 0 Then CollectMembers = Reject(T, N, D, InvalidUse, EmptyType, ModuleIndex, Node): Exit Function
        End If
        Index = Index + 1
    Loop
    CollectMembers = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Collects procedure-wide locals and separate labels independent of block nesting.
Private Function CollectLocals(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SourceParser.SyntaxNode, ByRef M() As ProjectSyntax.ParsedModule, ByRef C As ProjectSyntax.ProjectCounts, ByRef A() As BoundSymbol, ByRef Buckets() As Long, ByRef Links() As Long, ByRef NodeSymbols() As Long, ByRef S As BindingState, ByRef D As BindingDiagnostic) As Boolean
    Dim ModuleIndex As Long
    Dim Node As Long
    Dim Finish As Long
    Dim Kind As Long
    Dim Scope As Long
    Dim Region As Long
    Dim Symbol As Long
    On Error GoTo Failed
    Do While ModuleIndex < C.ModuleCount
        If Not ContinueBinding(S) Then CollectLocals = Reject(T, N, D, LimitExceeded, BindingWorkLimit, -1, 0): Exit Function
        Node = M(ModuleIndex).NodeBase + 1
        Finish = M(ModuleIndex).NodeBase + M(ModuleIndex).NodeCount
        Do While Node <= Finish
            If Not ContinueBinding(S) Then CollectLocals = Reject(T, N, D, LimitExceeded, BindingWorkLimit, -1, 0): Exit Function
            Kind = N(Node - 1).Kind
            If NodeSymbols(Node - 1) = 0 And (Kind = SourceParser.VariableNode Or Kind = SourceParser.ConstantNode Or Kind = SourceParser.LabelNode) Then
                Scope = ContainerScope(N, NodeSymbols, S, Node)
                If S.Work >= 4000000 Then CollectLocals = Reject(T, N, D, LimitExceeded, BindingWorkLimit, ModuleIndex, Node): Exit Function
                If Scope = 0 Then CollectLocals = Reject(T, N, D, InvalidFacts, LocalOutsideProcedure, ModuleIndex, Node): Exit Function
                If A(Scope - 1).Kind <> SourceParser.FunctionNode And A(Scope - 1).Kind <> SourceParser.SubNode Then CollectLocals = Reject(T, N, D, InvalidFacts, LocalOutsideProcedure, ModuleIndex, Node): Exit Function
                Region = ValueRegion
                If Kind = SourceParser.LabelNode Then Region = LabelRegion
                If Kind = SourceParser.VariableNode And (N(Node - 1).Value = SourceParser.SelectValue Or N(Node - 1).Value = SourceParser.WithObject Or N(Node - 1).Value = SourceParser.OmittedStorage) Then Region = HeldValueRegion
                Symbol = AddDeclaration(B, T, N, C.TokenCount, A, Buckets, Links, S, D, ModuleIndex, Node, Scope, Region, Kind, 0)
                If Symbol = 0 Then Exit Function
                NodeSymbols(Node - 1) = Symbol
            End If
            Node = Node + 1
        Loop
        ModuleIndex = ModuleIndex + 1
    Loop
    CollectLocals = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Compares an explicit package-name byte value with a decoded type qualifier.
Public Function PackageMatches(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByVal TokenCount As Long, ByVal Token As Long, ByRef PackageName() As Byte) As Boolean
    Dim Index As Long
    Dim Length As Long
    Dim Character As Long
    On Error GoTo Failed
    Length = ByteLength(PackageName)
    Do While Index < Length
        Character = PackageName(Index)
        If Character >= 65 And Character <= 90 Then Character = Character + 32
        If Character <> SyntaxTokens.SpellingByte(B, T, Token, TokenCount, Index) Then Exit Function
        Index = Index + 1
    Loop
    PackageMatches = SyntaxTokens.SpellingByte(B, T, Token, TokenCount, Index) = -1
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

Public Function StandardPackageMatches(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByVal Count As Long, ByVal Token As Long) As Boolean
    If SyntaxTokens.SpellingByte(B, T, Token, Count, 0) <> 117 Then Exit Function
    If SyntaxTokens.SpellingByte(B, T, Token, Count, 1) <> 98 Then Exit Function
    If SyntaxTokens.SpellingByte(B, T, Token, Count, 2) <> 101 Then Exit Function
    If SyntaxTokens.SpellingByte(B, T, Token, Count, 3) <> 99 Then Exit Function
    If SyntaxTokens.SpellingByte(B, T, Token, Count, 4) <> 111 Then Exit Function
    If SyntaxTokens.SpellingByte(B, T, Token, Count, 5) <> 114 Then Exit Function
    If SyntaxTokens.SpellingByte(B, T, Token, Count, 6) <> 101 Then Exit Function
    StandardPackageMatches = SyntaxTokens.SpellingByte(B, T, Token, Count, 7) = -1
End Function

' Resolves nominal type references after every declaration has a stable identity.
Public Function ResolveTypeNode(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SourceParser.SyntaxNode, ByRef C As ProjectSyntax.ProjectCounts, ByRef PackageName() As Byte, ByRef A() As BoundSymbol, ByRef Buckets() As Long, ByRef Links() As Long, ByRef ModuleSymbols() As Long, ByRef S As BindingState, ByRef D As BindingDiagnostic, ByVal Node As Long, ByVal ModuleIndex As Long, ByVal LookupDomain As Long) As Long
    Dim First As Long
    Dim Last As Long
    Dim Selected As Long
    Dim Candidate As Long
    Dim Index As Long
    Dim ModuleSymbol As Long
    On Error GoTo Failed
    First = N(Node - 1).TypeFirstToken
    Last = N(Node - 1).TypeLastToken
    If LookupDomain <> 1 And Last - First >= 2 Then
        If StandardPackageMatches(B, T, C.TokenCount, First) And Not PackageMatches(B, T, C.TokenCount, First, PackageName) Then
            Candidate = FindSymbol(B, T, C.TokenCount, A, Buckets, Links, S, 0, ModuleRegion, First, LookupDomain)
            If Candidate = 0 Then LookupDomain = 2
        End If
    End If
    If Last = First Then
        Selected = FindSymbol(B, T, C.TokenCount, A, Buckets, Links, S, ModuleSymbols(ModuleIndex), ValueRegion, First, LookupDomain)
        If Selected = 0 Then
            Do While Index < C.ModuleCount
                Candidate = FindSymbol(B, T, C.TokenCount, A, Buckets, Links, S, ModuleSymbols(Index), ValueRegion, First, LookupDomain)
                If Candidate <> 0 Then
                    If A(Candidate - 1).Visibility = SyntaxTokens.KwPublic Or (A(Candidate - 1).Visibility = SyntaxTokens.KwFriend And LookupDomain = A(ModuleSymbols(ModuleIndex) - 1).LookupDomain) Then
                        If Selected <> 0 Then Reject T, N, D, AmbiguousName, AmbiguousType, ModuleIndex, Node: Exit Function
                        Selected = Candidate
                    End If
                End If
                Index = Index + 1
            Loop
            Candidate = FindSymbol(B, T, C.TokenCount, A, Buckets, Links, S, 0, ModuleRegion, First, LookupDomain)
            If Candidate <> 0 Then
                If A(Candidate - 1).Kind = SourceParser.ClassNode Then
                    If Selected <> 0 Then Reject T, N, D, AmbiguousName, AmbiguousType, ModuleIndex, Node: Exit Function
                    Selected = Candidate
                End If
            End If
        End If
    ElseIf Last - First = 2 Or Last - First = 4 Then
        If Last - First = 4 Then
            If Not PackageMatches(B, T, C.TokenCount, First, PackageName) And Not (LookupDomain = 2 And StandardPackageMatches(B, T, C.TokenCount, First)) Then Reject T, N, D, UnknownName, PackageNotFound, ModuleIndex, Node: Exit Function
            Candidate = FindSymbol(B, T, C.TokenCount, A, Buckets, Links, S, 0, ModuleRegion, First, LookupDomain)
            If Candidate <> 0 Then Reject T, N, D, Unsupported, PackageQualifiedModule, ModuleIndex, Node: Exit Function
            First = First + 2
        End If
        ModuleSymbol = FindSymbol(B, T, C.TokenCount, A, Buckets, Links, S, 0, ModuleRegion, First, LookupDomain)
        If ModuleSymbol <> 0 Then Selected = FindSymbol(B, T, C.TokenCount, A, Buckets, Links, S, ModuleSymbol, ValueRegion, First + 2, LookupDomain)
        If ModuleSymbol = 0 And N(Node - 1).TypeLastToken - N(Node - 1).TypeFirstToken = 2 Then
            If PackageMatches(B, T, C.TokenCount, First, PackageName) Or (LookupDomain = 2 And StandardPackageMatches(B, T, C.TokenCount, First)) Then
                Candidate = FindSymbol(B, T, C.TokenCount, A, Buckets, Links, S, 0, ModuleRegion, Last, LookupDomain)
                If Candidate <> 0 Then
                    If A(Candidate - 1).Kind = SourceParser.ClassNode Then Selected = Candidate
                End If
            End If
        End If
    End If
    If S.Work >= 4000000 Then Reject T, N, D, LimitExceeded, BindingWorkLimit, ModuleIndex, Node: Exit Function
    If Selected = 0 And LookupDomain = 0 And ModuleSymbol = 0 And N(Node - 1).TypeLastToken - N(Node - 1).TypeFirstToken <= 2 Then
        If Last = First Or Not PackageMatches(B, T, C.TokenCount, First, PackageName) Then
            ResolveTypeNode = ResolveTypeNode(B, T, N, C, PackageName, A, Buckets, Links, ModuleSymbols, S, D, Node, ModuleIndex, 2)
            Exit Function
        End If
    End If
    If Selected = 0 Then Reject T, N, D, UnknownName, TypeNotFound, ModuleIndex, Node: Exit Function
    If A(Selected - 1).Kind <> SourceParser.TypeNode And A(Selected - 1).Kind <> SourceParser.ClassNode And A(Selected - 1).Kind <> SourceParser.EnumNode Then Reject T, N, D, InvalidUse, InvalidDeclaredType, ModuleIndex, Node: Exit Function
    If A(Selected - 1).Visibility = SyntaxTokens.KwPrivate And A(Selected - 1).ModuleIndex <> ModuleIndex Then Reject T, N, D, UnknownName, TypeNotVisible, ModuleIndex, Node: Exit Function
    If A(Selected - 1).LookupDomain <> A(ModuleSymbols(ModuleIndex) - 1).LookupDomain And A(Selected - 1).Visibility <> SyntaxTokens.KwPublic Then Reject T, N, D, UnknownName, TypeNotVisible, ModuleIndex, Node: Exit Function
    ResolveTypeNode = Selected
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Resolves declared scalar or nominal signatures without evaluating values or computing layout.
Private Function ResolveSignatures(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SourceParser.SyntaxNode, ByRef C As ProjectSyntax.ProjectCounts, ByRef PackageName() As Byte, ByRef A() As BoundSymbol, ByRef Buckets() As Long, ByRef Links() As Long, ByRef ModuleSymbols() As Long, ByRef S As BindingState, ByRef D As BindingDiagnostic) As Boolean
    Dim Index As Long
    Dim Node As Long
    Dim Kind As Long
    Dim Code As Long
    Dim First As Long
    Dim Selected As Long
    On Error GoTo Failed
    Do While Index < S.Count
        If Not ContinueBinding(S) Then ResolveSignatures = Reject(T, N, D, LimitExceeded, BindingWorkLimit, -1, 0): Exit Function
        Node = A(Index).DeclarationNode
        Kind = A(Index).Kind
        If Kind = SourceParser.TypeNode Or Kind = SourceParser.ClassNode Then
            A(Index).TypeSymbol = Index + 1
            If Kind = SourceParser.ClassNode Then A(Index).TypeCode = SyntaxTokens.KwObject
        ElseIf Kind = SourceParser.VariableNode Or Kind = SourceParser.ConstantNode Or Kind = SourceParser.FieldNode Or Kind = SourceParser.ParameterNode Or Kind = SourceParser.FunctionNode Or Kind = ResultSymbol Then
            If Kind = SourceParser.ParameterNode Then
                If A(Index).PassingMode <> SyntaxTokens.KwByRef And A(Index).PassingMode <> SyntaxTokens.KwByVal Then ResolveSignatures = Reject(T, N, D, InvalidUse, MissingPassingMode, A(Index).ModuleIndex, Node): Exit Function
            End If
            Code = 0
            First = N(Node - 1).TypeFirstToken
            If First >= 0 Then Code = SyntaxTokens.DeclaredTypeCode(B, T, First, C.TokenCount)
            ' As in VB6, a variable, a parameter or a Function written without a type is a Variant.
            If SourceParser.HasNoWrittenType(N(Node - 1)) Then Code = SyntaxTokens.KwVariant
            If Code = SyntaxTokens.KwBoolean Or Code = SyntaxTokens.KwByte Or Code = SyntaxTokens.KwInteger Or Code = SyntaxTokens.KwLong Or Code = SyntaxTokens.KwLongLong Or Code = SyntaxTokens.KwSingle Or Code = SyntaxTokens.KwDouble Or Code = SyntaxTokens.KwString Or Code = SyntaxTokens.KwVariant Or Code = SyntaxTokens.KwObject Then
                If Kind = SourceParser.ConstantNode And (Code = SyntaxTokens.KwVariant Or Code = SyntaxTokens.KwObject) Then ResolveSignatures = Reject(T, N, D, InvalidUse, InvalidDeclaredType, A(Index).ModuleIndex, Node): Exit Function
                If First >= 0 Then
                    If N(Node - 1).TypeLastToken <> First Then ResolveSignatures = Reject(T, N, D, InvalidUse, InvalidDeclaredType, A(Index).ModuleIndex, Node): Exit Function
                End If
                A(Index).TypeCode = Code
            ElseIf Code = SyntaxTokens.KwAny Then
                ' The parser accepts Any only for a parameter of a library procedure.
                A(Index).TypeCode = Code
            ElseIf (Kind = SourceParser.ConstantNode Or A(Index).Region = HeldValueRegion) And First < 0 Then
                ' A constant written without a type has no type until its value is bound.
                ' Neither has the variable that holds the tested value of a Select Case or the object of a With.
                A(Index).TypeCode = 0
                ' The hidden parameter that tells whether an Optional argument was given is a Boolean.
                If Kind = SourceParser.ParameterNode Then A(Index).TypeCode = SyntaxTokens.KwBoolean
                ' A member of an Enum is a Long, whatever its value is written as.
                If Kind = SourceParser.ConstantNode And N(Node - 1).Value <> 0 Then A(Index).TypeCode = SyntaxTokens.KwLong
            Else
                If First < 0 Then ResolveSignatures = Reject(T, N, D, InvalidUse, InvalidDeclaredType, A(Index).ModuleIndex, Node): Exit Function
                Selected = ResolveTypeNode(B, T, N, C, PackageName, A, Buckets, Links, ModuleSymbols, S, D, Node, A(Index).ModuleIndex, A(Index).LookupDomain)
                If Selected = 0 Then Exit Function
                If Kind = SourceParser.ConstantNode And A(Selected - 1).Kind = SourceParser.ClassNode Then ResolveSignatures = Reject(T, N, D, InvalidUse, InvalidDeclaredType, A(Index).ModuleIndex, Node): Exit Function
                If A(Selected - 1).Kind = SourceParser.EnumNode Then
                    ' Something declared as an Enum is a Long and may hold any Long. VB6 refuses a constant declared so.
                    If Kind = SourceParser.ConstantNode Then ResolveSignatures = Reject(T, N, D, InvalidUse, InvalidDeclaredType, A(Index).ModuleIndex, Node): Exit Function
                    A(Index).TypeCode = SyntaxTokens.KwLong
                Else
                    A(Index).TypeSymbol = Selected
                    If A(Selected - 1).Kind = SourceParser.ClassNode Then A(Index).TypeCode = SyntaxTokens.KwObject
                End If
            End If
        End If
        Index = Index + 1
    Loop
    ResolveSignatures = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Recognizes the Main identifier by decoded bytes, independently of caller casing or brackets.
Private Function IsMain(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByVal Count As Long, ByVal Token As Long) As Boolean
    On Error GoTo Failed
    If SyntaxTokens.SpellingByte(B, T, Token, Count, 0) <> 109 Then Exit Function
    If SyntaxTokens.SpellingByte(B, T, Token, Count, 1) <> 97 Then Exit Function
    If SyntaxTokens.SpellingByte(B, T, Token, Count, 2) <> 105 Then Exit Function
    If SyntaxTokens.SpellingByte(B, T, Token, Count, 3) <> 110 Then Exit Function
    IsMain = SyntaxTokens.SpellingByte(B, T, Token, Count, 4) = -1
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Selects exactly one executable Main while leaving Library projects without an entry role.
Private Function SelectEntry(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SourceParser.SyntaxNode, ByRef C As ProjectSyntax.ProjectCounts, ByRef A() As BoundSymbol, ByRef S As BindingState, ByRef D As BindingDiagnostic, ByVal IsExecutable As Boolean, ByRef Entry As Long) As Boolean
    Dim Index As Long
    Dim Node As Long
    Dim Kind As Long
    On Error GoTo Failed
    If IsExecutable = False Then SelectEntry = True: Exit Function
    Do While Index < S.Count
        If Not ContinueBinding(S) Then SelectEntry = Reject(T, N, D, LimitExceeded, BindingWorkLimit, -1, 0): Exit Function
        Kind = A(Index).Kind
        If (Kind = SourceParser.SubNode Or Kind = SourceParser.FunctionNode) And A(Index).LookupDomain = 0 And Not IsInstanceMember(A, Index + 1) Then
            If IsMain(B, T, C.TokenCount, A(Index).NameToken) Then
                Node = A(Index).DeclarationNode
                If N(Node - 1).IsIntrinsic Or N(Node - 1).Value = SourceParser.LibraryProcedure Then SelectEntry = Reject(T, N, D, InvalidUse, IntrinsicEntry, A(Index).ModuleIndex, Node): Exit Function
                If A(Index).ParameterCount <> 0 Then SelectEntry = Reject(T, N, D, InvalidEntry, EntrySignature, A(Index).ModuleIndex, Node): Exit Function
                If Kind = SourceParser.FunctionNode Then
                    If A(Index).TypeCode <> SyntaxTokens.KwLong Or A(Index).ArrayRank <> 0 Then SelectEntry = Reject(T, N, D, InvalidEntry, EntrySignature, A(Index).ModuleIndex, Node): Exit Function
                End If
                If Entry <> 0 Then SelectEntry = Reject(T, N, D, InvalidEntry, EntryRepeated, A(Index).ModuleIndex, Node): Exit Function
                Entry = Index + 1
            End If
        End If
        Index = Index + 1
    Loop
    If Entry = 0 Then SelectEntry = Reject(T, N, D, InvalidEntry, EntryMissing, -1, 0): Exit Function
    SelectEntry = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Reuses arena validation and checks the separately supplied ASCII package identity.
Private Function ValidateProject(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SourceParser.SyntaxNode, ByRef M() As ProjectSyntax.ParsedModule, ByRef C As ProjectSyntax.ProjectCounts, ByRef PackageName() As Byte, ByRef D As BindingDiagnostic) As Boolean
    Dim Index As Long
    Dim Length As Long
    Dim Character As Long
    On Error GoTo Failed
    If ProjectSyntax.IsValidProject(B, T, N, M, C) = False Then ValidateProject = Reject(T, N, D, InvalidFacts, InvalidProject, -1, 0): Exit Function
    If C.ModuleCount = 0 Then ValidateProject = Reject(T, N, D, InvalidFacts, InvalidProject, -1, 0): Exit Function
    Length = ByteLength(PackageName)
    If Length < 1 Or Length > 128 Then ValidateProject = Reject(T, N, D, InvalidFacts, InvalidPackageName, -1, 0): Exit Function
    Do While Index < Length
        Character = PackageName(Index)
        If Character >= 65 And Character <= 90 Then Character = Character + 32
        If (Character < 97 Or Character > 122) And Character <> 95 Then
            If Index = 0 Or Character < 48 Or Character > 57 Then ValidateProject = Reject(T, N, D, InvalidFacts, InvalidPackageName, -1, 0): Exit Function
        End If
        Index = Index + 1
    Loop
    ValidateProject = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Checks tree ownership and reachability once, reusing the future node-to-symbol map as visit marks.
Private Function ValidateTrees(ByRef T() As SourceScanner.SourceToken, ByRef N() As SourceParser.SyntaxNode, ByRef M() As ProjectSyntax.ParsedModule, ByRef C As ProjectSyntax.ProjectCounts, ByRef Marks() As Long, ByRef S As BindingState, ByRef D As BindingDiagnostic) As Boolean
    Dim Index As Long
    Dim Node As Long
    Dim Root As Long
    Dim Child As Long
    Dim Parent As Long
    Dim Reached As Long
    On Error GoTo Failed
    Do While Index < C.ModuleCount
        If Not ContinueBinding(S) Then ValidateTrees = Reject(T, N, D, LimitExceeded, BindingWorkLimit, -1, 0): Exit Function
        Root = M(Index).RootNode
        Node = Root
        Reached = 0
        If N(Root - 1).Parent <> 0 Or N(Root - 1).NextSibling <> 0 Then ValidateTrees = Reject(T, N, D, InvalidFacts, InvalidTree, Index, Root): Exit Function
        Do
            If Not ContinueBinding(S) Then ValidateTrees = Reject(T, N, D, LimitExceeded, BindingWorkLimit, -1, 0): Exit Function
            If Charge(S) = False Then ValidateTrees = Reject(T, N, D, LimitExceeded, BindingWorkLimit, Index, Node): Exit Function
            If Marks(Node - 1) <> 0 Then ValidateTrees = Reject(T, N, D, InvalidFacts, InvalidTree, Index, Node): Exit Function
            Marks(Node - 1) = 1
            Reached = Reached + 1
            Child = N(Node - 1).FirstChild
            If Child <> 0 Then
                If N(Child - 1).Parent <> Node Then ValidateTrees = Reject(T, N, D, InvalidFacts, InvalidTree, Index, Child): Exit Function
                Node = Child
            Else
                If N(Node - 1).LastChild <> 0 Then ValidateTrees = Reject(T, N, D, InvalidFacts, InvalidTree, Index, Node): Exit Function
                Do
                    If Not ContinueBinding(S) Then ValidateTrees = Reject(T, N, D, LimitExceeded, BindingWorkLimit, -1, 0): Exit Function
                    If Node = Root Then Exit Do
                    If Charge(S) = False Then ValidateTrees = Reject(T, N, D, LimitExceeded, BindingWorkLimit, Index, Node): Exit Function
                    Parent = N(Node - 1).Parent
                    If Parent = 0 Then ValidateTrees = Reject(T, N, D, InvalidFacts, InvalidTree, Index, Node): Exit Function
                    Child = N(Node - 1).NextSibling
                    If Child <> 0 Then
                        If N(Child - 1).Parent <> Parent Then ValidateTrees = Reject(T, N, D, InvalidFacts, InvalidTree, Index, Child): Exit Function
                        Node = Child
                        Exit Do
                    End If
                    If N(Parent - 1).LastChild <> Node Then ValidateTrees = Reject(T, N, D, InvalidFacts, InvalidTree, Index, Parent): Exit Function
                    Node = Parent
                Loop
                If Node = Root Then Exit Do
            End If
        Loop
        If Reached <> M(Index).NodeCount Then ValidateTrees = Reject(T, N, D, InvalidFacts, InvalidTree, Index, Root): Exit Function
        Index = Index + 1
    Loop
    Index = 0
    Do While Index < C.NodeCount
        If Not ContinueBinding(S) Then ValidateTrees = Reject(T, N, D, LimitExceeded, BindingWorkLimit, -1, 0): Exit Function
        Marks(Index) = 0
        Index = Index + 1
    Loop
    ValidateTrees = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Rebuilds request-owned lookup workspaces from this pass's complete declaration result.
' Scratch arrays may change on failure; State.Count becomes nonzero only after success.
' Consumers retain the matching immutable project and symbols while using this index.
Public Function TryBuildIndex(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SourceParser.SyntaxNode, ByRef C As ProjectSyntax.ProjectCounts, ByRef A() As BoundSymbol, ByVal SymbolCount As Long, ByRef Buckets() As Long, ByRef Links() As Long, ByRef NodeSymbols() As Long, ByRef ModuleSymbols() As Long, ByRef State As BindingState) As Boolean
    Dim Index As Long
    Dim Node As Long
    Dim Bucket As Long
    Dim ModuleIndex As Long
    On Error GoTo Failed
    State.Count = 0
    State.Capacity = 0
    State.Work = 0
    State.CancelRemaining = 0
    State.CancelledObserved = False
    If SymbolCount < 1 Then Exit Function
    If C.NodeCount < 1 Or C.ModuleCount < 1 Then Exit Function
    If ResizeIndex(Buckets, 32749, False) = False Then Exit Function
    If ResizeIndex(Links, SymbolCount, False) = False Then Exit Function
    If ResizeIndex(NodeSymbols, C.NodeCount, False) = False Then Exit Function
    If ResizeIndex(ModuleSymbols, C.ModuleCount, False) = False Then Exit Function
    Do While Index < SymbolCount
        If Not ContinueBinding(State) Then Exit Function
        If Charge(State) = False Then Exit Function
        Node = A(Index).DeclarationNode
        ModuleIndex = A(Index).ModuleIndex
        If Node < 1 Or Node > C.NodeCount Or ModuleIndex < 0 Or ModuleIndex >= C.ModuleCount Then Exit Function
        If A(Index).NameToken < 0 Or A(Index).NameToken >= C.TokenCount Then Exit Function
        If A(Index).ScopeSymbol < 0 Or A(Index).ScopeSymbol > SymbolCount Then Exit Function
        If A(Index).LookupDomain < 0 Or A(Index).LookupDomain > 2 Then Exit Function
        If A(Index).ScopeSymbol <> 0 Then
            If A(A(Index).ScopeSymbol - 1).LookupDomain <> A(Index).LookupDomain Then Exit Function
        End If
        If A(Index).Kind = ResultSymbol Then
            If N(Node - 1).Kind <> SourceParser.FunctionNode Then Exit Function
        Else
            If N(Node - 1).Kind <> A(Index).Kind Then Exit Function
        End If
        If N(Node - 1).NameToken <> A(Index).NameToken Then Exit Function
        Bucket = NameHash(B, T, C.TokenCount, A(Index).NameToken, A(Index).ScopeSymbol, A(Index).Region, A(Index).LookupDomain, State)
        Links(Index) = Buckets(Bucket)
        Buckets(Bucket) = Index + 1
        If A(Index).Kind <> ResultSymbol Then
            If NodeSymbols(Node - 1) <> 0 Then Exit Function
            NodeSymbols(Node - 1) = Index + 1
        End If
        If A(Index).Kind = SourceParser.ModuleNode Or A(Index).Kind = SourceParser.ClassNode Then
            If ModuleSymbols(ModuleIndex) <> 0 Then Exit Function
            ModuleSymbols(ModuleIndex) = Index + 1
        End If
        Index = Index + 1
    Loop
    Index = 0
    Do While Index < C.ModuleCount
        If Not ContinueBinding(State) Then Exit Function
        If ModuleSymbols(Index) = 0 Then Exit Function
        Index = Index + 1
    Loop
    Index = 0
    Do While Index < SymbolCount
        If Not ContinueBinding(State) Then Exit Function
        If A(ModuleSymbols(A(Index).ModuleIndex) - 1).LookupDomain <> A(Index).LookupDomain Then Exit Function
        Index = Index + 1
    Loop
    State.Count = SymbolCount
    State.Capacity = SymbolCount
    TryBuildIndex = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Publishes declaration facts atomically; expression checking, layouts and primitive authority remain later passes.
Public Function TryBindDeclarations(ByRef Bytes() As Byte, ByRef Tokens() As SourceScanner.SourceToken, ByRef Nodes() As SourceParser.SyntaxNode, ByRef Modules() As ProjectSyntax.ParsedModule, ByRef Counts As ProjectSyntax.ProjectCounts, ByRef PackageName() As Byte, ByVal IsExecutable As Boolean, ByRef Symbols() As BoundSymbol, ByRef SymbolCount As Long, ByRef EntrySymbol As Long, ByRef Diagnostic As BindingDiagnostic) As Boolean
    Dim Candidate() As BoundSymbol
    Dim Buckets() As Long
    Dim Links() As Long
    Dim NodeSymbols() As Long
    Dim ModuleSymbols() As Long
    Dim State As BindingState
    Dim Entry As Long
    On Error GoTo StorageFailure
    SymbolCount = 0
    EntrySymbol = 0
    Diagnostic.Code = 0
    Diagnostic.Reason = 0
    Diagnostic.ModuleIndex = -1
    Diagnostic.Node = 0
    Diagnostic.TokenIndex = -1
    Diagnostic.ByteOffset = 0
    Diagnostic.Utf16Offset = 1
    Diagnostic.Line = 1
    Diagnostic.Column = 1
    If Not ContinueBinding(State) Then Diagnostic.Code = SourceScanner.Cancelled: GoTo Rejected
    If ValidateProject(Bytes, Tokens, Nodes, Modules, Counts, PackageName, Diagnostic) = False Then GoTo Rejected
    If ResizeIndex(Buckets, 32749, False) = False Then GoTo StorageFailure
    If ResizeIndex(NodeSymbols, Counts.NodeCount, False) = False Then GoTo StorageFailure
    If ResizeIndex(ModuleSymbols, Counts.ModuleCount, False) = False Then GoTo StorageFailure
    If ValidateTrees(Tokens, Nodes, Modules, Counts, NodeSymbols, State, Diagnostic) = False Then GoTo Rejected
    If CollectTop(Bytes, Tokens, Nodes, Modules, Counts, Candidate, Buckets, Links, NodeSymbols, ModuleSymbols, State, Diagnostic) = False Then GoTo Rejected
    If CheckPropertyNames(Bytes, Tokens, Nodes, Counts, Candidate, Buckets, Links, State, Diagnostic) = False Then GoTo Rejected
    If CollectMembers(Bytes, Tokens, Nodes, Counts, Candidate, Buckets, Links, NodeSymbols, State, Diagnostic) = False Then GoTo Rejected
    If CollectLocals(Bytes, Tokens, Nodes, Modules, Counts, Candidate, Buckets, Links, NodeSymbols, State, Diagnostic) = False Then GoTo Rejected
    If ResolveSignatures(Bytes, Tokens, Nodes, Counts, PackageName, Candidate, Buckets, Links, ModuleSymbols, State, Diagnostic) = False Then GoTo Rejected
    If SelectEntry(Bytes, Tokens, Nodes, Counts, Candidate, State, Diagnostic, IsExecutable, Entry) = False Then GoTo Rejected
    If State.CancelledObserved Then Diagnostic.Code = SourceScanner.Cancelled: Diagnostic.Reason = 0: GoTo Rejected
    Symbols = Candidate
    SymbolCount = State.Count
    EntrySymbol = Entry
    TryBindDeclarations = True
    Exit Function
Rejected:
    If State.CancelledObserved And Diagnostic.Code = LimitExceeded And Diagnostic.Reason = BindingWorkLimit Then
        Diagnostic.Code = SourceScanner.Cancelled
        Diagnostic.Reason = 0
    End If
    If Diagnostic.ModuleIndex >= 0 And Diagnostic.ModuleIndex < Counts.ModuleCount Then
        If Modules(Diagnostic.ModuleIndex).ByteBase >= 0 And Modules(Diagnostic.ModuleIndex).ByteBase <= Diagnostic.ByteOffset Then
            Diagnostic.ByteOffset = Diagnostic.ByteOffset - Modules(Diagnostic.ModuleIndex).ByteBase
        End If
    End If
    Exit Function
StorageFailure:
    SymbolCount = 0
    EntrySymbol = 0
    Diagnostic.Code = OutOfStorage
    Diagnostic.Reason = SymbolStorage
    Diagnostic.ModuleIndex = -1
    Diagnostic.Node = 0
    Diagnostic.TokenIndex = -1
    Diagnostic.ByteOffset = 0
    Diagnostic.Utf16Offset = 1
    Diagnostic.Line = 1
    Diagnostic.Column = 1
End Function
