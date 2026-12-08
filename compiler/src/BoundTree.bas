Attribute VB_Name = "BoundTree"
' The bound trees of the build (Target-Design 6.11): P7 makes one per
' procedure, one work item per procedure, from its syntax tree and the frozen
' tables of P6. Every name points to a symbol; every value has a TypeId; every
' implicit conversion is an explicit Convert node with its rule; every
' operator names its rule; a(1) is resolved to an element or a call; the
' statements that keep their own kinds keep them.
'
' A tree is an array of 32-byte nodes (Kind, Flags, Type, Syntax, three
' operands, Constant, Rule), a Long array of lists (a block's statements, a
' call's arguments) and the constant values its nodes hold. A node's children
' are made before it, so a child's index is below its parent's; the root (the
' body's Block) comes last. What each kind's operands and rule are is written
' at the kind; an operand that is absent is NoBound.
'
' A work item writes only its own procedure's slot; afterwards the trees are
' only read.
'
' Shared source: this module keeps to the profile of Target-Design 5.7.
Option Explicit

' An absent operand or list entry.
Public Const NoBound As Long = -1

Public Enum BoundKind
    ' Values. Each has a Type.
    ' A constant: Constant is its value; First the Const or Enum member it
    ' names, or NoSymbol for a literal.
    BoundConstant = 1
    ' A variable or a parameter: First is its symbol.
    BoundVariable = 2
    ' A Function's, Property Get's, Operator's or Convert's own result, inside
    ' it: First is the procedure.
    BoundResult = 3
    ' A field of a record: First the record, Second the field's symbol.
    BoundField = 4
    ' An element of an array: First the array, Second the list of indexes
    ' (each converted to Long), Third their count.
    BoundElement = 5
    ' A call of a procedure, a Property or a Declare: First the procedure,
    ' Second the list of arguments in the order of its parameters, Third
    ' their count. An argument is the value passed (converted to a ByVal
    ' parameter's type), the place passed ByRef, a Temporary, a Missing or a
    ' ParamArray.
    BoundCall = 6
    ' An implicit conversion: First the value; Rule the ConversionMethod.
    BoundConvert = 7
    ' An operator: First and Second the operands (converted as the rule says);
    ' Rule the OperatorId + 256 * the OperatorMethod.
    BoundBinary = 8
    ' Not, the minus sign: First the operand; Rule as BoundBinary.
    BoundUnary = 9
    ' WasError (spec 3.4): reads and clears the thread's error flag.
    BoundWasError = 10
    ' The object of the With statement that holds it: First the With's object.
    BoundWithObject = 11
    ' A value passed ByRef that is no place: a copy made for the call. First
    ' the value, converted to the parameter's type.
    BoundTemporary = 12
    ' An Optional parameter left out: First the parameter.
    BoundMissing = 13
    ' The arguments a ParamArray parameter takes: First the list, Second the
    ' count, each converted to Variant.
    BoundParamArray = 14
    ' A part of the language the binder does not handle yet, or a name of
    ' VB6's library that the library does not have yet (Vb6LibraryNames). Its
    ' Type is the error type, so nothing more is checked; First the list of its
    ' arguments' values, Second their count.
    BoundNotBuilt = 15
    ' Statements.
    ' First the list of statements, Second their count.
    BoundBlock = 20
    ' Rule: AssignLet, AssignSet, AssignLSet or AssignRSet. First the place,
    ' Second the value (converted to the place's type).
    BoundAssign = 21
    ' First the call (a BoundCall or a BoundNotBuilt).
    BoundCallStatement = 22
    ' First the condition (converted to Boolean), Second the block, Third what
    ' runs otherwise: an If for an ElseIf, a Block for an Else, or NoBound.
    BoundIf = 23
    ' Select Case. Type: T, the tested value's type. First the tested value,
    ' Second the list of Case nodes, Third their count.
    BoundSelect = 24
    ' Rule: CaseElse or 0. First the list of tests, Second their count, Third
    ' the block.
    BoundCase = 25
    ' Rule: the syntax's flags (CaseValue, CaseRange, CaseCompare + operator *
    ' 16). First the value, Second the upper value of a range, or NoBound; each
    ' converted to T unless T is Variant (C1).
    BoundCaseTest = 26
    ' First the counter, Second the list of start, end and step (NoBound when
    ' not written), each converted to the counter's type; Third the block.
    BoundFor = 27
    ' First the element, Second the collection, Third the block.
    BoundForEach = 28
    ' Rule: the syntax's Do flags. First the condition after Do, Second the
    ' block, Third the condition after Loop; a condition NoBound when not
    ' written.
    BoundDo = 29
    ' First the condition, Second the block.
    BoundWhile = 30
    ' First the object, Second the block.
    BoundWith = 31
    ' First the object, Second the block.
    BoundSyncLock = 32
    ' First the label's symbol.
    BoundGoTo = 33
    BoundGoSub = 34
    ' Rule: OnGoSub or 0. First the value (converted to Long), Second the list
    ' of labels' symbols, Third their count.
    BoundOnGoTo = 35
    BoundReturn = 36
    ' Rule: the keyword number of the word after Exit.
    BoundExit = 37
    BoundStop = 38
    BoundEnd = 39
    ' First the label's symbol.
    BoundLabel = 40
    ' Rule: the syntax's flags. First the label's symbol, or NoSymbol; Second
    ' the number after GoTo (0 or -1) when no label is named.
    BoundOnError = 41
    ' Rule: ResumeNext or 0. First the label's symbol, or NoSymbol.
    BoundResume = 42
    ' Error n: First the number (converted to Long).
    BoundErrorStatement = 43
    ' Rule: ReDimPreserve or 0. First the list of ReDimItem nodes, Second their
    ' count.
    BoundReDim = 44
    ' First the array, Second the list of bounds (lower, upper; a lower NoBound
    ' when not written), each converted to Long; Third the count of
    ' dimensions.
    BoundReDimItem = 45
    ' First the list of the arrays, Second their count.
    BoundErase = 46
    ' A statement of the library that keeps its own form (Open, Close, Print #,
    ' Write #, Input #, Line Input #, Get, Put, Seek, Lock, Unlock, Width, Name)
    ' and the parts of a Print list. Rule: the syntax's kind; First the list of
    ' its parts in the syntax's order (a value, a nested form, or NoBound),
    ' Second their count.
    BoundStatementForm = 47
    ' An Asm block, kept as written.
    BoundAsm = 48
End Enum

' Node flags.
' The operation is worked out in 64 bits (OperatorAnswer.Wide64).
Public Const BoundWide64 As Long = 1
' The value is a place that can be assigned and passed ByRef.
Public Const BoundIsPlace As Long = 2

Public Type BoundNode
    Kind As Integer
    Flags As Integer
    TypeId As Long
    Syntax As Long                  ' the syntax node it was made from
    First As Long
    Second As Long
    Third As Long
    Constant As Long                ' an index in the tree's values, or NoBound
    Rule As Long
End Type

' One procedure's tree.
Public Type BoundProcedure
    Procedure As Long               ' its symbol
    Nodes() As BoundNode
    NodeCount As Long
    Lists() As Long
    ListCount As Long
    Values() As ConstantValue
    ValueCount As Long
    Root As Long                    ' the body's Block, or NoBound
    ' The parts not built yet it uses (BoundNotBuilt): the count and the first.
    NotBuiltCount As Long
    NotBuiltWhat As String
    NotBuiltStart As Long
End Type

Private Trees() As BoundProcedure
Private TreeTotal As Long

' Makes room for Count trees, before P7's job.
Public Sub PrepareBoundTrees(ByVal Count As Long)
    Erase Trees
    TreeTotal = Count
    If Count > 0 Then ReDim Trees(0 To Count - 1)
End Sub

' Stores a procedure's finished tree (P7's work item Item).
Public Sub StoreBoundTree(ByVal Item As Long, Tree As BoundProcedure)
    Trees(Item) = Tree
End Sub

' The count of trees, one per procedure with a body, in symbol order.
Public Function BoundTreeCount() As Long
    BoundTreeCount = TreeTotal
End Function

' The procedure of tree Item, and its root.
Public Function BoundProcedureOf(ByVal Item As Long) As Long
    BoundProcedureOf = Trees(Item).Procedure
End Function

Public Function BoundRootOf(ByVal Item As Long) As Long
    BoundRootOf = Trees(Item).Root
End Function

' Node Index of tree Item.
Public Sub GetBoundNode(ByVal Item As Long, ByVal Index As Long, Node As BoundNode)
    Node = Trees(Item).Nodes(Index)
End Sub

' Entry Index of tree Item's lists.
Public Function BoundListEntry(ByVal Item As Long, ByVal Index As Long) As Long
    BoundListEntry = Trees(Item).Lists(Index)
End Function

' Constant value Index of tree Item.
Public Sub GetBoundValue(ByVal Item As Long, ByVal Index As Long, Value As ConstantValue)
    Value = Trees(Item).Values(Index)
End Sub

' The parts not built yet tree Item uses: the count, and the first's text and
' position in its file.
Public Function NotBuiltCountOf(ByVal Item As Long) As Long
    NotBuiltCountOf = Trees(Item).NotBuiltCount
End Function

Public Function NotBuiltWhatOf(ByVal Item As Long) As String
    NotBuiltWhatOf = Trees(Item).NotBuiltWhat
End Function

Public Function NotBuiltStartOf(ByVal Item As Long) As Long
    NotBuiltStartOf = Trees(Item).NotBuiltStart
End Function

' Adds a node to a tree being built and returns its index.
Public Function AddBoundNode(Tree As BoundProcedure, ByVal Kind As Long, ByVal TypeId As Long, ByVal Syntax As Long, _
        ByVal First As Long, ByVal Second As Long, ByVal Third As Long) As Long
    Dim Index As Long
    Index = Tree.NodeCount
    If Index > UBound(Tree.Nodes) Then ReDim Preserve Tree.Nodes(0 To 2 * Index - 1)
    Tree.Nodes(Index).Kind = Kind
    Tree.Nodes(Index).Flags = 0
    Tree.Nodes(Index).TypeId = TypeId
    Tree.Nodes(Index).Syntax = Syntax
    Tree.Nodes(Index).First = First
    Tree.Nodes(Index).Second = Second
    Tree.Nodes(Index).Third = Third
    Tree.Nodes(Index).Constant = NoBound
    Tree.Nodes(Index).Rule = 0
    Tree.NodeCount = Index + 1
    AddBoundNode = Index
End Function

' Adds a list of Count entries to a tree being built, taken from Entries(0) to
' Entries(Count - 1), and returns where it starts.
Public Function AddBoundList(Tree As BoundProcedure, Entries() As Long, ByVal Count As Long) As Long
    Dim Index As Long
    Dim Size As Long
    AddBoundList = Tree.ListCount
    If Tree.ListCount + Count > UBound(Tree.Lists) + 1 Then
        Size = 2 * (Tree.ListCount + Count)
        ReDim Preserve Tree.Lists(0 To Size - 1)
    End If
    For Index = 0 To Count - 1
        Tree.Lists(Tree.ListCount + Index) = Entries(Index)
    Next
    Tree.ListCount = Tree.ListCount + Count
End Function

' Adds a constant value to a tree being built and returns its index.
Public Function AddBoundValue(Tree As BoundProcedure, Value As ConstantValue) As Long
    Dim Index As Long
    Index = Tree.ValueCount
    If Index > UBound(Tree.Values) Then ReDim Preserve Tree.Values(0 To 2 * Index - 1)
    Tree.Values(Index) = Value
    Tree.ValueCount = Index + 1
    AddBoundValue = Index
End Function

' Starts an empty tree for a procedure.
Public Sub StartBoundTree(Tree As BoundProcedure, ByVal Procedure As Long)
    Tree.Procedure = Procedure
    ReDim Tree.Nodes(0 To 31)
    Tree.NodeCount = 0
    ReDim Tree.Lists(0 To 31)
    Tree.ListCount = 0
    ReDim Tree.Values(0 To 7)
    Tree.ValueCount = 0
    Tree.Root = NoBound
    Tree.NotBuiltCount = 0
    Tree.NotBuiltWhat = ""
    Tree.NotBuiltStart = 0
End Sub
