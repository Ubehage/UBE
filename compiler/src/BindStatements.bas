Attribute VB_Name = "BindStatements"
' P7 (Target-Design 6.11): binds the statements of one procedure (BindCore
' holds the state). Select Case, With, For, For Each, the file statements and
' Print # keep their own kinds; each condition is converted to Boolean, each
' Case item to the tested value's type unless that is Variant (C1).
'
' VB6's rules, measured (probe compiler\vb6-measurements\probes\binding):
' - A label a GoTo, GoSub, On ... GoTo, Resume or On Error GoTo names must be
'   a label or line number of the same procedure ("Label not defined").
' - A For's counter must be a number or a Variant (a String or a record is
'   "Type mismatch"); a field or an array element may be one. A counter that
'   an enclosing For uses already is "For control variable already in use", a
'   Next that names another counter "Invalid Next control variable
'   reference".
' - Exit For outside a For, Exit Do outside a Do, and Exit Sub, Function or
'   Property in another kind of procedure are refused, each with its message.
'   Return without GoSub fails only when the program runs.
' - With takes a record, an object or a Variant ("With object must be
'   user-defined type, Object, or Variant"); .name outside With is "Invalid or
'   unqualified reference". Select Case and If refuse a record ("Type
'   mismatch").
'
' Shared source: this module keeps to the profile of Target-Design 5.7.
Option Explicit

' Binds a Block node: its statements in order.
Public Function BindBlock(State As BindState, ByVal Syntax As Long) As Long
    Dim Node As SyntaxNode
    Dim Statements() As Long
    Dim Count As Long
    Dim Index As Long
    Dim Bound As Long
    If Syntax = NoNode Then
        BindBlock = NewNode(State, BoundBlock, NoType, Syntax, NoBound, 0, NoBound)
        Exit Function
    End If
    SyntaxTree.GetNode State.File, Syntax, Node
    If Node.ChildCount > 0 Then ReDim Statements(0 To Node.ChildCount - 1) Else ReDim Statements(0 To 0)
    For Index = 0 To Node.ChildCount - 1
        Bound = BindStatement(State, ChildAt(State, Node, Index))
        If Bound <> NoBound Then
            Statements(Count) = Bound
            Count = Count + 1
        End If
    Next
    BindBlock = NewNode(State, BoundBlock, NoType, Syntax, BoundTree.AddBoundList(State.Tree, Statements, Count), Count, NoBound)
End Function

' Binds one statement; NoBound for a statement that does nothing when it runs
' (Dim, Const) or that failed.
Private Function BindStatement(State As BindState, ByVal Syntax As Long) As Long
    Dim Node As SyntaxNode
    BindStatement = NoBound
    If Syntax = NoNode Then Exit Function
    SyntaxTree.GetNode State.File, Syntax, Node
    Select Case Node.Kind
    Case NodeAssignment
        BindStatement = BindExpressions.BindAssignment(State, Syntax, Node)
    Case NodeCallStatement
        BindStatement = BindExpressions.BindCallStatement(State, Syntax, Node)
    Case NodeIf
        BindStatement = BindIf(State, Syntax, Node)
    Case NodeSelect
        BindStatement = BindSelect(State, Syntax, Node)
    Case NodeFor
        BindStatement = BindFor(State, Syntax, Node)
    Case NodeForEach
        BindStatement = BindForEach(State, Syntax, Node)
    Case NodeDo
        BindStatement = BindDo(State, Syntax, Node)
    Case NodeWhile
        BindStatement = BindWhile(State, Syntax, Node)
    Case NodeWith
        BindStatement = BindWith(State, Syntax, Node)
    Case NodeSyncLock
        BindStatement = BindSyncLock(State, Syntax, Node)
    Case NodeGoTo, NodeGoSub
        BindStatement = BindJump(State, Syntax, Node)
    Case NodeOnGoTo
        BindStatement = BindOnGoTo(State, Syntax, Node)
    Case NodeReturn
        BindStatement = NewNode(State, BoundReturn, NoType, Syntax, NoBound, NoBound, NoBound)
    Case NodeStop
        BindStatement = NewNode(State, BoundStop, NoType, Syntax, NoBound, NoBound, NoBound)
    Case NodeEnd
        BindStatement = NewNode(State, BoundEnd, NoType, Syntax, NoBound, NoBound, NoBound)
    Case NodeExit
        BindStatement = BindExit(State, Syntax, Node)
    Case NodeLabel
        BindStatement = NewNode(State, BoundLabel, NoType, Syntax, LabelOf(State, Syntax, False), NoBound, NoBound)
    Case NodeOnError
        BindStatement = BindOnError(State, Syntax, Node)
    Case NodeResume
        BindStatement = BindResume(State, Syntax, Node)
    Case NodeErrorStatement
        BindStatement = NewNode(State, BoundErrorStatement, NoType, Syntax, LongValue(State, ChildAt(State, Node, 0)), NoBound, NoBound)
    Case NodeReDim
        BindStatement = BindReDim(State, Syntax, Node)
    Case NodeErase
        BindStatement = BindErase(State, Syntax, Node)
    Case NodeRaiseEvent
        BindStatement = NewNode(State, BoundCallStatement, NoType, Syntax, NotBuilt(State, Syntax, "RaiseEvent", NoBound, 0), NoBound, NoBound)
    Case NodeCallNew
        BindStatement = NewNode(State, BoundCallStatement, NoType, Syntax, NotBuilt(State, Syntax, "CallNew", NoBound, 0), NoBound, NoBound)
    Case NodeOpen, NodeClose, NodePrintFile, NodeInputFile, NodeLineInput, NodeGetPut, NodeSeek, NodeLock, NodeWidth, NodeRename
        BindStatement = BindForm(State, Syntax, Node)
    Case NodeAsmBlock
        BindStatement = NewNode(State, BoundAsm, NoType, Syntax, NoBound, NoBound, NoBound)
    End Select
End Function

' ---------------------------------------------------------------------------
' Blocks that open and close
' ---------------------------------------------------------------------------

' Marks a statement as open around the ones inside it.
Private Sub OpenStatement(State As BindState, ByVal Kind As Long, ByVal Counter As Long, ByVal WithObject As Long)
    If State.OpenCount > UBound(State.OpenKinds) Then
        ReDim Preserve State.OpenKinds(0 To 2 * State.OpenCount - 1)
        ReDim Preserve State.OpenCounters(0 To 2 * State.OpenCount - 1)
        ReDim Preserve State.OpenWith(0 To 2 * State.OpenCount - 1)
    End If
    State.OpenKinds(State.OpenCount) = Kind
    State.OpenCounters(State.OpenCount) = Counter
    State.OpenWith(State.OpenCount) = WithObject
    State.OpenCount = State.OpenCount + 1
End Sub

Private Sub CloseStatement(State As BindState)
    State.OpenCount = State.OpenCount - 1
End Sub

' A block bound while a statement of Kind is open.
Private Function BlockInside(State As BindState, ByVal Syntax As Long, ByVal Kind As Long, ByVal Counter As Long, ByVal WithObject As Long) As Long
    OpenStatement State, Kind, Counter, WithObject
    BlockInside = BindBlock(State, Syntax)
    CloseStatement State
End Function

' A condition: the value converted to Boolean.
Private Function Condition(State As BindState, ByVal Syntax As Long) As Long
    If Syntax = NoNode Then
        Condition = NoBound
    Else
        Condition = ConvertValue(State, BindValue(State, Syntax), TypeBoolean, Syntax)
    End If
End Function

' A value converted to Long.
Private Function LongValue(State As BindState, ByVal Syntax As Long) As Long
    LongValue = ConvertValue(State, BindValue(State, Syntax), TypeLong, Syntax)
End Function

' If, with its ElseIf and Else parts: an If node per condition, the next as
' its third operand.
Private Function BindIf(State As BindState, ByVal Syntax As Long, Node As SyntaxNode) As Long
    Dim Conditions() As Long
    Dim Blocks() As Long
    Dim Parts() As Long
    Dim Count As Long
    Dim Index As Long
    Dim Child As Long
    Dim Part As SyntaxNode
    Dim Otherwise As Long
    ReDim Conditions(0 To Node.ChildCount)
    ReDim Blocks(0 To Node.ChildCount)
    ReDim Parts(0 To Node.ChildCount)
    Conditions(0) = Condition(State, ChildAt(State, Node, 0))
    Blocks(0) = BindBlock(State, ChildAt(State, Node, 1))
    Parts(0) = Syntax
    Count = 1
    Otherwise = NoBound
    For Index = 2 To Node.ChildCount - 1
        Child = ChildAt(State, Node, Index)
        If Child <> NoNode Then
            SyntaxTree.GetNode State.File, Child, Part
            If Part.Kind = NodeElseIf Then
                Conditions(Count) = Condition(State, ChildAt(State, Part, 0))
                Blocks(Count) = BindBlock(State, ChildAt(State, Part, 1))
                Parts(Count) = Child
                Count = Count + 1
            ElseIf Part.Kind = NodeElse Then
                Otherwise = BindBlock(State, ChildAt(State, Part, 0))
            End If
        End If
    Next
    For Index = Count - 1 To 0 Step -1
        Otherwise = NewNode(State, BoundIf, NoType, Parts(Index), Conditions(Index), Blocks(Index), Otherwise)
    Next
    BindIf = Otherwise
End Function

' Select Case: the tested value, and each Case's tests converted to its type.
Private Function BindSelect(State As BindState, ByVal Syntax As Long, Node As SyntaxNode) As Long
    Dim Tested As Long
    Dim TypeId As Long
    Dim Cases() As Long
    Dim Count As Long
    Dim Index As Long
    Dim Child As Long
    Dim Item As SyntaxNode
    Dim Checked As Boolean
    Tested = BindValue(State, ChildAt(State, Node, 0))
    TypeId = NodeType(State, Tested)
    Checked = Not (IsErrorType(TypeId) Or IsVariantType(TypeId))
    If IsRecordType(TypeId) Or IsArrayType(TypeId) Then
        Report State, CodeTypeMismatch, ChildAt(State, Node, 0), ""
        Checked = False
    ElseIf IsObjectType(TypeId) Or IsBlockType(TypeId) Then
        Tested = NotBuilt(State, ChildAt(State, Node, 0), "Select Case on objects", NoBound, 0)
        Checked = False
    End If
    ReDim Cases(0 To Node.ChildCount)
    For Index = 1 To Node.ChildCount - 1
        Child = ChildAt(State, Node, Index)
        If Child <> NoNode Then
            SyntaxTree.GetNode State.File, Child, Item
            If Item.Kind = NodeCase Then
                Cases(Count) = BindCase(State, Child, Item, TypeId, Checked)
                Count = Count + 1
            End If
        End If
    Next
    BindSelect = NewNode(State, BoundSelect, TypeId, Syntax, Tested, BoundTree.AddBoundList(State.Tree, Cases, Count), Count)
End Function

' A Case: its tests (the last child is the block).
Private Function BindCase(State As BindState, ByVal Syntax As Long, Node As SyntaxNode, ByVal TypeId As Long, ByVal Checked As Boolean) As Long
    Dim Tests() As Long
    Dim Count As Long
    Dim Index As Long
    Dim Child As Long
    Dim Test As SyntaxNode
    Dim Low As Long
    Dim High As Long
    Dim Block As Long
    ReDim Tests(0 To Node.ChildCount)
    For Index = 0 To Node.ChildCount - 2
        Child = ChildAt(State, Node, Index)
        If Child <> NoNode Then
            SyntaxTree.GetNode State.File, Child, Test
            If Test.Kind = NodeCaseTest Then
                Low = CaseValue(State, ChildAt(State, Test, 0), TypeId, Checked)
                High = NoBound
                If (Test.Flags And 15) = CaseRange Then High = CaseValue(State, ChildAt(State, Test, 1), TypeId, Checked)
                Tests(Count) = NewNode(State, BoundCaseTest, NoType, Child, Low, High, NoBound)
                State.Tree.Nodes(Tests(Count)).Rule = Test.Flags
                Count = Count + 1
            End If
        End If
    Next
    Block = BindBlock(State, ChildAt(State, Node, Node.ChildCount - 1))
    BindCase = NewNode(State, BoundCase, NoType, Syntax, BoundTree.AddBoundList(State.Tree, Tests, Count), Count, Block)
    State.Tree.Nodes(BindCase).Rule = Node.Flags And CaseElse
End Function

Private Function CaseValue(State As BindState, ByVal Syntax As Long, ByVal TypeId As Long, ByVal Checked As Boolean) As Long
    CaseValue = BindValue(State, Syntax)
    If Checked Then CaseValue = ConvertValue(State, CaseValue, TypeId, Syntax)
End Function

' For counter = start To end [Step step] ... Next.
Private Function BindFor(State As BindState, ByVal Syntax As Long, Node As SyntaxNode) As Long
    Dim Counter As Long
    Dim CounterSymbol As Long
    Dim TypeId As Long
    Dim Parts(0 To 2) As Long
    Dim Index As Long
    Dim Block As Long
    Dim Fits As Boolean
    Counter = BindValue(State, ChildAt(State, Node, 0))
    TypeId = NodeType(State, Counter)
    CounterSymbol = NoSymbol
    If State.Tree.Nodes(Counter).Kind = BoundVariable Then CounterSymbol = State.Tree.Nodes(Counter).First
    Fits = True
    If Not IsErrorType(TypeId) Then
        If Not IsPlace(State, Counter) Then
            Report State, CodeVariableRequired, ChildAt(State, Node, 0), ""
            Fits = False
        Else
            Select Case TypeTable.ValueKindOf(TypeId)
            Case KindNone, KindString, KindObject
                Report State, CodeTypeMismatch, ChildAt(State, Node, 0), ""
                Fits = False
            End Select
        End If
        If Fits And CounterSymbol <> NoSymbol Then
            For Index = 0 To State.OpenCount - 1
                If State.OpenKinds(Index) = NodeFor And State.OpenCounters(Index) = CounterSymbol Then
                    Report State, CodeForVariableInUse, ChildAt(State, Node, 0), ""
                    Exit For
                End If
            Next
        End If
    Else
        Fits = False
    End If
    For Index = 0 To 2
        Parts(Index) = NoBound
        If ChildAt(State, Node, Index + 1) <> NoNode Then
            Parts(Index) = BindValue(State, ChildAt(State, Node, Index + 1))
            If Fits Then Parts(Index) = ConvertValue(State, Parts(Index), TypeId, ChildAt(State, Node, Index + 1))
        End If
    Next
    Block = BlockInside(State, ChildAt(State, Node, 4), NodeFor, CounterSymbol, NoBound)
    CheckNext State, ChildAt(State, Node, 5), CounterSymbol
    BindFor = NewNode(State, BoundFor, NoType, Syntax, Counter, BoundTree.AddBoundList(State.Tree, Parts, 3), Block)
End Function

' The counters a Next names: the first must be this For's, each further one
' that of the next enclosing For.
Private Sub CheckNext(State As BindState, ByVal Syntax As Long, ByVal CounterSymbol As Long)
    Dim Node As SyntaxNode
    Dim Index As Long
    Dim Wanted As Long
    Dim Outer As Long
    Dim Named As Long
    Dim Value As Long
    If Syntax = NoNode Then Exit Sub
    SyntaxTree.GetNode State.File, Syntax, Node
    Outer = State.OpenCount
    Wanted = CounterSymbol
    For Index = 0 To Node.ChildCount - 1
        If Index > 0 Then
            ' The next enclosing For.
            Wanted = NoSymbol
            Do While Outer > 0
                Outer = Outer - 1
                If State.OpenKinds(Outer) = NodeFor Then
                    Wanted = State.OpenCounters(Outer)
                    Exit Do
                End If
            Loop
        End If
        Value = BindValue(State, ChildAt(State, Node, Index))
        Named = NoSymbol
        If State.Tree.Nodes(Value).Kind = BoundVariable Then Named = State.Tree.Nodes(Value).First
        If Named <> NoSymbol And Wanted <> NoSymbol And Named <> Wanted Then
            Report State, CodeInvalidNextVariable, ChildAt(State, Node, Index), ""
            Exit Sub
        End If
    Next
End Sub

' For Each element In collection ... Next.
Private Function BindForEach(State As BindState, ByVal Syntax As Long, Node As SyntaxNode) As Long
    Dim Element As Long
    Dim Source As Long
    Dim Block As Long
    Element = BindValue(State, ChildAt(State, Node, 0))
    Source = BindValue(State, ChildAt(State, Node, 1))
    Block = BlockInside(State, ChildAt(State, Node, 2), NodeForEach, NoSymbol, NoBound)
    CheckNext State, ChildAt(State, Node, 3), NoSymbol
    BindForEach = NewNode(State, BoundForEach, NoType, Syntax, Element, Source, Block)
End Function

Private Function BindDo(State As BindState, ByVal Syntax As Long, Node As SyntaxNode) As Long
    Dim Before As Long
    Dim After As Long
    Dim Block As Long
    Before = Condition(State, ChildAt(State, Node, 0))
    Block = BlockInside(State, ChildAt(State, Node, 1), NodeDo, NoSymbol, NoBound)
    After = Condition(State, ChildAt(State, Node, 2))
    BindDo = NewNode(State, BoundDo, NoType, Syntax, Before, Block, After)
    State.Tree.Nodes(BindDo).Rule = Node.Flags
End Function

Private Function BindWhile(State As BindState, ByVal Syntax As Long, Node As SyntaxNode) As Long
    Dim Test As Long
    Dim Block As Long
    Test = Condition(State, ChildAt(State, Node, 0))
    Block = BlockInside(State, ChildAt(State, Node, 1), NodeWhile, NoSymbol, NoBound)
    BindWhile = NewNode(State, BoundWhile, NoType, Syntax, Test, Block, NoBound)
End Function

' With object: a record, an object or a Variant.
Private Function BindWith(State As BindState, ByVal Syntax As Long, Node As SyntaxNode) As Long
    Dim Target As Long
    Dim TypeId As Long
    Dim Block As Long
    Target = BindValue(State, ChildAt(State, Node, 0))
    TypeId = NodeType(State, Target)
    If Not (IsErrorType(TypeId) Or IsRecordType(TypeId) Or IsObjectType(TypeId) Or IsVariantType(TypeId) Or IsBlockType(TypeId)) Then
        Report State, CodeInvalidWith, ChildAt(State, Node, 0), ""
        Target = ErrorValue(State, ChildAt(State, Node, 0))
    End If
    Block = BlockInside(State, ChildAt(State, Node, 1), NodeWith, NoSymbol, Target)
    BindWith = NewNode(State, BoundWith, NoType, Syntax, Target, Block, NoBound)
End Function

Private Function BindSyncLock(State As BindState, ByVal Syntax As Long, Node As SyntaxNode) As Long
    Dim Target As Long
    Dim Block As Long
    Target = BindValue(State, ChildAt(State, Node, 0))
    Block = BlockInside(State, ChildAt(State, Node, 1), NodeSyncLock, NoSymbol, NoBound)
    BindSyncLock = NewNode(State, BoundSyncLock, NoType, Syntax, Target, Block, NoBound)
End Function

' ---------------------------------------------------------------------------
' Jumps and errors
' ---------------------------------------------------------------------------

' The label a Label node names (a declaring Label node, or one in a jump), in
' the procedure; NoSymbol, and "Label not defined" when Reported, when it
' has none.
Private Function LabelOf(State As BindState, ByVal Syntax As Long, ByVal Reported As Boolean) As Long
    Dim Node As SyntaxNode
    Dim Found As LookupResult
    LabelOf = NoSymbol
    If Syntax = NoNode Then Exit Function
    SyntaxTree.GetNode State.File, Syntax, Node
    If Node.Kind <> NodeLabel Then Exit Function
    LookUpName State, Node.FirstToken, SpaceLabel, Found
    If Found.Symbol <> NoSymbol Then
        If NameLookup.ProcedureOf(Found.Symbol) = State.Procedure Then
            LabelOf = Found.Symbol
            Exit Function
        End If
    End If
    If Reported Then Report State, CodeLabelNotDefined, Syntax, ""
End Function

Private Function BindJump(State As BindState, ByVal Syntax As Long, Node As SyntaxNode) As Long
    Dim Kind As Long
    If Node.Kind = NodeGoTo Then Kind = BoundGoTo Else Kind = BoundGoSub
    BindJump = NewNode(State, Kind, NoType, Syntax, LabelOf(State, ChildAt(State, Node, 0), True), NoBound, NoBound)
End Function

Private Function BindOnGoTo(State As BindState, ByVal Syntax As Long, Node As SyntaxNode) As Long
    Dim Value As Long
    Dim Labels() As Long
    Dim Count As Long
    Dim Index As Long
    Value = LongValue(State, ChildAt(State, Node, 0))
    ReDim Labels(0 To Node.ChildCount)
    For Index = 1 To Node.ChildCount - 1
        Labels(Count) = LabelOf(State, ChildAt(State, Node, Index), True)
        Count = Count + 1
    Next
    BindOnGoTo = NewNode(State, BoundOnGoTo, NoType, Syntax, Value, BoundTree.AddBoundList(State.Tree, Labels, Count), Count)
    State.Tree.Nodes(BindOnGoTo).Rule = Node.Flags
End Function

' The number written in place of a label (On Error GoTo 0, GoTo -1, Resume
' 0): 0 or -1, or 1 when a label is written.
Private Function JumpNumber(State As BindState, ByVal Syntax As Long) As Long
    Dim Node As SyntaxNode
    Dim Token As SourceToken
    JumpNumber = 1
    If Syntax = NoNode Then Exit Function
    SyntaxTree.GetNode State.File, Syntax, Node
    If Node.Kind <> NodeLabel Then Exit Function
    SourceScan.GetToken State.File, Node.FirstToken, Token
    If Token.Kind = TokenMinus Then
        JumpNumber = -1
    ElseIf Token.Kind = TokenNumber Then
        If TokenText(State, Node.FirstToken) = "0" Then JumpNumber = 0
    End If
End Function

Private Function BindOnError(State As BindState, ByVal Syntax As Long, Node As SyntaxNode) As Long
    Dim Target As Long
    Dim Number As Long
    Target = NoSymbol
    Number = 0
    If (Node.Flags And OnErrorGoTo) <> 0 Then
        Number = JumpNumber(State, ChildAt(State, Node, 0))
        If Number = 1 Then Target = LabelOf(State, ChildAt(State, Node, 0), True)
    End If
    BindOnError = NewNode(State, BoundOnError, NoType, Syntax, Target, Number, NoBound)
    State.Tree.Nodes(BindOnError).Rule = Node.Flags
End Function

Private Function BindResume(State As BindState, ByVal Syntax As Long, Node As SyntaxNode) As Long
    Dim Target As Long
    Target = NoSymbol
    If ChildAt(State, Node, 0) <> NoNode Then
        If JumpNumber(State, ChildAt(State, Node, 0)) = 1 Then Target = LabelOf(State, ChildAt(State, Node, 0), True)
    End If
    BindResume = NewNode(State, BoundResume, NoType, Syntax, Target, NoBound, NoBound)
    State.Tree.Nodes(BindResume).Rule = Node.Flags
End Function

' Exit: refused outside the statement or the kind of procedure it names.
Private Function BindExit(State As BindState, ByVal Syntax As Long, Node As SyntaxNode) As Long
    Dim Allowed As Boolean
    Dim What As String
    Select Case Node.Flags
    Case KeywordFor
        Allowed = IsOpen(State, NodeFor) Or IsOpen(State, NodeForEach)
        What = "Exit For not within For...Next"
    Case KeywordDo
        Allowed = IsOpen(State, NodeDo)
        What = "Exit Do not within Do...Loop"
    Case KeywordLoop
        Allowed = IsOpen(State, NodeFor) Or IsOpen(State, NodeForEach) Or IsOpen(State, NodeDo) Or IsOpen(State, NodeWhile)
        What = "Exit Loop not within a loop"
    Case KeywordSub
        Allowed = (Symbols.SymbolKindOf(State.Procedure) = SymbolProcedure And State.ProcedureKind = ProcedureSub)
        What = "Exit Sub not allowed in Function or Property"
    Case KeywordFunction
        Allowed = (Symbols.SymbolKindOf(State.Procedure) = SymbolProcedure And State.ProcedureKind = ProcedureFunction)
        What = "Exit Function not allowed in Sub or Property"
    Case KeywordProperty
        Allowed = (Symbols.SymbolKindOf(State.Procedure) = SymbolProperty)
        What = "Exit Property not allowed in Function or Sub"
    Case KeywordOperator
        Allowed = (Symbols.SymbolKindOf(State.Procedure) = SymbolOperator)
        What = "Exit Operator not allowed outside an Operator"
    Case KeywordConvert
        Allowed = (Symbols.SymbolKindOf(State.Procedure) = SymbolConvert)
        What = "Exit Convert not allowed outside a Convert"
    Case Else
        Allowed = True
    End Select
    If Not Allowed Then Report State, CodeExitNotAllowed, Syntax, What
    BindExit = NewNode(State, BoundExit, NoType, Syntax, NoBound, NoBound, NoBound)
    State.Tree.Nodes(BindExit).Rule = Node.Flags
End Function

' Tells whether a statement of a kind is open around the one being bound.
Private Function IsOpen(State As BindState, ByVal Kind As Long) As Boolean
    Dim Index As Long
    For Index = 0 To State.OpenCount - 1
        If State.OpenKinds(Index) = Kind Then
            IsOpen = True
            Exit Function
        End If
    Next
End Function

' ---------------------------------------------------------------------------
' Arrays and the library's statement forms
' ---------------------------------------------------------------------------

' ReDim [Preserve] array(bounds) [As type], ...
Private Function BindReDim(State As BindState, ByVal Syntax As Long, Node As SyntaxNode) As Long
    Dim Items() As Long
    Dim Count As Long
    Dim Index As Long
    Dim Child As Long
    Dim Item As SyntaxNode
    ReDim Items(0 To Node.ChildCount)
    For Index = 0 To Node.ChildCount - 1
        Child = ChildAt(State, Node, Index)
        If Child <> NoNode Then
            SyntaxTree.GetNode State.File, Child, Item
            If Item.Kind = NodeReDimItem Then
                Items(Count) = BindReDimItem(State, Child, Item)
                Count = Count + 1
            End If
        End If
    Next
    BindReDim = NewNode(State, BoundReDim, NoType, Syntax, BoundTree.AddBoundList(State.Tree, Items, Count), Count, NoBound)
    State.Tree.Nodes(BindReDim).Rule = Node.Flags
End Function

Private Function BindReDimItem(State As BindState, ByVal Syntax As Long, Node As SyntaxNode) As Long
    Dim Target As Long
    Dim TypeId As Long
    Dim Bounds As SyntaxNode
    Dim Pair As SyntaxNode
    Dim Values() As Long
    Dim Count As Long
    Dim Index As Long
    Dim Child As Long
    Target = BindValue(State, ChildAt(State, Node, 0))
    TypeId = NodeType(State, Target)
    If Not (IsErrorType(TypeId) Or IsVariantType(TypeId)) Then
        If TypeTable.TypeKindOf(TypeId) <> TypeNative Or TypeTable.TypeLibraryOf(TypeId) <> LibraryArray Then
            Report State, CodeExpectedArray, ChildAt(State, Node, 0), ""
        End If
    End If
    ReDim Values(0 To 1)
    If ChildAt(State, Node, 1) <> NoNode Then
        SyntaxTree.GetNode State.File, ChildAt(State, Node, 1), Bounds
        ReDim Values(0 To 2 * Bounds.ChildCount + 1)
        For Index = 0 To Bounds.ChildCount - 1
            Child = ChildAt(State, Bounds, Index)
            Values(2 * Count) = NoBound
            Values(2 * Count + 1) = NoBound
            If Child <> NoNode Then
                SyntaxTree.GetNode State.File, Child, Pair
                If ChildAt(State, Pair, 0) <> NoNode Then Values(2 * Count) = LongValue(State, ChildAt(State, Pair, 0))
                If ChildAt(State, Pair, 1) <> NoNode Then Values(2 * Count + 1) = LongValue(State, ChildAt(State, Pair, 1))
            End If
            Count = Count + 1
        Next
    End If
    BindReDimItem = NewNode(State, BoundReDimItem, NoType, Syntax, Target, BoundTree.AddBoundList(State.Tree, Values, 2 * Count), Count)
End Function

Private Function BindErase(State As BindState, ByVal Syntax As Long, Node As SyntaxNode) As Long
    Dim Targets() As Long
    Dim Count As Long
    Dim Index As Long
    ReDim Targets(0 To Node.ChildCount)
    For Index = 0 To Node.ChildCount - 1
        If ChildAt(State, Node, Index) <> NoNode Then
            Targets(Count) = BindValue(State, ChildAt(State, Node, Index))
            Count = Count + 1
        End If
    Next
    BindErase = NewNode(State, BoundErase, NoType, Syntax, BoundTree.AddBoundList(State.Tree, Targets, Count), Count, NoBound)
End Function

' A statement of the library that keeps its form, and the parts of a Print
' list: each part a value, a nested form, or NoBound (a word of Open, a part
' not written).
Private Function BindForm(State As BindState, ByVal Syntax As Long, Node As SyntaxNode) As Long
    Dim Parts() As Long
    Dim Index As Long
    Dim Child As Long
    Dim Part As SyntaxNode
    ReDim Parts(0 To Node.ChildCount)
    For Index = 0 To Node.ChildCount - 1
        Child = ChildAt(State, Node, Index)
        Parts(Index) = NoBound
        If Child <> NoNode Then
            SyntaxTree.GetNode State.File, Child, Part
            Select Case Part.Kind
            Case NodeOutputList, NodeOutputItem, NodeSpc, NodeTab
                Parts(Index) = BindForm(State, Child, Part)
            Case NodeTypeName, NodeError
            Case Else
                If Not (Node.Kind = NodeOpen And Index >= 1 And Index <= 3) Then Parts(Index) = BindValue(State, Child)
            End Select
        End If
    Next
    BindForm = NewNode(State, BoundStatementForm, NoType, Syntax, BoundTree.AddBoundList(State.Tree, Parts, Node.ChildCount), Node.ChildCount, NoBound)
    State.Tree.Nodes(BindForm).Rule = Node.Kind
End Function
