Attribute VB_Name = "SyntaxTree"
' The syntax trees of the build (Target-Design 6.4): one per module, made by
' P4 (SourceParse) and never rewritten. A tree is one array of 20-byte nodes
' (Kind, Flags, FirstToken, LastToken, FirstChild, ChildCount) and one Long
' array of children; a node's children are Children(FirstChild) to
' Children(FirstChild + ChildCount - 1), each a node index, or NoNode for an
' optional part that is absent. Nodes are made bottom-up, so a child's index is
' always below its parent's. Every node keeps its tokens (FirstToken to
' LastToken, indexes in the file's token list), so tree, tokens and text
' reproduce the file exactly; a node with no tokens has LastToken below
' FirstToken and stands at FirstToken.
'
' What each kind's children and flags are is written at the kind.
'
' Shared source: this module keeps to the profile of Target-Design 5.7.
Option Explicit

' An optional child that is absent.
Public Const NoNode As Long = -1

Public Enum SyntaxKind
    ' The file: its items in order.
    NodeModule = 1
    ' Sub, Function, Property. Flags: ProcedureKind + visibility * 16 +
    ' ProcedureStatic. Children: name, parameters or NoNode, as-type or
    ' NoNode, body (Block).
    NodeProcedure = 2
    ' Children: Parameter nodes.
    NodeParameters = 3
    ' Flags: Parameter... flags. Children: name, as-type or NoNode, default
    ' value or NoNode.
    NodeParameter = 4
    ' As [New] type [Of type]. Flags: AsNew. Children: TypeName, String * length
    ' or NoNode, the element type after Of (spec 3.5) or NoNode.
    NodeAsType = 5
    ' A type's name as written (a built-in type's word or a qualified name).
    NodeTypeName = 6
    ' Statements in order.
    NodeBlock = 7
    ' A line label or line number.
    NodeLabel = 8
    ' [Let | Set] target = value. Flags: AssignLet, AssignSet. Children:
    ' target, value.
    NodeAssignment = 9
    ' A call. Flags: CallWithKeyword. Children: the callee, then arguments.
    NodeCallStatement = 10
    ' Flags: IfOnOneLine. Children: condition, Then block, ElseIf nodes, then
    ' an Else node if written.
    NodeIf = 11
    ' Children: condition, block.
    NodeElseIf = 12
    ' Children: block.
    NodeElse = 13
    ' Children: the tested expression, then Case nodes.
    NodeSelect = 14
    ' Flags: CaseElse. Children: CaseTest nodes, then the block.
    NodeCase = 15
    ' Flags: CaseValue, CaseRange, or CaseCompare + operator * 16.
    ' Children: one expression, or two for a range.
    NodeCaseTest = 16
    ' Flags: ForSharedNext. Children: counter, start, end, step or NoNode,
    ' block, Next or NoNode.
    NodeFor = 17
    ' Flags: ForSharedNext. Children: element, collection, block, Next or NoNode.
    NodeForEach = 18
    ' Children: the counters written after Next.
    NodeNext = 19
    ' Flags: Do... flags. Children: the condition after Do or NoNode, block,
    ' the condition after Loop or NoNode.
    NodeDo = 20
    ' Children: condition, block.
    NodeWhile = 21
    ' Children: object, block.
    NodeWith = 22
    ' Children: the label.
    NodeGoTo = 23
    NodeGoSub = 24
    NodeReturn = 25
    ' On expression GoTo | GoSub labels. Flags: OnGoSub. Children: the
    ' expression, then the labels.
    NodeOnGoTo = 26
    ' Flags: the keyword number of the word after Exit.
    NodeExit = 27
    NodeStop = 28
    NodeEnd = 29
    ' Dim, Static, Private, Public, Global. Flags: the keyword number of the
    ' first word + DeclareWithEvents. Children: Variable nodes.
    NodeVariables = 30
    ' Children: name, bounds or NoNode, as-type or NoNode.
    NodeVariable = 31
    ' Children: Bound nodes (none for "()").
    NodeBounds = 32
    ' Children: lower bound or NoNode, upper bound.
    NodeBound = 33
    ' [visibility] Const. Flags: the keyword number of the visibility word or
    ' 0. Children: ConstItem nodes.
    NodeConst = 34
    ' Children: name, as-type or NoNode, value.
    NodeConstItem = 35
    ' What could not be parsed, to the end of its logical line.
    NodeError = 36
    ' Attribute name = values. Children: the name, then the values.
    NodeAttribute = 37
    ' Option ... Flags: the keyword number of the word after Option.
    ' Children: the option's value (Base) or NoNode.
    NodeOption = 38
    ' Expressions.
    NodeLiteral = 40
    NodeName = 41
    ' .name or !name. Flags: MemberBang, MemberOfWith. Children: object or
    ' NoNode (inside With), name.
    NodeMember = 42
    ' target(arguments): an index or a call, as the binder decides.
    ' Children: target, then arguments.
    NodeIndex = 43
    ' Flags: ArgumentNamed, ArgumentByVal. Children: name or NoNode, value.
    NodeArgument = 44
    ' An argument left out between commas; no tokens.
    NodeMissingArgument = 45
    ' Flags: the operator (OperatorId). Children: left, right.
    NodeBinary = 46
    ' Flags: the operator. Children: the operand.
    NodeUnary = 47
    ' ( expression ). Children: the expression.
    NodeParenthesis = 48
    ' New type. Children: TypeName.
    NodeNew = 49
    ' TypeOf value Is type. Children: value, TypeName.
    NodeTypeOf = 50
    ' AddressOf name. Children: the name (TypeName).
    NodeAddressOf = 51
    ' A class or form file's VERSION line and BEGIN ... END block, as written.
    NodeHeader = 60
    ' [visibility] Type name ... End Type. Flags: visibility keyword or 0.
    ' Children: name, then Variable nodes.
    NodeTypeBlock = 61
    ' [visibility] Enum name ... End Enum. Flags: as NodeTypeBlock. Children:
    ' name, then EnumMember nodes.
    NodeEnumBlock = 62
    ' Children: name, value or NoNode.
    NodeEnumMember = 63
    ' [visibility] Declare Sub | Function. Flags: ProcedureSub or
    ' ProcedureFunction + visibility * VisibilityUnit. Children: name, the Lib
    ' string, the Alias string or NoNode, parameters or NoNode, as-type or
    ' NoNode.
    NodeDeclare = 64
    ' [Public] Event name. Children: name, parameters or NoNode.
    NodeEvent = 65
    ' Implements. Children: TypeName.
    NodeImplements = 66
    ' DefInt and the others. Flags: the keyword number. Children: LetterRange
    ' nodes (a letter, or two with -).
    NodeDefType = 67
    NodeLetterRange = 68
    ' On [Local] Error GoTo label | 0 | -1, or Resume Next. Flags: OnErrorLocal,
    ' OnErrorGoTo, OnErrorResumeNext. Children: the label or number, or NoNode.
    NodeOnError = 69
    ' Resume [Next | label]. Flags: ResumeNext. Children: label or NoNode.
    NodeResume = 70
    ' Error number. Children: the expression.
    NodeErrorStatement = 71
    ' ReDim [Preserve]. Flags: ReDimPreserve. Children: ReDimItem nodes.
    NodeReDim = 72
    ' Children: target, bounds, as-type or NoNode.
    NodeReDimItem = 73
    ' Erase. Children: the arrays.
    NodeErase = 74
    ' RaiseEvent name [(arguments)]. Children: name, then arguments.
    NodeRaiseEvent = 75
    ' Open path [For mode] [Access ...] [lock] As [#]number [Len = length].
    ' Children: path, mode or NoNode, access or NoNode, lock or NoNode (each
    ' the words as written, a TypeName-like leaf), number, length or NoNode.
    NodeOpen = 76
    ' Close [#]numbers. Children: the numbers.
    NodeClose = 77
    ' Print # and Write #. Flags: the keyword number. Children: number,
    ' OutputList.
    NodePrintFile = 78
    ' Input #. Children: number, then the targets.
    NodeInputFile = 79
    ' Line Input #. Children: number, target.
    NodeLineInput = 80
    ' Get and Put. Flags: the keyword number. Children: number, record or
    ' NoNode, target.
    NodeGetPut = 81
    ' Seek #number, position. Children: number, position.
    NodeSeek = 82
    ' Lock and Unlock. Flags: the keyword number. Children: number, first
    ' record or NoNode, last record or NoNode.
    NodeLock = 83
    ' Width #number, width. Children: number, width.
    NodeWidth = 84
    ' Name old As new. Children: old, new.
    NodeRename = 85
    ' The items of a Print list. Children: OutputItem nodes.
    NodeOutputList = 86
    ' Flags: OutputSemicolon or OutputComma, the separator after it.
    ' Children: the expression, Spc or Tab node, or NoNode.
    NodeOutputItem = 87
    ' Spc(expression). Children: the expression.
    NodeSpc = 88
    ' Tab[(expression)]. Children: the expression or NoNode.
    NodeTab = 89
    ' The UBE additions (4c).
    ' Asm ... End Asm inside a procedure. Children: AsmText or NoNode.
    NodeAsmBlock = 90
    ' Assembly lines as written.
    NodeAsmText = 91
    ' [visibility] Native Type name ... End Type. Flags: the visibility keyword
    ' or 0. Children: name, then its items (NativeOption, Variables for a
    ' field, Procedure, Operator, LiteralBlock, Attribute).
    NodeNativeType = 92
    ' Option Set | Element | Align n | Bits n | Size n. Flags: the keyword
    ' number. Children: the number or NoNode.
    NodeNativeOption = 93
    ' [visibility] Operator symbol name(parameters) As type ... End Operator.
    ' Flags: visibility * VisibilityUnit. Children: OperatorSymbol, name,
    ' parameters or NoNode, as-type or NoNode, body.
    NodeOperator = 94
    ' An operator as written after Operator (+, <>, Mod, &=, ...).
    NodeOperatorSymbol = 95
    ' Literal ... End Literal. Children: LiteralItem nodes.
    NodeLiteralBlock = 96
    ' name As type = value. Children: name, as-type, value.
    NodeLiteralItem = 97
    ' SyncLock object ... End SyncLock. Children: object, block.
    NodeSyncLock = 98
    ' CallNew value, a statement or a value; the binder decides whether it is a
    ' program's own procedure named CallNew (6.3). Children: the value.
    NodeCallNew = 99
End Enum

' More NodeProcedure flags: an Asm procedure, an Intrinsic procedure.
Public Const ProcedureAsm As Long = 512
Public Const ProcedureIntrinsic As Long = 1024

' Flags of the statements of 4b.
Public Const OnErrorLocal As Long = 1
Public Const OnErrorGoTo As Long = 2
Public Const OnErrorResumeNext As Long = 4
Public Const ResumeNext As Long = 1
Public Const ReDimPreserve As Long = 1
Public Const OutputSemicolon As Long = 1
Public Const OutputComma As Long = 2
' A call whose argument is a Print list (Debug.Print a; b).
Public Const CallPrintList As Long = 2

' NodeProcedure flags.
Public Enum ProcedureKind
    ProcedureSub = 1
    ProcedureFunction = 2
    ProcedureGet = 3
    ProcedureLet = 4
    ProcedureSet = 5
    ProcedureConvert = 6
End Enum
Public Const VisibilityUnit As Long = 16
Public Const ProcedureStatic As Long = 256

' A procedure's visibility word, in its flags \ VisibilityUnit.
Public Enum VisibilityKind
    VisibilityNone = 0
    VisibilityPublic = 1
    VisibilityPrivate = 2
    VisibilityFriend = 3
    VisibilityGlobal = 4
End Enum

' NodeParameter flags.
Public Const ParameterOptional As Long = 1
Public Const ParameterByVal As Long = 2
Public Const ParameterByRef As Long = 4
Public Const ParameterParamArray As Long = 8
Public Const ParameterArray As Long = 16

' Other flags.
Public Const AsNew As Long = 1
Public Const AssignLet As Long = 1
Public Const AssignSet As Long = 2
Public Const AssignLSet As Long = 3
Public Const AssignRSet As Long = 4
Public Const CallWithKeyword As Long = 1
Public Const IfOnOneLine As Long = 1
Public Const CaseElse As Long = 1
Public Const CaseValue As Long = 0
Public Const CaseRange As Long = 1
Public Const CaseCompare As Long = 2
Public Const ForSharedNext As Long = 1
Public Const DoWhileFirst As Long = 1
Public Const DoUntilFirst As Long = 2
Public Const DoWhileLast As Long = 4
Public Const DoUntilLast As Long = 8
Public Const OnGoSub As Long = 1
Public Const DeclareWithEvents As Long = 1024
Public Const MemberBang As Long = 1
Public Const MemberOfWith As Long = 2
Public Const ArgumentNamed As Long = 1
Public Const ArgumentByVal As Long = 2

' The operators of NodeBinary and NodeUnary are OperatorRules.OperatorId values
' (the one rule table, Target-Design 6.9); a unary plus is OperatorAdd beside
' OperatorNegate.

Public Type SyntaxNode
    Kind As Integer
    Flags As Integer
    FirstToken As Long
    LastToken As Long
    FirstChild As Long
    ChildCount As Long
End Type

' One file's tree.
Public Type FileTree
    Nodes() As SyntaxNode
    NodeCount As Long
    Children() As Long
    ChildTotal As Long
    Root As Long
End Type

Private Trees() As FileTree
Private TreeTotal As Long

' Makes room for the trees of FileCount files, before P4's job.
Public Sub PrepareTrees(ByVal FileCount As Long)
    Erase Trees
    TreeTotal = FileCount
    If FileCount > 0 Then ReDim Trees(0 To FileCount - 1)
End Sub

' Stores a file's finished tree (P4's work item for that file).
Public Sub StoreTree(ByVal File As Long, Tree As FileTree)
    Trees(File) = Tree
End Sub

' The root node of a file's tree, or NoNode.
Public Function TreeRoot(ByVal File As Long) As Long
    TreeRoot = NoNode
    If File >= 0 And File < TreeTotal Then
        If Trees(File).NodeCount > 0 Then TreeRoot = Trees(File).Root
    End If
End Function

' Node Index of a file's tree.
Public Sub GetNode(ByVal File As Long, ByVal Index As Long, Node As SyntaxNode)
    Node = Trees(File).Nodes(Index)
End Sub

' Child Position (from 0) of a node: a node index or NoNode.
Public Function ChildOf(ByVal File As Long, Node As SyntaxNode, ByVal Position As Long) As Long
    ChildOf = Trees(File).Children(Node.FirstChild + Position)
End Function
