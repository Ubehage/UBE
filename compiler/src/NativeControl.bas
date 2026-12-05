Attribute VB_Name = "NativeControl"
' Emits statement continuations independently of sticky Err, including False branches for failed If tests.
Public Function SequenceEntry(ByRef N() As SourceParser.SyntaxNode, ByVal Parent As Long, ByVal Continuation As Long) As Long
    On Error GoTo Failed
    SequenceEntry = Continuation
    If Parent <> 0 Then
        If N(Parent - 1).FirstChild <> 0 Then SequenceEntry = N(Parent - 1).FirstChild
    End If
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Each sibling has its own next-statement identity, including the final statement of a nested body.
Public Function TryEmitSequence(ByRef N() As SourceParser.SyntaxNode, ByRef A() As DeclarationBinder.BoundSymbol, ByRef E() As ExpressionBinder.BoundExpression, ByRef L() As AggregateLayout.StorageFact, ByRef P() As NativePlanning.NativeSymbolPlan, ByRef Pins() As Long, ByRef Escapes() As NativeEscapes.EscapeFact, ByRef S As NativeEmission.EmissionState, ByRef B() As Byte, ByVal Token As Long, ByRef Catalog() As Byte, ByRef Seen() As Long, ByRef Nexts() As Long, ByVal Parent As Long, ByVal Continuation As Long) As Boolean
    Dim Node As Long
    Dim NextNode As Long
    Dim Target As Long
    Dim FailureNext As Long
    On Error GoTo Failed
    If Parent = 0 Then TryEmitSequence = True: Exit Function
    Node = N(Parent - 1).FirstChild
    Do While Node <> 0
        If NativeEmission.Charge(S) = False Then Exit Function
        NextNode = N(Node - 1).NextSibling
        Target = Continuation
        If NextNode <> 0 Then Target = NextNode
        FailureNext = Target
        ' When the tested value of a Select Case fails, its Case clauses, the next statement, are skipped too.
        If NextNode <> 0 And N(Node - 1).Kind = SourceParser.AssignmentNode And N(Node - 1).Modifier = SourceParser.SkipsNextStatement Then
            FailureNext = Continuation
            If N(NextNode - 1).NextSibling <> 0 Then FailureNext = N(NextNode - 1).NextSibling
        End If
        If TryEmitStatement(N, A, E, L, P, Pins, Escapes, S, B, Token, Catalog, Seen, Nexts, Node, Target, FailureNext) = False Then Exit Function
        Node = NextNode
    Loop
    TryEmitSequence = True
    Exit Function
Failed:
    S.Text.Failed = True
    S.Text.Failure = 1
    S.Text.ErrorNumber = Err.Number
    S.ErrorNode = S.CurrentNode
End Function

' A failed loop condition resumes beyond the entire loop, never as an ordinary False value.
Private Function TryEmitLoop(ByRef N() As SourceParser.SyntaxNode, ByRef A() As DeclarationBinder.BoundSymbol, ByRef E() As ExpressionBinder.BoundExpression, ByRef L() As AggregateLayout.StorageFact, ByRef P() As NativePlanning.NativeSymbolPlan, ByRef Pins() As Long, ByRef Escapes() As NativeEscapes.EscapeFact, ByRef S As NativeEmission.EmissionState, ByRef B() As Byte, ByVal Token As Long, ByRef Catalog() As Byte, ByRef Seen() As Long, ByRef Nexts() As Long, ByVal Node As Long, ByVal Continuation As Long) As Boolean
    Dim Condition As Long
    Dim Body As Long
    Dim Header As Long
    Dim BodyEntry As Long
    Dim PreviousExit As Long
    Dim Value As Long
    Dim Test As Long
    Dim Template As Long
    Dim Mode As Long
    Dim Terminated As Boolean
    On Error GoTo Failed
    Mode = N(Node - 1).Value
    Body = N(Node - 1).FirstChild
    If Mode <> 0 Then
        Condition = Body
        Body = N(Condition - 1).NextSibling
    End If
    Header = NativeEmission.NewBlock(S)
    BodyEntry = SequenceEntry(N, Body, Header)
    ' While ... Wend has no exit statement, so Exit Do inside it still leaves the enclosing Do.
    If N(Node - 1).Kind <> SourceParser.WhileNode Then
        PreviousExit = S.LoopExit
        S.LoopExit = Continuation
    End If
    Value = BodyEntry
    If Mode = 1 Or Mode = 2 Then Value = Header
    If NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.Branch, Value, 0, 0, 0) = False Then Exit Function
    If TryEmitSequence(N, A, E, L, P, Pins, Escapes, S, B, Token, Catalog, Seen, Nexts, Body, Header) = False Then Exit Function
    If NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.Label, Header, 0, 0, 0) = False Then Exit Function
    If Not NativeFrames.TryLeaveConstructs(N, E, S, B, Token, Catalog, Node, True, False) Then Exit Function
    S.CurrentNode = Node
    S.ErrorNode = Node
    S.CurrentNext = Continuation
    If NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.ControlSite, Node, 0, 0, 0) = False Then Exit Function
    If Not NativeFrames.TryRetireTemporaries(P, S, B, Token, Catalog) Then Exit Function
    If Not NativeEmission.Safepoint(S, B, Token, Catalog) Then Exit Function
    If Condition <> 0 Then
        Value = NativeExpressions.EmitCondition(N, A, E, L, P, Pins, Escapes, S, B, Token, Catalog, Seen, Nexts, Condition, Terminated)
        If S.Text.Failed Then Exit Function
        If Terminated = False Then
            Test = NativeEmission.NewValue(S)
            Template = LLVMTemplates.ValueNonzero
            If Mode = 2 Or Mode = 4 Then Template = LLVMTemplates.ControlZero
            If NativeEmission.TryLine(S, B, Token, Catalog, Template, Test, Value, 0, 0) = False Then Exit Function
            If NativeStorage.ReleaseAllPins(S, B, Token, Catalog, P(S.CurrentSymbol - 1).PinCount) = False Then Exit Function
            If NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.ConditionalBranch, Test, BodyEntry, Continuation, 0) = False Then Exit Function
        End If
    Else
        If NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.Branch, BodyEntry, 0, 0, 0) = False Then Exit Function
    End If
    If N(Node - 1).Kind <> SourceParser.WhileNode Then S.LoopExit = PreviousExit
    TryEmitLoop = True
    Exit Function
Failed:
    S.Text.Failed = True
    S.Text.Failure = 1
    S.Text.ErrorNumber = Err.Number
    S.ErrorNode = S.CurrentNode
End Function

' Compares already converted loop operands without changing their numeric family.
Private Function CompareLoop(ByRef S As NativeEmission.EmissionState, ByRef B() As Byte, ByVal Token As Long, ByRef Catalog() As Byte, ByVal LeftValue As Long, ByVal RightValue As Long, ByVal TypeCode As Long, ByVal LessEqual As Boolean) As Long
    Dim Operator As Long
    Operator = SyntaxTokens.SymGreaterEqual
    Dim Template As Long
    Template = LLVMTemplates.CompareGreaterEqual
    Dim Result As Long
    If LessEqual Then Operator = SyntaxTokens.SymLessEqual: Template = LLVMTemplates.CompareLessEqual
    If ConstantValues.IsFloating(TypeCode) Then
        CompareLoop = NativeValues.FloatingCompare(S, B, Token, Catalog, LeftValue, RightValue, TypeCode, Operator)
        Exit Function
    End If
    Result = NativeEmission.NewValue(S)
    If Not NativeEmission.TryLine(S, B, Token, Catalog, Template, Result, LeftValue, RightValue, 0) Then Exit Function
    CompareLoop = Result
End Function

' Reads one cell from invocation-owned enumeration state without carrying SSA addresses across branches.
Private Function EnumerationValue(ByRef S As NativeEmission.EmissionState, ByRef B() As Byte, ByVal Token As Long, ByRef Catalog() As Byte, ByVal Node As Long, ByVal Cell As Long) As Long
    Dim Value As Long
    Value = NativeEmission.NewValue(S)
    If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.EnumerationLoad, Value, Node, Cell, 0) Then Exit Function
    EnumerationValue = Value
End Function

' Emits the block a For Each goes to when no element is left: as in VB6 its variable then holds
' nothing. A loop that is left with Exit For keeps the element and does not come here.
Private Function EmitEachFinished(ByRef N() As SourceParser.SyntaxNode, ByRef A() As DeclarationBinder.BoundSymbol, ByRef E() As ExpressionBinder.BoundExpression, ByRef L() As AggregateLayout.StorageFact, ByRef P() As NativePlanning.NativeSymbolPlan, ByRef Pins() As Long, ByRef Escapes() As NativeEscapes.EscapeFact, ByRef S As NativeEmission.EmissionState, ByRef B() As Byte, ByVal Token As Long, ByRef Catalog() As Byte, ByRef Seen() As Long, ByRef Nexts() As Long, ByVal Target As Long, ByVal Finished As Long, ByVal Continuation As Long) As Boolean
    Dim Address As Long
    Dim Unset As Long
    Dim Terminated As Boolean
    On Error GoTo Failed
    If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.Label, Finished, 0, 0, 0) Then Exit Function
    Address = NativeStorage.EmitAddress(N, A, E, L, P, Pins, Escapes, S, B, Token, Catalog, Seen, Nexts, Target, Terminated)
    If Address = 0 Or Terminated Then Exit Function
    Unset = NativeEmission.Literal(S, B, Token, Catalog, 0)
    If Unset = 0 Then Exit Function
    If Not NativeStorage.StoreScalar(S, B, Token, Catalog, Address, Unset, SyntaxTokens.KwVariant) Then Exit Function
    EmitEachFinished = NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.Branch, Continuation, 0, 0, 0)
    Exit Function
Failed:
    S.Text.Failed = True
    S.Text.Failure = 1
    S.Text.ErrorNumber = Err.Number
    S.ErrorNode = S.CurrentNode
End Function

' Retains the evaluated array storage, not a copy of its elements, until the construct is left.
Private Function TryEmitEach(ByRef N() As SourceParser.SyntaxNode, ByRef A() As DeclarationBinder.BoundSymbol, ByRef E() As ExpressionBinder.BoundExpression, ByRef L() As AggregateLayout.StorageFact, ByRef P() As NativePlanning.NativeSymbolPlan, ByRef Pins() As Long, ByRef Escapes() As NativeEscapes.EscapeFact, ByRef S As NativeEmission.EmissionState, ByRef B() As Byte, ByVal Token As Long, ByRef Catalog() As Byte, ByRef Seen() As Long, ByRef Nexts() As Long, ByVal Node As Long, ByVal Continuation As Long) As Boolean
    Dim Target As Long
    Dim Collection As Long
    Dim Body As Long
    Dim Header As Long
    Dim Increment As Long
    Dim Advance As Long
    Dim Assign As Long
    Dim Finished As Long
    Dim BodyEntry As Long
    Dim PreviousExit As Long
    Dim Address As Long
    Dim Index As Long
    Dim Limit As Long
    Dim Lower As Long
    Dim Value As Long
    Dim One As Long
    Dim Test As Long
    Dim Pointer As Long
    Dim Data As Long
    Dim Offset As Long
    Dim Relative As Long
    Dim Template As Long
    Dim Terminated As Boolean
    On Error GoTo Failed
    Target = N(Node - 1).FirstChild
    Collection = N(Target - 1).NextSibling
    Body = N(Collection - 1).NextSibling
    Header = NativeEmission.NewBlock(S)
    Increment = NativeEmission.NewBlock(S)
    Advance = NativeEmission.NewBlock(S)
    Assign = NativeEmission.NewBlock(S)
    Finished = NativeEmission.NewBlock(S)
    BodyEntry = SequenceEntry(N, Body, Increment)
    PreviousExit = S.ForExit
    S.ForExit = Continuation
    Address = NativeStorage.EmitAddress(N, A, E, L, P, Pins, Escapes, S, B, Token, Catalog, Seen, Nexts, Collection, Terminated)
    If Address = 0 Or Terminated Then Exit Function
    If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.EnumerationCapture, Node, Address, 0, 0) Then Exit Function
    If Not NativeStorage.ReleaseAllPins(S, B, Token, Catalog, P(S.CurrentSymbol - 1).PinCount) Then Exit Function
    If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.Branch, Header, 0, 0, 0) Then Exit Function
    If Not TryEmitSequence(N, A, E, L, P, Pins, Escapes, S, B, Token, Catalog, Seen, Nexts, Body, Increment) Then Exit Function
    S.CurrentNode = Node
    S.ErrorNode = Node
    S.CurrentNext = Continuation
    If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.Label, Increment, 0, 0, 0) Then Exit Function
    If Not NativeFrames.TryLeaveConstructs(N, E, S, B, Token, Catalog, Node, True, False) Then Exit Function
    Index = EnumerationValue(S, B, Token, Catalog, Node, 4)
    Limit = EnumerationValue(S, B, Token, Catalog, Node, 1)
    Test = NativeEmission.NewValue(S)
    If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.CompareGreaterEqual, Test, Index, Limit, 0) Then Exit Function
    If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.ConditionalBranch, Test, Finished, Advance, 0) Then Exit Function
    If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.Label, Advance, 0, 0, 0) Then Exit Function
    One = NativeEmission.Literal(S, B, Token, Catalog, -1)
    Value = NativeEmission.NewValue(S)
    If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.RelativeIndex, Value, Index, One, 0) Then Exit Function
    Pointer = NativeEmission.NewValue(S)
    If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.EnumerationStoreIndex, Pointer, Node, Value, 0) Then Exit Function
    If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.Branch, Header, 0, 0, 0) Then Exit Function
    If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.Label, Header, 0, 0, 0) Then Exit Function
    If Not NativeFrames.TryLeaveConstructs(N, E, S, B, Token, Catalog, Node, True, False) Then Exit Function
    If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.ControlSite, Node, 0, 0, 0) Then Exit Function
    If Not NativeFrames.TryRetireTemporaries(P, S, B, Token, Catalog) Then Exit Function
    If Not NativeEmission.Safepoint(S, B, Token, Catalog) Then Exit Function
    Index = EnumerationValue(S, B, Token, Catalog, Node, 4)
    Limit = EnumerationValue(S, B, Token, Catalog, Node, 1)
    Test = NativeEmission.NewValue(S)
    If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.CompareLessEqual, Test, Index, Limit, 0) Then Exit Function
    If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.ConditionalBranch, Test, Assign, Finished, 0) Then Exit Function
    If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.Label, Assign, 0, 0, 0) Then Exit Function
    Lower = EnumerationValue(S, B, Token, Catalog, Node, 0)
    Relative = NativeEmission.NewValue(S)
    If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.RelativeIndex, Relative, Index, Lower, 0) Then Exit Function
    Offset = NativeEmission.NewValue(S)
    If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.ElementOffset, Offset, Relative, L(Collection - 1).ElementCells, 0) Then Exit Function
    Data = NativeEmission.NewValue(S)
    If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.EnumerationPayload, Data, Node, 0, 0) Then Exit Function
    Address = NativeEmission.NewValue(S)
    If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.IndexedAddress, Address, Data, Offset, 0) Then Exit Function
    If ManagedLayouts.IsRecordValue(E(Collection - 1).TypeCode, E(Collection - 1).TypeSymbol) Then
        Value = NativeStorage.BoxRecord(A, L, S, B, Token, Catalog, Seen, Nexts, Target, Address, E(Collection - 1).TypeSymbol)
    Else
        Value = NativeEmission.NewValue(S)
        Template = LLVMTemplates.LoadValue
        If ManagedLayouts.IsManagedScalar(E(Collection - 1).TypeCode) Then Template = LLVMTemplates.TextRootLoad
        If Not NativeEmission.TryLine(S, B, Token, Catalog, Template, Value, Address, Target, 0) Then Exit Function
        If E(Collection - 1).TypeCode = SyntaxTokens.KwObject Then
            Value = NativeStorage.BoxReference(S, B, Token, Catalog, Seen, Nexts, Target, Value, E(Collection - 1).TypeSymbol)
        Else
            Value = NativeText.ConvertVariant(A, S, B, Token, Catalog, Seen, Nexts, Target, Value, E(Collection - 1).TypeCode, SyntaxTokens.KwVariant)
        End If
    End If
    If Value = 0 Then Exit Function
    Address = NativeStorage.EmitAddress(N, A, E, L, P, Pins, Escapes, S, B, Token, Catalog, Seen, Nexts, Target, Terminated)
    If Address = 0 Or Terminated Then Exit Function
    If Not NativeStorage.StoreScalar(S, B, Token, Catalog, Address, Value, SyntaxTokens.KwVariant) Then Exit Function
    If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.Branch, BodyEntry, 0, 0, 0) Then Exit Function
    If Not EmitEachFinished(N, A, E, L, P, Pins, Escapes, S, B, Token, Catalog, Seen, Nexts, Target, Finished, Continuation) Then Exit Function
    S.ForExit = PreviousExit
    TryEmitEach = True
    Exit Function
Failed:
    S.Text.Failed = True
    S.Text.Failure = 1
    S.Text.ErrorNumber = Err.Number
    S.ErrorNode = S.CurrentNode
End Function

' Bounds and steps live in the checked invocation frame, surviving body calls and recursion.
Private Function TryEmitFor(ByRef N() As SourceParser.SyntaxNode, ByRef A() As DeclarationBinder.BoundSymbol, ByRef E() As ExpressionBinder.BoundExpression, ByRef L() As AggregateLayout.StorageFact, ByRef P() As NativePlanning.NativeSymbolPlan, ByRef Pins() As Long, ByRef Escapes() As NativeEscapes.EscapeFact, ByRef S As NativeEmission.EmissionState, ByRef B() As Byte, ByVal Token As Long, ByRef Catalog() As Byte, ByRef Seen() As Long, ByRef Nexts() As Long, ByVal Node As Long, ByVal Continuation As Long) As Boolean
    Dim Target As Long
    Dim Initial As Long
    Dim Limit As Long
    Dim StepNode As Long
    Dim Body As Long
    Dim TypeCode As Long
    Dim ArithmeticType As Long
    Dim Address As Long
    Dim Slots As Long
    Dim StepAddress As Long
    Dim InitialValue As Long
    Dim LimitValue As Long
    Dim StepValue As Long
    Dim Value As Long
    Dim Zero As Long
    Dim Test As Long
    Dim Header As Long
    Dim Increment As Long
    Dim Ascending As Long
    Dim Descending As Long
    Dim BodyEntry As Long
    Dim PreviousExit As Long
    Dim Terminated As Boolean
    On Error GoTo Failed
    Target = N(Node - 1).FirstChild
    Initial = N(Target - 1).NextSibling
    Limit = N(Initial - 1).NextSibling
    Body = N(Limit - 1).NextSibling
    If N(Node - 1).Value <> 0 Then StepNode = Body: Body = N(Body - 1).NextSibling
    TypeCode = E(Node - 1).TypeCode
    ArithmeticType = TypeCode
    If TypeCode = SyntaxTokens.KwByte Then ArithmeticType = SyntaxTokens.KwInteger
    Header = NativeEmission.NewBlock(S)
    Increment = NativeEmission.NewBlock(S)
    Ascending = NativeEmission.NewBlock(S)
    Descending = NativeEmission.NewBlock(S)
    BodyEntry = SequenceEntry(N, Body, Increment)
    PreviousExit = S.ForExit
    S.ForExit = Continuation
    Slots = NativeStorage.TempAddress(Escapes, S, B, Token, Catalog, Node)
    StepAddress = NativeEmission.NewValue(S)
    If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.CellAddress, StepAddress, Slots, 1, 0) Then Exit Function
    ' VB6 order: the end value, then the step, then the start value; the counter is assigned after all three.
    LimitValue = NativeExpressions.EmitConvertedExpression(N, A, E, L, P, Pins, Escapes, S, B, Token, Catalog, Seen, Nexts, Limit, TypeCode, Terminated)
    If Not Terminated Then
        If StepNode <> 0 Then
            StepValue = NativeExpressions.EmitConvertedExpression(N, A, E, L, P, Pins, Escapes, S, B, Token, Catalog, Seen, Nexts, StepNode, TypeCode, Terminated)
        Else
            StepValue = NativeEmission.Literal(S, B, Token, Catalog, 1)
            StepValue = NativeValues.ConvertValue(S, B, Token, Catalog, Seen, Nexts, StepValue, SyntaxTokens.KwLong, TypeCode)
        End If
    End If
    If Not Terminated Then InitialValue = NativeExpressions.EmitConvertedExpression(N, A, E, L, P, Pins, Escapes, S, B, Token, Catalog, Seen, Nexts, Initial, TypeCode, Terminated)
    If S.Text.Failed Then Exit Function
    If Not Terminated Then
        Address = NativeStorage.EmitAddress(N, A, E, L, P, Pins, Escapes, S, B, Token, Catalog, Seen, Nexts, Target, Terminated)
        If Not NativeStorage.StoreScalar(S, B, Token, Catalog, Address, InitialValue, TypeCode) Then Exit Function
        If Not NativeStorage.StoreScalar(S, B, Token, Catalog, Slots, LimitValue, TypeCode) Then Exit Function
        If Not NativeStorage.StoreScalar(S, B, Token, Catalog, StepAddress, StepValue, TypeCode) Then Exit Function
        If Not NativeStorage.ReleaseAllPins(S, B, Token, Catalog, P(S.CurrentSymbol - 1).PinCount) Then Exit Function
        If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.Branch, Header, 0, 0, 0) Then Exit Function
    End If
    If Not TryEmitSequence(N, A, E, L, P, Pins, Escapes, S, B, Token, Catalog, Seen, Nexts, Body, Increment) Then Exit Function
    S.CurrentNode = Node
    S.ErrorNode = Node
    S.CurrentNext = Continuation
    If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.Label, Increment, 0, 0, 0) Then Exit Function
    If Not NativeFrames.TryLeaveConstructs(N, E, S, B, Token, Catalog, Node, True, False) Then Exit Function
    If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.ControlSite, Node, 0, 0, 0) Then Exit Function
    If Not NativeFrames.TryRetireTemporaries(P, S, B, Token, Catalog) Then Exit Function
    If Not NativeEmission.Safepoint(S, B, Token, Catalog) Then Exit Function
    ' Re-materialize addresses here so arbitrary source branches cannot bypass SSA definitions.
    Slots = NativeStorage.TempAddress(Escapes, S, B, Token, Catalog, Node)
    StepAddress = NativeEmission.NewValue(S)
    If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.CellAddress, StepAddress, Slots, 1, 0) Then Exit Function
    Address = NativeStorage.EmitAddress(N, A, E, L, P, Pins, Escapes, S, B, Token, Catalog, Seen, Nexts, Target, Terminated)
    Value = NativeEmission.NewValue(S)
    StepValue = NativeEmission.NewValue(S)
    If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.LoadValue, Value, Address, 0, 0) Then Exit Function
    If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.LoadValue, StepValue, StepAddress, 0, 0) Then Exit Function
    Value = NativeValues.CheckedArithmetic(S, B, Token, Catalog, Seen, Nexts, Value, StepValue, ArithmeticType, False)
    Value = NativeValues.ConvertValue(S, B, Token, Catalog, Seen, Nexts, Value, ArithmeticType, TypeCode)
    If S.Text.Failed Then Exit Function
    If Not NativeStorage.StoreScalar(S, B, Token, Catalog, Address, Value, TypeCode) Then Exit Function
    If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.Branch, Header, 0, 0, 0) Then Exit Function
    If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.Label, Header, 0, 0, 0) Then Exit Function
    Slots = NativeStorage.TempAddress(Escapes, S, B, Token, Catalog, Node)
    StepAddress = NativeEmission.NewValue(S)
    If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.CellAddress, StepAddress, Slots, 1, 0) Then Exit Function
    Address = NativeStorage.EmitAddress(N, A, E, L, P, Pins, Escapes, S, B, Token, Catalog, Seen, Nexts, Target, Terminated)
    Value = NativeEmission.NewValue(S)
    StepValue = NativeEmission.NewValue(S)
    LimitValue = NativeEmission.NewValue(S)
    If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.LoadValue, Value, Address, 0, 0) Then Exit Function
    If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.LoadValue, StepValue, StepAddress, 0, 0) Then Exit Function
    If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.LoadValue, LimitValue, Slots, 0, 0) Then Exit Function
    Zero = NativeEmission.Literal(S, B, Token, Catalog, 0)
    Test = CompareLoop(S, B, Token, Catalog, StepValue, Zero, TypeCode, False)
    If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.ConditionalBranch, Test, Ascending, Descending, 0) Then Exit Function
    If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.Label, Ascending, 0, 0, 0) Then Exit Function
    Test = CompareLoop(S, B, Token, Catalog, Value, LimitValue, TypeCode, True)
    If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.ConditionalBranch, Test, BodyEntry, Continuation, 0) Then Exit Function
    If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.Label, Descending, 0, 0, 0) Then Exit Function
    Test = CompareLoop(S, B, Token, Catalog, Value, LimitValue, TypeCode, False)
    If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.ConditionalBranch, Test, BodyEntry, Continuation, 0) Then Exit Function
    S.ForExit = PreviousExit
    TryEmitFor = True
    Exit Function
Failed:
    S.Text.Failed = True
    S.Text.Failure = 1
    S.Text.ErrorNumber = Err.Number
    S.ErrorNode = S.CurrentNode
End Function

' Assigns an array or a record: every cell of the source is read before the first one is stored.
' A Variant on the right holds the record. Returns False when nothing more may be emitted.
Private Function AssignAggregate(ByRef N() As SourceParser.SyntaxNode, ByRef A() As DeclarationBinder.BoundSymbol, ByRef E() As ExpressionBinder.BoundExpression, ByRef L() As AggregateLayout.StorageFact, ByRef P() As NativePlanning.NativeSymbolPlan, ByRef Pins() As Long, ByRef Escapes() As NativeEscapes.EscapeFact, ByRef S As NativeEmission.EmissionState, ByRef B() As Byte, ByVal Token As Long, ByRef Catalog() As Byte, ByRef Seen() As Long, ByRef Nexts() As Long, ByVal Target As Long, ByVal ValueNode As Long, ByVal Address As Long, ByRef Terminated As Boolean) As Boolean
    Dim SourceAddress As Long
    Dim Value As Long
    Dim Test As Long
    Dim Values() As Long
    On Error GoTo Failed
    If E(ValueNode - 1).TypeCode = SyntaxTokens.KwVariant And E(ValueNode - 1).ArrayRank = 0 Then
        Value = NativeExpressions.EmitExpression(N, A, E, L, P, Pins, Escapes, S, B, Token, Catalog, Seen, Nexts, ValueNode, Terminated)
        If Value = 0 Or Terminated Then Exit Function
        SourceAddress = NativeStorage.VariantRecordAddress(A, L, S, B, Token, Catalog, Seen, Nexts, Value, E(Target - 1).TypeSymbol)
    Else
        SourceAddress = NativeStorage.EmitAddress(N, A, E, L, P, Pins, Escapes, S, B, Token, Catalog, Seen, Nexts, ValueNode, Terminated)
    End If
    If S.Text.Failed Then Exit Function
    If Terminated = False Then
        If E(Target - 1).ArrayRank = 1 Then
            Test = NativeEmission.NewValue(S)
            If Not NativeStorage.CopyArray(A, L, S, B, Token, Catalog, Test, Address, SourceAddress, L(Target - 1).ElementCells, L(Target - 1).ManagedReferences, E(Target - 1).TypeCode, E(Target - 1).TypeSymbol) Then Exit Function
            If NativeEmission.GuardStatus(S, B, Token, Catalog, Seen, Nexts, Test) = False Then Exit Function
        Else
            If NativeStorage.SnapshotCells(S, B, Token, Catalog, SourceAddress, L(Target - 1).StorageCells, Values) = False Then Exit Function
            If Not NativeStorage.StoreTypedCells(A, L, E(Target - 1).TypeCode, E(Target - 1).TypeSymbol, L(Target - 1).ManagedReferences, S, B, Token, Catalog, Address, Values) Then Exit Function
        End If
        If NativeStorage.ReleaseNodePins(N, E, Pins, S, B, Token, Catalog, ValueNode) = False Then Exit Function
    End If
    AssignAggregate = True
    Exit Function
Failed:
    S.Text.Failed = True
    S.Text.Failure = 1
    S.Text.ErrorNumber = Err.Number
    S.ErrorNode = S.CurrentNode
End Function

' A declaration statement gives its variable neutral storage. An assignment publishes only after all
' source evaluation, conversion and aggregate snapshots succeed.
Private Function TryEmitAssignment(ByRef N() As SourceParser.SyntaxNode, ByRef A() As DeclarationBinder.BoundSymbol, ByRef E() As ExpressionBinder.BoundExpression, ByRef L() As AggregateLayout.StorageFact, ByRef P() As NativePlanning.NativeSymbolPlan, ByRef Pins() As Long, ByRef Escapes() As NativeEscapes.EscapeFact, ByRef S As NativeEmission.EmissionState, ByRef B() As Byte, ByVal Token As Long, ByRef Catalog() As Byte, ByRef Seen() As Long, ByRef Nexts() As Long, ByVal Node As Long, ByRef Terminated As Boolean) As Boolean
    Dim Kind As Long
    Dim Target As Long
    Dim Symbol As Long
    Dim ValueNode As Long
    Dim Address As Long
    Dim Value As Long
    Dim DeferredAddress As Boolean
    On Error GoTo Failed
    Kind = N(Node - 1).Kind
    If Kind = SourceParser.VariableNode Then
        Symbol = E(Node - 1).SymbolIndex
        Address = NativeStorage.StorageAddress(A, P, S, B, Token, Catalog, Symbol)
        If S.Text.Failed Then Exit Function
        If NativeOwnership.HasLocalBox(A, P, Symbol) And A(Symbol - 1).ArrayRank <> 0 And E(Node - 1).HasBounds Then
            If NativeOwnership.TryResetFixedArray(A, E, L, S, B, Token, Catalog, Seen, Nexts, Symbol, Address, False) = False Then Exit Function
        Else
            If NativeStorage.NeutralStorage(A, E, L, S, B, Token, Catalog, Symbol, Address, False, True) = False Then Exit Function
        End If
        TryEmitAssignment = True
        Exit Function
    End If
    Target = N(Node - 1).FirstChild
    ValueNode = N(Target - 1).NextSibling
    Symbol = E(Target - 1).SymbolIndex
    ' Direct scalar frame addresses are stable and have no evaluation effects.
    ' Materialize them at the store instead of carrying an SSA pointer across RHS calls.
    If Symbol > 0 And E(Target - 1).AccessKind = 0 And E(Target - 1).ArrayRank = 0 And E(Target - 1).TypeSymbol = 0 Then
        If P(Symbol - 1).ContextOffset < 0 Then DeferredAddress = True
    End If
    If DeferredAddress = False Then
        Address = NativeStorage.EmitAddress(N, A, E, L, P, Pins, Escapes, S, B, Token, Catalog, Seen, Nexts, Target, Terminated)
        If S.Text.Failed Then Exit Function
    End If
    If Terminated = False Then
        If E(Target - 1).ArrayRank <> 0 Or ManagedLayouts.IsRecordValue(E(Target - 1).TypeCode, E(Target - 1).TypeSymbol) Then
            If Not AssignAggregate(N, A, E, L, P, Pins, Escapes, S, B, Token, Catalog, Seen, Nexts, Target, ValueNode, Address, Terminated) Then Exit Function
        Else
            Value = NativeExpressions.EmitConvertedExpression(N, A, E, L, P, Pins, Escapes, S, B, Token, Catalog, Seen, Nexts, ValueNode, E(Target - 1).TypeCode, Terminated)
            If S.Text.Failed Then Exit Function
            If Terminated = False Then
                If DeferredAddress Then
                    Address = NativeStorage.StorageAddress(A, P, S, B, Token, Catalog, Symbol)
                    If S.Text.Failed Then Exit Function
                End If
                If Not NativeStorage.StoreScalar(S, B, Token, Catalog, Address, Value, E(Target - 1).TypeCode) Then Exit Function
            End If
        End If
    End If
    TryEmitAssignment = True
    Exit Function
Failed:
    S.Text.Failed = True
    S.Text.Failure = 1
    S.Text.ErrorNumber = Err.Number
    S.ErrorNode = S.CurrentNode
End Function

' Emits an If. Its conditions are tested in order and the first that holds selects the Then branch;
' an ordinary If has one condition, an If made from a Case list has one for each item.
' A condition that fails counts as one that does not hold and selects the Else branch; handlers still dispatch first.
Private Function TryEmitIf(ByRef N() As SourceParser.SyntaxNode, ByRef A() As DeclarationBinder.BoundSymbol, ByRef E() As ExpressionBinder.BoundExpression, ByRef L() As AggregateLayout.StorageFact, ByRef P() As NativePlanning.NativeSymbolPlan, ByRef Pins() As Long, ByRef Escapes() As NativeEscapes.EscapeFact, ByRef S As NativeEmission.EmissionState, ByRef B() As Byte, ByVal Token As Long, ByRef Catalog() As Byte, ByRef Seen() As Long, ByRef Nexts() As Long, ByVal Node As Long, ByVal Continuation As Long) As Boolean
    Dim Child As Long
    Dim ThenNode As Long
    Dim ElseNode As Long
    Dim ThenEntry As Long
    Dim ElseEntry As Long
    Dim NextTest As Long
    Dim Value As Long
    Dim Test As Long
    Dim Terminated As Boolean
    On Error GoTo Failed
    Child = N(Node - 1).FirstChild
    ThenNode = N(Child - 1).NextSibling
    Do While N(ThenNode - 1).Kind <> SourceParser.ThenNode
        If Not NativeEmission.Charge(S) Then Exit Function
        ThenNode = N(ThenNode - 1).NextSibling
    Loop
    ElseNode = N(ThenNode - 1).NextSibling
    ElseEntry = SequenceEntry(N, ElseNode, Continuation)
    ThenEntry = SequenceEntry(N, ThenNode, Continuation)
    S.CurrentNext = ElseEntry
    Do While Child <> ThenNode
        If Not NativeEmission.Charge(S) Then Exit Function
        NextTest = ElseEntry
        If N(Child - 1).NextSibling <> ThenNode Then NextTest = NativeEmission.NewBlock(S)
        Terminated = False
        Value = NativeExpressions.EmitCondition(N, A, E, L, P, Pins, Escapes, S, B, Token, Catalog, Seen, Nexts, Child, Terminated)
        If S.Text.Failed Then Exit Function
        If Terminated = False Then
            Test = NativeEmission.NewValue(S)
            If NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.ValueNonzero, Test, Value, 0, 0) = False Then Exit Function
            If NativeStorage.ReleaseAllPins(S, B, Token, Catalog, P(S.CurrentSymbol - 1).PinCount) = False Then Exit Function
            If NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.ConditionalBranch, Test, ThenEntry, NextTest, 0) = False Then Exit Function
        End If
        If NextTest <> ElseEntry Then
            If NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.Label, NextTest, 0, 0, 0) = False Then Exit Function
        End If
        Child = N(Child - 1).NextSibling
    Loop
    If TryEmitSequence(N, A, E, L, P, Pins, Escapes, S, B, Token, Catalog, Seen, Nexts, ThenNode, Continuation) = False Then Exit Function
    If TryEmitSequence(N, A, E, L, P, Pins, Escapes, S, B, Token, Catalog, Seen, Nexts, ElseNode, Continuation) = False Then Exit Function
    TryEmitIf = True
    Exit Function
Failed:
    S.Text.Failed = True
    S.Text.Failure = 1
    S.Text.ErrorNumber = Err.Number
    S.ErrorNode = S.CurrentNode
End Function

' Emits ReDim of one array. The bounds are evaluated first. Without Preserve the old elements are
' released before the bounds are checked, as VB6 does; with Preserve a refused statement leaves the
' array as it was. The runtime sizes an array from zero, so the lower bound is set afterwards, and
' an array that keeps its elements is moved to zero first.
Private Function TryEmitResize(ByRef N() As SourceParser.SyntaxNode, ByRef A() As DeclarationBinder.BoundSymbol, ByRef E() As ExpressionBinder.BoundExpression, ByRef L() As AggregateLayout.StorageFact, ByRef P() As NativePlanning.NativeSymbolPlan, ByRef Pins() As Long, ByRef Escapes() As NativeEscapes.EscapeFact, ByRef S As NativeEmission.EmissionState, ByRef B() As Byte, ByVal Token As Long, ByRef Catalog() As Byte, ByRef Seen() As Long, ByRef Nexts() As Long, ByVal Node As Long, ByRef Terminated As Boolean) As Boolean
    Dim Target As Long
    Dim Bound As Long
    Dim Base As Long
    Dim Lower As Long
    Dim Upper As Long
    Dim Count As Long
    Dim Invalid As Long
    Dim Moved As Long
    Dim Status As Long
    Dim Keeps As Long
    On Error GoTo Failed
    Target = N(Node - 1).FirstChild
    Bound = N(N(Target - 1).NextSibling - 1).FirstChild
    Keeps = N(Node - 1).Value
    If Not ManagedLayouts.ValidPublication(A, L, E(Target - 1).TypeCode, E(Target - 1).TypeSymbol, L(Target - 1).ElementCells, L(Target - 1).ManagedReferences) Then
        S.Text.Failed = True
        S.FailureCode = 9
        S.FailureReason = 62
        S.ErrorNode = S.CurrentNode
        Exit Function
    End If
    Base = NativeStorage.EmitAddress(N, A, E, L, P, Pins, Escapes, S, B, Token, Catalog, Seen, Nexts, Target, Terminated)
    If S.Text.Failed Then Exit Function
    If Not Terminated Then
        Lower = NativeExpressions.EmitConvertedExpression(N, A, E, L, P, Pins, Escapes, S, B, Token, Catalog, Seen, Nexts, Bound, SyntaxTokens.KwLong, Terminated)
        If S.Text.Failed Then Exit Function
    End If
    If Not Terminated Then
        Upper = NativeExpressions.EmitConvertedExpression(N, A, E, L, P, Pins, Escapes, S, B, Token, Catalog, Seen, Nexts, N(Bound - 1).NextSibling, SyntaxTokens.KwLong, Terminated)
        If S.Text.Failed Then Exit Function
    End If
    If Terminated Then TryEmitResize = True: Exit Function
    Count = NativeEmission.NewValue(S)
    If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.ResizeCount, Count, Lower, Upper, 0) Then Exit Function
    ' VB6 has no array without elements: fewer than one is error 9.
    Status = NativeEmission.Literal(S, B, Token, Catalog, 1)
    Invalid = NativeEmission.NewValue(S)
    If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.BelowBound, Invalid, Count, Status, 0) Then Exit Function
    If Keeps <> 0 Then
        ' Elements are kept only under an unchanged lower bound.
        Moved = NativeEmission.NewValue(S)
        If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.KeptLowerMoved, Moved, Base, Lower, 0) Then Exit Function
        Status = NativeEmission.NewValue(S)
        If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.EitherCondition, Status, Invalid, Moved, 0) Then Exit Function
        Invalid = Status
    Else
        If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.ClearArray, Base, 0, 0, 0) Then Exit Function
    End If
    If Not NativeEmission.GuardError(S, B, Token, Catalog, Seen, Nexts, Invalid, 9) Then Exit Function
    ' More elements than a Long can count is error 7, as storage that cannot be had is.
    Status = NativeEmission.Literal(S, B, Token, Catalog, 2147483647)
    Invalid = NativeEmission.NewValue(S)
    If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.AboveBound, Invalid, Count, Status, 0) Then Exit Function
    If Not NativeEmission.GuardError(S, B, Token, Catalog, Seen, Nexts, Invalid, 7) Then Exit Function
    If Keeps <> 0 Then
        Status = NativeEmission.Literal(S, B, Token, Catalog, 0)
        If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.RebaseArray, NativeEmission.NewValue(S), Base, Status, 0) Then Exit Function
    End If
    Status = NativeEmission.NewValue(S)
    If Not LLVMFormat.TryFormat(S.Text, B, Token, Catalog, LLVMTemplates.ResizeArrayStart, Status, Base, Count, Keeps) Then Exit Function
    If L(Target - 1).ManagedReferences = 0 Then
        If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.ResizeArrayEnd, L(Target - 1).ElementCells, 0, 0, 0) Then Exit Function
    Else
        If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.ResizeManagedArrayEnd, L(Target - 1).ElementCells, E(Target - 1).TypeSymbol, 0, 0) Then Exit Function
    End If
    ' An array that kept its elements gets its lower bound back whether or not it was resized.
    If Keeps <> 0 Then
        If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.RebaseArray, NativeEmission.NewValue(S), Base, Lower, 0) Then Exit Function
    End If
    If Not NativeEmission.GuardStatus(S, B, Token, Catalog, Seen, Nexts, Status) Then Exit Function
    If Keeps = 0 Then
        If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.RebaseArray, NativeEmission.NewValue(S), Base, Lower, 0) Then Exit Function
    End If
    TryEmitResize = True
    Exit Function
Failed:
    S.Text.Failed = True
    S.Text.Failure = 1
    S.Text.ErrorNumber = Err.Number
    S.ErrorNode = S.CurrentNode
End Function

' Emits Erase of one array. An array declared with a size gets new, empty elements, which is what
' its declaration does; any other array is left without elements.
Private Function TryEmitErase(ByRef N() As SourceParser.SyntaxNode, ByRef A() As DeclarationBinder.BoundSymbol, ByRef E() As ExpressionBinder.BoundExpression, ByRef L() As AggregateLayout.StorageFact, ByRef P() As NativePlanning.NativeSymbolPlan, ByRef Pins() As Long, ByRef Escapes() As NativeEscapes.EscapeFact, ByRef S As NativeEmission.EmissionState, ByRef B() As Byte, ByVal Token As Long, ByRef Catalog() As Byte, ByRef Seen() As Long, ByRef Nexts() As Long, ByVal Node As Long, ByRef Terminated As Boolean) As Boolean
    Dim Target As Long
    Dim Declaration As Long
    Dim Base As Long
    On Error GoTo Failed
    Target = N(Node - 1).FirstChild
    Declaration = A(E(Target - 1).SymbolIndex - 1).DeclarationNode
    If E(Declaration - 1).HasBounds Then
        TryEmitErase = TryEmitAssignment(N, A, E, L, P, Pins, Escapes, S, B, Token, Catalog, Seen, Nexts, Declaration, Terminated)
        Exit Function
    End If
    Base = NativeStorage.EmitAddress(N, A, E, L, P, Pins, Escapes, S, B, Token, Catalog, Seen, Nexts, Target, Terminated)
    If S.Text.Failed Then Exit Function
    If Not Terminated Then
        If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.ClearArray, Base, 0, 0, 0) Then Exit Function
    End If
    TryEmitErase = True
    Exit Function
Failed:
    S.Text.Failed = True
    S.Text.Failure = 1
    S.Text.ErrorNumber = Err.Number
    S.ErrorNode = S.CurrentNode
End Function

' Adds Change to the count of each For Each and SyncLock around a GoSub: one more when the GoSub
' jumps, one less when it has returned. NativeFrames.TryLeaveConstructs keeps a construct whose
' count is not zero. Stage tells the two uses apart in the names of the values.
Private Function TryCountSubroutineCall(ByRef N() As SourceParser.SyntaxNode, ByRef A() As DeclarationBinder.BoundSymbol, ByRef S As NativeEmission.EmissionState, ByRef B() As Byte, ByVal Token As Long, ByRef Catalog() As Byte, ByVal Node As Long, ByVal Change As Long, ByVal Stage As Long) As Boolean
    Dim Construct As Long
    On Error GoTo Failed
    Construct = N(Node - 1).Parent
    Do While Construct <> 0 And Construct <> A(S.CurrentSymbol - 1).DeclarationNode
        If Not NativeEmission.Charge(S) Then Exit Function
        If N(Construct - 1).Kind = SourceParser.SyncLockNode Or (N(Construct - 1).Kind = SourceParser.ForNode And N(Construct - 1).Value = 2) Then
            If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.ConstructHoldChange, Construct, Node, Change, Stage) Then Exit Function
        End If
        Construct = N(Construct - 1).Parent
    Loop
    TryCountSubroutineCall = True
    Exit Function
Failed:
    S.Text.Failed = True
    S.Text.Failure = 1
    S.Text.ErrorNumber = Err.Number
    S.ErrorNode = S.CurrentNode
End Function

' Emits GoSub or Return. The frame holds the GoSubs of this call that have not returned, each as
' the number of its node. GoSub adds itself and jumps to its label; more of them than the frame
' holds is error 28. Return takes the last one and jumps to the statement after it; with none it is
' error 3, as in VB6. The statement after a GoSub is reached through a block of its own, so that
' Return can select it by the number of the GoSub.
Private Function TryEmitSubroutine(ByRef N() As SourceParser.SyntaxNode, ByRef A() As DeclarationBinder.BoundSymbol, ByRef E() As ExpressionBinder.BoundExpression, ByRef P() As NativePlanning.NativeSymbolPlan, ByRef S As NativeEmission.EmissionState, ByRef B() As Byte, ByVal Token As Long, ByRef Catalog() As Byte, ByRef Seen() As Long, ByRef Nexts() As Long, ByVal Node As Long, ByVal Continuation As Long) As Boolean
    Dim Test As Long
    Dim Root As Long
    Dim Other As Long
    On Error GoTo Failed
    Test = NativeEmission.NewValue(S)
    If N(Node - 1).Kind = SourceParser.GoSubNode Then
        If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.SubroutineFull, Test, Node, (NativePlanning.ReturnSiteFrameCells - 1) * 2, 0) Then Exit Function
        If Not NativeEmission.GuardError(S, B, Token, Catalog, Seen, Nexts, Test, 28) Then Exit Function
        If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.SubroutineEnter, Node, 0, 0, 0) Then Exit Function
        If Not TryCountSubroutineCall(N, A, S, B, Token, Catalog, Node, 1, 0) Then Exit Function
        If Not NativeStorage.ReleaseAllPins(S, B, Token, Catalog, P(S.CurrentSymbol - 1).PinCount) Then Exit Function
        If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.Branch, A(E(Node - 1).SymbolIndex - 1).DeclarationNode, 0, 0, 0) Then Exit Function
        If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.SubroutineSite, Node, 0, 0, 0) Then Exit Function
        If Not TryCountSubroutineCall(N, A, S, B, Token, Catalog, Node, -1, 1) Then Exit Function
        TryEmitSubroutine = NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.Branch, Continuation, 0, 0, 0)
        Exit Function
    End If
    If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.SubroutineNone, Test, Node, 0, 0) Then Exit Function
    If Not NativeEmission.GuardError(S, B, Token, Catalog, Seen, Nexts, Test, 3) Then Exit Function
    If Not NativeStorage.ReleaseAllPins(S, B, Token, Catalog, P(S.CurrentSymbol - 1).PinCount) Then Exit Function
    If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.SubroutineLeave, Node, 0, 0, 0) Then Exit Function
    Root = A(S.CurrentSymbol - 1).DeclarationNode
    Other = Root
    Do While Other <> 0
        If Not NativeEmission.Charge(S) Then Exit Function
        If N(Other - 1).Kind = SourceParser.GoSubNode Then
            If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.SubroutineCase, Other, 0, 0, 0) Then Exit Function
        End If
        Other = NativeFrames.NextInScope(N, Root, Other)
    Loop
    TryEmitSubroutine = NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.SwitchEnd, 0, 0, 0, 0)
    Exit Function
Failed:
    S.Text.Failed = True
    S.Text.Failure = 1
    S.Text.ErrorNumber = Err.Number
    S.ErrorNode = S.CurrentNode
End Function

' Emits On expression GoTo or GoSub. The expression is evaluated once, as an Integer, so a value
' an Integer cannot hold is error 6. Below 0 or above 255 is error 5. Both are as in VB6. The value selects a label by its place in the list, from one; any
' other value goes on to the next statement. A GoSub in the list gets the block and the return
' place that the plain statement has, so Return finds it as it finds any other GoSub.
Private Function TryEmitComputedBranch(ByRef N() As SourceParser.SyntaxNode, ByRef A() As DeclarationBinder.BoundSymbol, ByRef E() As ExpressionBinder.BoundExpression, ByRef L() As AggregateLayout.StorageFact, ByRef P() As NativePlanning.NativeSymbolPlan, ByRef Pins() As Long, ByRef Escapes() As NativeEscapes.EscapeFact, ByRef S As NativeEmission.EmissionState, ByRef B() As Byte, ByVal Token As Long, ByRef Catalog() As Byte, ByRef Seen() As Long, ByRef Nexts() As Long, ByVal Node As Long, ByVal Continuation As Long, ByRef Terminated As Boolean) As Boolean
    Dim Value As Long
    Dim Limit As Long
    Dim Below As Long
    Dim Above As Long
    Dim Invalid As Long
    Dim Child As Long
    Dim Place As Long
    Dim Target As Long
    On Error GoTo Failed
    Child = N(Node - 1).FirstChild
    Value = NativeExpressions.EmitConvertedExpression(N, A, E, L, P, Pins, Escapes, S, B, Token, Catalog, Seen, Nexts, Child, SyntaxTokens.KwInteger, Terminated)
    If S.Text.Failed Then Exit Function
    If Terminated Then TryEmitComputedBranch = True: Exit Function
    Limit = NativeEmission.Literal(S, B, Token, Catalog, 0)
    Below = NativeEmission.NewValue(S)
    If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.BelowBound, Below, Value, Limit, 0) Then Exit Function
    Limit = NativeEmission.Literal(S, B, Token, Catalog, 255)
    Above = NativeEmission.NewValue(S)
    If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.AboveBound, Above, Value, Limit, 0) Then Exit Function
    Invalid = NativeEmission.NewValue(S)
    If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.EitherCondition, Invalid, Below, Above, 0) Then Exit Function
    If Not NativeEmission.GuardError(S, B, Token, Catalog, Seen, Nexts, Invalid, 5) Then Exit Function
    If Not NativeStorage.ReleaseAllPins(S, B, Token, Catalog, P(S.CurrentSymbol - 1).PinCount) Then Exit Function
    If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.ComputedBranch, Value, Continuation, 0, 0) Then Exit Function
    Child = N(Child - 1).NextSibling
    Do While Child <> 0
        If Not NativeEmission.Charge(S) Then Exit Function
        Place = Place + 1
        ' A GoTo goes straight to its label; a GoSub goes to its own block below.
        Target = Child
        If N(Child - 1).Kind = SourceParser.GoToNode Then Target = A(E(Child - 1).SymbolIndex - 1).DeclarationNode
        If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.ComputedBranchCase, Place, Target, 0, 0) Then Exit Function
        Child = N(Child - 1).NextSibling
    Loop
    If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.SwitchEnd, 0, 0, 0, 0) Then Exit Function
    Child = N(N(Node - 1).FirstChild - 1).NextSibling
    Do While Child <> 0
        If Not NativeEmission.Charge(S) Then Exit Function
        If N(Child - 1).Kind = SourceParser.GoSubNode Then
            If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.Label, Child, 0, 0, 0) Then Exit Function
            If Not TryEmitSubroutine(N, A, E, P, S, B, Token, Catalog, Seen, Nexts, Child, Continuation) Then Exit Function
        End If
        Child = N(Child - 1).NextSibling
    Loop
    Terminated = True
    TryEmitComputedBranch = True
    Exit Function
Failed:
    S.Text.Failed = True
    S.Text.Failure = 1
    S.Text.ErrorNumber = Err.Number
    S.ErrorNode = S.CurrentNode
End Function

' Emits one statement and its control-flow continuation. FailureNext is where control resumes when
' the statement fails and the procedure goes on to the next statement.
Public Function TryEmitStatement(ByRef N() As SourceParser.SyntaxNode, ByRef A() As DeclarationBinder.BoundSymbol, ByRef E() As ExpressionBinder.BoundExpression, ByRef L() As AggregateLayout.StorageFact, ByRef P() As NativePlanning.NativeSymbolPlan, ByRef Pins() As Long, ByRef Escapes() As NativeEscapes.EscapeFact, ByRef S As NativeEmission.EmissionState, ByRef B() As Byte, ByVal Token As Long, ByRef Catalog() As Byte, ByRef Seen() As Long, ByRef Nexts() As Long, ByVal Node As Long, ByVal Continuation As Long, ByVal FailureNext As Long) As Boolean
    Dim Kind As Long
    Dim Child As Long
    Dim ThenNode As Long
    Dim Value As Long
    Dim Test As Long
    Dim Terminated As Boolean
    Dim Target As Long
    Dim ThenEntry As Long
    On Error GoTo Failed
    If NativeEmission.Charge(S) = False Then Exit Function
    S.CurrentNode = Node
    S.ErrorNode = Node
    S.CurrentNext = FailureNext
    Kind = N(Node - 1).Kind
    If NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.SourceLocation, S.CurrentModule, Node, N(Node - 1).Line, N(Node - 1).Column) = False Then Exit Function
    If NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.Label, Node, 0, 0, 0) = False Then Exit Function
    If Not NativeFrames.TryLeaveConstructs(N, E, S, B, Token, Catalog, Node, False, False) Then Exit Function
    If NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.ControlSite, Node, 0, 0, 0) = False Then Exit Function
    If Not NativeFrames.TryRetireTemporaries(P, S, B, Token, Catalog) Then Exit Function
    If Not NativeEmission.Safepoint(S, B, Token, Catalog) Then Exit Function
    If ExpressionBinder.StoresProperty(N, A, E, Node) Then
        ' An assignment to a property is a call of its Property Let or Property Set.
        Value = NativeExpressions.EmitExpression(N, A, E, L, P, Pins, Escapes, S, B, Token, Catalog, Seen, Nexts, Node, Terminated)
        If S.Text.Failed Then Exit Function
    ElseIf Kind = SourceParser.VariableNode Or Kind = SourceParser.AssignmentNode Then
        If TryEmitAssignment(N, A, E, L, P, Pins, Escapes, S, B, Token, Catalog, Seen, Nexts, Node, Terminated) = False Then Exit Function
    ElseIf Kind = SourceParser.CallNode Or Kind = SourceParser.ThreadStartNode Then
        Value = NativeExpressions.EmitExpression(N, A, E, L, P, Pins, Escapes, S, B, Token, Catalog, Seen, Nexts, Node, Terminated)
        If S.Text.Failed Then Exit Function
    ElseIf Kind = SourceParser.ResizeNode Then
        If Not TryEmitResize(N, A, E, L, P, Pins, Escapes, S, B, Token, Catalog, Seen, Nexts, Node, Terminated) Then Exit Function
    ElseIf Kind = SourceParser.EraseNode Then
        If Not TryEmitErase(N, A, E, L, P, Pins, Escapes, S, B, Token, Catalog, Seen, Nexts, Node, Terminated) Then Exit Function
    ElseIf Kind = SourceParser.GoToNode Or Kind = SourceParser.ExitNode Then
        Target = 0
        If Kind = SourceParser.GoToNode Then
            Target = A(E(Node - 1).SymbolIndex - 1).DeclarationNode
        ElseIf N(Node - 1).Value = SyntaxTokens.KwDo Then
            Target = S.LoopExit
        ElseIf N(Node - 1).Value = SyntaxTokens.KwFor Then
            Target = S.ForExit
        End If
        If NativeStorage.ReleaseAllPins(S, B, Token, Catalog, P(S.CurrentSymbol - 1).PinCount) = False Then Exit Function
        If NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.Branch, Target, 0, 0, 0) = False Then Exit Function
        Terminated = True
    ElseIf Kind = SourceParser.GoSubNode Or Kind = SourceParser.ReturnNode Then
        If Not TryEmitSubroutine(N, A, E, P, S, B, Token, Catalog, Seen, Nexts, Node, Continuation) Then Exit Function
        Terminated = True
    ElseIf Kind = SourceParser.ComputedBranchNode Then
        If Not TryEmitComputedBranch(N, A, E, L, P, Pins, Escapes, S, B, Token, Catalog, Seen, Nexts, Node, Continuation, Terminated) Then Exit Function
    ElseIf Kind = SourceParser.OnErrorNode Then
        If NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.ControlHandler, E(Node - 1).SymbolIndex, 0, 0, 0) = False Then Exit Function
    ElseIf Kind = SourceParser.IfNode Then
        If Not TryEmitIf(N, A, E, L, P, Pins, Escapes, S, B, Token, Catalog, Seen, Nexts, Node, Continuation) Then Exit Function
        Terminated = True
    ElseIf Kind = SourceParser.SyncLockNode Then
        Child = N(Node - 1).FirstChild
        ThenNode = N(Child - 1).NextSibling
        Value = NativeExpressions.EmitExpression(N, A, E, L, P, Pins, Escapes, S, B, Token, Catalog, Seen, Nexts, Child, Terminated)
        If S.Text.Failed Then Exit Function
        If Not Terminated Then
            If S.ManagedRoles.MonitorEnterSymbol = 0 Then S.Text.Failed = True: Exit Function
            If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.MonitorCapture, Node, Value, 0, 0) Then Exit Function
            Test = NativeEmission.NewValue(S)
            If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.MonitorAcquire, Test, S.ManagedRoles.MonitorEnterSymbol, Value, 0) Then Exit Function
            If Not NativeEmission.GuardCall(S, B, Token, Catalog, Seen, Nexts, Test) Then Exit Function
            If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.MonitorAcquired, Node, 0, 0, 0) Then Exit Function
            If Not NativeStorage.ReleaseAllPins(S, B, Token, Catalog, P(S.CurrentSymbol - 1).PinCount) Then Exit Function
            ThenEntry = SequenceEntry(N, ThenNode, Continuation)
            If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.Branch, ThenEntry, 0, 0, 0) Then Exit Function
        End If
        If Not TryEmitSequence(N, A, E, L, P, Pins, Escapes, S, B, Token, Catalog, Seen, Nexts, ThenNode, Continuation) Then Exit Function
        Terminated = True
    ElseIf Kind = SourceParser.DoNode Or Kind = SourceParser.WhileNode Then
        If TryEmitLoop(N, A, E, L, P, Pins, Escapes, S, B, Token, Catalog, Seen, Nexts, Node, Continuation) = False Then Exit Function
        Terminated = True
    ElseIf Kind = SourceParser.ForNode Then
        If N(Node - 1).Value = 2 Then
            If Not TryEmitEach(N, A, E, L, P, Pins, Escapes, S, B, Token, Catalog, Seen, Nexts, Node, Continuation) Then Exit Function
        Else
            If Not TryEmitFor(N, A, E, L, P, Pins, Escapes, S, B, Token, Catalog, Seen, Nexts, Node, Continuation) Then Exit Function
        End If
        Terminated = True
    ElseIf Kind <> SourceParser.ConstantNode And Kind <> SourceParser.LabelNode Then
        S.Text.Failed = True
        S.FailureCode = 9
        S.FailureReason = 64
        Exit Function
    End If
    If Terminated = False Then
        If NativeStorage.ReleaseAllPins(S, B, Token, Catalog, P(S.CurrentSymbol - 1).PinCount) = False Then Exit Function
        If NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.Branch, Continuation, 0, 0, 0) = False Then Exit Function
    End If
    TryEmitStatement = True
    Exit Function
Failed:
    S.Text.Failed = True
    S.Text.Failure = 1
    S.Text.ErrorNumber = Err.Number
    S.ErrorNode = S.CurrentNode
End Function
