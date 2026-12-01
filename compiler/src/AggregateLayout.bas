Attribute VB_Name = "AggregateLayout"
' Computes bounded logical cell layouts from freshly checked project syntax without assigning native frame addresses.

' Reasons this module reports. The codes are DeclarationBinder's; the numbers are part of the
' compiler's output and tests assert them, so do not renumber them.

' Reasons reported with DeclarationBinder.InvalidUse: a declaration is not valid.
Private Const EmptyRecord As Long = 44

' Reasons reported with DeclarationBinder.LimitExceeded: a size or nesting limit was exceeded.
Private Const RecordNestingTooDeep As Long = 41
Private Const RecordTooLarge As Long = 42
Private Const StorageTooLarge As Long = 43
Private Const ArrayTooLarge As Long = 45

' Reasons reported with DeclarationBinder.OutOfStorage: layout storage could not be allocated; Err keeps its number.
Private Const LayoutStorage As Long = 1

' Reasons reported with DeclarationBinder.Unsupported: the source uses a feature the compiler does not support yet.
Private Const RecursiveRecord As Long = 40
Private Const ArrayInClass As Long = 48

' Reasons reported with DeclarationBinder.InvalidFacts: the facts handed over by an earlier stage are inconsistent.
Private Const InvalidArrayShape As Long = 46
Private Const InvalidFieldFacts As Long = 47
Public Type StorageFact
    ElementCells As Long
    StorageCells As Long
    FieldOffset As Long
    ManagedReferences As Long
    InstanceCells As Long
    InstanceReferences As Long
End Type

' Allocates private layout facts before independent publication.
Private Intrinsic Function ResizeFacts(ByRef Values() As StorageFact, ByVal Count As Long, ByVal Preserve As Boolean) As Boolean
Attribute ResizeFacts.UBE_Primitive = "Array.TryResize"
End Function

' Allocates per-type visitation state for bounded recursive layout.
Private Intrinsic Function ResizeStates(ByRef Values() As Long, ByVal Count As Long, ByVal Preserve As Boolean) As Boolean
Attribute ResizeStates.UBE_Primitive = "Array.TryResize"
End Function

Private Intrinsic Function SymbolLength(ByRef Values() As DeclarationBinder.BoundSymbol) As Long
Attribute SymbolLength.UBE_Primitive = "Array.Length"
End Function

Private Intrinsic Function ExpressionLength(ByRef Values() As ExpressionBinder.BoundExpression) As Long
Attribute ExpressionLength.UBE_Primitive = "Array.Length"
End Function

Private Intrinsic Function MoveFacts(ByRef Destination() As StorageFact, ByRef Source() As StorageFact) As Boolean
Attribute MoveFacts.UBE_Primitive = "Array.Move"
End Function

Private Function Checkpoint(ByRef D As DeclarationBinder.BindingDiagnostic, ByRef Remaining As Long) As Boolean
    If D.Code <> 0 Then Exit Function
    If Remaining = 0 Then
        If ThreadPrimitives.StopRequested() Then D.Code = SourceScanner.Cancelled: D.Reason = 0: Exit Function
        Remaining = 256
    End If
    Remaining = Remaining - 1
    Checkpoint = True
End Function
' Reports a located layout rejection using source-local coordinates and retained global identities.
Private Function Reject(ByRef N() As SourceParser.SyntaxNode, ByRef M() As ProjectSyntax.ParsedModule, ByRef A() As DeclarationBinder.BoundSymbol, ByRef D As DeclarationBinder.BindingDiagnostic, ByVal Symbol As Long, ByVal Code As Long, ByVal Reason As Long) As Boolean
    Dim Node As Long
    Dim ModuleIndex As Long
    On Error GoTo Failed
    If D.Code <> 0 Then Exit Function
    Node = A(Symbol - 1).DeclarationNode
    ModuleIndex = A(Symbol - 1).ModuleIndex
    D.Code = Code
    D.Reason = Reason
    D.ModuleIndex = ModuleIndex
    D.Node = Node
    D.TokenIndex = N(Node - 1).FirstToken
    D.ByteOffset = N(Node - 1).ByteStart - M(ModuleIndex).ByteBase
    D.Utf16Offset = N(Node - 1).Utf16Start
    D.Line = N(Node - 1).Line
    D.Column = N(Node - 1).Column
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Flattens finite records in field declaration order and rejects storage cycles even in unused types.
Private Function LayoutRecord(ByRef N() As SourceParser.SyntaxNode, ByRef M() As ProjectSyntax.ParsedModule, ByRef A() As DeclarationBinder.BoundSymbol, ByRef F() As StorageFact, ByRef State() As Long, ByRef D As DeclarationBinder.BindingDiagnostic, ByVal Symbol As Long, ByVal Depth As Long) As Boolean
    Dim Remaining As Long
    Dim Field As Long
    Dim Cells As Long
    Dim Count As Long
    Dim Managed As Long
    On Error GoTo Failed
    If State(Symbol - 1) = 2 Then LayoutRecord = True: Exit Function
    If State(Symbol - 1) = 1 Then LayoutRecord = Reject(N, M, A, D, Symbol, DeclarationBinder.Unsupported, RecursiveRecord): Exit Function
    If Depth >= 64 Then LayoutRecord = Reject(N, M, A, D, Symbol, DeclarationBinder.LimitExceeded, RecordNestingTooDeep): Exit Function
    State(Symbol - 1) = 1
    Field = A(Symbol - 1).FirstField
    Do While Field <> 0
        If Not Checkpoint(D, Remaining) Then Exit Function
        Cells = 1
        If ManagedLayouts.IsRecordValue(A(Field - 1).TypeCode, A(Field - 1).TypeSymbol) Then
            If Not LayoutRecord(N, M, A, F, State, D, A(Field - 1).TypeSymbol, Depth + 1) Then Exit Function
            Cells = F(A(Field - 1).TypeSymbol - 1).StorageCells
        End If
        If Cells > 128 - Count Then LayoutRecord = Reject(N, M, A, D, Field, DeclarationBinder.LimitExceeded, RecordTooLarge): Exit Function
        F(Field - 1).FieldOffset = Count
        F(Field - 1).ElementCells = Cells
        F(Field - 1).StorageCells = Cells
        F(Field - 1).ManagedReferences = 0
        If ManagedLayouts.IsManagedScalar(A(Field - 1).TypeCode) Then F(Field - 1).ManagedReferences = 1
        If ManagedLayouts.IsRecordValue(A(Field - 1).TypeCode, A(Field - 1).TypeSymbol) Then F(Field - 1).ManagedReferences = F(A(Field - 1).TypeSymbol - 1).ManagedReferences
        Managed = Managed + F(Field - 1).ManagedReferences
        Count = Count + Cells
        Field = A(Field - 1).NextField
    Loop
    If Count = 0 Then LayoutRecord = Reject(N, M, A, D, Symbol, DeclarationBinder.InvalidUse, EmptyRecord): Exit Function
    F(Symbol - 1).ElementCells = Count
    F(Symbol - 1).StorageCells = Count
    F(Symbol - 1).ManagedReferences = Managed
    State(Symbol - 1) = 2
    LayoutRecord = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Computes fixed owner size from checked bounds without overflowing signed arithmetic.
Private Function ArrayCells(ByRef E As ExpressionBinder.BoundExpression, ByVal Stride As Long, ByRef Cells As Long) As Boolean
    Dim Count As LongLong
    Dim Difference As LongLong
    Dim Total As LongLong
    Total = 4
    Dim TypeCode As Long
    Dim Reason As Long
    Dim Index As Long
    On Error GoTo Failed
    If Stride < 1 Or Stride > 128 Then Exit Function
    If Not ConstantValues.TryBinary(SyntaxTokens.SymMinus, E.UpperBound, SyntaxTokens.KwLongLong, E.LowerBound, SyntaxTokens.KwLongLong, Difference, TypeCode, Reason) Then Exit Function
    If Not ConstantValues.TryBinary(SyntaxTokens.SymPlus, Difference, SyntaxTokens.KwLongLong, 1, SyntaxTokens.KwLongLong, Count, TypeCode, Reason) Then Exit Function
    If Count < 1 Or Count > 1048576 Then Exit Function
    ' At most 128 additions of at most 1048576 cells fit Long; retain LongLong intermediates explicitly.
    Do While Index < Stride
        Total = Total + Count
        Index = Index + 1
    Loop
    If Total > 2147483647 Then Exit Function
    Cells = Total
    ArrayCells = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Rejects malformed retained array shape tags before expression binding can interpret their bounds.
Private Function ValidArrayShapes(ByRef N() As SourceParser.SyntaxNode, ByRef M() As ProjectSyntax.ParsedModule, ByRef A() As DeclarationBinder.BoundSymbol, ByVal Count As Long, ByRef D As DeclarationBinder.BindingDiagnostic) As Boolean
    Dim Remaining As Long
    Dim Index As Long
    Dim Shape As Long
    Dim LowerNode As Long
    Dim UpperNode As Long
    On Error GoTo Failed
    Do While Index < Count
        If Not Checkpoint(D, Remaining) Then Exit Function
        If A(Index).ArrayRank <> 0 Then
            Shape = N(A(Index).DeclarationNode - 1).FirstChild
            If Shape = 0 Then ValidArrayShapes = Reject(N, M, A, D, Index + 1, DeclarationBinder.InvalidFacts, InvalidArrayShape): Exit Function
            If N(Shape - 1).Kind <> SourceParser.ArrayShapeNode Then ValidArrayShapes = Reject(N, M, A, D, Index + 1, DeclarationBinder.InvalidFacts, InvalidArrayShape): Exit Function
            If N(Shape - 1).Value <> 1 And N(Shape - 1).Value <> 2 Then ValidArrayShapes = Reject(N, M, A, D, Index + 1, DeclarationBinder.InvalidFacts, InvalidArrayShape): Exit Function
            LowerNode = N(Shape - 1).FirstChild
            If N(Shape - 1).Value = 2 Then
                If LowerNode <> 0 Or N(Shape - 1).LastChild <> 0 Then ValidArrayShapes = Reject(N, M, A, D, Index + 1, DeclarationBinder.InvalidFacts, InvalidArrayShape): Exit Function
            Else
                If LowerNode = 0 Then ValidArrayShapes = Reject(N, M, A, D, Index + 1, DeclarationBinder.InvalidFacts, InvalidArrayShape): Exit Function
                UpperNode = N(LowerNode - 1).NextSibling
                If UpperNode = 0 Then ValidArrayShapes = Reject(N, M, A, D, Index + 1, DeclarationBinder.InvalidFacts, InvalidArrayShape): Exit Function
                If N(UpperNode - 1).NextSibling <> 0 Or N(Shape - 1).LastChild <> UpperNode Then ValidArrayShapes = Reject(N, M, A, D, Index + 1, DeclarationBinder.InvalidFacts, InvalidArrayShape): Exit Function
            End If
            If A(Index).Kind = SourceParser.ParameterNode And N(Shape - 1).Value <> 2 Then ValidArrayShapes = Reject(N, M, A, D, Index + 1, DeclarationBinder.InvalidFacts, InvalidArrayShape): Exit Function
        End If
        Index = Index + 1
    Loop
    ValidArrayShapes = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Assigns declaration sizes while distinguishing owned descriptors from borrowed array parameters.
Private Function LayoutValues(ByRef N() As SourceParser.SyntaxNode, ByRef M() As ProjectSyntax.ParsedModule, ByRef A() As DeclarationBinder.BoundSymbol, ByVal Count As Long, ByRef E() As ExpressionBinder.BoundExpression, ByRef F() As StorageFact, ByRef D As DeclarationBinder.BindingDiagnostic) As Boolean
    Dim Remaining As Long
    Dim Index As Long
    Dim Kind As Long
    Dim Node As Long
    Dim Cells As Long
    Dim Scope As Long
    Dim ModuleCells As Long
    On Error GoTo Failed
    Do While Index < Count
        If Not Checkpoint(D, Remaining) Then Exit Function
        Kind = A(Index).Kind
        Node = A(Index).DeclarationNode
        If Kind <> SourceParser.TypeNode And Kind <> SourceParser.FieldNode Then
            Cells = 0
            If A(Index).TypeCode = SyntaxTokens.KwBoolean Or ManagedLayouts.IsManagedScalar(A(Index).TypeCode) Or ConstantValues.IsNumeric(A(Index).TypeCode) Then Cells = 1
            If ManagedLayouts.IsRecordValue(A(Index).TypeCode, A(Index).TypeSymbol) Then Cells = F(A(Index).TypeSymbol - 1).StorageCells
            F(Index).ElementCells = Cells
            F(Index).StorageCells = Cells
            If ManagedLayouts.IsManagedScalar(A(Index).TypeCode) Then F(Index).ManagedReferences = 1
            If ManagedLayouts.IsRecordValue(A(Index).TypeCode, A(Index).TypeSymbol) Then F(Index).ManagedReferences = F(A(Index).TypeSymbol - 1).ManagedReferences
            If A(Index).ArrayRank <> 0 Then
                If Kind = SourceParser.ParameterNode Then
                    F(Index).StorageCells = 0
                ElseIf E(Node - 1).HasBounds Then
                    If Not ArrayCells(E(Node - 1), Cells, F(Index).StorageCells) Then LayoutValues = Reject(N, M, A, D, Index + 1, DeclarationBinder.LimitExceeded, ArrayTooLarge): Exit Function
                Else
                    F(Index).StorageCells = 4
                End If
            End If
        End If
        If Kind = SourceParser.VariableNode Then
            Scope = A(Index).ScopeSymbol
            If A(Scope - 1).Kind = SourceParser.ModuleNode Then
                Cells = F(Index).StorageCells
                If Cells < 1 Or Cells > 65536 - ModuleCells Then LayoutValues = Reject(N, M, A, D, Index + 1, DeclarationBinder.LimitExceeded, StorageTooLarge): Exit Function
                ModuleCells = ModuleCells + Cells
            End If
        End If
        Index = Index + 1
    Loop
    LayoutValues = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Computes instance payloads separately from the one-cell class reference value.
Private Function LayoutInstances(ByRef N() As SourceParser.SyntaxNode, ByRef M() As ProjectSyntax.ParsedModule, ByRef A() As DeclarationBinder.BoundSymbol, ByVal Count As Long, ByRef F() As StorageFact, ByRef D As DeclarationBinder.BindingDiagnostic) As Boolean
    Dim Remaining As Long
    Dim Index As Long
    Dim Field As Long
    Dim Seen As Long
    Dim Cells As Long
    Dim References As Long
    On Error GoTo Failed
    Do While Index < Count
        If Not Checkpoint(D, Remaining) Then Exit Function
        If A(Index).Kind = SourceParser.ClassNode Then
            Field = A(Index).FirstField
            Cells = 0
            References = 0
            Seen = 0
            Do While Field <> 0
                If Not Checkpoint(D, Remaining) Then Exit Function
                If Field < 1 Or Field > Count Or Seen >= Count Then LayoutInstances = Reject(N, M, A, D, Index + 1, DeclarationBinder.InvalidFacts, InvalidFieldFacts): Exit Function
                If A(Field - 1).Kind <> SourceParser.VariableNode Or A(Field - 1).ScopeSymbol <> Index + 1 Then LayoutInstances = Reject(N, M, A, D, Index + 1, DeclarationBinder.InvalidFacts, InvalidFieldFacts): Exit Function
                If A(Field - 1).ArrayRank <> 0 Then LayoutInstances = Reject(N, M, A, D, Field, DeclarationBinder.Unsupported, ArrayInClass): Exit Function
                If F(Field - 1).StorageCells < 1 Or F(Field - 1).StorageCells > 65536 - Cells Then LayoutInstances = Reject(N, M, A, D, Field, DeclarationBinder.LimitExceeded, StorageTooLarge): Exit Function
                F(Field - 1).FieldOffset = Cells
                Cells = Cells + F(Field - 1).StorageCells
                References = References + F(Field - 1).ManagedReferences
                Seen = Seen + 1
                Field = A(Field - 1).NextField
            Loop
            F(Index).InstanceCells = Cells
            F(Index).InstanceReferences = References
        End If
        Index = Index + 1
    Loop
    LayoutInstances = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Projects logical expression sizes and relative field offsets without allocating frame slots or payloads.
Private Function ProjectFacts(ByRef N() As SourceParser.SyntaxNode, ByRef C As ProjectSyntax.ProjectCounts, ByRef A() As DeclarationBinder.BoundSymbol, ByVal Count As Long, ByRef E() As ExpressionBinder.BoundExpression, ByRef SymbolFacts() As StorageFact, ByRef Candidate() As StorageFact, ByRef D As DeclarationBinder.BindingDiagnostic) As Boolean
    Dim Remaining As Long
    Dim Index As Long
    Dim Symbol As Long
    Dim Cells As Long
    Dim Node As Long
    On Error GoTo Failed
    Do While Index < C.NodeCount
        If Not Checkpoint(D, Remaining) Then Exit Function
        Symbol = E(Index).SymbolIndex
        If Symbol <> 0 Then
            Candidate(Index) = SymbolFacts(Symbol - 1)
        Else
            Cells = 0
            If E(Index).TypeCode = SyntaxTokens.KwBoolean Or ManagedLayouts.IsManagedScalar(E(Index).TypeCode) Or ConstantValues.IsNumeric(E(Index).TypeCode) Then Cells = 1
            If ManagedLayouts.IsRecordValue(E(Index).TypeCode, E(Index).TypeSymbol) Then Cells = SymbolFacts(E(Index).TypeSymbol - 1).StorageCells
            Candidate(Index).ElementCells = Cells
            Candidate(Index).StorageCells = Cells
            If ManagedLayouts.IsManagedScalar(E(Index).TypeCode) Then Candidate(Index).ManagedReferences = 1
            If ManagedLayouts.IsRecordValue(E(Index).TypeCode, E(Index).TypeSymbol) Then Candidate(Index).ManagedReferences = SymbolFacts(E(Index).TypeSymbol - 1).ManagedReferences
            If E(Index).ArrayRank <> 0 Then Candidate(Index).StorageCells = 0
        End If
        Index = Index + 1
    Loop
    Index = 0
    Do While Index < Count
        If Not Checkpoint(D, Remaining) Then Exit Function
        Node = A(Index).DeclarationNode
        Candidate(Node - 1) = SymbolFacts(Index)
        Index = Index + 1
    Loop
    ProjectFacts = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Revalidates source semantics and publishes an independent complete layout only after all bounds pass.
Public Function TryLayout(ByRef Bytes() As Byte, ByRef Tokens() As SourceScanner.SourceToken, ByRef Nodes() As SourceParser.SyntaxNode, ByRef Modules() As ProjectSyntax.ParsedModule, ByRef Counts As ProjectSyntax.ProjectCounts, ByRef PackageName() As Byte, ByVal IsExecutable As Boolean, ByRef Layout() As StorageFact, ByRef LayoutCount As Long, ByRef Diagnostic As DeclarationBinder.BindingDiagnostic) As Boolean
    Dim Symbols() As DeclarationBinder.BoundSymbol
    Dim Expressions() As ExpressionBinder.BoundExpression
    Dim TextArena() As Byte
    Dim TextUsed As Long
    Dim SymbolCount As Long
    Dim ExpressionCount As Long
    Dim EntrySymbol As Long
    On Error GoTo StorageFailure
    LayoutCount = 0
    If Not DeclarationBinder.TryBindDeclarations(Bytes, Tokens, Nodes, Modules, Counts, PackageName, IsExecutable, Symbols, SymbolCount, EntrySymbol, Diagnostic) Then Exit Function
    If Not ValidArrayShapes(Nodes, Modules, Symbols, SymbolCount, Diagnostic) Then Exit Function
    If Not ExpressionBinder.TryBindExpressions(Bytes, Tokens, Nodes, Modules, Counts, PackageName, IsExecutable, Expressions, ExpressionCount, TextArena, TextUsed, Diagnostic) Then Exit Function
    ExpressionBinder.ApplyConstantValueTypes Symbols, SymbolCount, Expressions
    TryLayout = TryLayoutPrepared(Bytes, Tokens, Nodes, Modules, Counts, Symbols, SymbolCount, Expressions, ExpressionCount, Layout, LayoutCount, Diagnostic)
    Exit Function
StorageFailure:
    LayoutCount = 0
    Diagnostic.Code = DeclarationBinder.OutOfStorage
    Diagnostic.Reason = LayoutStorage
    Diagnostic.ModuleIndex = -1
    Diagnostic.Node = 0
    Diagnostic.TokenIndex = -1
    Diagnostic.ByteOffset = 0
    Diagnostic.Utf16Offset = 1
    Diagnostic.Line = 1
    Diagnostic.Column = 1
End Function

' Consumes the matching immutable declaration/expression facts already checked by this request.
' Rechecks structural provenance before using layout-driving fields; standalone TryLayout still binds source.
Public Function TryLayoutPrepared(ByRef Bytes() As Byte, ByRef Tokens() As SourceScanner.SourceToken, ByRef Nodes() As SourceParser.SyntaxNode, ByRef Modules() As ProjectSyntax.ParsedModule, ByRef Counts As ProjectSyntax.ProjectCounts, ByRef Symbols() As DeclarationBinder.BoundSymbol, ByVal SymbolCount As Long, ByRef Expressions() As ExpressionBinder.BoundExpression, ByVal ExpressionCount As Long, ByRef Layout() As StorageFact, ByRef LayoutCount As Long, ByRef Diagnostic As DeclarationBinder.BindingDiagnostic) As Boolean
    Dim Remaining As Long
    Dim SymbolFacts() As StorageFact
    Dim Candidate() As StorageFact
    Dim States() As Long
    Dim Buckets() As Long
    Dim Links() As Long
    Dim NodeSymbols() As Long
    Dim ModuleSymbols() As Long
    Dim Lookup As DeclarationBinder.BindingState
    Dim Index As Long
    Dim Selected As Long
    Dim Moved As Boolean
    On Error GoTo StorageFailure
    LayoutCount = 0
    If Not ProjectSyntax.IsValidProject(Bytes, Tokens, Nodes, Modules, Counts) Then GoTo InvalidFacts
    If SymbolCount < 1 Or SymbolCount > SymbolLength(Symbols) Or ExpressionCount <> Counts.NodeCount Or ExpressionCount > ExpressionLength(Expressions) Then GoTo InvalidFacts
    If Not DeclarationBinder.TryBuildIndex(Bytes, Tokens, Nodes, Counts, Symbols, SymbolCount, Buckets, Links, NodeSymbols, ModuleSymbols, Lookup) Then
        If Lookup.CancelledObserved Then
            If Diagnostic.Code = 0 Then Diagnostic.Code = SourceScanner.Cancelled: Diagnostic.Reason = 0
            Exit Function
        End If
        If Err.Number = 7 Then GoTo StorageFailure
        GoTo InvalidFacts
    End If
    If Not ValidArrayShapes(Nodes, Modules, Symbols, SymbolCount, Diagnostic) Then Exit Function
    Do While Index < SymbolCount
        If Not Checkpoint(Diagnostic, Remaining) Then Exit Function
        If Symbols(Index).LookupDomain <> Modules(Symbols(Index).ModuleIndex).LookupDomain Then GoTo InvalidFacts
        Selected = Symbols(Index).TypeSymbol
        If Selected < 0 Or Selected > SymbolCount Then GoTo InvalidFacts
        If Selected > 0 Then
            If Symbols(Selected - 1).Kind = SourceParser.ClassNode Then
                If Symbols(Index).TypeCode <> SyntaxTokens.KwObject Then GoTo InvalidFacts
            ElseIf Symbols(Selected - 1).Kind <> SourceParser.TypeNode Or Symbols(Index).TypeCode <> 0 Then
                GoTo InvalidFacts
            End If
        End If
        Index = Index + 1
    Loop
    Index = 0
    Do While Index < ExpressionCount
        If Not Checkpoint(Diagnostic, Remaining) Then Exit Function
        Selected = Expressions(Index).SymbolIndex
        If Selected < 0 Or Selected > SymbolCount Then GoTo InvalidFacts
        Selected = Expressions(Index).TypeSymbol
        If Selected < 0 Or Selected > SymbolCount Then GoTo InvalidFacts
        If Selected > 0 Then
            If Symbols(Selected - 1).Kind = SourceParser.ClassNode Then
                If Expressions(Index).TypeCode <> SyntaxTokens.KwObject Then GoTo InvalidFacts
            ElseIf Symbols(Selected - 1).Kind <> SourceParser.TypeNode Or Expressions(Index).TypeCode <> 0 Then
                GoTo InvalidFacts
            End If
        End If
        If Expressions(Index).ArrayRank < 0 Or Expressions(Index).ArrayRank > 1 Then GoTo InvalidFacts
        Index = Index + 1
    Loop
    Index = 0
    If Not ResizeFacts(SymbolFacts, SymbolCount, False) Then GoTo StorageFailure
    If Not ResizeStates(States, SymbolCount, False) Then GoTo StorageFailure
    If Not ResizeFacts(Candidate, Counts.NodeCount, False) Then GoTo StorageFailure
    Do While Index < SymbolCount
        If Not Checkpoint(Diagnostic, Remaining) Then Exit Function
        If Symbols(Index).Kind = SourceParser.TypeNode Then
            If Not LayoutRecord(Nodes, Modules, Symbols, SymbolFacts, States, Diagnostic, Index + 1, 0) Then Exit Function
        End If
        Index = Index + 1
    Loop
    If Not LayoutValues(Nodes, Modules, Symbols, SymbolCount, Expressions, SymbolFacts, Diagnostic) Then Exit Function
    If Not LayoutInstances(Nodes, Modules, Symbols, SymbolCount, SymbolFacts, Diagnostic) Then Exit Function
    If Not ProjectFacts(Nodes, Counts, Symbols, SymbolCount, Expressions, SymbolFacts, Candidate, Diagnostic) Then Exit Function
    Moved = MoveFacts(Layout, Candidate)
    LayoutCount = Counts.NodeCount
    TryLayoutPrepared = True
    Exit Function
InvalidFacts:
    Diagnostic.Code = DeclarationBinder.InvalidFacts
    Diagnostic.Reason = InvalidFieldFacts
    Exit Function
StorageFailure:
    LayoutCount = 0
    Diagnostic.Code = DeclarationBinder.OutOfStorage
    Diagnostic.Reason = LayoutStorage
    Diagnostic.ModuleIndex = -1
    Diagnostic.Node = 0
    Diagnostic.TokenIndex = -1
    Diagnostic.ByteOffset = 0
    Diagnostic.Utf16Offset = 1
    Diagnostic.Line = 1
    Diagnostic.Column = 1
End Function
