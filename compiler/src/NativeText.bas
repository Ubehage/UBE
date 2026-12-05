Attribute VB_Name = "NativeText"
' Emits immutable byte inputs and calls ordinary UBE text support by bound identity.

' The tag of a Variant that holds Null, and the error of giving Null to a value of a declared type.
Private Const NullTag As Long = 1
Private Const InvalidUseOfNull As Long = 94

' The tag and the value of the Variant an Optional parameter holds when its argument is left out:
' an error value with the number VB6 uses for a parameter that was not found (&H80020004).
Private Const ErrorTag As Long = 10
Private Const ParameterNotFound As LongLong = -2147352572&&

' Stable language value tags are independent of parser keyword numbering.
Public Function VariantTag(ByVal TypeCode As Long) As Long
    If TypeCode = SyntaxTokens.KwBoolean Then VariantTag = 11
    If TypeCode = SyntaxTokens.KwByte Then VariantTag = 17
    If TypeCode = SyntaxTokens.KwInteger Then VariantTag = 2
    If TypeCode = SyntaxTokens.KwLong Then VariantTag = 3
    If TypeCode = SyntaxTokens.KwLongLong Then VariantTag = 20
    If TypeCode = SyntaxTokens.KwSingle Then VariantTag = 4
    If TypeCode = SyntaxTokens.KwDouble Then VariantTag = 5
    If TypeCode = SyntaxTokens.KwString Then VariantTag = 8
End Function

Private Function VariantScalarType(ByVal Index As Long) As Long
    If Index = 0 Or Index = 4 Then VariantScalarType = SyntaxTokens.KwLong
    If Index = 1 Then VariantScalarType = SyntaxTokens.KwBoolean
    If Index = 2 Then VariantScalarType = SyntaxTokens.KwByte
    If Index = 3 Then VariantScalarType = SyntaxTokens.KwInteger
    If Index = 5 Then VariantScalarType = SyntaxTokens.KwLongLong
    If Index = 6 Then VariantScalarType = SyntaxTokens.KwSingle
    If Index = 7 Then VariantScalarType = SyntaxTokens.KwDouble
    If Index = 8 Then VariantScalarType = SyntaxTokens.KwString
End Function

' Boxes exact scalar values; fixed-type extraction reuses the existing checked conversion algorithms.
Public Function ConvertVariant(ByRef A() As DeclarationBinder.BoundSymbol, ByRef S As NativeEmission.EmissionState, ByRef B() As Byte, ByVal Token As Long, ByRef Catalog() As Byte, ByRef Seen() As Long, ByRef Nexts() As Long, ByVal Node As Long, ByVal Value As Long, ByVal SourceType As Long, ByVal DestinationType As Long) As Long
    Dim Pair As Long
    Dim TagCode As Long
    Dim Converted As Long
    Dim Template As Long
    On Error GoTo Failed
    If SourceType = DestinationType Then ConvertVariant = Value: Exit Function
    If DestinationType <> SyntaxTokens.KwVariant Then
        ConvertVariant = FromVariant(A, S, B, Token, Catalog, Seen, Nexts, Node, Value, DestinationType, False)
        Exit Function
    End If
    TagCode = VariantTag(SourceType)
    If TagCode = 0 Then Call InvalidFacts(S, Node): Exit Function
    Template = LLVMTemplates.VariantBoxValue
    If ManagedLayouts.IsManagedScalar(SourceType) Then Template = LLVMTemplates.VariantBoxReference
    Pair = NativeEmission.NewValue(S)
    If Not NativeEmission.TryLine(S, B, Token, Catalog, Template, Pair, TagCode, Value, Node) Then Exit Function
    If Not NativeEmission.GuardStatus(S, B, Token, Catalog, Seen, Nexts, Pair) Then Exit Function
    Converted = NativeEmission.NewValue(S)
    If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.LoadManagedExpression, Converted, Node, 0, 0) Then Exit Function
    ConvertVariant = Converted
    Exit Function
Failed:
    S.Text.Failed = True
    S.Text.Failure = 1
    S.Text.ErrorNumber = Err.Number
    S.ErrorNode = Node
End Function

' Empty or Null written as a value, or the value of an argument that was left out; Word is the word
' of the node. A Variant that holds nothing is the identity zero; the two others are made in the
' managed slot of the node.
Public Function ValuelessValue(ByRef S As NativeEmission.EmissionState, ByRef B() As Byte, ByVal Token As Long, ByRef Catalog() As Byte, ByRef Seen() As Long, ByRef Nexts() As Long, ByVal Node As Long, ByVal Word As Long) As Long
    Dim Pair As Long
    Dim Made As Long
    Dim TagCode As Long
    Dim Held As LongLong
    On Error GoTo Failed
    If Word = SyntaxTokens.KwNull Then
        TagCode = NullTag
    ElseIf Word = SyntaxTokens.KwOptional Then
        TagCode = ErrorTag
        Held = ParameterNotFound
    Else
        ValuelessValue = NativeEmission.Literal(S, B, Token, Catalog, 0)
        Exit Function
    End If
    Pair = NativeEmission.NewValue(S)
    If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.VariantBoxValue, Pair, TagCode, NativeEmission.Literal(S, B, Token, Catalog, Held), Node) Then Exit Function
    If Not NativeEmission.GuardStatus(S, B, Token, Catalog, Seen, Nexts, Pair) Then Exit Function
    Made = NativeEmission.NewValue(S)
    If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.LoadManagedExpression, Made, Node, 0, 0) Then Exit Function
    ValuelessValue = Made
    Exit Function
Failed:
    S.Text.Failed = True
    S.Text.Failure = 1
    S.Text.ErrorNumber = Err.Number
    S.ErrorNode = Node
End Function

' What a Variant holds, as a Boolean for a statement that asks whether something is so. Null is
' not so there; everywhere else it cannot be given to a value of a declared type.
Public Function VariantCondition(ByRef A() As DeclarationBinder.BoundSymbol, ByRef S As NativeEmission.EmissionState, ByRef B() As Byte, ByVal Token As Long, ByRef Catalog() As Byte, ByRef Seen() As Long, ByRef Nexts() As Long, ByVal Node As Long, ByVal Value As Long) As Long
    VariantCondition = FromVariant(A, S, B, Token, Catalog, Seen, Nexts, Node, Value, SyntaxTokens.KwBoolean, True)
End Function

' Takes what a Variant holds out as a value of a declared type, with the checked conversion from
' the kind it holds. Null is error 94, or False where NullIsFalse is set.
Private Function FromVariant(ByRef A() As DeclarationBinder.BoundSymbol, ByRef S As NativeEmission.EmissionState, ByRef B() As Byte, ByVal Token As Long, ByRef Catalog() As Byte, ByRef Seen() As Long, ByRef Nexts() As Long, ByVal Node As Long, ByVal Value As Long, ByVal DestinationType As Long, ByVal NullIsFalse As Boolean) As Long
    Dim Pair As Long
    Dim Tag As Long
    Dim Scalar As Long
    Dim TypeCode As Long
    Dim TagCode As Long
    Dim Literal As Long
    Dim Test As Long
    Dim Accepted As Long
    Dim NextCase As Long
    Dim Finish As Long
    Dim Converted As Long
    Dim Index As Long
    On Error GoTo Failed
    Pair = NativeEmission.NewValue(S)
    If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.VariantTag, Pair, Value, 0, 0) Then Exit Function
    If Not NativeEmission.GuardCall(S, B, Token, Catalog, Seen, Nexts, Pair) Then Exit Function
    Tag = NativeEmission.NewValue(S)
    If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.CallValue, Tag, Pair, 0, 0) Then Exit Function
    Finish = NativeEmission.NewBlock(S)
    Literal = NativeEmission.Literal(S, B, Token, Catalog, NullTag)
    Test = NativeEmission.NewValue(S)
    If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.CompareEqual, Test, Tag, Literal, 0) Then Exit Function
    If NullIsFalse Then
        Accepted = NativeEmission.NewBlock(S)
        NextCase = NativeEmission.NewBlock(S)
        If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.ConditionalBranch, Test, Accepted, NextCase, 0) Then Exit Function
        If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.Label, Accepted, 0, 0, 0) Then Exit Function
        Literal = NativeEmission.Literal(S, B, Token, Catalog, 0)
        If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.StoreVariantConversion, Node, Literal, 0, 0) Then Exit Function
        If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.Branch, Finish, 0, 0, 0) Then Exit Function
        If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.Label, NextCase, 0, 0, 0) Then Exit Function
    Else
        If Not NativeEmission.GuardError(S, B, Token, Catalog, Seen, Nexts, Test, InvalidUseOfNull) Then Exit Function
    End If
    Pair = NativeEmission.NewValue(S)
    If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.VariantScalar, Pair, Value, 0, 0) Then Exit Function
    If Not NativeEmission.GuardCall(S, B, Token, Catalog, Seen, Nexts, Pair) Then Exit Function
    Scalar = NativeEmission.NewValue(S)
    If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.CallValue, Scalar, Pair, 0, 0) Then Exit Function
    Do While Index <= 8
        TypeCode = VariantScalarType(Index)
        TagCode = VariantTag(TypeCode)
        If Index = 0 Then TagCode = 0
        Literal = NativeEmission.Literal(S, B, Token, Catalog, TagCode)
        Test = NativeEmission.NewValue(S)
        If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.CompareEqual, Test, Tag, Literal, 0) Then Exit Function
        Accepted = NativeEmission.NewBlock(S)
        NextCase = NativeEmission.NewBlock(S)
        If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.ConditionalBranch, Test, Accepted, NextCase, 0) Then Exit Function
        If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.Label, Accepted, 0, 0, 0) Then Exit Function
        If Index = 0 And DestinationType = SyntaxTokens.KwString Then
            Converted = Scalar
        ElseIf TypeCode = SyntaxTokens.KwString Or DestinationType = SyntaxTokens.KwString Then
            Converted = ConvertValue(A, S, B, Token, Catalog, Seen, Nexts, Node, Scalar, TypeCode, DestinationType)
        Else
            Converted = NativeValues.ConvertValue(S, B, Token, Catalog, Seen, Nexts, Scalar, TypeCode, DestinationType)
        End If
        If Converted = 0 Then Exit Function
        If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.StoreVariantConversion, Node, Converted, 0, 0) Then Exit Function
        If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.Branch, Finish, 0, 0, 0) Then Exit Function
        If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.Label, NextCase, 0, 0, 0) Then Exit Function
        Index = Index + 1
    Loop
    Literal = NativeEmission.Literal(S, B, Token, Catalog, 1)
    Test = NativeEmission.NewValue(S)
    If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.ValueNonzero, Test, Literal, 0, 0) Then Exit Function
    If Not NativeEmission.GuardError(S, B, Token, Catalog, Seen, Nexts, Test, 13) Then Exit Function
    If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.Branch, Finish, 0, 0, 0) Then Exit Function
    If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.Label, Finish, 0, 0, 0) Then Exit Function
    Converted = NativeEmission.NewValue(S)
    If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.LoadVariantConversion, Converted, Node, 0, 0) Then Exit Function
    FromVariant = Converted
    Exit Function
Failed:
    S.Text.Failed = True
    S.Text.Failure = 1
    S.Text.ErrorNumber = Err.Number
    S.ErrorNode = Node
End Function

' Rejects invalid internal facts before a private output can be published.
Private Function InvalidFacts(ByRef S As NativeEmission.EmissionState, ByVal Node As Long) As Boolean
    S.Text.Failed = True
    S.FailureCode = 9
    S.FailureReason = 62
    S.ErrorNode = Node
End Function

' Routes admitted text conversions through the validated ordinary library roles.
Public Function ConvertValue(ByRef A() As DeclarationBinder.BoundSymbol, ByRef S As NativeEmission.EmissionState, ByRef B() As Byte, ByVal Token As Long, ByRef Catalog() As Byte, ByRef Seen() As Long, ByRef Nexts() As Long, ByVal Node As Long, ByVal Value As Long, ByVal SourceType As Long, ByVal DestinationType As Long) As Long
    Dim Symbol As Long
    Dim Low As Long
    Dim High As Long
    Dim BitWidth As Long
    On Error GoTo Failed
    If SourceType = DestinationType Then ConvertValue = Value: Exit Function
    If DestinationType = SyntaxTokens.KwString Then
        If SourceType = SyntaxTokens.KwBoolean Then
            Symbol = S.ManagedRoles.FromBooleanSymbol
        ElseIf ConstantValues.IntegerWidth(SourceType) <> 0 Then
            Symbol = S.ManagedRoles.FromIntegerSymbol
        ElseIf ConstantValues.IsFloating(SourceType) Then
            BitWidth = 64
            If SourceType = SyntaxTokens.KwSingle Then BitWidth = 32
            Low = NativeEmission.Literal(S, B, Token, Catalog, BitWidth)
            ConvertValue = CallSupport(A, S, B, Token, Catalog, Seen, Nexts, S.ManagedRoles.FromFloatingSymbol, Node, 2, Value, Low, 0, False, True)
            Exit Function
        End If
        If Symbol = 0 Then Call InvalidFacts(S, Node): Exit Function
        ConvertValue = CallSupport(A, S, B, Token, Catalog, Seen, Nexts, Symbol, Node, 1, Value, 0, 0, False, True)
    ElseIf SourceType = SyntaxTokens.KwString Then
        If DestinationType = SyntaxTokens.KwBoolean Then
            ConvertValue = CallSupport(A, S, B, Token, Catalog, Seen, Nexts, S.ManagedRoles.ToBooleanSymbol, Node, 1, Value, 0, 0, False, False)
        ElseIf ConstantValues.IntegerWidth(DestinationType) <> 0 Then
            Low = NativeEmission.Literal(S, B, Token, Catalog, ConstantValues.Minimum(DestinationType))
            High = NativeEmission.Literal(S, B, Token, Catalog, ConstantValues.Maximum(DestinationType))
            ConvertValue = CallSupport(A, S, B, Token, Catalog, Seen, Nexts, S.ManagedRoles.ToIntegerSymbol, Node, 3, Value, Low, High, False, False)
        ElseIf ConstantValues.IsFloating(DestinationType) Then
            BitWidth = 64
            If DestinationType = SyntaxTokens.KwSingle Then BitWidth = 32
            Low = NativeEmission.Literal(S, B, Token, Catalog, BitWidth)
            ConvertValue = CallSupport(A, S, B, Token, Catalog, Seen, Nexts, S.ManagedRoles.ToFloatingSymbol, Node, 2, Value, Low, 0, False, False)
        Else
            Call InvalidFacts(S, Node)
        End If
    Else
        Call InvalidFacts(S, Node)
    End If
    Exit Function
Failed:
    S.Text.Failed = True
    S.Text.Failure = 1
    S.Text.ErrorNumber = Err.Number
    S.ErrorNode = Node
End Function

' Publishes a returned managed identity before failure dispatch or further calls.
Public Function TakeResult(ByRef S As NativeEmission.EmissionState, ByRef B() As Byte, ByVal Token As Long, ByRef Catalog() As Byte, ByVal Node As Long) As Long
    Dim Value As Long
    On Error GoTo Failed
    Value = NativeEmission.NewValue(S)
    If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.TextRootTake, Value, Node, 0, 0) Then Exit Function
    TakeResult = Value
    Exit Function
Failed:
    S.Text.Failed = True
    S.Text.Failure = 1
    S.Text.ErrorNumber = Err.Number
End Function

' Calls an already validated ordinary support identity with prepared rooted operands.
Public Function CallSupport(ByRef A() As DeclarationBinder.BoundSymbol, ByRef S As NativeEmission.EmissionState, ByRef B() As Byte, ByVal Token As Long, ByRef Catalog() As Byte, ByRef Seen() As Long, ByRef Nexts() As Long, ByVal Symbol As Long, ByVal Node As Long, ByVal ArgumentCount As Long, ByVal First As Long, ByVal Second As Long, ByVal Third As Long, ByVal FirstIsReference As Boolean, ByVal ManagedResult As Boolean) As Long
    Dim Pair As Long
    Dim Value As Long
    Dim Template As Long
    On Error GoTo Failed
    If Symbol < 1 Or ArgumentCount < 1 Or ArgumentCount > 3 Then Call InvalidFacts(S, Node): Exit Function
    If Not NativeEmission.Safepoint(S, B, Token, Catalog) Then Exit Function
    If Not NativeStorage.EnsureModule(S, B, Token, Catalog, A(Symbol - 1).ModuleIndex) Then Exit Function
    Pair = NativeEmission.NewValue(S)
    If Not LLVMFormat.TryFormat(S.Text, B, Token, Catalog, LLVMTemplates.CallStart, Pair, Symbol, 0, 0) Then Exit Function
    Template = LLVMTemplates.CallValueArgument
    If FirstIsReference Then Template = LLVMTemplates.CallReferenceArgument
    If Not LLVMFormat.TryFormat(S.Text, B, Token, Catalog, Template, First, 0, 0, 0) Then Exit Function
    If ArgumentCount > 1 Then
        If Not LLVMFormat.TryFormat(S.Text, B, Token, Catalog, LLVMTemplates.CallValueArgument, Second, 0, 0, 0) Then Exit Function
    End If
    If ArgumentCount > 2 Then
        If Not LLVMFormat.TryFormat(S.Text, B, Token, Catalog, LLVMTemplates.CallValueArgument, Third, 0, 0, 0) Then Exit Function
    End If
    If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.CallEnd, 0, 0, 0, 0) Then Exit Function
    If ManagedResult Then
        Value = TakeResult(S, B, Token, Catalog, Node)
        If Value = 0 Then Exit Function
    End If
    If Not NativeEmission.GuardCall(S, B, Token, Catalog, Seen, Nexts, Pair) Then Exit Function
    If Not NativeEmission.Safepoint(S, B, Token, Catalog) Then Exit Function
    If Not ManagedResult Then
        Value = NativeEmission.NewValue(S)
        If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.CallValue, Value, Pair, 0, 0) Then Exit Function
    End If
    CallSupport = Value
    Exit Function
Failed:
    S.Text.Failed = True
    S.Text.Failure = 1
    S.Text.ErrorNumber = Err.Number
    S.ErrorNode = Node
End Function

' Creates a value through the same ordinary UTF-8 constructor used by source code.
Public Function Literal(ByRef A() As DeclarationBinder.BoundSymbol, ByRef E() As ExpressionBinder.BoundExpression, ByRef S As NativeEmission.EmissionState, ByRef B() As Byte, ByVal Token As Long, ByRef Catalog() As Byte, ByRef Seen() As Long, ByRef Nexts() As Long, ByVal Node As Long) As Long
    Dim Address As Long
    Dim Offset As Long
    Dim Count As Long
    Dim Value As Long
    On Error GoTo Failed
    If E(Node - 1).ConstantTextLength = 0 Then
        Value = NativeEmission.Literal(S, B, Token, Catalog, 0)
        If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.TextRootStore, Node, Value, 0, 0) Then Exit Function
        Literal = Value
        Exit Function
    End If
    Address = NativeEmission.NewValue(S)
    If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.TextLiteralAddress, Address, Node, 0, 0) Then Exit Function
    Offset = NativeEmission.Literal(S, B, Token, Catalog, 0)
    Count = NativeEmission.Literal(S, B, Token, Catalog, E(Node - 1).ConstantTextLength)
    Literal = CallSupport(A, S, B, Token, Catalog, Seen, Nexts, S.ManagedRoles.FromUtf8Symbol, Node, 3, Address, Offset, Count, True, True)
    Exit Function
Failed:
    S.Text.Failed = True
    S.Text.Failure = 1
    S.Text.ErrorNumber = Err.Number
    S.ErrorNode = Node
End Function

' Literal bytes are nonmanaged read-only inputs, never unrooted managed identities.
' Their descriptors use the existing Byte array ABI consumed by Text.FromUtf8.
Public Function TryEmitLiterals(ByRef E() As ExpressionBinder.BoundExpression, ByRef Plans() As NativePlanning.NativeSymbolPlan, ByVal NodeCount As Long, ByRef Arena() As Byte, ByVal Used As Long, ByRef S As NativeEmission.EmissionState, ByRef B() As Byte, ByVal Token As Long, ByRef Catalog() As Byte) As Boolean
    Dim Node As Long
    Node = 1
    Dim Scope As Long
    Dim Start As Long
    Dim Count As Long
    Dim Position As Long
    Dim Template As Long
    On Error GoTo Failed
    If S.Text.Failed Then Exit Function
    If Used < 0 Or Used > BufferPrimitives.ByteStorageLength(Arena) Then TryEmitLiterals = InvalidFacts(S, 0): Exit Function
    Do While Node <= NodeCount
        If Not NativeEmission.Charge(S) Then Exit Function
        Scope = E(Node - 1).ScopeSymbol
        If Scope <> 0 Then
        If Plans(Scope - 1).IsReachable And E(Node - 1).TypeCode = SyntaxTokens.KwString And E(Node - 1).ConstantKnown Then
            Start = E(Node - 1).ConstantTextStart
            Count = E(Node - 1).ConstantTextLength
            If Start < 0 Or Count < 0 Or Start > Used Then TryEmitLiterals = InvalidFacts(S, Node): Exit Function
            If Count > Used - Start Then TryEmitLiterals = InvalidFacts(S, Node): Exit Function
            If Count > 0 Then
                If Not LLVMFormat.TryFormat(S.Text, B, Token, Catalog, LLVMTemplates.TextLiteralStart, Node, Count, 0, 0) Then Exit Function
                Position = 0
                Do While Position < Count
                    If Not NativeEmission.Charge(S) Then Exit Function
                    Template = LLVMTemplates.TextLiteralByte
                    If Position = Count - 1 Then Template = LLVMTemplates.TextLiteralLastByte
                    If Not LLVMFormat.TryFormat(S.Text, B, Token, Catalog, Template, Arena(Start + Position), 0, 0, 0) Then Exit Function
                    Position = Position + 1
                Loop
                If Not NativeEmission.TryLine(S, B, Token, Catalog, LLVMTemplates.TextLiteralEnd, Node, Count - 1, 0, 0) Then Exit Function
            End If
        End If
        End If
        Node = Node + 1
    Loop
    TryEmitLiterals = True
    Exit Function
Failed:
    S.Text.Failed = True
    S.Text.Failure = 1
    S.Text.ErrorNumber = Err.Number
    S.ErrorNode = Node
End Function
