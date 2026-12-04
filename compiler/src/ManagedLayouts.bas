Attribute VB_Name = "ManagedLayouts"
' Text, boxed Variant values and object references carry one traced managed identity.

' The most fields that are looked at to decide whether a record can be handed to a library.
Private Const LibraryRecordWork As Long = 16384

Public Function IsManagedScalar(ByVal TypeCode As Long) As Boolean
    IsManagedScalar = TypeCode = SyntaxTokens.KwString Or TypeCode = SyntaxTokens.KwVariant Or TypeCode = SyntaxTokens.KwObject
End Function

' A nominal identity distinguishes a class reference without making it a value record.
Public Function IsRecordValue(ByVal TypeCode As Long, ByVal TypeSymbol As Long) As Boolean
    IsRecordValue = TypeCode = 0 And TypeSymbol <> 0
End Function

' Array descriptors and unboxed record arguments travel by address in ordinary and thread calls.
Public Function IsAggregateArgument(ByRef E() As ExpressionBinder.BoundExpression, ByVal Node As Long) As Boolean
    IsAggregateArgument = E(Node - 1).ArrayRank <> 0 Or (IsRecordValue(E(Node - 1).TypeCode, E(Node - 1).TypeSymbol) And E(Node - 1).ConvertedType <> SyntaxTokens.KwVariant)
End Function

' Rejects inconsistent publication facts before raw or managed store selection.
' Type declaration layout is authoritative; caller expression counts may not erase roots.
Public Function ValidPublication(ByRef Symbols() As DeclarationBinder.BoundSymbol, ByRef Layouts() As AggregateLayout.StorageFact, ByVal TypeCode As Long, ByVal TypeSymbol As Long, ByVal Cells As Long, ByVal References As Long) As Boolean
    Dim Expected As Long
    Dim ExpectedCells As Long
    ExpectedCells = 1
    Dim Node As Long
    Dim Index As Long
    Dim Offset As Long
    Dim Previous As Long
    Previous = -1
    On Error GoTo Failed
    If Cells < 1 Or Cells > 128 Or References < 0 Or References > Cells Then Exit Function
    If IsManagedScalar(TypeCode) Then
        If TypeSymbol <> 0 Then
            If TypeCode <> SyntaxTokens.KwObject Or TypeSymbol < 1 Then Exit Function
            If Symbols(TypeSymbol - 1).Kind <> SourceParser.ClassNode Then Exit Function
        End If
        Expected = 1
    ElseIf TypeSymbol <> 0 Then
        If Not IsRecordValue(TypeCode, TypeSymbol) Then Exit Function
        If TypeSymbol < 1 Then Exit Function
        If Symbols(TypeSymbol - 1).Kind <> SourceParser.TypeNode Then Exit Function
        Node = Symbols(TypeSymbol - 1).DeclarationNode
        Expected = Layouts(Node - 1).ManagedReferences
        ExpectedCells = Layouts(Node - 1).ElementCells
    ElseIf TypeCode <> SyntaxTokens.KwBoolean And Not ConstantValues.IsNumeric(TypeCode) Then
        Exit Function
    End If
    If Cells <> ExpectedCells Or References <> Expected Then Exit Function
    Do While Index < References
        If Not TryReferenceOffset(Symbols, Layouts, TypeCode, TypeSymbol, Index, Offset) Then Exit Function
        If Offset <= Previous Or Offset >= Cells Then Exit Function
        Previous = Offset
        Index = Index + 1
    Loop
    ValidPublication = True
    Exit Function
Failed:
    ValidPublication = False
End Function
' Reads exact managed-reference offsets from completed finite aggregate layout facts.

' Only executable expression values need spills; declarations retain their ordinary storage roots.
Public Function StatementOf(ByRef Nodes() As SourceParser.SyntaxNode, ByVal Node As Long) As Long
    Dim Parent As Long
    Dim Kind As Long
    Dim Depth As Long
    On Error GoTo Failed
    Do While Node <> 0
        Parent = Nodes(Node - 1).Parent
        If Parent = 0 Then Exit Do
        Kind = Nodes(Parent - 1).Kind
        If Kind = SourceParser.BodyNode Or Kind = SourceParser.ThenNode Or Kind = SourceParser.ElseNode Or Kind = SourceParser.ModuleNode Or Kind = SourceParser.ClassNode Then Exit Do
        If Depth >= 256 Then Exit Function
        Depth = Depth + 1
        Node = Parent
    Loop
    StatementOf = Node
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

Public Function NeedsTextSlot(ByRef Nodes() As SourceParser.SyntaxNode, ByRef Expressions() As ExpressionBinder.BoundExpression, ByVal Node As Long) As Boolean
    Dim Kind As Long
    Dim Parent As Long
    On Error GoTo Failed
    Kind = Nodes(Node - 1).Kind
    If Kind = SourceParser.NameNode Or Kind = SourceParser.MemberNode Or Kind = SourceParser.CallNode Then
        If Expressions(Node - 1).AccessKind = 4 Or Expressions(Node - 1).InstanceReceiver <> 0 Then NeedsTextSlot = True: Exit Function
    End If
    If Expressions(Node - 1).ArrayRank <> 0 Then Exit Function
    If IsRecordValue(Expressions(Node - 1).TypeCode, Expressions(Node - 1).TypeSymbol) And Expressions(Node - 1).ConvertedType <> SyntaxTokens.KwVariant Then Exit Function
    If Not IsManagedScalar(Expressions(Node - 1).TypeCode) And Not IsManagedScalar(Expressions(Node - 1).ConvertedType) Then Exit Function
    Parent = Nodes(Node - 1).Parent
    Do While Parent <> 0
        Kind = Nodes(Parent - 1).Kind
        If Kind <> SourceParser.BinaryNode And Kind <> SourceParser.UnaryNode And Kind <> SourceParser.GroupNode And Kind <> SourceParser.MemberNode Then Exit Do
        If Expressions(Parent - 1).ConstantKnown Then Exit Function
        Parent = Nodes(Parent - 1).Parent
    Loop
    Kind = Nodes(Node - 1).Kind
    NeedsTextSlot = Kind = SourceParser.NameNode Or Kind = SourceParser.MemberNode Or Kind = SourceParser.CallNode Or Kind = SourceParser.ThreadStartNode Or Kind = SourceParser.GroupNode Or Kind = SourceParser.StringNode Or Kind = SourceParser.BinaryNode Or Kind = SourceParser.NumberNode Or Kind = SourceParser.BooleanNode Or Kind = SourceParser.UnaryNode Or Kind = SourceParser.NewObjectNode Or Kind = SourceParser.NothingNode Or Kind = SourceParser.ArrayBoundNode Or Kind = SourceParser.ValuelessNode
    Exit Function
Failed:
    NeedsTextSlot = False
End Function

' Record comparisons evaluate the right operand after retaining a rooted independent left snapshot.
Public Function NeedsRecordSnapshot(ByRef Nodes() As SourceParser.SyntaxNode, ByRef Expressions() As ExpressionBinder.BoundExpression, ByRef Layouts() As AggregateLayout.StorageFact, ByVal Node As Long) As Boolean
    Dim Parent As Long
    On Error GoTo Failed
    If Not IsRecordValue(Expressions(Node - 1).TypeCode, Expressions(Node - 1).TypeSymbol) Or Expressions(Node - 1).ArrayRank <> 0 Then Exit Function
    If Layouts(Node - 1).ManagedReferences = 0 Then Exit Function
    Parent = Nodes(Node - 1).Parent
    If Parent = 0 Then Exit Function
    If Nodes(Parent - 1).Kind <> SourceParser.BinaryNode Then Exit Function
    NeedsRecordSnapshot = Nodes(Parent - 1).Value = SyntaxTokens.SymEqual Or Nodes(Parent - 1).Value = SyntaxTokens.SymNotEqual
    Exit Function
Failed:
    NeedsRecordSnapshot = False
End Function

' Counts only private value temporaries; escaped payloads remain owned by their leases.
Public Function TemporaryReferences(ByRef Nodes() As SourceParser.SyntaxNode, ByRef Expressions() As ExpressionBinder.BoundExpression, ByRef Layouts() As AggregateLayout.StorageFact, ByVal Node As Long, ByVal Owned As Boolean) As Long
    On Error GoTo Failed
    If Owned Or Expressions(Node - 1).ArrayRank <> 0 Then Exit Function
    If Expressions(Node - 1).ArgumentMode = 3 Then
        If IsManagedScalar(Expressions(Node - 1).ConvertedType) Then TemporaryReferences = 1
    ElseIf Expressions(Node - 1).ArgumentMode = 1 Or NeedsRecordSnapshot(Nodes, Expressions, Layouts, Node) Then
        If IsRecordValue(Expressions(Node - 1).TypeCode, Expressions(Node - 1).TypeSymbol) And Expressions(Node - 1).ConvertedType <> SyntaxTokens.KwVariant Then TemporaryReferences = Layouts(Node - 1).ManagedReferences
    End If
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Reference indexes enumerate String cells in field order; numeric cells never become roots.
' Facts must belong to one successfully bound and laid-out immutable source request.
Public Function TryReferenceOffset(ByRef Symbols() As DeclarationBinder.BoundSymbol, ByRef Layouts() As AggregateLayout.StorageFact, ByVal TypeCode As Long, ByVal TypeSymbol As Long, ByVal ReferenceIndex As Long, ByRef Offset As Long) As Boolean
    Dim Field As Long
    Dim Node As Long
    Dim Position As Long
    Dim Depth As Long
    Dim Count As Long
    Dim Selected As Boolean
    On Error GoTo Failed
    If ReferenceIndex < 0 Then Exit Function
    Do
        If IsManagedScalar(TypeCode) Then
            If ReferenceIndex <> 0 Then Exit Function
            Offset = Position
            TryReferenceOffset = True
            Exit Function
        End If
        If TypeSymbol < 1 Or Depth >= 64 Then Exit Function
        If Symbols(TypeSymbol - 1).Kind <> SourceParser.TypeNode Then Exit Function
        Node = Symbols(TypeSymbol - 1).DeclarationNode
        If ReferenceIndex >= Layouts(Node - 1).ManagedReferences Then Exit Function
        Field = Symbols(TypeSymbol - 1).FirstField
        Selected = False
        Do While Field <> 0
            Node = Symbols(Field - 1).DeclarationNode
            Count = Layouts(Node - 1).ManagedReferences
            If ReferenceIndex < Count Then
                Position = Position + Layouts(Node - 1).FieldOffset
                TypeCode = Symbols(Field - 1).TypeCode
                TypeSymbol = Symbols(Field - 1).TypeSymbol
                Selected = True
                Exit Do
            End If
            ReferenceIndex = ReferenceIndex - Count
            Field = Symbols(Field - 1).NextField
        Loop
        If Not Selected Then Exit Function
        Depth = Depth + 1
    Loop
    Exit Function
Failed:
    TryReferenceOffset = False
End Function

' The bytes a value of this type takes in a record that is handed to a library. Its place there is
' rounded up to a multiple of the same number. Zero for a type that cannot be handed over.
Public Function LibraryBytes(ByVal TypeCode As Long) As Long
    If TypeCode = SyntaxTokens.KwByte Then LibraryBytes = 1
    If TypeCode = SyntaxTokens.KwInteger Or TypeCode = SyntaxTokens.KwBoolean Then LibraryBytes = 2
    If TypeCode = SyntaxTokens.KwLong Or TypeCode = SyntaxTokens.KwSingle Then LibraryBytes = 4
    If TypeCode = SyntaxTokens.KwLongLong Or TypeCode = SyntaxTokens.KwDouble Then LibraryBytes = 8
End Function

' The multiple that the place of a record is rounded up to when it is handed to a library: that of
' its widest value. Zero when the record holds something that cannot be handed over (text, an
' object, a Variant, an array), so this also tells whether the record can be handed over at all.
' Budget bounds the work, because a record that holds itself has not been refused yet when the
' binder asks; the caller starts it at LibraryRecordWork.
Private Function LibraryAlignment(ByRef Symbols() As DeclarationBinder.BoundSymbol, ByVal TypeSymbol As Long, ByVal Depth As Long, ByRef Budget As Long) As Long
    Dim Field As Long
    Dim Size As Long
    Dim Widest As Long
    On Error GoTo Failed
    If TypeSymbol < 1 Or Depth >= 64 Then Exit Function
    If Symbols(TypeSymbol - 1).Kind <> SourceParser.TypeNode Then Exit Function
    Field = Symbols(TypeSymbol - 1).FirstField
    Do While Field <> 0
        If Budget < 1 Then Exit Function
        Budget = Budget - 1
        If Symbols(Field - 1).ArrayRank <> 0 Then Exit Function
        If IsRecordValue(Symbols(Field - 1).TypeCode, Symbols(Field - 1).TypeSymbol) Then
            Size = LibraryAlignment(Symbols, Symbols(Field - 1).TypeSymbol, Depth + 1, Budget)
        Else
            Size = LibraryBytes(Symbols(Field - 1).TypeCode)
        End If
        If Size = 0 Then Exit Function
        If Size > Widest Then Widest = Size
        Field = Symbols(Field - 1).NextField
    Loop
    LibraryAlignment = Widest
    Exit Function
Failed:
    LibraryAlignment = 0
End Function

' Walks a record as a library sees it, value by value in the order of its cells. Cell and Offset are
' carried along: Cell counts the values passed, Offset is the byte after the last one, and on return
' Offset is rounded up to the multiple of the record itself. When the value numbered Wanted is met,
' its type and the byte it starts at are kept. A record that cannot be handed over gives False.
Public Function TryLibraryPlace(ByRef Symbols() As DeclarationBinder.BoundSymbol, ByVal TypeSymbol As Long, ByVal Wanted As Long, ByRef Cell As Long, ByRef Offset As Long, ByRef FoundType As Long, ByRef FoundOffset As Long, ByVal Depth As Long) As Boolean
    Dim Field As Long
    Dim Size As Long
    Dim Widest As Long
    Dim Budget As Long
    On Error GoTo Failed
    If TypeSymbol < 1 Or Depth >= 64 Then Exit Function
    Field = Symbols(TypeSymbol - 1).FirstField
    Do While Field <> 0
        If IsRecordValue(Symbols(Field - 1).TypeCode, Symbols(Field - 1).TypeSymbol) Then
            Budget = LibraryRecordWork
            Size = LibraryAlignment(Symbols, Symbols(Field - 1).TypeSymbol, Depth + 1, Budget)
            If Size = 0 Then Exit Function
            Offset = ((Offset + Size - 1) \ Size) * Size
            If Not TryLibraryPlace(Symbols, Symbols(Field - 1).TypeSymbol, Wanted, Cell, Offset, FoundType, FoundOffset, Depth + 1) Then Exit Function
        Else
            Size = LibraryBytes(Symbols(Field - 1).TypeCode)
            If Size = 0 Or Symbols(Field - 1).ArrayRank <> 0 Then Exit Function
            Offset = ((Offset + Size - 1) \ Size) * Size
            If Cell = Wanted Then
                FoundType = Symbols(Field - 1).TypeCode
                FoundOffset = Offset
            End If
            Cell = Cell + 1
            Offset = Offset + Size
        End If
        If Size > Widest Then Widest = Size
        Field = Symbols(Field - 1).NextField
    Loop
    If Widest = 0 Then Exit Function
    Offset = ((Offset + Widest - 1) \ Widest) * Widest
    TryLibraryPlace = True
    Exit Function
Failed:
    TryLibraryPlace = False
End Function

' The bytes a record takes when it is handed to a library, laid out as a 64-bit Visual Basic lays
' out a Type: each value at a multiple of its own size, the whole rounded up to its widest value.
' Cells receives the number of values. Zero when the record cannot be handed over.
Public Function LibraryRecordBytes(ByRef Symbols() As DeclarationBinder.BoundSymbol, ByVal TypeSymbol As Long, ByRef Cells As Long) As Long
    Dim Budget As Long
    Dim Offset As Long
    Dim FoundType As Long
    Dim FoundOffset As Long
    On Error GoTo Failed
    Cells = 0
    Budget = LibraryRecordWork
    If LibraryAlignment(Symbols, TypeSymbol, 0, Budget) = 0 Then Exit Function
    If Not TryLibraryPlace(Symbols, TypeSymbol, -1, Cells, Offset, FoundType, FoundOffset, 0) Then Exit Function
    LibraryRecordBytes = Offset
    Exit Function
Failed:
    LibraryRecordBytes = 0
End Function
