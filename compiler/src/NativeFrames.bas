Attribute VB_Name = "NativeFrames"
' Emits invocation-local control cells, preallocated storage and balanced native returns.

Private Intrinsic Function ResizeNumbers(ByRef Values() As Long, ByVal Count As Long, ByVal Preserve As Boolean) As Boolean
Attribute ResizeNumbers.UBE_Primitive = "Array.TryResize"
End Function

' Walks one lexical subtree without rescanning other procedures or recursively consuming host frames.
Public Function NextInScope(ByRef N() As SourceParser.SyntaxNode, ByVal Root As Long, ByVal Node As Long) As Long
    Dim Kind As Long
    On Error GoTo Failed
    Kind = N(Node - 1).Kind
    If Node = Root Or (Kind <> SourceParser.SubNode And Kind <> SourceParser.FunctionNode And Kind <> SourceParser.TypeNode) Then
        If N(Node - 1).FirstChild <> 0 Then NextInScope = N(Node - 1).FirstChild: Exit Function
    End If
    Do While Node <> Root
        If N(Node - 1).NextSibling <> 0 Then NextInScope = N(Node - 1).NextSibling: Exit Function
        Node = N(Node - 1).Parent
    Loop
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Tells whether a GoSub is written inside a For Each or SyncLock. Such a construct counts the
' GoSubs from inside it that have not returned, and is not released while there are any: the
' subroutine usually lies outside the construct and returns into it.
Public Function HoldsSubroutineCall(ByRef N() As SourceParser.SyntaxNode, ByVal Construct As Long) As Boolean
    Dim Node As Long
    On Error GoTo Failed
    Node = NextInScope(N, Construct, Construct)
    Do While Node <> 0
        If N(Node - 1).Kind = SourceParser.GoSubNode Then HoldsSubroutineCall = True: Exit Function
        Node = NextInScope(N, Construct, Node)
    Loop
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Registers real local or borrowed storage after its neutral payload exists.
Private Function RegisterSymbols(ByRef A() As DeclarationBinder.BoundSymbol, ByRef L() As AggregateLayout.StorageFact, ByRef P() As NativePlanning.NativeSymbolPlan, ByRef S As NativeEmission.EmissionState, ByRef B() As Byte, ByVal Token As Long, ByRef Catalog() As Byte) As Boolean
    Dim Symbol As Long
    Dim Node As Long
    Dim Address As Long
    Dim Template As Long
    On Error GoTo Failed
    If S.ManagedRoles.CollectSymbol = 0 Then RegisterSymbols = True: Exit Function
    Symbol = P(S.CurrentSymbol - 1).FirstScopeSymbol
    Do While Symbol <> 0
        Node = A(Symbol - 1).DeclarationNode
        If NativeOwnership.HasIncomingOwner(A, P, Symbol) Then
            If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.ManagedIncomingOwnerRoot, Symbol, 0, 0, 0) Then Exit Function
        End If
        If P(Symbol - 1).ContextOffset < 0 And L(Node - 1).ManagedReferences > 0 Then
            If A(Symbol - 1).Kind = SourceParser.VariableNode Or A(Symbol - 1).Kind = SourceParser.ParameterNode Or A(Symbol - 1).Kind = DeclarationBinder.ResultSymbol Then
                If Not NativeOwnership.HasLocalBox(A, P, Symbol) Then
                    Address = NativeStorage.StorageAddress(A, P, S, B, Token, Catalog, Symbol)
                    If Address = 0 Then Exit Function
                    Template = LLVMTemplates.ManagedSymbolRoot
                    If A(Symbol - 1).ArrayRank <> 0 Then Template = LLVMTemplates.ManagedArraySymbolRoot
                    If Not NativeEmission.TryLine(S, B, Token, Catalog, Template, Symbol, Address, A(Symbol - 1).TypeSymbol, 0) Then Exit Function
                End If
            End If
        End If
        Symbol = P(Symbol - 1).NextScopeSymbol
    Loop
    RegisterSymbols = True
    Exit Function
Failed:
    S.Text.Failed = True
    S.Text.Failure = 1
    S.Text.ErrorNumber = Err.Number
    S.ErrorNode = S.CurrentNode
End Function

' Neutralizes and registers a private grouped or aggregate argument before any source call.
Private Function RegisterTemporary(ByRef N() As SourceParser.SyntaxNode, ByRef E() As ExpressionBinder.BoundExpression, ByRef L() As AggregateLayout.StorageFact, ByRef Escapes() As NativeEscapes.EscapeFact, ByRef S As NativeEmission.EmissionState, ByRef B() As Byte, ByVal Token As Long, ByRef Catalog() As Byte, ByVal Node As Long) As Boolean
    Dim Address As Long
    Dim Template As Long
    Dim Cells As Long
    Dim Index As Long
    Dim Zero As Long
    Dim Pointer As Long
    Dim LayoutSymbol As Long
    On Error GoTo Failed
    If S.ManagedRoles.CollectSymbol = 0 Then RegisterTemporary = True: Exit Function
    If Escapes(Node - 1).NeedsOwner Then RegisterTemporary = True: Exit Function
    If E(Node - 1).ArgumentMode = 1 And E(Node - 1).ArrayRank = 0 Then
        If Not ManagedLayouts.IsRecordValue(E(Node - 1).TypeCode, E(Node - 1).TypeSymbol) Or E(Node - 1).ConvertedType = SyntaxTokens.KwVariant Then RegisterTemporary = True: Exit Function
    End If
    Cells = L(Node - 1).StorageCells
    LayoutSymbol = E(Node - 1).TypeSymbol
    If E(Node - 1).ArgumentMode = 3 Then
        If Not ManagedLayouts.IsManagedScalar(E(Node - 1).ConvertedType) Then RegisterTemporary = True: Exit Function
        Cells = 1
        LayoutSymbol = 0
    ElseIf E(Node - 1).ArgumentMode <> 1 Or L(Node - 1).ManagedReferences = 0 Then
        If Not ManagedLayouts.NeedsRecordSnapshot(N, E, L, Node) Then RegisterTemporary = True: Exit Function
    End If
    Address = NativeStorage.TempAddress(Escapes, S, B, Token, Catalog, Node)
    If Address = 0 Then Exit Function
    Template = LLVMTemplates.ManagedTemporaryRoot
    If E(Node - 1).ArrayRank <> 0 Then
        Template = LLVMTemplates.ManagedArrayTemporaryRoot
        ' The descriptor has already been initialized by EmitFrame.
    Else
        Zero = NativeEmission.Literal(S, B, Token, Catalog, 0)
        If Zero = 0 Then Exit Function
        Do While Index < Cells
            Pointer = NativeEmission.NewValue(S)
            If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.CellAddress, Pointer, Address, Index, 0) Then Exit Function
            If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.StoreVolatileValue, Zero, Pointer, 0, 0) Then Exit Function
            Index = Index + 1
        Loop
    End If
    RegisterTemporary = NativeEmission.TryLine(S, B, Token, Catalog, Template, Node, Address, LayoutSymbol, 0)
    Exit Function
Failed:
    S.Text.Failed = True
    S.Text.Failure = 1
    S.Text.ErrorNumber = Err.Number
    S.ErrorNode = S.CurrentNode
End Function

' Builds a bounded pointer table for statement-local String values, excluding user storage.
Private Function EmitTextSlots(ByRef N() As SourceParser.SyntaxNode, ByRef A() As DeclarationBinder.BoundSymbol, ByRef E() As ExpressionBinder.BoundExpression, ByRef P() As NativePlanning.NativeSymbolPlan, ByRef S As NativeEmission.EmissionState, ByRef B() As Byte, ByVal Token As Long, ByRef Catalog() As Byte) As Boolean
    Dim Used() As Long
    Dim Root As Long
    Dim Node As Long
    Dim Statement As Long
    On Error GoTo Failed
    If S.ManagedRoles.CollectSymbol = 0 Or P(S.CurrentSymbol - 1).TextSlotCount = 0 Then EmitTextSlots = True: Exit Function
    If Not ResizeNumbers(Used, S.NodeCount, False) Then GoTo Failed
    If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.ManagedTextSlots, P(S.CurrentSymbol - 1).TextSlotCount, 0, 0, 0) Then Exit Function
    Root = A(S.CurrentSymbol - 1).DeclarationNode
    Node = Root
    Do While Node <> 0
        If Not NativeEmission.Charge(S) Then Exit Function
        If E(Node - 1).ScopeSymbol = S.CurrentSymbol And ManagedLayouts.NeedsTextSlot(N, E, Node) Then
            Statement = ManagedLayouts.StatementOf(N, Node)
            If Statement = 0 Then GoTo Failed
            If Used(Statement - 1) >= P(S.CurrentSymbol - 1).TextSlotCount Then GoTo Failed
            If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.ManagedTextAlias, Node, Used(Statement - 1), 0, 0) Then Exit Function
            Used(Statement - 1) = Used(Statement - 1) + 1
        End If
        Node = NextInScope(N, Root, Node)
    Loop
    EmitTextSlots = True
    Exit Function
Failed:
    S.Text.Failed = True
    S.Text.Failure = 3
    S.ErrorNode = S.CurrentNode
End Function

' Builds one table entry per actual slot, never per alias in another source statement.
Private Function EmitTemporaryTable(ByRef N() As SourceParser.SyntaxNode, ByRef A() As DeclarationBinder.BoundSymbol, ByRef E() As ExpressionBinder.BoundExpression, ByRef L() As AggregateLayout.StorageFact, ByRef P() As NativePlanning.NativeSymbolPlan, ByRef Escapes() As NativeEscapes.EscapeFact, ByRef S As NativeEmission.EmissionState, ByRef B() As Byte, ByVal Token As Long, ByRef Catalog() As Byte) As Boolean
    Dim Root As Long
    Dim Node As Long
    Dim Written As Long
    Dim Count As Long
    Dim Index As Long
    Dim Offset As Long
    Dim Address As Long
    Dim Pointer As Long
    Dim Entry As Long
    On Error GoTo Failed
    If S.ManagedRoles.CollectSymbol = 0 Or P(S.CurrentSymbol - 1).TemporaryTextCount = 0 Then EmitTemporaryTable = True: Exit Function
    If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.ManagedTemporaryTable, P(S.CurrentSymbol - 1).TemporaryTextCount, 0, 0, 0) Then Exit Function
    Do While Written < P(S.CurrentSymbol - 1).TextSlotCount
        Entry = NativeEmission.NewValue(S)
        Pointer = NativeEmission.NewValue(S)
        If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.ManagedTextTableEntry, Entry, Written, Pointer, 0) Then Exit Function
        Written = Written + 1
    Loop
    Root = A(S.CurrentSymbol - 1).DeclarationNode
    Node = Root
    Do While Node <> 0
        If Not NativeEmission.Charge(S) Then Exit Function
        If E(Node - 1).ScopeSymbol = S.CurrentSymbol Then
            Count = ManagedLayouts.TemporaryReferences(N, E, L, Node, Escapes(Node - 1).NeedsOwner)
            If Count <> 0 Then
                Address = NativeStorage.TempAddress(Escapes, S, B, Token, Catalog, Node)
                If Address = 0 Then Exit Function
                Index = 0
                Do While Index < Count
                    Offset = 0
                    If ManagedLayouts.IsRecordValue(E(Node - 1).TypeCode, E(Node - 1).TypeSymbol) And E(Node - 1).ArgumentMode <> 3 Then
                        If Not ManagedLayouts.TryReferenceOffset(A, L, E(Node - 1).TypeCode, E(Node - 1).TypeSymbol, Index, Offset) Then GoTo Failed
                    End If
                    Pointer = NativeEmission.NewValue(S)
                    If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.CellAddress, Pointer, Address, Offset, 0) Then Exit Function
                    Entry = NativeEmission.NewValue(S)
                    If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.ManagedTemporaryTableEntry, Entry, Written, Pointer, 0) Then Exit Function
                    Written = Written + 1
                    Index = Index + 1
                Loop
            End If
        End If
        Node = NextInScope(N, Root, Node)
    Loop
    If Written <> P(S.CurrentSymbol - 1).TemporaryTextCount Then GoTo Failed
    EmitTemporaryTable = True
    Exit Function
Failed:
    S.Text.Failed = True
    S.Text.Failure = 3
    S.ErrorNode = S.CurrentNode
End Function

' Called only at source statement boundaries, before the next safepoint or evaluation.
Public Function TryRetireTemporaries(ByRef P() As NativePlanning.NativeSymbolPlan, ByRef S As NativeEmission.EmissionState, ByRef B() As Byte, ByVal Token As Long, ByRef Catalog() As Byte) As Boolean
    On Error GoTo Failed
    If S.ManagedRoles.CollectSymbol = 0 Or P(S.CurrentSymbol - 1).TemporaryTextCount = 0 Then TryRetireTemporaries = True: Exit Function
    TryRetireTemporaries = NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.ManagedRetireTemporaries, P(S.CurrentSymbol - 1).TemporaryTextCount, 0, 0, 0)
    Exit Function
Failed:
    S.Text.Failed = True
    S.Text.Failure = 3
End Function

' Emits a signature fragment without introducing a newline between its ordered parameters.
Private Function Fragment(ByRef S As NativeEmission.EmissionState, ByRef B() As Byte, ByVal Token As Long, ByRef Catalog() As Byte, ByVal Template As Long, ByVal Value As Long) As Boolean
    On Error GoTo Failed
    If S.Text.Failed Then Exit Function
    Fragment = LLVMFormat.TryFormat(S.Text, B, Token, Catalog, Template, Value, 0, 0, 0)
    If S.Text.Failed Then S.ErrorNode = S.CurrentNode
    Exit Function
Failed:
    S.Text.Failed = True
    S.Text.Failure = 1
    S.Text.ErrorNumber = Err.Number
    S.ErrorNode = S.CurrentNode
End Function

' Emits one node's temporary owners, construct cells and precise roots in their existing order.
Private Function EmitNodeStorage(ByRef N() As SourceParser.SyntaxNode, ByRef E() As ExpressionBinder.BoundExpression, ByRef L() As AggregateLayout.StorageFact, ByRef Escapes() As NativeEscapes.EscapeFact, ByRef S As NativeEmission.EmissionState, ByRef B() As Byte, ByVal Token As Long, ByRef Catalog() As Byte, ByVal Node As Long) As Boolean
    Dim Address As Long
    Dim Cells As Long
    Dim Collection As Long
    On Error GoTo Failed
    If E(Node - 1).ScopeSymbol = S.CurrentSymbol And Escapes(Node - 1).NeedsOwner And Escapes(Node - 1).OwnerKind = NativeEscapes.TemporaryOwner Then
        If NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.AllocateTemporaryOwner, Node, 0, 0, 0) = False Then Exit Function
        If S.ManagedRoles.CollectSymbol <> 0 Then
            If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.ManagedTemporaryOwnerRoot, Node, 0, 0, 0) Then Exit Function
        End If
    ElseIf E(Node - 1).ScopeSymbol = S.CurrentSymbol And E(Node - 1).ArgumentMode = 3 Then
        If NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.AllocateTemporary, Node, 0, 0, 0) = False Then Exit Function
    ElseIf E(Node - 1).ScopeSymbol = S.CurrentSymbol And E(Node - 1).ArgumentMode = 1 Then
        Cells = 0
        If E(Node - 1).ArrayRank <> 0 Then
            Cells = 4
        ElseIf ManagedLayouts.IsRecordValue(E(Node - 1).TypeCode, E(Node - 1).TypeSymbol) And E(Node - 1).ConvertedType <> SyntaxTokens.KwVariant Then
            Cells = L(Node - 1).StorageCells
        End If
        If Cells <> 0 Then
            If NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.AllocateAggregateTemporary, Node, Cells, 0, 0) = False Then Exit Function
            If E(Node - 1).ArrayRank <> 0 Then
                Address = NativeStorage.TempAddress(Escapes, S, B, Token, Catalog, Node)
                If Address = 0 Then Exit Function
                If NativeStorage.TryInitializeEmptyArray(S, B, Token, Catalog, Address) = False Then Exit Function
            End If
        End If
    End If
    If E(Node - 1).ScopeSymbol = S.CurrentSymbol Then
        If N(Node - 1).Kind = SourceParser.SyncLockNode Or (N(Node - 1).Kind = SourceParser.ForNode And N(Node - 1).Value = 2) Then
            If HoldsSubroutineCall(N, Node) Then
                If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.ConstructHold, Node, 0, 0, 0) Then Exit Function
            End If
        End If
        If N(Node - 1).Kind = SourceParser.SyncLockNode Then
            If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.MonitorSlots, Node, 0, 0, 0) Then Exit Function
        End If
        If E(Node - 1).TypeCode = SyntaxTokens.KwVariant And E(Node - 1).ConvertedType <> 0 And E(Node - 1).ConvertedType <> SyntaxTokens.KwVariant Then
            If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.AllocateVariantConversion, Node, 0, 0, 0) Then Exit Function
        End If
        If N(Node - 1).Kind = SourceParser.ForNode Then
            Cells = 2
            If N(Node - 1).Value = 2 Then Cells = 5
            If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.AllocateAggregateTemporary, Node, Cells, 0, 0) Then Exit Function
            If N(Node - 1).Value = 2 Then
                If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.EnumerationRoot, Node, 0, 0, 0) Then Exit Function
                Collection = N(Node - 1).FirstChild
                Collection = N(Collection - 1).NextSibling
                If L(Collection - 1).ManagedReferences > 0 Then
                    Address = NativeStorage.TempAddress(Escapes, S, B, Token, Catalog, Node)
                    If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.ManagedArrayTemporaryRoot, Node, Address, E(Collection - 1).TypeSymbol, 0) Then Exit Function
                End If
            End If
        End If
        If ManagedLayouts.NeedsRecordSnapshot(N, E, L, Node) Then
            If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.AllocateAggregateTemporary, Node, L(Node - 1).StorageCells, 0, 0) Then Exit Function
        End If
        If Not RegisterTemporary(N, E, L, Escapes, S, B, Token, Catalog, Node) Then Exit Function
    End If
    EmitNodeStorage = True
    Exit Function
Failed:
    S.Text.Failed = True
    S.Text.Failure = 1
    S.Text.ErrorNumber = Err.Number
    S.ErrorNode = S.CurrentNode
End Function

' Tells whether a parameter is Optional and passed ByRef. Its argument may be left out, which the
' caller passes as no address.
Public Function IsOptionalReference(ByRef N() As SourceParser.SyntaxNode, ByRef A() As DeclarationBinder.BoundSymbol, ByVal Parameter As Long) As Boolean
    On Error GoTo Failed
    If A(Parameter - 1).PassingMode <> SyntaxTokens.KwByRef Then Exit Function
    IsOptionalReference = N(A(Parameter - 1).DeclarationNode - 1).Value = SourceParser.OptionalParameter
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Points each Optional ByRef parameter whose argument was left out at the hidden variable the parser
' made for it, so that the procedure reads and writes a value of its own. Runs after the frame's
' slots exist and before any other code uses the parameter's address.
Private Function EmitOmittedReferences(ByRef N() As SourceParser.SyntaxNode, ByRef A() As DeclarationBinder.BoundSymbol, ByRef P() As NativePlanning.NativeSymbolPlan, ByRef S As NativeEmission.EmissionState, ByRef B() As Byte, ByVal Token As Long, ByRef Catalog() As Byte) As Boolean
    Dim Parameter As Long
    Dim Holder As Long
    Dim Address As Long
    On Error GoTo Failed
    Parameter = A(S.CurrentSymbol - 1).FirstParameter
    Do While Parameter <> 0
        If NativeEmission.Charge(S) = False Then Exit Function
        If IsOptionalReference(N, A, Parameter) Then
            Holder = P(S.CurrentSymbol - 1).FirstScopeSymbol
            Do While Holder <> 0
                If NativeEmission.Charge(S) = False Then Exit Function
                If A(Holder - 1).Kind = SourceParser.VariableNode And A(Holder - 1).NameToken = A(Parameter - 1).NameToken Then
                    If N(A(Holder - 1).DeclarationNode - 1).Value = SourceParser.OmittedStorage Then Exit Do
                End If
                Holder = P(Holder - 1).NextScopeSymbol
            Loop
            If Holder = 0 Then GoTo Failed
            Address = NativeStorage.StorageAddress(A, P, S, B, Token, Catalog, Holder)
            If Address = 0 Then Exit Function
            If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.OmittedReference, Parameter, Address, 0, 0) Then Exit Function
        End If
        Parameter = A(Parameter - 1).NextParameter
    Loop
    EmitOmittedReferences = True
    Exit Function
Failed:
    S.Text.Failed = True
    S.Text.Failure = 1
    S.Text.ErrorNumber = Err.Number
    S.ErrorNode = S.CurrentNode
End Function

' Allocates each local owner, value parameter, grouped temporary and borrow slot once at native entry.
Private Function EmitFrame(ByRef N() As SourceParser.SyntaxNode, ByRef A() As DeclarationBinder.BoundSymbol, ByRef E() As ExpressionBinder.BoundExpression, ByRef L() As AggregateLayout.StorageFact, ByRef P() As NativePlanning.NativeSymbolPlan, ByRef Escapes() As NativeEscapes.EscapeFact, ByRef S As NativeEmission.EmissionState, ByRef B() As Byte, ByVal Token As Long, ByRef Catalog() As Byte) As Boolean
    Dim Symbol As Long
    Dim Kind As Long
    Dim Node As Long
    Dim Root As Long
    Dim Address As Long
    Dim Slot As Long
    Dim FrameTemplate As Long
    On Error GoTo Failed
    S.FrameCells = P(S.CurrentSymbol - 1).FrameCells
    S.FrameUsed = 0
    FrameTemplate = LLVMTemplates.HeapFrame
    ' Small fixed frames retain bounded native storage; larger frames remain dynamically allocated.
    If S.FrameCells <= 128 Then FrameTemplate = LLVMTemplates.StackFrame
    If Not NativeEmission.TryLine(S, B, Token, Catalog, FrameTemplate, S.FrameCells, 0, 0, 0) Then Exit Function
    If NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.FrameControls, 0, 0, 0, 0) = False Then Exit Function
    If P(S.CurrentSymbol - 1).FirstConstruct <> 0 Then
        If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.ConstructState, 0, 0, 0, 0) Then Exit Function
    End If
    If P(S.CurrentSymbol - 1).ReturnSiteCells <> 0 Then
        If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.SubroutineState, 0, 0, 0, 0) Then Exit Function
    End If
    If S.ManagedRoles.CollectSymbol <> 0 Then
        If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.ManagedEntryFrame, 0, 0, 0, 0) Then Exit Function
    End If
    If DeclarationBinder.IsInstanceMember(A, S.CurrentSymbol) Then
        If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.InstanceRoot, 0, 0, 0, 0) Then Exit Function
    End If
    Symbol = P(S.CurrentSymbol - 1).FirstScopeSymbol
    Do While Symbol <> 0
        If NativeEmission.Charge(S) = False Then Exit Function
        Kind = A(Symbol - 1).Kind
        If Kind = SourceParser.VariableNode Or Kind = DeclarationBinder.ResultSymbol Or (Kind = SourceParser.ParameterNode And A(Symbol - 1).PassingMode = SyntaxTokens.KwByVal And A(Symbol - 1).ArrayRank = 0 And Not ManagedLayouts.IsRecordValue(A(Symbol - 1).TypeCode, A(Symbol - 1).TypeSymbol)) Then
            Node = A(Symbol - 1).DeclarationNode
            If P(Symbol - 1).ContextOffset < 0 Then
                If NativeOwnership.HasLocalBox(A, P, Symbol) Then
                    If NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.AllocateLocalOwner, Symbol, 0, 0, 0) = False Then Exit Function
                    If S.ManagedRoles.CollectSymbol <> 0 Then
                        If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.ManagedLocalOwnerRoot, Symbol, 0, 0, 0) Then Exit Function
                    End If
                Else
                    If NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.AllocateSlot, Symbol, L(Node - 1).StorageCells, 0, 0) = False Then Exit Function
                    If Kind = SourceParser.ParameterNode Then
                        If NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.StoreParameter, Symbol, 0, 0, 0) = False Then Exit Function
                    Else
                        Address = NativeStorage.StorageAddress(A, P, S, B, Token, Catalog, Symbol)
                        If Address = 0 Then Exit Function
                        If NativeStorage.NeutralStorage(A, E, L, S, B, Token, Catalog, Symbol, Address, False, False) = False Then Exit Function
                    End If
                End If
            ElseIf A(Symbol - 1).ArrayRank = 1 Then
                Address = NativeStorage.StorageAddress(A, P, S, B, Token, Catalog, Symbol)
                If Address = 0 Then Exit Function
                If NativeStorage.NeutralStorage(A, E, L, S, B, Token, Catalog, Symbol, Address, True, False) = False Then Exit Function
            End If
        End If
        Symbol = P(Symbol - 1).NextScopeSymbol
    Loop
    If Not EmitOmittedReferences(N, A, P, S, B, Token, Catalog) Then Exit Function
    If Not RegisterSymbols(A, L, P, S, B, Token, Catalog) Then Exit Function
    If Not EmitTextSlots(N, A, E, P, S, B, Token, Catalog) Then Exit Function
    Root = A(S.CurrentSymbol - 1).DeclarationNode
    Node = Root
    Do While Node <> 0
        If NativeEmission.Charge(S) = False Then Exit Function
        If Not EmitNodeStorage(N, E, L, Escapes, S, B, Token, Catalog, Node) Then Exit Function
        Node = NextInScope(N, Root, Node)
    Loop
    Slot = 1
    Do While Slot <= P(S.CurrentSymbol - 1).PinCount
        If NativeEmission.Charge(S) = False Then Exit Function
        If NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.AllocatePin, Slot, 0, 0, 0) = False Then Exit Function
        If S.ManagedRoles.CollectSymbol <> 0 Then
            If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.ManagedPinRoot, Slot, 0, 0, 0) Then Exit Function
        End If
        Slot = Slot + 1
    Loop
    If Not EmitTemporaryTable(N, A, E, L, P, Escapes, S, B, Token, Catalog) Then Exit Function
    If S.FrameUsed <> S.FrameCells Then GoTo Failed
    EmitFrame = True
    Exit Function
Failed:
    S.Text.Failed = True
    S.Text.Failure = 1
    S.Text.ErrorNumber = Err.Number
    S.ErrorNode = S.CurrentNode
End Function

' Starts an ordinary procedure and guards call depth before any source statement can execute.
Public Function TryProcedureStart(ByRef N() As SourceParser.SyntaxNode, ByRef A() As DeclarationBinder.BoundSymbol, ByRef E() As ExpressionBinder.BoundExpression, ByRef L() As AggregateLayout.StorageFact, ByRef P() As NativePlanning.NativeSymbolPlan, ByRef Escapes() As NativeEscapes.EscapeFact, ByRef S As NativeEmission.EmissionState, ByRef B() As Byte, ByVal Token As Long, ByRef Catalog() As Byte, ByVal Symbol As Long, ByVal NodeCount As Long, ByRef Body As Long) As Boolean
    Dim Parameter As Long
    Dim Template As Long
    Dim Child As Long
    Dim EntryNode As Long
    Dim Initialized As Long
    On Error GoTo Failed
    Body = 0
    If S.Text.Failed Then Exit Function
    NativeEmission.BeginFunction S, Symbol, A(Symbol - 1).ModuleIndex, NodeCount, P(Symbol - 1).ResultSymbol, True
    S.FirstConstruct = P(Symbol - 1).FirstConstruct
    S.LastConstruct = P(Symbol - 1).LastConstruct
    S.CountsSubroutineCalls = P(Symbol - 1).ReturnSiteCells <> 0
    S.CurrentNode = A(Symbol - 1).DeclarationNode
    If Fragment(S, B, Token, Catalog, LLVMTemplates.ProcedureStart, Symbol) = False Then Exit Function
    If DeclarationBinder.IsInstanceMember(A, Symbol) Then
        If Not Fragment(S, B, Token, Catalog, LLVMTemplates.InstanceParameter, 0) Then Exit Function
    End If
    Parameter = A(Symbol - 1).FirstParameter
    Do While Parameter <> 0
        If NativeEmission.Charge(S) = False Then Exit Function
        Template = LLVMTemplates.ValueParameter
        If A(Parameter - 1).PassingMode = SyntaxTokens.KwByRef Or A(Parameter - 1).ArrayRank <> 0 Or ManagedLayouts.IsRecordValue(A(Parameter - 1).TypeCode, A(Parameter - 1).TypeSymbol) Then Template = LLVMTemplates.ReferenceParameter
        If IsOptionalReference(N, A, Parameter) Then Template = LLVMTemplates.OptionalReferenceParameter
        If Fragment(S, B, Token, Catalog, Template, Parameter) = False Then Exit Function
        If NativeOwnership.HasIncomingOwner(A, P, Parameter) Then
            If Fragment(S, B, Token, Catalog, LLVMTemplates.OwnerParameter, Parameter) = False Then Exit Function
        End If
        Parameter = A(Parameter - 1).NextParameter
    Loop
    If NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.ProcedureBody, 0, 0, 0, 0) = False Then Exit Function
    If NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.ProcedurePointers, 0, 0, 0, 0) = False Then Exit Function
    If EmitFrame(N, A, E, L, P, Escapes, S, B, Token, Catalog) = False Then Exit Function
    Template = LLVMTemplates.ProcedureDepth
    If S.ManagedRoles.CollectSymbol <> 0 Then Template = LLVMTemplates.ManagedProcedureDepth
    If NativeEmission.TryLine(S, B, Token, Catalog, Template, 0, 0, 0, 0) = False Then Exit Function
    If NativeOwnership.TryInitializeLocals(A, E, L, P, S, B, Token, Catalog) = False Then Exit Function
    Initialized = NativeEmission.NewValue(S)
    If NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.EnsureModuleValue, Initialized, S.CurrentModule, 0, 0) = False Then Exit Function
    Child = N(A(Symbol - 1).DeclarationNode - 1).FirstChild
    Do While Child <> 0
        If NativeEmission.Charge(S) = False Then Exit Function
        If N(Child - 1).Kind = SourceParser.BodyNode Then Body = Child: Exit Do
        Child = N(Child - 1).NextSibling
    Loop
    If Body <> 0 Then EntryNode = N(Body - 1).FirstChild
    TryProcedureStart = NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.Branch, EntryNode, 0, 0, 0)
    Exit Function
Failed:
    S.Text.Failed = True
    S.Text.Failure = 1
    S.Text.ErrorNumber = Err.Number
    S.ErrorNode = S.CurrentNode
End Function

' Starts a module initializer with descriptor headers established before declaration-order initialization.
Public Function TryModuleStart(ByRef N() As SourceParser.SyntaxNode, ByRef A() As DeclarationBinder.BoundSymbol, ByRef E() As ExpressionBinder.BoundExpression, ByRef L() As AggregateLayout.StorageFact, ByRef P() As NativePlanning.NativeSymbolPlan, ByRef Escapes() As NativeEscapes.EscapeFact, ByRef S As NativeEmission.EmissionState, ByRef B() As Byte, ByVal Token As Long, ByRef Catalog() As Byte, ByVal ModuleSymbol As Long, ByVal NodeCount As Long, ByRef FirstVariable As Long) As Boolean
    Dim Child As Long
    On Error GoTo Failed
    FirstVariable = 0
    If S.Text.Failed Then Exit Function
    NativeEmission.BeginFunction S, ModuleSymbol, A(ModuleSymbol - 1).ModuleIndex, NodeCount, 0, False
    S.CurrentNode = A(ModuleSymbol - 1).DeclarationNode
    If NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.ModuleInitializeStart, S.CurrentModule, 0, 0, 0) = False Then Exit Function
    If EmitFrame(N, A, E, L, P, Escapes, S, B, Token, Catalog) = False Then Exit Function
    Child = N(A(ModuleSymbol - 1).DeclarationNode - 1).FirstChild
    If A(ModuleSymbol - 1).Kind = SourceParser.ClassNode Then Child = 0
    Do While Child <> 0
        If NativeEmission.Charge(S) = False Then Exit Function
        If N(Child - 1).Kind = SourceParser.VariableNode Then FirstVariable = Child: Exit Do
        Child = N(Child - 1).NextSibling
    Loop
    TryModuleStart = NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.Branch, FirstVariable, 0, 0, 0)
    Exit Function
Failed:
    S.Text.Failed = True
    S.Text.Failure = 1
    S.Text.ErrorNumber = Err.Number
    S.ErrorNode = S.CurrentNode
End Function

' Releases caller-owned array snapshots in one completed call or abandoned invocation subtree.
' Every descriptor is initialized at entry, so unevaluated and already released arguments are harmless.
Public Function TryReleaseArgumentArrays(ByRef N() As SourceParser.SyntaxNode, ByRef E() As ExpressionBinder.BoundExpression, ByRef P() As NativePlanning.NativeSymbolPlan, ByRef Escapes() As NativeEscapes.EscapeFact, ByRef S As NativeEmission.EmissionState, ByRef B() As Byte, ByVal Token As Long, ByRef Catalog() As Byte, ByVal Root As Long) As Boolean
    Dim Node As Long
    Dim Address As Long
    Dim Collected As Long
    Dim Released As Boolean
    On Error GoTo Failed
    If S.Text.Failed Then Exit Function
    If P(S.CurrentSymbol - 1).ArgumentArrayCount = 0 And P(S.CurrentSymbol - 1).TemporaryOwnerCount = 0 Then TryReleaseArgumentArrays = True: Exit Function
    Node = Root
    Do While Node <> 0
        If NativeEmission.Charge(S) = False Then Exit Function
        If E(Node - 1).ScopeSymbol = S.CurrentSymbol And Escapes(Node - 1).NeedsOwner And Escapes(Node - 1).OwnerKind = NativeEscapes.TemporaryOwner Then
            If NativeOwnership.ReleaseTemporary(E, S, B, Token, Catalog, Node) = False Then Exit Function
            Released = True
        ElseIf E(Node - 1).ScopeSymbol = S.CurrentSymbol And E(Node - 1).ArgumentMode = 1 And E(Node - 1).ArrayRank <> 0 Then
            Address = NativeStorage.TempAddress(Escapes, S, B, Token, Catalog, Node)
            If Address = 0 Then Exit Function
            If NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.ClearArray, Address, 0, 0, 0) = False Then Exit Function
            Released = True
        End If
        Node = NextInScope(N, Root, Node)
    Loop
    If Released Then
        Collected = NativeEmission.NewValue(S)
        If NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.CollectMemory, Collected, 0, 0, 0) = False Then Exit Function
    End If
    TryReleaseArgumentArrays = True
    Exit Function
Failed:
    S.Text.Failed = True
    S.Text.Failure = 1
    S.Text.ErrorNumber = Err.Number
    S.ErrorNode = S.CurrentNode
End Function

' Retires construct-owned leases at each destination, retaining only enclosing active enumerators.
' Reverse source-node order releases nested constructs before their owners; zero owner slots are harmless.
Public Function TryLeaveConstructs(ByRef N() As SourceParser.SyntaxNode, ByRef E() As ExpressionBinder.BoundExpression, ByRef S As NativeEmission.EmissionState, ByRef B() As Byte, ByVal Token As Long, ByRef Catalog() As Byte, ByVal Destination As Long, ByVal IncludeSelf As Boolean, ByVal TerminalFailure As Boolean) As Boolean
    Dim Node As Long
    Dim Ancestor As Long
    Dim Keep As Boolean
    Dim Value As Long
    Dim Held As Long
    On Error GoTo Failed
    If S.FirstConstruct = 0 Then TryLeaveConstructs = True: Exit Function
    Node = S.LastConstruct
    Do While Node >= S.FirstConstruct
        If Not NativeEmission.Charge(S) Then Exit Function
        If E(Node - 1).ScopeSymbol = S.CurrentSymbol And (N(Node - 1).Kind = SourceParser.SyncLockNode Or (N(Node - 1).Kind = SourceParser.ForNode And N(Node - 1).Value = 2)) Then
            Keep = False
            Ancestor = Destination
            If Not IncludeSelf And Ancestor <> 0 Then Ancestor = N(Ancestor - 1).Parent
            Do While Ancestor <> 0
                If Not NativeEmission.Charge(S) Then Exit Function
                If Ancestor = Node Then Keep = True: Exit Do
                Ancestor = N(Ancestor - 1).Parent
            Loop
            If Not Keep Then
                ' A construct that a GoSub left is kept until that GoSub has returned. Its own first
                ' statement and the end of the procedure release it whatever is pending.
                Held = 0
                If S.CountsSubroutineCalls And Destination <> 0 And Destination <> Node Then
                    If HoldsSubroutineCall(N, Node) Then
                        Held = NativeEmission.NewValue(S)
                        If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.ConstructHeld, Held, Node, 0, 0) Then Exit Function
                    End If
                End If
                Value = NativeEmission.NewValue(S)
                If N(Node - 1).Kind = SourceParser.SyncLockNode Then
                    If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.MonitorRelease, Value, Node, 0, 0) Then Exit Function
                Else
                    If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.EnumerationRelease, Value, Node, 0, 0) Then Exit Function
                End If
                If Held <> 0 Then
                    If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.ConstructKept, Held, 0, 0, 0) Then Exit Function
                End If
            ElseIf N(Node - 1).Kind = SourceParser.SyncLockNode Then
                Value = NativeEmission.NewValue(S)
                If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.MonitorRequire, Value, Node, 0, 0) Then Exit Function
            End If
        End If
        Node = Node - 1
    Loop
    If Not TerminalFailure Then
        Value = NativeEmission.NewValue(S)
        If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.ConstructGuard, Value, 0, 0, 0) Then Exit Function
    End If
    TryLeaveConstructs = True
    Exit Function
Failed:
    S.Text.Failed = True
    S.Text.Failure = 1
    S.Text.ErrorNumber = Err.Number
    S.ErrorNode = S.CurrentNode
End Function

' Dispatches fresh failures after releasing abandoned borrows and private argument snapshots.
Public Function TryFailureDispatch(ByRef N() As SourceParser.SyntaxNode, ByRef A() As DeclarationBinder.BoundSymbol, ByRef E() As ExpressionBinder.BoundExpression, ByRef P() As NativePlanning.NativeSymbolPlan, ByRef Escapes() As NativeEscapes.EscapeFact, ByRef S As NativeEmission.EmissionState, ByRef B() As Byte, ByVal Token As Long, ByRef Catalog() As Byte, ByRef Seen() As Long, ByRef Nexts() As Long) As Boolean
    Dim Symbol As Long
    Dim Root As Long
    Dim Node As Long
    On Error GoTo Failed
    If S.Text.Failed Then Exit Function
    If NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.FailureDispatchLabel, 0, 0, 0, 0) = False Then Exit Function
    If NativeStorage.ReleaseAllPins(S, B, Token, Catalog, P(S.CurrentSymbol - 1).PinCount) = False Then Exit Function
    If TryReleaseArgumentArrays(N, E, P, Escapes, S, B, Token, Catalog, A(S.CurrentSymbol - 1).DeclarationNode) = False Then Exit Function
    If NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.FailureHandlerDispatch, 0, 0, 0, 0) = False Then Exit Function
    Symbol = P(S.CurrentSymbol - 1).FirstScopeSymbol
    Do While Symbol <> 0
        If NativeEmission.Charge(S) = False Then Exit Function
        If A(Symbol - 1).Kind = SourceParser.LabelNode Then
            If NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.SwitchCase, Symbol, A(Symbol - 1).DeclarationNode, 0, 0) = False Then Exit Function
        End If
        Symbol = P(Symbol - 1).NextScopeSymbol
    Loop
    If NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.SwitchEnd, 0, 0, 0, 0) = False Then Exit Function
    If NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.FailureSkipDispatch, 0, 0, 0, 0) = False Then Exit Function
    Root = A(S.CurrentSymbol - 1).DeclarationNode
    Node = Root
    Do While Node <> 0
        If NativeEmission.Charge(S) = False Then Exit Function
        If Seen(Node - 1) = S.CurrentSymbol Then
            If NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.SwitchCase, Node, Nexts(Node - 1), 0, 0) = False Then Exit Function
        End If
        Node = NextInScope(N, Root, Node)
    Loop
    TryFailureDispatch = NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.SwitchEnd, 0, 0, 0, 0)
    Exit Function
Failed:
    S.Text.Failed = True
    S.Text.Failure = 1
    S.Text.ErrorNumber = Err.Number
    S.ErrorNode = S.CurrentNode
End Function

' Balances pins, owned arrays and guarded depth on both successful and failed source returns.
Public Function TryReturns(ByRef N() As SourceParser.SyntaxNode, ByRef A() As DeclarationBinder.BoundSymbol, ByRef E() As ExpressionBinder.BoundExpression, ByRef P() As NativePlanning.NativeSymbolPlan, ByRef Escapes() As NativeEscapes.EscapeFact, ByRef S As NativeEmission.EmissionState, ByRef B() As Byte, ByVal Token As Long, ByRef Catalog() As Byte, ByVal SymbolCount As Long) As Boolean
    Dim Value As Long
    Dim Result As Long
    Dim Address As Long
    On Error GoTo Failed
    If S.Text.Failed Then Exit Function
    If NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.Label, 0, 0, 0, 0) = False Then Exit Function
    If Not TryLeaveConstructs(N, E, S, B, Token, Catalog, 0, False, False) Then Exit Function
    If NativeStorage.ReleaseAllPins(S, B, Token, Catalog, P(S.CurrentSymbol - 1).PinCount) = False Then Exit Function
    If TryReleaseArgumentArrays(N, E, P, Escapes, S, B, Token, Catalog, A(S.CurrentSymbol - 1).DeclarationNode) = False Then Exit Function
    If NativeStorage.ReleaseLocalArrays(A, P, S, B, Token, Catalog, SymbolCount) = False Then Exit Function
    If S.CountedDepth Then
        If NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.ReturnDepthSuccess, 0, 0, 0, 0) = False Then Exit Function
    End If
    If S.ResultSymbol = 0 Then
        Value = NativeEmission.Literal(S, B, Token, Catalog, 0)
        If Value = 0 Then Exit Function
    Else
        Address = NativeStorage.StorageAddress(A, P, S, B, Token, Catalog, S.ResultSymbol)
        If Address = 0 Then Exit Function
        Value = NativeEmission.NewValue(S)
        If NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.LoadVolatileValue, Value, Address, 0, 0) = False Then Exit Function
    End If
    If S.ManagedRoles.CollectSymbol <> 0 Then
        If S.ResultSymbol <> 0 Then
            If ManagedLayouts.IsManagedScalar(A(S.ResultSymbol - 1).TypeCode) Then
                If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.ManagedReturnValue, Value, 0, 0, 0) Then Exit Function
            End If
        End If
        If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.ManagedRestoreRoots, 0, 0, 0, 0) Then Exit Function
    End If
    If NativeOwnership.ReleaseLocals(A, P, S, B, Token, Catalog) = False Then Exit Function
    If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.ReleaseFrame, 0, 0, 0, 0) Then Exit Function
    Result = NativeEmission.NewValue(S)
    If NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.ReturnSuccessValue, Result, Value, 0, 0) = False Then Exit Function
    If NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.ReturnFailureLabel, 0, 0, 0, 0) = False Then Exit Function
    If Not TryLeaveConstructs(N, E, S, B, Token, Catalog, 0, False, True) Then Exit Function
    If NativeStorage.ReleaseAllPins(S, B, Token, Catalog, P(S.CurrentSymbol - 1).PinCount) = False Then Exit Function
    If TryReleaseArgumentArrays(N, E, P, Escapes, S, B, Token, Catalog, A(S.CurrentSymbol - 1).DeclarationNode) = False Then Exit Function
    If NativeStorage.ReleaseLocalArrays(A, P, S, B, Token, Catalog, SymbolCount) = False Then Exit Function
    If S.CountedDepth Then
        If NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.ReturnDepthFailure, 0, 0, 0, 0) = False Then Exit Function
    End If
    If S.ManagedRoles.CollectSymbol <> 0 Then
        If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.ManagedDiscardReturn, 0, 0, 0, 0) Then Exit Function
        If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.ManagedRestoreRoots, 0, 0, 0, 0) Then Exit Function
    End If
    If NativeOwnership.ReleaseLocals(A, P, S, B, Token, Catalog) = False Then Exit Function
    If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.ReleaseFrame, 0, 0, 0, 0) Then Exit Function
    If NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.ReturnFailedValue, 0, 0, 0, 0) = False Then Exit Function
    If NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.FunctionEnd, 0, 0, 0, 0) = False Then Exit Function
    TryReturns = LLVMWriter.TryEndLine(S.Text, B, Token)
    Exit Function
Failed:
    S.Text.Failed = True
    S.Text.Failure = 1
    S.Text.ErrorNumber = Err.Number
    S.ErrorNode = S.CurrentNode
End Function

' Defines the on-access initializer wrapper; only validated acyclic initialization dependencies reach lowering.
Public Function TryModuleEnsure(ByRef S As NativeEmission.EmissionState, ByRef B() As Byte, ByVal Token As Long, ByRef Catalog() As Byte, ByVal ModuleIndex As Long) As Boolean
    On Error GoTo Failed
    If S.Text.Failed Then Exit Function
    If NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.ModuleEnsureDefinition, ModuleIndex, 0, 0, 0) = False Then Exit Function
    TryModuleEnsure = LLVMWriter.TryEndLine(S.Text, B, Token)
    Exit Function
Failed:
    S.Text.Failed = True
    S.Text.Failure = 1
    S.Text.ErrorNumber = Err.Number
    S.ErrorNode = S.CurrentNode
End Function
