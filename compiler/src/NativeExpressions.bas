Attribute VB_Name = "NativeExpressions"
' Lowers validated expressions in written order, preserving fresh failures and storage identities.

' Holds prepared argument SSA identities without consuming a large fixed compiler frame.
Private Intrinsic Function ResizeValues(ByRef Values() As Long, ByVal Count As Long, ByVal Preserve As Boolean) As Boolean
Attribute ResizeValues.UBE_Primitive = "Array.TryResize"
End Function

' Records an impossible internal expression request without accepting partial output.
Private Sub InvalidRequest(ByRef S As NativeEmission.EmissionState)
    S.Text.Failed = True
    S.FailureCode = 9
    S.FailureReason = 62
    S.ErrorNode = S.CurrentNode
End Sub

' Writes part of a call instruction only after all argument evaluation has completed.
Private Function Fragment(ByRef S As NativeEmission.EmissionState, ByRef B() As Byte, ByVal Token As Long, ByRef Catalog() As Byte, ByVal Template As Long, ByVal P0 As LongLong, ByVal P1 As LongLong) As Boolean
    On Error GoTo Failed
    If S.Text.Failed Then Exit Function
    Fragment = LLVMFormat.TryFormat(S.Text, B, Token, Catalog, Template, P0, P1, 0, 0)
    If S.Text.Failed Then S.ErrorNode = S.CurrentNode
    Exit Function
Failed:
    S.Text.Failed = True
    S.Text.Failure = 1
    S.Text.ErrorNumber = Err.Number
    S.ErrorNode = S.CurrentNode
End Function

' Resolves a scalar cell through the authoritative finite record field layout.
Private Function RecordCellType(ByRef A() As DeclarationBinder.BoundSymbol, ByRef L() As AggregateLayout.StorageFact, ByVal TypeSymbol As Long, ByVal Cell As Long) As Long
    Dim Field As Long
    Dim Node As Long
    Dim Depth As Long
    Dim Selected As Boolean
    On Error GoTo Failed
    Do While TypeSymbol <> 0 And Depth < 64
        Field = A(TypeSymbol - 1).FirstField
        Selected = False
        Do While Field <> 0
            Node = A(Field - 1).DeclarationNode
            If Cell >= L(Node - 1).FieldOffset And Cell < L(Node - 1).FieldOffset + L(Node - 1).StorageCells Then
                Cell = Cell - L(Node - 1).FieldOffset
                TypeSymbol = A(Field - 1).TypeSymbol
                If Not ManagedLayouts.IsRecordValue(A(Field - 1).TypeCode, TypeSymbol) Then RecordCellType = A(Field - 1).TypeCode: Exit Function
                Selected = True
                Exit Do
            End If
            Field = A(Field - 1).NextField
        Loop
        If Not Selected Then Exit Function
        Depth = Depth + 1
    Loop
    Exit Function
Failed:
    RecordCellType = 0
End Function

' Captures the complete left record before any right-side evaluation can mutate its storage.
Private Function EmitRecordComparison(ByRef N() As SourceParser.SyntaxNode, ByRef A() As DeclarationBinder.BoundSymbol, ByRef E() As ExpressionBinder.BoundExpression, ByRef L() As AggregateLayout.StorageFact, ByRef P() As NativePlanning.NativeSymbolPlan, ByRef Pins() As Long, ByRef Escapes() As NativeEscapes.EscapeFact, ByRef S As NativeEmission.EmissionState, ByRef B() As Byte, ByVal Token As Long, ByRef Catalog() As Byte, ByRef Seen() As Long, ByRef Nexts() As Long, ByVal Node As Long, ByRef Terminated As Boolean) As Long
    Dim LeftNode As Long
    Dim RightNode As Long
    Dim Count As Long
    Dim Index As Long
    Dim Address As Long
    Dim LeftValues() As Long
    Dim RightValues() As Long
    Dim Equal As Long
    Dim Test As Long
    Dim Combined As Long
    Dim Result As Long
    Dim Snapshot As Long
    Dim ReferenceIndex As Long
    Dim ReferenceOffset As Long
    ReferenceOffset = -1
    Dim Comparison As Long
    Dim ZeroValue As Long
    Dim CellType As Long
    On Error GoTo Failed
    LeftNode = N(Node - 1).FirstChild
    RightNode = N(LeftNode - 1).NextSibling
    Count = L(LeftNode - 1).StorageCells
    If Count < 1 Or Count > 128 Then InvalidRequest S: Exit Function
    Address = NativeStorage.EmitAddress(N, A, E, L, P, Pins, Escapes, S, B, Token, Catalog, Seen, Nexts, LeftNode, Terminated)
    If Address = 0 Or Terminated Then Exit Function
    If NativeStorage.SnapshotCells(S, B, Token, Catalog, Address, Count, LeftValues) = False Then Exit Function
    If L(LeftNode - 1).ManagedReferences <> 0 Then
        Snapshot = NativeStorage.TempAddress(Escapes, S, B, Token, Catalog, LeftNode)
        If Not NativeStorage.StoreTypedCells(A, L, E(LeftNode - 1).TypeCode, E(LeftNode - 1).TypeSymbol, L(LeftNode - 1).ManagedReferences, S, B, Token, Catalog, Snapshot, LeftValues) Then Exit Function
    End If
    If NativeStorage.ReleaseNodePins(N, E, Pins, S, B, Token, Catalog, LeftNode) = False Then Exit Function
    Address = NativeStorage.EmitAddress(N, A, E, L, P, Pins, Escapes, S, B, Token, Catalog, Seen, Nexts, RightNode, Terminated)
    If Address = 0 Or Terminated Then Exit Function
    If NativeStorage.SnapshotCells(S, B, Token, Catalog, Address, Count, RightValues) = False Then Exit Function
    If L(RightNode - 1).ManagedReferences <> 0 Then
        Snapshot = NativeStorage.TempAddress(Escapes, S, B, Token, Catalog, RightNode)
        If Not NativeStorage.StoreTypedCells(A, L, E(RightNode - 1).TypeCode, E(RightNode - 1).TypeSymbol, L(RightNode - 1).ManagedReferences, S, B, Token, Catalog, Snapshot, RightValues) Then Exit Function
        If Not ManagedLayouts.TryReferenceOffset(A, L, E(LeftNode - 1).TypeCode, E(LeftNode - 1).TypeSymbol, 0, ReferenceOffset) Then InvalidRequest S: Exit Function
        ZeroValue = NativeEmission.Literal(S, B, Token, Catalog, 0)
    End If
    If NativeStorage.ReleaseNodePins(N, E, Pins, S, B, Token, Catalog, RightNode) = False Then Exit Function
    Do While Index < Count
        Test = NativeEmission.NewValue(S)
        If Index = ReferenceOffset Then
            Comparison = NativeText.CallSupport(A, S, B, Token, Catalog, Seen, Nexts, S.ManagedRoles.CompareBinarySymbol, Node, 2, LeftValues(Index), RightValues(Index), 0, False, False)
            If Comparison = 0 Then Exit Function
            If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.CompareEqual, Test, Comparison, ZeroValue, 0) Then Exit Function
            ReferenceIndex = ReferenceIndex + 1
            ReferenceOffset = -1
            If ReferenceIndex < L(LeftNode - 1).ManagedReferences Then
                If Not ManagedLayouts.TryReferenceOffset(A, L, E(LeftNode - 1).TypeCode, E(LeftNode - 1).TypeSymbol, ReferenceIndex, ReferenceOffset) Then InvalidRequest S: Exit Function
            End If
        Else
            CellType = RecordCellType(A, L, E(LeftNode - 1).TypeSymbol, Index)
            If CellType = 0 Then InvalidRequest S: Exit Function
            If ConstantValues.IsFloating(CellType) Then
                Test = NativeValues.FloatingCompare(S, B, Token, Catalog, LeftValues(Index), RightValues(Index), CellType, SyntaxTokens.SymEqual)
                If Test = 0 Then Exit Function
            Else
                If NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.CompareEqual, Test, LeftValues(Index), RightValues(Index), 0) = False Then Exit Function
            End If
        End If
        If Index = 0 Then
            Equal = Test
        Else
            Combined = NativeEmission.NewValue(S)
            If NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.BooleanAnd, Combined, Equal, Test, 0) = False Then Exit Function
            Equal = Combined
        End If
        Index = Index + 1
    Loop
    If N(Node - 1).Value = SyntaxTokens.SymNotEqual Then
        Test = NativeEmission.NewValue(S)
        If NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.BooleanInvert, Test, Equal, 0, 0) = False Then Exit Function
        Equal = Test
    End If
    Result = NativeEmission.NewValue(S)
    If NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.BooleanSelect, Result, Equal, 0, 0) = False Then Exit Function
    EmitRecordComparison = Result
    Exit Function
Failed:
    S.Text.Failed = True
    S.Text.Failure = 1
    S.Text.ErrorNumber = Err.Number
    S.ErrorNode = S.CurrentNode
End Function

' Copies one aggregate argument into caller-owned storage before later arguments can mutate its source.
Private Function PrepareAggregateArgument(ByRef N() As SourceParser.SyntaxNode, ByRef A() As DeclarationBinder.BoundSymbol, ByRef E() As ExpressionBinder.BoundExpression, ByRef L() As AggregateLayout.StorageFact, ByRef P() As NativePlanning.NativeSymbolPlan, ByRef Pins() As Long, ByRef Escapes() As NativeEscapes.EscapeFact, ByRef S As NativeEmission.EmissionState, ByRef B() As Byte, ByVal Token As Long, ByRef Catalog() As Byte, ByRef Seen() As Long, ByRef Nexts() As Long, ByVal Node As Long, ByRef Terminated As Boolean) As Long
    Dim Values() As Long
    Dim SourceAddress As Long
    Dim Destination As Long
    Dim Copied As Long
    On Error GoTo Failed
    SourceAddress = NativeStorage.EmitAddress(N, A, E, L, P, Pins, Escapes, S, B, Token, Catalog, Seen, Nexts, Node, Terminated)
    If SourceAddress = 0 Or Terminated Then Exit Function
    If Escapes(Node - 1).NeedsOwner Then
        If NativeOwnership.TryAllocateTemporary(E, L, S, B, Token, Catalog, Seen, Nexts, Node) = False Then Exit Function
    End If
    Destination = NativeStorage.TempAddress(Escapes, S, B, Token, Catalog, Node)
    If Destination = 0 Then Exit Function
    If E(Node - 1).ArrayRank <> 0 Then
        Copied = NativeEmission.NewValue(S)
        If Not NativeStorage.CopyArray(A, L, S, B, Token, Catalog, Copied, Destination, SourceAddress, L(Node - 1).ElementCells, L(Node - 1).ManagedReferences, E(Node - 1).TypeCode, E(Node - 1).TypeSymbol) Then Exit Function
        If NativeEmission.GuardStatus(S, B, Token, Catalog, Seen, Nexts, Copied) = False Then Exit Function
    Else
        If NativeStorage.SnapshotCells(S, B, Token, Catalog, SourceAddress, L(Node - 1).StorageCells, Values) = False Then Exit Function
        If Not NativeStorage.StoreTypedCells(A, L, E(Node - 1).TypeCode, E(Node - 1).TypeSymbol, L(Node - 1).ManagedReferences, S, B, Token, Catalog, Destination, Values) Then Exit Function
    End If
    PrepareAggregateArgument = Destination
    Exit Function
Failed:
    S.Text.Failed = True
    S.Text.Failure = 1
    S.Text.ErrorNumber = Err.Number
    S.ErrorNode = S.CurrentNode
End Function

' Evaluates each actual once, retaining caller-owned snapshots until the containing call completes.
Private Function TryPrepareArguments(ByRef N() As SourceParser.SyntaxNode, ByRef A() As DeclarationBinder.BoundSymbol, ByRef E() As ExpressionBinder.BoundExpression, ByRef L() As AggregateLayout.StorageFact, ByRef P() As NativePlanning.NativeSymbolPlan, ByRef Pins() As Long, ByRef Escapes() As NativeEscapes.EscapeFact, ByRef S As NativeEmission.EmissionState, ByRef B() As Byte, ByVal Token As Long, ByRef Catalog() As Byte, ByRef Seen() As Long, ByRef Nexts() As Long, ByVal Node As Long, ByRef Terminated As Boolean, ByRef Values() As Long, ByRef Owners() As Long, ByRef Count As Long) As Boolean
    Dim Argument As Long
    Dim Value As Long
    Dim Address As Long
    Dim Role As Long
    Dim OwnersReady As Boolean
    Dim Parameter As Long
    Dim Place As Long
    Dim Given As LongLong
    Dim Source As Long
    On Error GoTo Failed
    Role = E(Node - 1).TrustedRole
    Argument = ExpressionBinder.FirstArgument(N, Node)
    If E(Node - 1).SymbolIndex > 0 And Role <> 2 And Role <> 3 Then Parameter = A(E(Node - 1).SymbolIndex - 1).FirstParameter
    If ResizeValues(Values, 64, False) = False Then GoTo Failed
    Do
        Place = ExpressionBinder.CallPlace(N, A, Parameter, Argument)
        If Place = 0 Then Exit Do
        If Count >= 64 Then InvalidRequest S: Exit Function
        ' An argument written "ByVal value" for a library procedure is the value after the word.
        Source = Argument
        If Place = ExpressionBinder.GivenPlace Then
            If N(Argument - 1).Kind = SourceParser.UnaryNode And N(Argument - 1).Value = SyntaxTokens.KwByVal Then Source = N(Argument - 1).FirstChild
        End If
        If Place = ExpressionBinder.FlagPlace Then
            ' Tells the procedure whether the argument before this place was given.
            Value = NativeEmission.Literal(S, B, Token, Catalog, Given)
            If Value = 0 Then Exit Function
        ElseIf Place = ExpressionBinder.OmittedPlace Then
            ' An argument that was left out is passed as zero, or as no address when it is passed ByRef.
            Given = 0
            If NativeFrames.IsOptionalReference(N, A, Parameter) Then
                Value = NativeEmission.NewValue(S)
                If NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.NullOwner, Value, 0, 0, 0) = False Then Exit Function
            Else
                Value = NativeEmission.Literal(S, B, Token, Catalog, 0)
            End If
            If Value = 0 Then Exit Function
        ElseIf E(Argument - 1).ArgumentMode = 4 Then
            ' "ByVal value" for a ByRef parameter of a library procedure: the value stands where the address would.
            Given = -1
            Address = EmitConvertedExpression(N, A, E, L, P, Pins, Escapes, S, B, Token, Catalog, Seen, Nexts, Source, SyntaxTokens.KwLongLong, Terminated)
            If Address = 0 Or Terminated Then Exit Function
            Value = NativeEmission.NewValue(S)
            If NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.PointerValue, Value, Address, 0, 0) = False Then Exit Function
        ElseIf E(Argument - 1).ArgumentMode = 2 Then
            Given = -1
            Value = NativeStorage.EmitAddress(N, A, E, L, P, Pins, Escapes, S, B, Token, Catalog, Seen, Nexts, Source, Terminated)
            If Value = 0 Or Terminated Then Exit Function
        ElseIf E(Argument - 1).ArgumentMode = 1 And E(Argument - 1).ConvertedType <> SyntaxTokens.KwVariant And (E(Argument - 1).ArrayRank <> 0 Or ManagedLayouts.IsRecordValue(E(Argument - 1).TypeCode, E(Argument - 1).TypeSymbol)) Then
            Given = -1
            Value = PrepareAggregateArgument(N, A, E, L, P, Pins, Escapes, S, B, Token, Catalog, Seen, Nexts, Argument, Terminated)
            If Value = 0 Or Terminated Then Exit Function
        ElseIf E(Argument - 1).ArgumentMode = 1 And E(Argument - 1).ConstantKnown And Role = 0 And N(Node - 1).Kind <> SourceParser.ThreadStartNode And Not ManagedLayouts.IsManagedScalar(E(Argument - 1).TypeCode) And Not ManagedLayouts.IsManagedScalar(E(Argument - 1).ConvertedType) Then
            ' A checked pure constant can be materialized after module initialization without spanning its call.
            Given = -1
            Value = 0
        Else
            Given = -1
            Value = EmitConvertedExpression(N, A, E, L, P, Pins, Escapes, S, B, Token, Catalog, Seen, Nexts, Source, E(Argument - 1).ConvertedType, Terminated)
            If Value = 0 Or Terminated Then Exit Function
            If E(Argument - 1).ArgumentMode = 3 Then
                If Escapes(Argument - 1).NeedsOwner Then
                    If NativeOwnership.TryAllocateTemporary(E, L, S, B, Token, Catalog, Seen, Nexts, Argument) = False Then Exit Function
                End If
                Address = NativeStorage.TempAddress(Escapes, S, B, Token, Catalog, Argument)
                If Address = 0 Then Exit Function
                If Not NativeStorage.StoreScalar(S, B, Token, Catalog, Address, Value, E(Argument - 1).ConvertedType) Then Exit Function
                Value = Address
            End If
        End If
        Values(Count) = Value
        If Place = ExpressionBinder.GivenPlace Then
            If Escapes(Argument - 1).NeedsOwner Then
                If OwnersReady = False Then
                    If ResizeValues(Owners, 64, False) = False Then GoTo Failed
                    OwnersReady = True
                End If
                Owners(Count) = NativeOwnership.ArgumentOwner(A, P, Escapes, Pins, S, B, Token, Catalog, Argument)
                If Owners(Count) = 0 Then Exit Function
            End If
        End If
        Count = Count + 1
        ExpressionBinder.NextCallPlace N, A, Place, Parameter, Argument
    Loop
    TryPrepareArguments = True
    Exit Function
Failed:
    S.Text.Failed = True
    S.Text.Failure = 1
    S.Text.ErrorNumber = Err.Number
    S.ErrorNode = S.CurrentNode
End Function

' Tells whether an argument of a library procedure is text: the binder gave it the address of a String.
Private Function IsLibraryText(ByRef E() As ExpressionBinder.BoundExpression, ByVal Argument As Long) As Boolean
    On Error GoTo Failed
    If E(Argument - 1).ArgumentMode = 2 Or E(Argument - 1).ArgumentMode = 3 Then IsLibraryText = E(Argument - 1).ConvertedType = SyntaxTokens.KwString
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Makes, just before a library procedure is called, the bytes it reads for each argument that is
' text, and passes their address in place of the String's. Slots keeps the address of each String
' for RestoreLibraryArguments. Nothing else can fail between here and the call, and the runtime
' releases the bytes already made when it cannot make the next, so none are left behind.
Private Function PassLibraryText(ByRef N() As SourceParser.SyntaxNode, ByRef A() As DeclarationBinder.BoundSymbol, ByRef E() As ExpressionBinder.BoundExpression, ByRef S As NativeEmission.EmissionState, ByRef B() As Byte, ByVal Token As Long, ByRef Catalog() As Byte, ByRef Seen() As Long, ByRef Nexts() As Long, ByVal Node As Long, ByVal Symbol As Long, ByRef Values() As Long, ByRef Slots() As Long, ByRef TextCount As Long) As Boolean
    Dim Argument As Long
    Dim Parameter As Long
    Dim Place As Long
    Dim Index As Long
    Dim Bytes As Long
    Dim Made As Long
    Dim Previous As Long
    On Error GoTo Failed
    Argument = ExpressionBinder.FirstArgument(N, Node)
    Parameter = A(Symbol - 1).FirstParameter
    Do
        Place = ExpressionBinder.CallPlace(N, A, Parameter, Argument)
        If Place = 0 Then Exit Do
        If Place = ExpressionBinder.GivenPlace Then
            If IsLibraryText(E, Argument) Then
                If TextCount = 0 Then
                    If ResizeValues(Slots, 64, False) = False Then GoTo Failed
                End If
                TextCount = TextCount + 1
                Slots(Index) = Values(Index)
                Bytes = NativeEmission.NewValue(S)
                If Previous = 0 Then
                    If NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.LibraryTextFirst, Bytes, Slots(Index), 0, 0) = False Then Exit Function
                Else
                    If NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.LibraryTextNext, Bytes, Slots(Index), Previous, 0) = False Then Exit Function
                End If
                Made = NativeEmission.NewValue(S)
                If NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.LibraryTextMade, Made, Bytes, 0, 0) = False Then Exit Function
                If NativeEmission.GuardStatus(S, B, Token, Catalog, Seen, Nexts, Made) = False Then Exit Function
                Values(Index) = Bytes
                Previous = Bytes
            End If
        End If
        Index = Index + 1
        ExpressionBinder.NextCallPlace N, A, Place, Parameter, Argument
    Loop
    PassLibraryText = True
    Exit Function
Failed:
    S.Text.Failed = True
    S.Text.Failure = 1
    S.Text.ErrorNumber = Err.Number
    S.ErrorNode = S.CurrentNode
End Function

' Brings each variable that was passed by its address to a library procedure back to the width of its
' type. The library writes only the bytes of that type (four for a Long); a number is kept here in 64
' bits with its sign carried upward.
' Text is read back from its bytes into the variable it came from, as in VB6, and the bytes are
' released. Status is zero when no text was passed, and otherwise the value that tells whether
' every text was read back.
Private Function RestoreLibraryArguments(ByRef N() As SourceParser.SyntaxNode, ByRef A() As DeclarationBinder.BoundSymbol, ByRef E() As ExpressionBinder.BoundExpression, ByRef S As NativeEmission.EmissionState, ByRef B() As Byte, ByVal Token As Long, ByRef Catalog() As Byte, ByVal Node As Long, ByVal Symbol As Long, ByRef Values() As Long, ByRef Slots() As Long, ByVal TextCount As Long, ByRef Status As Long) As Boolean
    Dim Argument As Long
    Dim Parameter As Long
    Dim Place As Long
    Dim Index As Long
    Dim Bits As Long
    Dim Loaded As Long
    Dim Narrow As Long
    Dim Wide As Long
    Dim Template As Long
    Dim Result As Long
    Dim Written As Boolean
    On Error GoTo Failed
    Argument = ExpressionBinder.FirstArgument(N, Node)
    Parameter = A(Symbol - 1).FirstParameter
    Do
        Place = ExpressionBinder.CallPlace(N, A, Parameter, Argument)
        If Place = 0 Then Exit Do
        Bits = 0
        Written = False
        If Place = ExpressionBinder.GivenPlace And TextCount <> 0 Then Written = IsLibraryText(E, Argument)
        If Written Then
            Template = LLVMTemplates.LibraryTextDrop
            If E(Argument - 1).ArgumentMode = 2 Then Template = LLVMTemplates.LibraryTextKeep
            Result = NativeEmission.NewValue(S)
            If NativeEmission.TryLine(S, B, Token, Catalog, Template, Result, Slots(Index), Values(Index), 0) = False Then Exit Function
            If Status <> 0 Then
                Wide = NativeEmission.NewValue(S)
                If NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.BooleanAnd, Wide, Status, Result, 0) = False Then Exit Function
                Result = Wide
            End If
            Status = Result
        ElseIf Place = ExpressionBinder.GivenPlace Then
            If E(Argument - 1).ArgumentMode = 2 Then
                Bits = ConstantValues.IntegerWidth(E(Argument - 1).TypeCode)
                If E(Argument - 1).TypeCode = SyntaxTokens.KwBoolean Then Bits = 16
            End If
        End If
        If Bits <> 0 And Bits <> 64 Then
            Template = LLVMTemplates.SignExtendValue
            If Bits = 8 Then Template = LLVMTemplates.ZeroExtendValue
            Loaded = NativeEmission.NewValue(S)
            If NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.LoadValue, Loaded, Values(Index), 0, 0) = False Then Exit Function
            Narrow = NativeEmission.NewValue(S)
            If NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.TruncateValue, Narrow, Loaded, Bits, 0) = False Then Exit Function
            Wide = NativeEmission.NewValue(S)
            If NativeEmission.TryLine(S, B, Token, Catalog, Template, Wide, Narrow, Bits, 0) = False Then Exit Function
            If NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.StoreValue, Wide, Values(Index), 0, 0) = False Then Exit Function
        End If
        Index = Index + 1
        ExpressionBinder.NextCallPlace N, A, Place, Parameter, Argument
    Loop
    RestoreLibraryArguments = True
    Exit Function
Failed:
    S.Text.Failed = True
    S.Text.Failure = 1
    S.Text.ErrorNumber = Err.Number
    S.ErrorNode = S.CurrentNode
End Function

' Gives each variable of a declared type that was handed to a ByRef parameter that is a Variant what
' that Variant holds now the call has returned, converted to the type of the variable
' (ExpressionBinder.GivesBack). A value that the type cannot take is the error of that conversion,
' raised here. Values holds the address of each Variant that was handed over.
Private Function GiveBackArguments(ByRef N() As SourceParser.SyntaxNode, ByRef A() As DeclarationBinder.BoundSymbol, ByRef E() As ExpressionBinder.BoundExpression, ByRef P() As NativePlanning.NativeSymbolPlan, ByRef S As NativeEmission.EmissionState, ByRef B() As Byte, ByVal Token As Long, ByRef Catalog() As Byte, ByRef Seen() As Long, ByRef Nexts() As Long, ByVal Node As Long, ByVal Symbol As Long, ByRef Values() As Long) As Boolean
    Dim Argument As Long
    Dim Parameter As Long
    Dim Place As Long
    Dim Index As Long
    Dim Held As Long
    Dim Converted As Long
    Dim Address As Long
    On Error GoTo Failed
    Argument = ExpressionBinder.FirstArgument(N, Node)
    Parameter = A(Symbol - 1).FirstParameter
    Do
        Place = ExpressionBinder.CallPlace(N, A, Parameter, Argument)
        If Place = 0 Then Exit Do
        If Place = ExpressionBinder.GivenPlace Then
            If ExpressionBinder.GivesBack(N, E, Argument) Then
                Held = NativeEmission.NewValue(S)
                If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.TextRootLoad, Held, Values(Index), Argument, 0) Then Exit Function
                Converted = NativeText.ConvertVariant(A, S, B, Token, Catalog, Seen, Nexts, Argument, Held, SyntaxTokens.KwVariant, E(Argument - 1).TypeCode)
                If Converted = 0 Then Exit Function
                Address = NativeStorage.StorageAddress(A, P, S, B, Token, Catalog, E(Argument - 1).SymbolIndex)
                If Address = 0 Then Exit Function
                If Not NativeStorage.StoreScalar(S, B, Token, Catalog, Address, Converted, E(Argument - 1).TypeCode) Then Exit Function
            End If
        End If
        Index = Index + 1
        ExpressionBinder.NextCallPlace N, A, Place, Parameter, Argument
    Loop
    GiveBackArguments = True
    Exit Function
Failed:
    S.Text.Failed = True
    S.Text.Failure = 1
    S.Text.ErrorNumber = Err.Number
    S.ErrorNode = S.CurrentNode
End Function

' Writes the call instruction itself: the procedure, the object it belongs to when it has one, and
' every prepared argument with its owner. Returns the value that holds the status and the result,
' or zero when the text could not be written.
Private Function WriteCall(ByRef N() As SourceParser.SyntaxNode, ByRef A() As DeclarationBinder.BoundSymbol, ByRef E() As ExpressionBinder.BoundExpression, ByRef P() As NativePlanning.NativeSymbolPlan, ByRef S As NativeEmission.EmissionState, ByRef B() As Byte, ByVal Token As Long, ByRef Catalog() As Byte, ByVal Node As Long, ByVal Symbol As Long, ByVal ReceiverValue As Long, ByRef Values() As Long, ByRef Owners() As Long) As Long
    Dim Parameter As Long
    Dim Argument As Long
    Dim Place As Long
    Dim Index As Long
    Dim Pair As Long
    Dim Template As Long
    On Error GoTo Failed
    Parameter = A(Symbol - 1).FirstParameter
    Pair = NativeEmission.NewValue(S)
    If Fragment(S, B, Token, Catalog, LLVMTemplates.CallStart, Pair, Symbol) = False Then Exit Function
    If ReceiverValue <> 0 Then
        If Not Fragment(S, B, Token, Catalog, LLVMTemplates.CallValueArgument, ReceiverValue, 0) Then Exit Function
    End If
    Argument = ExpressionBinder.FirstArgument(N, Node)
    Do
        Place = ExpressionBinder.CallPlace(N, A, Parameter, Argument)
        If Place = 0 Then Exit Do
        Template = LLVMTemplates.CallValueArgument
        If Place = ExpressionBinder.GivenPlace Then
            If E(Argument - 1).ArgumentMode >= 2 Or ManagedLayouts.IsAggregateArgument(E, Argument) Then Template = LLVMTemplates.CallReferenceArgument
        ElseIf Place = ExpressionBinder.OmittedPlace Then
            If NativeFrames.IsOptionalReference(N, A, Parameter) Then Template = LLVMTemplates.CallReferenceArgument
        End If
        If Fragment(S, B, Token, Catalog, Template, Values(Index), 0) = False Then Exit Function
        If Parameter <> 0 Then
            If NativeOwnership.HasIncomingOwner(A, P, Parameter) Then
                If Owners(Index) = 0 Then InvalidRequest S: Exit Function
                If Fragment(S, B, Token, Catalog, LLVMTemplates.CallReferenceArgument, Owners(Index), 0) = False Then Exit Function
            End If
        End If
        Index = Index + 1
        ExpressionBinder.NextCallPlace N, A, Place, Parameter, Argument
    Loop
    If NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.CallEnd, 0, 0, 0, 0) = False Then Exit Function
    WriteCall = Pair
    Exit Function
Failed:
    S.Text.Failed = True
    S.Text.Failure = 1
    S.Text.ErrorNumber = Err.Number
    S.ErrorNode = S.CurrentNode
End Function

' Works out the object whose member is called and checks that it is one. Returns 0 on failure.
Private Function CallReceiver(ByRef N() As SourceParser.SyntaxNode, ByRef A() As DeclarationBinder.BoundSymbol, ByRef E() As ExpressionBinder.BoundExpression, ByRef L() As AggregateLayout.StorageFact, ByRef P() As NativePlanning.NativeSymbolPlan, ByRef Pins() As Long, ByRef Escapes() As NativeEscapes.EscapeFact, ByRef S As NativeEmission.EmissionState, ByRef B() As Byte, ByVal Token As Long, ByRef Catalog() As Byte, ByRef Seen() As Long, ByRef Nexts() As Long, ByVal Node As Long, ByVal Symbol As Long, ByRef Terminated As Boolean) As Long
    Dim Callee As Long
    Dim ReceiverValue As Long
    On Error GoTo Failed
    ' The object of an assignment to a property is kept by the name written there.
    Callee = Node
    If N(Node - 1).Kind = SourceParser.AssignmentNode Then
        Callee = N(Node - 1).FirstChild
        If N(Callee - 1).Kind = SourceParser.CallNode Then Callee = N(Callee - 1).FirstChild
    End If
    ReceiverValue = NativeObjects.CaptureReceiver(N, A, E, L, P, Pins, Escapes, S, B, Token, Catalog, Seen, Nexts, Callee, Terminated)
    If ReceiverValue = 0 Or Terminated Then Exit Function
    If NativeObjects.PayloadAddress(S, B, Token, Catalog, Seen, Nexts, ReceiverValue, A(Symbol - 1).ScopeSymbol) = 0 Then Exit Function
    CallReceiver = ReceiverValue
    Exit Function
Failed:
    S.Text.Failed = True
    S.Text.Failure = 1
    S.Text.ErrorNumber = Err.Number
    S.ErrorNode = S.CurrentNode
End Function

' Works out each argument written at the call that was not prepared earlier, as the kind of its parameter.
Private Function EmitGivenArguments(ByRef N() As SourceParser.SyntaxNode, ByRef A() As DeclarationBinder.BoundSymbol, ByRef E() As ExpressionBinder.BoundExpression, ByRef L() As AggregateLayout.StorageFact, ByRef P() As NativePlanning.NativeSymbolPlan, ByRef Pins() As Long, ByRef Escapes() As NativeEscapes.EscapeFact, ByRef S As NativeEmission.EmissionState, ByRef B() As Byte, ByVal Token As Long, ByRef Catalog() As Byte, ByRef Seen() As Long, ByRef Nexts() As Long, ByVal Node As Long, ByVal Symbol As Long, ByRef Terminated As Boolean, ByRef Values() As Long) As Boolean
    Dim Parameter As Long
    Dim Argument As Long
    Dim Index As Long
    Dim Value As Long
    Dim Place As Long
    On Error GoTo Failed
    Argument = ExpressionBinder.FirstArgument(N, Node)
    Parameter = A(Symbol - 1).FirstParameter
    Do
        Place = ExpressionBinder.CallPlace(N, A, Parameter, Argument)
        If Place = 0 Then Exit Do
        If Place = ExpressionBinder.GivenPlace And Values(Index) = 0 Then
            Value = EmitConvertedExpression(N, A, E, L, P, Pins, Escapes, S, B, Token, Catalog, Seen, Nexts, Argument, E(Argument - 1).ConvertedType, Terminated)
            If Value = 0 Or Terminated Then Exit Function
            Values(Index) = Value
        End If
        Index = Index + 1
        ExpressionBinder.NextCallPlace N, A, Place, Parameter, Argument
    Loop
    EmitGivenArguments = True
    Exit Function
Failed:
    S.Text.Failed = True
    S.Text.Failure = 1
    S.Text.ErrorNumber = Err.Number
    S.ErrorNode = S.CurrentNode
End Function

' Publishes prepared arguments and guards fresh status after releasing caller-owned values.
' Node is a call, a name or member read by calling a Function or Property Get, or an assignment to a property.
Private Function EmitCall(ByRef N() As SourceParser.SyntaxNode, ByRef A() As DeclarationBinder.BoundSymbol, ByRef E() As ExpressionBinder.BoundExpression, ByRef L() As AggregateLayout.StorageFact, ByRef P() As NativePlanning.NativeSymbolPlan, ByRef Pins() As Long, ByRef Escapes() As NativeEscapes.EscapeFact, ByRef S As NativeEmission.EmissionState, ByRef B() As Byte, ByVal Token As Long, ByRef Catalog() As Byte, ByRef Seen() As Long, ByRef Nexts() As Long, ByVal Node As Long, ByRef Terminated As Boolean) As Long
    Dim Values() As Long
    Dim Owners() As Long
    Dim Symbol As Long
    Dim Count As Long
    Dim Pair As Long
    Dim Result As Long
    Dim Role As Long
    Dim ReceiverValue As Long
    Dim Slots() As Long
    Dim TextCount As Long
    Dim TextStatus As Long
    On Error GoTo Failed
    Symbol = E(Node - 1).SymbolIndex
    Role = E(Node - 1).TrustedRole
    If DeclarationBinder.IsInstanceMember(A, Symbol) Then
        ReceiverValue = CallReceiver(N, A, E, L, P, Pins, Escapes, S, B, Token, Catalog, Seen, Nexts, Node, Symbol, Terminated)
        If ReceiverValue = 0 Or Terminated Then Exit Function
    End If
    If TryPrepareArguments(N, A, E, L, P, Pins, Escapes, S, B, Token, Catalog, Seen, Nexts, Node, Terminated, Values, Owners, Count) = False Then Exit Function
    If N(Node - 1).Kind = SourceParser.ThreadStartNode Then
        EmitCall = NativeThreads.EmitStart(N, E, P, Escapes, Pins, Values, Owners, S, B, Token, Catalog, Seen, Nexts, Node, Count)
        Exit Function
    End If
    If Role = 2 Then
        If NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.StoreErrorValue, Values(0), 0, 0, 0) = False Then Exit Function
        If NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.ReturnFailureBranch, 0, 0, 0, 0) = False Then Exit Function
        Terminated = True
        Exit Function
    ElseIf Role = 3 Then
        If NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.StoreError, 0, 0, 0, 0) = False Then Exit Function
        EmitCall = NativeEmission.Literal(S, B, Token, Catalog, 0)
        Exit Function
    End If
    If Symbol < 1 Then InvalidRequest S: Exit Function
    If Not NativeEmission.Safepoint(S, B, Token, Catalog) Then Exit Function
    If NativeStorage.EnsureModule(S, B, Token, Catalog, A(Symbol - 1).ModuleIndex) = False Then Exit Function
    If Not EmitGivenArguments(N, A, E, L, P, Pins, Escapes, S, B, Token, Catalog, Seen, Nexts, Node, Symbol, Terminated, Values) Then Exit Function
    If DeclarationBinder.IsLibraryProcedure(N, A, Symbol) Then
        If Not PassLibraryText(N, A, E, S, B, Token, Catalog, Seen, Nexts, Node, Symbol, Values, Slots, TextCount) Then Exit Function
    End If
    Pair = WriteCall(N, A, E, P, S, B, Token, Catalog, Node, Symbol, ReceiverValue, Values, Owners)
    If Pair = 0 Then Exit Function
    If DeclarationBinder.IsLibraryProcedure(N, A, Symbol) Then
        If Not RestoreLibraryArguments(N, A, E, S, B, Token, Catalog, Node, Symbol, Values, Slots, TextCount, TextStatus) Then Exit Function
    End If
    If ManagedLayouts.IsManagedScalar(E(Node - 1).TypeCode) Then
        Result = NativeText.TakeResult(S, B, Token, Catalog, Node)
        If Result = 0 Then Exit Function
    End If
    If NativeStorage.ReleaseNodePins(N, E, Pins, S, B, Token, Catalog, Node) = False Then Exit Function
    If NativeFrames.TryReleaseArgumentArrays(N, E, P, Escapes, S, B, Token, Catalog, Node) = False Then Exit Function
    If NativeEmission.GuardCall(S, B, Token, Catalog, Seen, Nexts, Pair) = False Then Exit Function
    If TextStatus <> 0 Then
        ' Text that came back from a library procedure could not be stored: the runtime set the error.
        If NativeEmission.GuardStatus(S, B, Token, Catalog, Seen, Nexts, TextStatus) = False Then Exit Function
    End If
    If Not GiveBackArguments(N, A, E, P, S, B, Token, Catalog, Seen, Nexts, Node, Symbol, Values) Then Exit Function
    If Not NativeEmission.Safepoint(S, B, Token, Catalog) Then Exit Function
    If Not ManagedLayouts.IsManagedScalar(E(Node - 1).TypeCode) Then
        Result = NativeEmission.NewValue(S)
        If NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.CallValue, Result, Pair, 0, 0) = False Then Exit Function
    End If
    EmitCall = Result
    Exit Function
Failed:
    S.Text.Failed = True
    S.Text.Failure = 1
    S.Text.ErrorNumber = Err.Number
    S.ErrorNode = S.CurrentNode
End Function

' Converts a checked constant before materialization; runtime values retain their ordinary checked conversion edge.
Public Function EmitConvertedExpression(ByRef N() As SourceParser.SyntaxNode, ByRef A() As DeclarationBinder.BoundSymbol, ByRef E() As ExpressionBinder.BoundExpression, ByRef L() As AggregateLayout.StorageFact, ByRef P() As NativePlanning.NativeSymbolPlan, ByRef Pins() As Long, ByRef Escapes() As NativeEscapes.EscapeFact, ByRef S As NativeEmission.EmissionState, ByRef B() As Byte, ByVal Token As Long, ByRef Catalog() As Byte, ByRef Seen() As Long, ByRef Nexts() As Long, ByVal Node As Long, ByVal DestinationType As Long, ByRef Terminated As Boolean) As Long
    Dim Converted As LongLong
    Dim Reason As Long
    Dim Value As Long
    Dim Pair As Long
    On Error GoTo Failed
    If S.Text.Failed Or Terminated Then Exit Function
    If DestinationType = 0 Then DestinationType = E(Node - 1).TypeCode
    If E(Node - 1).TypeCode = SyntaxTokens.KwVariant And DestinationType = SyntaxTokens.KwVariant And E(Node - 1).ReferenceAssignment Then
        Value = EmitExpression(N, A, E, L, P, Pins, Escapes, S, B, Token, Catalog, Seen, Nexts, Node, Terminated)
        If Value = 0 Or Terminated Then Exit Function
        Pair = NativeEmission.NewValue(S)
        If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.VariantReference, Pair, Value, 0, 0) Then Exit Function
        If Not NativeEmission.GuardCall(S, B, Token, Catalog, Seen, Nexts, Pair) Then Exit Function
        EmitConvertedExpression = Value
        Exit Function
    End If
    If E(Node - 1).TypeCode = SyntaxTokens.KwVariant And DestinationType = SyntaxTokens.KwObject Then
        Value = EmitExpression(N, A, E, L, P, Pins, Escapes, S, B, Token, Catalog, Seen, Nexts, Node, Terminated)
        If Value = 0 Or Terminated Then Exit Function
        Pair = NativeEmission.NewValue(S)
        If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.VariantReference, Pair, Value, E(Node - 1).ConvertedTypeSymbol, 0) Then Exit Function
        If Not NativeEmission.GuardCall(S, B, Token, Catalog, Seen, Nexts, Pair) Then Exit Function
        Value = NativeEmission.NewValue(S)
        If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.CallValue, Value, Pair, 0, 0) Then Exit Function
        If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.TextRootStore, Node, Value, 0, 0) Then Exit Function
        EmitConvertedExpression = Value
        Exit Function
    End If
    If E(Node - 1).TypeCode = SyntaxTokens.KwObject And DestinationType = SyntaxTokens.KwObject Then
        EmitConvertedExpression = EmitExpression(N, A, E, L, P, Pins, Escapes, S, B, Token, Catalog, Seen, Nexts, Node, Terminated)
        Exit Function
    End If
    If DestinationType = SyntaxTokens.KwVariant And ManagedLayouts.IsRecordValue(E(Node - 1).TypeCode, E(Node - 1).TypeSymbol) Then
        Value = NativeStorage.EmitAddress(N, A, E, L, P, Pins, Escapes, S, B, Token, Catalog, Seen, Nexts, Node, Terminated)
        If Value = 0 Or Terminated Then Exit Function
        EmitConvertedExpression = NativeStorage.BoxRecord(A, L, S, B, Token, Catalog, Seen, Nexts, Node, Value, E(Node - 1).TypeSymbol)
        Exit Function
    End If
    If E(Node - 1).TypeCode = SyntaxTokens.KwObject And DestinationType = SyntaxTokens.KwVariant Then
        Value = EmitExpression(N, A, E, L, P, Pins, Escapes, S, B, Token, Catalog, Seen, Nexts, Node, Terminated)
        If Value = 0 Or Terminated Then Exit Function
        EmitConvertedExpression = NativeStorage.BoxReference(S, B, Token, Catalog, Seen, Nexts, Node, Value, E(Node - 1).TypeSymbol)
        Exit Function
    End If
    If E(Node - 1).TypeCode = SyntaxTokens.KwVariant Or DestinationType = SyntaxTokens.KwVariant Then
        Value = EmitExpression(N, A, E, L, P, Pins, Escapes, S, B, Token, Catalog, Seen, Nexts, Node, Terminated)
        If Value = 0 Or Terminated Then Exit Function
        EmitConvertedExpression = NativeText.ConvertVariant(A, S, B, Token, Catalog, Seen, Nexts, Node, Value, E(Node - 1).TypeCode, DestinationType)
        Exit Function
    End If
    If E(Node - 1).TypeCode = SyntaxTokens.KwString Or DestinationType = SyntaxTokens.KwString Then
        Value = EmitExpression(N, A, E, L, P, Pins, Escapes, S, B, Token, Catalog, Seen, Nexts, Node, Terminated)
        If Value = 0 Or Terminated Then Exit Function
        EmitConvertedExpression = NativeText.ConvertValue(A, S, B, Token, Catalog, Seen, Nexts, Node, Value, E(Node - 1).TypeCode, DestinationType)
        Exit Function
    End If
    If E(Node - 1).ConstantKnown Then
        If Not NativeEmission.Charge(S) Then Exit Function
        If Not ConstantValues.TryConvert(E(Node - 1).ConstantValue, E(Node - 1).TypeCode, DestinationType, Converted, Reason) Then InvalidRequest S: Exit Function
        EmitConvertedExpression = NativeEmission.Literal(S, B, Token, Catalog, Converted)
        Exit Function
    End If
    Value = EmitExpression(N, A, E, L, P, Pins, Escapes, S, B, Token, Catalog, Seen, Nexts, Node, Terminated)
    If Value = 0 Or Terminated Then Exit Function
    EmitConvertedExpression = NativeValues.ConvertValue(S, B, Token, Catalog, Seen, Nexts, Value, E(Node - 1).TypeCode, DestinationType)
    Exit Function
Failed:
    S.Text.Failed = True
    S.Text.Failure = 1
    S.Text.ErrorNumber = Err.Number
    S.ErrorNode = S.CurrentNode
End Function

' Emits the value a statement asks about (If, ElseIf, While, Until) as a Boolean. A Variant that
' holds Null is not so, as in Visual Basic 6, where giving it to a Boolean variable is error 94.
Public Function EmitCondition(ByRef N() As SourceParser.SyntaxNode, ByRef A() As DeclarationBinder.BoundSymbol, ByRef E() As ExpressionBinder.BoundExpression, ByRef L() As AggregateLayout.StorageFact, ByRef P() As NativePlanning.NativeSymbolPlan, ByRef Pins() As Long, ByRef Escapes() As NativeEscapes.EscapeFact, ByRef S As NativeEmission.EmissionState, ByRef B() As Byte, ByVal Token As Long, ByRef Catalog() As Byte, ByRef Seen() As Long, ByRef Nexts() As Long, ByVal Node As Long, ByRef Terminated As Boolean) As Long
    Dim Value As Long
    On Error GoTo Failed
    If E(Node - 1).TypeCode <> SyntaxTokens.KwVariant Or E(Node - 1).ConvertedType <> SyntaxTokens.KwBoolean Then
        EmitCondition = EmitConvertedExpression(N, A, E, L, P, Pins, Escapes, S, B, Token, Catalog, Seen, Nexts, Node, SyntaxTokens.KwBoolean, Terminated)
        Exit Function
    End If
    Value = EmitExpression(N, A, E, L, P, Pins, Escapes, S, B, Token, Catalog, Seen, Nexts, Node, Terminated)
    If Value = 0 Or Terminated Then Exit Function
    EmitCondition = NativeText.VariantCondition(A, S, B, Token, Catalog, Seen, Nexts, Node, Value)
    Exit Function
Failed:
    S.Text.Failed = True
    S.Text.Failure = 1
    S.Text.ErrorNumber = Err.Number
    S.ErrorNode = S.CurrentNode
End Function

' Emits an operator that has a Variant on one side at least: each value is worked out as a Variant,
' in source order, and the Function of the library the binder kept in the node gives the result.
Private Function EmitVariantOperator(ByRef N() As SourceParser.SyntaxNode, ByRef A() As DeclarationBinder.BoundSymbol, ByRef E() As ExpressionBinder.BoundExpression, ByRef L() As AggregateLayout.StorageFact, ByRef P() As NativePlanning.NativeSymbolPlan, ByRef Pins() As Long, ByRef Escapes() As NativeEscapes.EscapeFact, ByRef S As NativeEmission.EmissionState, ByRef B() As Byte, ByVal Token As Long, ByRef Catalog() As Byte, ByRef Seen() As Long, ByRef Nexts() As Long, ByVal Node As Long, ByRef Terminated As Boolean) As Long
    Dim LeftNode As Long
    Dim RightNode As Long
    Dim LeftValue As Long
    Dim RightValue As Long
    Dim Code As Long
    On Error GoTo Failed
    LeftNode = N(Node - 1).FirstChild
    If N(Node - 1).Kind = SourceParser.BinaryNode Then RightNode = N(LeftNode - 1).NextSibling
    LeftValue = EmitConvertedExpression(N, A, E, L, P, Pins, Escapes, S, B, Token, Catalog, Seen, Nexts, LeftNode, SyntaxTokens.KwVariant, Terminated)
    If LeftValue = 0 Or Terminated Then Exit Function
    If RightNode <> 0 Then
        RightValue = EmitConvertedExpression(N, A, E, L, P, Pins, Escapes, S, B, Token, Catalog, Seen, Nexts, RightNode, SyntaxTokens.KwVariant, Terminated)
        If RightValue = 0 Or Terminated Then Exit Function
    End If
    Code = NativeEmission.Literal(S, B, Token, Catalog, ExpressionBinder.VariantOperatorCode(N(Node - 1).Value, RightNode = 0))
    If Code = 0 Then Exit Function
    If RightNode = 0 Then
        EmitVariantOperator = NativeText.CallSupport(A, S, B, Token, Catalog, Seen, Nexts, E(Node - 1).SymbolIndex, Node, 2, Code, LeftValue, 0, False, True)
    Else
        EmitVariantOperator = NativeText.CallSupport(A, S, B, Token, Catalog, Seen, Nexts, E(Node - 1).SymbolIndex, Node, 3, Code, LeftValue, RightValue, False, True)
    End If
    Exit Function
Failed:
    S.Text.Failed = True
    S.Text.Failure = 1
    S.Text.ErrorNumber = Err.Number
    S.ErrorNode = S.CurrentNode
End Function

' Lowers every admitted scalar expression or call using already checked identities and types.
' Evaluates binary operands in source order and emits their already-bound operator.
Private Function EmitBinaryExpression(ByRef N() As SourceParser.SyntaxNode, ByRef A() As DeclarationBinder.BoundSymbol, ByRef E() As ExpressionBinder.BoundExpression, ByRef L() As AggregateLayout.StorageFact, ByRef P() As NativePlanning.NativeSymbolPlan, ByRef Pins() As Long, ByRef Escapes() As NativeEscapes.EscapeFact, ByRef S As NativeEmission.EmissionState, ByRef B() As Byte, ByVal Token As Long, ByRef Catalog() As Byte, ByRef Seen() As Long, ByRef Nexts() As Long, ByVal Node As Long, ByRef Terminated As Boolean) As Long
    Dim Child As Long
    Dim RightNode As Long
    Dim LeftValue As Long
    Dim RightValue As Long
    Dim Result As Long
    Dim Test As Long
    Dim Template As Long
    Dim Operator As Long
    On Error GoTo Failed
    Child = N(Node - 1).FirstChild
    If ManagedLayouts.IsRecordValue(E(Child - 1).TypeCode, E(Child - 1).TypeSymbol) Then
        EmitBinaryExpression = EmitRecordComparison(N, A, E, L, P, Pins, Escapes, S, B, Token, Catalog, Seen, Nexts, Node, Terminated)
        Exit Function
    End If
    RightNode = N(Child - 1).NextSibling
    LeftValue = EmitConvertedExpression(N, A, E, L, P, Pins, Escapes, S, B, Token, Catalog, Seen, Nexts, Child, E(Child - 1).ConvertedType, Terminated)
    If LeftValue = 0 Or Terminated Then Exit Function
    RightValue = EmitConvertedExpression(N, A, E, L, P, Pins, Escapes, S, B, Token, Catalog, Seen, Nexts, RightNode, E(RightNode - 1).ConvertedType, Terminated)
    If RightValue = 0 Or Terminated Then Exit Function
    Operator = N(Node - 1).Value
    If Operator = SyntaxTokens.KwIs Then
        Result = NativeObjects.CompareIdentity(S, B, Token, Catalog, LeftValue, RightValue)
    ElseIf Operator = SyntaxTokens.SymAmpersand Or (Operator = SyntaxTokens.SymPlus And E(Node - 1).TypeCode = SyntaxTokens.KwString) Then
        Result = NativeText.CallSupport(A, S, B, Token, Catalog, Seen, Nexts, S.ManagedRoles.ConcatSymbol, Node, 2, LeftValue, RightValue, 0, False, True)
    ElseIf E(Child - 1).ConvertedType = SyntaxTokens.KwString Then
        LeftValue = NativeText.CallSupport(A, S, B, Token, Catalog, Seen, Nexts, S.ManagedRoles.CompareBinarySymbol, Node, 2, LeftValue, RightValue, 0, False, False)
        RightValue = NativeEmission.Literal(S, B, Token, Catalog, 0)
        If Operator = SyntaxTokens.SymEqual Then Template = LLVMTemplates.CompareEqual
        If Operator = SyntaxTokens.SymNotEqual Then Template = LLVMTemplates.DifferentValues
        If Operator = SyntaxTokens.SymLess Then Template = LLVMTemplates.BelowBound
        If Operator = SyntaxTokens.SymGreater Then Template = LLVMTemplates.AboveBound
        If Operator = SyntaxTokens.SymLessEqual Then Template = LLVMTemplates.CompareLessEqual
        If Operator = SyntaxTokens.SymGreaterEqual Then Template = LLVMTemplates.CompareGreaterEqual
        If Template = 0 Then InvalidRequest S: Exit Function
        Test = NativeEmission.NewValue(S)
        Result = NativeEmission.NewValue(S)
        If Not NativeEmission.TryLine(S, B, Token, Catalog, Template, Test, LeftValue, RightValue, 0) Then Exit Function
        If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.BooleanSelect, Result, Test, 0, 0) Then Exit Function
    ElseIf Operator = SyntaxTokens.SymPlus Or Operator = SyntaxTokens.SymMinus Then
        Result = NativeValues.CheckedArithmetic(S, B, Token, Catalog, Seen, Nexts, LeftValue, RightValue, E(Node - 1).TypeCode, Operator = SyntaxTokens.SymMinus)
    ElseIf Operator = SyntaxTokens.SymStar Then
        Result = NativeValues.CheckedProduct(S, B, Token, Catalog, Seen, Nexts, LeftValue, RightValue, E(Node - 1).TypeCode)
    ElseIf Operator = SyntaxTokens.SymSlash Then
        Result = NativeValues.FloatingBinary(S, B, Token, Catalog, Seen, Nexts, LeftValue, RightValue, E(Node - 1).TypeCode, Operator)
    ElseIf Operator = SyntaxTokens.SymCaret Then
        Result = NativeText.CallSupport(A, S, B, Token, Catalog, Seen, Nexts, S.ManagedRoles.PowerSymbol, Node, 2, LeftValue, RightValue, 0, False, False)
    ElseIf Operator = SyntaxTokens.SymBackslash Or Operator = SyntaxTokens.KwMod Then
        Result = NativeValues.CheckedDivision(S, B, Token, Catalog, Seen, Nexts, LeftValue, RightValue, E(Node - 1).TypeCode, Operator = SyntaxTokens.KwMod)
    ElseIf ConstantValues.IsLogical(Operator) Then
        Result = NativeValues.Logical(S, B, Token, Catalog, Seen, Nexts, LeftValue, RightValue, E(Node - 1).TypeCode, Operator)
    Else
        If ConstantValues.IsFloating(E(Child - 1).ConvertedType) Then
            Test = NativeValues.FloatingCompare(S, B, Token, Catalog, LeftValue, RightValue, E(Child - 1).ConvertedType, Operator)
            If Test = 0 Then Exit Function
            Result = NativeEmission.NewValue(S)
            If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.BooleanSelect, Result, Test, 0, 0) Then Exit Function
            EmitBinaryExpression = Result
            Exit Function
        End If
        If Operator = SyntaxTokens.SymEqual Then Template = LLVMTemplates.CompareEqual
        If Operator = SyntaxTokens.SymNotEqual Then Template = LLVMTemplates.DifferentValues
        If Operator = SyntaxTokens.SymLess Then Template = LLVMTemplates.BelowBound
        If Operator = SyntaxTokens.SymGreater Then Template = LLVMTemplates.AboveBound
        If Operator = SyntaxTokens.SymLessEqual Then Template = LLVMTemplates.CompareLessEqual
        If Operator = SyntaxTokens.SymGreaterEqual Then Template = LLVMTemplates.CompareGreaterEqual
        If Template = 0 Then InvalidRequest S: Exit Function
        Test = NativeEmission.NewValue(S)
        Result = NativeEmission.NewValue(S)
        If NativeEmission.TryLine(S, B, Token, Catalog, Template, Test, LeftValue, RightValue, 0) = False Then Exit Function
        If NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.BooleanSelect, Result, Test, 0, 0) = False Then Exit Function
    End If
    EmitBinaryExpression = Result
    Exit Function
Failed:
    S.Text.Failed = True
    S.Text.Failure = 1
    S.Text.ErrorNumber = Err.Number
    S.ErrorNode = S.CurrentNode
End Function

' Emits LBound or UBound: the bound the array holds. As in VB6 an array without elements and a
' dimension the array does not have are error 9; an array has one dimension.
Private Function EmitArrayBound(ByRef N() As SourceParser.SyntaxNode, ByRef A() As DeclarationBinder.BoundSymbol, ByRef E() As ExpressionBinder.BoundExpression, ByRef L() As AggregateLayout.StorageFact, ByRef P() As NativePlanning.NativeSymbolPlan, ByRef Pins() As Long, ByRef Escapes() As NativeEscapes.EscapeFact, ByRef S As NativeEmission.EmissionState, ByRef B() As Byte, ByVal Token As Long, ByRef Catalog() As Byte, ByRef Seen() As Long, ByRef Nexts() As Long, ByVal Node As Long, ByRef Terminated As Boolean) As Long
    Dim Source As Long
    Dim Dimension As Long
    Dim Base As Long
    Dim Wanted As Long
    Dim Invalid As Long
    Dim Bounds As Long
    Dim Lower As Long
    Dim Upper As Long
    On Error GoTo Failed
    Source = N(Node - 1).FirstChild
    Dimension = N(Source - 1).NextSibling
    Base = NativeStorage.EmitAddress(N, A, E, L, P, Pins, Escapes, S, B, Token, Catalog, Seen, Nexts, Source, Terminated)
    If Base = 0 Or Terminated Then Exit Function
    If Dimension <> 0 Then
        Wanted = EmitConvertedExpression(N, A, E, L, P, Pins, Escapes, S, B, Token, Catalog, Seen, Nexts, Dimension, SyntaxTokens.KwLong, Terminated)
        If Wanted = 0 Or Terminated Then Exit Function
        Invalid = NativeEmission.NewValue(S)
        If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.DifferentValues, Invalid, Wanted, NativeEmission.Literal(S, B, Token, Catalog, 1), 0) Then Exit Function
        If Not NativeEmission.GuardError(S, B, Token, Catalog, Seen, Nexts, Invalid, 9) Then Exit Function
    End If
    Bounds = NativeEmission.NewValue(S)
    If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.ArrayBounds, Bounds, Base, 0, 0) Then Exit Function
    Lower = NativeEmission.NewValue(S)
    If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.SnapshotValue, Lower, Bounds, 0, 0) Then Exit Function
    Upper = NativeEmission.NewValue(S)
    If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.SnapshotValue, Upper, Bounds, 1, 0) Then Exit Function
    Invalid = NativeEmission.NewValue(S)
    If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.BelowBound, Invalid, Upper, Lower, 0) Then Exit Function
    If Not NativeEmission.GuardError(S, B, Token, Catalog, Seen, Nexts, Invalid, 9) Then Exit Function
    EmitArrayBound = Lower
    If N(Node - 1).Value = SyntaxTokens.KwUbound Then EmitArrayBound = Upper
    Exit Function
Failed:
    S.Text.Failed = True
    S.Text.Failure = 1
    S.Text.ErrorNumber = Err.Number
    S.ErrorNode = S.CurrentNode
End Function

' Emits the minus sign, the plus sign or Not before a value of a declared type.
Private Function EmitUnaryExpression(ByRef N() As SourceParser.SyntaxNode, ByRef A() As DeclarationBinder.BoundSymbol, ByRef E() As ExpressionBinder.BoundExpression, ByRef L() As AggregateLayout.StorageFact, ByRef P() As NativePlanning.NativeSymbolPlan, ByRef Pins() As Long, ByRef Escapes() As NativeEscapes.EscapeFact, ByRef S As NativeEmission.EmissionState, ByRef B() As Byte, ByVal Token As Long, ByRef Catalog() As Byte, ByRef Seen() As Long, ByRef Nexts() As Long, ByVal Node As Long, ByRef Terminated As Boolean) As Long
    Dim Child As Long
    Dim Value As Long
    Dim Zero As Long
    Dim Operator As Long
    On Error GoTo Failed
    Child = N(Node - 1).FirstChild
    Value = EmitConvertedExpression(N, A, E, L, P, Pins, Escapes, S, B, Token, Catalog, Seen, Nexts, Child, E(Child - 1).ConvertedType, Terminated)
    If Value = 0 Or Terminated Then Exit Function
    Operator = N(Node - 1).Value
    If Operator = SyntaxTokens.SymMinus Then
        If ConstantValues.IsFloating(E(Node - 1).TypeCode) Then
            EmitUnaryExpression = NativeValues.FloatingNegate(S, B, Token, Catalog, Value, E(Node - 1).TypeCode)
        Else
            Zero = NativeEmission.Literal(S, B, Token, Catalog, 0)
            EmitUnaryExpression = NativeValues.CheckedArithmetic(S, B, Token, Catalog, Seen, Nexts, Zero, Value, E(Node - 1).TypeCode, True)
        End If
    ElseIf Operator = SyntaxTokens.KwNot Then
        EmitUnaryExpression = NativeValues.Complement(S, B, Token, Catalog, Seen, Nexts, Value, E(Node - 1).TypeCode)
    ElseIf Operator = SyntaxTokens.SymPlus Then
        EmitUnaryExpression = Value
    Else
        InvalidRequest S
    End If
    Exit Function
Failed:
    S.Text.Failed = True
    S.Text.Failure = 1
    S.Text.ErrorNumber = Err.Number
    S.ErrorNode = S.CurrentNode
End Function

Public Function EmitExpression(ByRef N() As SourceParser.SyntaxNode, ByRef A() As DeclarationBinder.BoundSymbol, ByRef E() As ExpressionBinder.BoundExpression, ByRef L() As AggregateLayout.StorageFact, ByRef P() As NativePlanning.NativeSymbolPlan, ByRef Pins() As Long, ByRef Escapes() As NativeEscapes.EscapeFact, ByRef S As NativeEmission.EmissionState, ByRef B() As Byte, ByVal Token As Long, ByRef Catalog() As Byte, ByRef Seen() As Long, ByRef Nexts() As Long, ByVal Node As Long, ByRef Terminated As Boolean) As Long
    Dim Kind As Long
    Dim Address As Long
    Dim Result As Long
    Dim Template As Long
    On Error GoTo Failed
    If Terminated Then Exit Function
    If NativeEmission.Charge(S) = False Then Exit Function
    If E(Node - 1).ConstantKnown Then
        If E(Node - 1).TypeCode = SyntaxTokens.KwString Then
            EmitExpression = NativeText.Literal(A, E, S, B, Token, Catalog, Seen, Nexts, Node)
        Else
            EmitExpression = NativeEmission.Literal(S, B, Token, Catalog, E(Node - 1).ConstantValue)
        End If
        Exit Function
    End If
    If E(Node - 1).IsCurrentInstance Then
        EmitExpression = NativeObjects.CurrentInstance(S, B, Token, Catalog)
        Exit Function
    End If
    If E(Node - 1).AccessKind = 1 Or E(Node - 1).AccessKind = 2 Or E(Node - 1).AccessKind = 4 Then
        Address = NativeStorage.EmitAddress(N, A, E, L, P, Pins, Escapes, S, B, Token, Catalog, Seen, Nexts, Node, Terminated)
        If Address = 0 Or Terminated Then Exit Function
        Result = NativeEmission.NewValue(S)
        Template = LLVMTemplates.LoadValue
        If ManagedLayouts.IsManagedScalar(E(Node - 1).TypeCode) Then Template = LLVMTemplates.TextRootLoad
        If NativeEmission.TryLine(S, B, Token, Catalog, Template, Result, Address, Node, 0) = False Then Exit Function
        If NativeStorage.ReleaseNodePins(N, E, Pins, S, B, Token, Catalog, Node) = False Then Exit Function
        EmitExpression = Result
        Exit Function
    End If
    Kind = N(Node - 1).Kind
    If Kind = SourceParser.NewObjectNode Then
        Result = NativeObjects.Create(A, E, L, S, B, Token, Catalog, Seen, Nexts, Node)
    ElseIf Kind = SourceParser.NothingNode Then
        Result = NativeEmission.Literal(S, B, Token, Catalog, 0)
    ElseIf Kind = SourceParser.ValuelessNode Then
        Result = NativeText.ValuelessValue(S, B, Token, Catalog, Seen, Nexts, Node, N(Node - 1).Value = SyntaxTokens.KwNull)
    ElseIf Kind = SourceParser.NameNode Or Kind = SourceParser.MemberNode Then
        If E(Node - 1).TrustedRole = 4 Then
            Result = NativeEmission.NewValue(S)
            If NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.LoadError, Result, 0, 0, 0) = False Then Exit Function
        ElseIf ExpressionBinder.ReadsByCall(N, A, E, Node) Then
            Result = EmitCall(N, A, E, L, P, Pins, Escapes, S, B, Token, Catalog, Seen, Nexts, Node, Terminated)
        Else
            Address = NativeStorage.StorageAddress(A, P, S, B, Token, Catalog, E(Node - 1).SymbolIndex)
            If Address = 0 Then Exit Function
            Result = NativeEmission.NewValue(S)
            Template = LLVMTemplates.LoadValue
            If ManagedLayouts.IsManagedScalar(E(Node - 1).TypeCode) Then Template = LLVMTemplates.TextRootLoad
            If NativeEmission.TryLine(S, B, Token, Catalog, Template, Result, Address, Node, 0) = False Then Exit Function
        End If
    ElseIf Kind = SourceParser.GroupNode Then
        Result = EmitExpression(N, A, E, L, P, Pins, Escapes, S, B, Token, Catalog, Seen, Nexts, N(Node - 1).FirstChild, Terminated)
    ElseIf (Kind = SourceParser.UnaryNode Or Kind = SourceParser.BinaryNode) And E(Node - 1).SymbolIndex > 0 Then
        Result = EmitVariantOperator(N, A, E, L, P, Pins, Escapes, S, B, Token, Catalog, Seen, Nexts, Node, Terminated)
        If Result = 0 Or Terminated Then Exit Function
    ElseIf Kind = SourceParser.UnaryNode Then
        Result = EmitUnaryExpression(N, A, E, L, P, Pins, Escapes, S, B, Token, Catalog, Seen, Nexts, Node, Terminated)
        If Result = 0 Or Terminated Then Exit Function
    ElseIf Kind = SourceParser.CallNode Or Kind = SourceParser.ThreadStartNode Or ExpressionBinder.StoresProperty(N, A, E, Node) Then
        Result = EmitCall(N, A, E, L, P, Pins, Escapes, S, B, Token, Catalog, Seen, Nexts, Node, Terminated)
    ElseIf Kind = SourceParser.BinaryNode Then
        Result = EmitBinaryExpression(N, A, E, L, P, Pins, Escapes, S, B, Token, Catalog, Seen, Nexts, Node, Terminated)
        If Result = 0 Or Terminated Then Exit Function
    ElseIf Kind = SourceParser.ArrayBoundNode Then
        Result = EmitArrayBound(N, A, E, L, P, Pins, Escapes, S, B, Token, Catalog, Seen, Nexts, Node, Terminated)
        If Result = 0 Or Terminated Then Exit Function
    Else
        InvalidRequest S: Exit Function
    End If
    If S.Text.Failed Or Terminated Then Exit Function
    If ManagedLayouts.IsManagedScalar(E(Node - 1).TypeCode) Then
        If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.TextRootStore, Node, Result, 0, 0) Then Exit Function
    End If
    EmitExpression = Result
    Exit Function
Failed:
    S.Text.Failed = True
    S.Text.Failure = 1
    S.Text.ErrorNumber = Err.Number
    S.ErrorNode = S.CurrentNode
End Function
