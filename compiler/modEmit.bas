Attribute VB_Name = "modEmit"
'Writes a checked unit as LLVM IR text. Portable: the start-up code that ties the program to an
'operating system comes from the host (modHostBuild).
'Every procedure gets the thread's context as its hidden first parameter (%ctx). Whole numbers are worked
'out in 128 bits with overflow checks. Each statement has its own exit: a run-time error stores its number
'in the context and jumps there, so the statement is abandoned and the next one runs.
Option Explicit

'The IR name of the program's Main procedure.
Public Const IR_MAIN_NAME As String = "@""Main"""

Private Const ERROR_OVERFLOW As Long = 6
Private Const ERROR_DIVISION_BY_ZERO As Long = 11
Private Const ERROR_OUT_OF_STACK As Long = 28

'The thread's context (%ctx): the number of the last run-time error (i32) at 0, and at CONTEXT_STACK_LIMIT
'the lowest stack address a call may start from (i64), set by the start-up code (modHostBuild).
Public Const CONTEXT_STACK_LIMIT As Long = 8

'The IR being written for one unit.
Private Type EmitState
  Lines() As String
  Count As Long
  Values() As String     'per node: the IR value of an expression node (a constant or %name)
  Temp As Long           'the last number used for a %t name
  UsesDivide As Boolean  'a \ or Mod was written, so @ube.divide is added after the procedure
  EntryLine As Long      'the line kept free at the start of the procedure being written, for EntryAllocas
  EntryAllocas As String 'the copies passed to ByRef parameters (one alloca each), so a loop does not grow the stack
End Type

'Returns the LLVM IR of one module: its variables and procedures. The IR of all modules goes into one
'LLVM module, after EmitShared; names carry the module's number (@m<unit>.g<node>, @m<unit>.p<node>), so
'they never clash, and the modules can be written one by one in any order. UsesDivide is set when the
'module needs @ube.divide. Function Main returns an i32 (a Long); Sub Main returns nothing.
Public Function EmitModule(Unit As SourceUnit, ByRef UsesDivide As Boolean) As String
  Dim State As EmitState
  Dim Node As Long

  ReDim State.Lines(0 To 63) As String
  ReDim State.Values(1 To Unit.NodeCount) As String
  'The module's variables live as long as the program and start at 0.
  Node = Unit.Nodes(Unit.Root).FirstChild
  Do While (Node <> 0)
    If (Unit.Nodes(Node).Kind = NODE_DIM) Then
      AddLine State, VariableName(Unit, Node) & " = internal global " & IRType(Unit.Nodes(Node).Flags) & " 0"
    End If
    Node = Unit.Nodes(Node).NextSibling
  Loop
  Node = Unit.Nodes(Unit.Root).FirstChild
  Do While (Node <> 0)
    If ((Unit.Nodes(Node).Kind = NODE_SUB) Or (Unit.Nodes(Node).Kind = NODE_FUNCTION)) Then
      AddLine State, ""
      EmitProcedure Unit, State, Node, TokenIs(Unit, Unit.Nodes(Node).Extra, "main")
    End If
    Node = Unit.Nodes(Node).NextSibling
  Loop
  If State.UsesDivide Then UsesDivide = True
  If (State.Count = 0) Then Exit Function
  ReDim Preserve State.Lines(0 To (State.Count - 1)) As String
  EmitModule = Join(State.Lines, vbLf) & vbLf
End Function

'Returns the IR every program needs once, before its modules: the LLVM functions it uses, and UBE's division
'routine when a module uses it.
Public Function EmitShared(ByVal UsesDivide As Boolean) As String
  Dim State As EmitState

  ReDim State.Lines(0 To 63) As String
  AddLine State, "declare {i128, i1} @llvm.sadd.with.overflow.i128(i128, i128)"
  AddLine State, "declare {i128, i1} @llvm.ssub.with.overflow.i128(i128, i128)"
  AddLine State, "declare {i128, i1} @llvm.smul.with.overflow.i128(i128, i128)"
  AddLine State, "declare ptr @llvm.frameaddress.p0(i32)"
  If UsesDivide Then EmitDivideRoutine State
  ReDim Preserve State.Lines(0 To (State.Count - 1)) As String
  EmitShared = Join(State.Lines, vbLf) & vbLf
End Function

'Writes one procedure. Every variable, also one declared inside a block, lives for the whole call and starts
'at 0; a ByVal parameter starts with the value passed to it (%a<node>). A ByRef parameter is no variable of
'its own: it is the address passed (%a<node>). A Function's value is one of the variables and is returned at
'the end. Only Main is seen outside the program's own IR (the start-up code calls it).
Private Sub EmitProcedure(Unit As SourceUnit, State As EmitState, ByVal Procedure As Long, ByVal IsMain As Boolean)
  Dim Statement As Long
  Dim Linkage As String
  Dim Result As Long
  Dim Parameters As String
  Dim Start As String

  If Not IsMain Then Linkage = "internal "
  Statement = Unit.Nodes(Procedure).FirstChild
  Do While (Statement <> 0)
    If IsParameter(Unit, Statement) Then Parameters = Parameters & ", " & ParameterType(Unit, Statement) & " %a" & CStr(Statement)
    Statement = Unit.Nodes(Statement).NextSibling
  Loop
  AddLine State, "define " & Linkage & ReturnType(Unit, Procedure) & " " & ProcedureName(Unit, Procedure, IsMain) & "(ptr %ctx" & Parameters & ") {"
  AddLine State, "entry:"
  State.EntryLine = State.Count
  State.EntryAllocas = ""
  AddLine State, ""
  Statement = Unit.Nodes(Procedure).FirstChild
  Do While (Statement <> 0)
    If (Unit.Nodes(Statement).Kind = NODE_DIM) Then
      If (Unit.Nodes(Statement).Link <> PARAMETER_BYREF) Then
        If IsParameter(Unit, Statement) Then Start = "%a" & CStr(Statement) Else Start = "0"
        AddLine State, "  " & VariableName(Unit, Statement) & " = alloca " & IRType(Unit.Nodes(Statement).Flags)
        AddLine State, "  store " & IRType(Unit.Nodes(Statement).Flags) & " " & Start & ", ptr " & VariableName(Unit, Statement)
      End If
    End If
    Statement = NextInSource(Unit, Statement, Procedure)
  Loop
  EmitStatements Unit, State, Procedure
  State.Lines(State.EntryLine) = State.EntryAllocas
  AddLine State, "  br label %return"
  AddLine State, "return:"
  If (Unit.Nodes(Procedure).Kind = NODE_FUNCTION) Then
    Result = Unit.Nodes(Procedure).Link
    AddLine State, "  %result = load " & IRType(Unit.Nodes(Result).Flags) & ", ptr " & VariableName(Unit, Result)
    AddLine State, "  ret " & IRType(Unit.Nodes(Result).Flags) & " %result"
  Else
    AddLine State, "  ret void"
  End If
  AddLine State, "}"
End Sub

'Returns the IR type a parameter is passed as: its own type for ByVal, an address (ptr) for ByRef.
Private Function ParameterType(Unit As SourceUnit, ByVal Parameter As Long) As String
  If (Unit.Nodes(Parameter).Link = PARAMETER_BYREF) Then ParameterType = "ptr" Else ParameterType = IRType(Unit.Nodes(Parameter).Flags)
End Function

'Returns the IR name of a procedure: Main's is fixed (the start-up code calls it), the others are named after
'their node, so any name works.
Private Function ProcedureName(Unit As SourceUnit, ByVal Procedure As Long, ByVal IsMain As Boolean) As String
  If IsMain Then
    ProcedureName = IR_MAIN_NAME
  Else
    ProcedureName = "@" & ModulePrefix(Unit, Procedure) & ".p" & CStr(NumberInModule(Unit, Procedure))
  End If
End Function

'Returns "m<unit>" for the module a procedure or module variable belongs to: this unit, or for a copy under
'a NODE_FOREIGN the module it comes from.
Private Function ModulePrefix(Unit As SourceUnit, ByVal Declaration As Long) As String
  Dim Parent As Long

  Parent = Unit.Nodes(Declaration).Parent
  If (Unit.Nodes(Parent).Kind = NODE_FOREIGN) Then
    ModulePrefix = "m" & CStr(Unit.Nodes(Parent).Flags)
  Else
    ModulePrefix = "m" & CStr(Unit.Index)
  End If
End Function

'Returns the node number of a procedure or module variable in its own module (a copy keeps it in Origin).
Private Function NumberInModule(Unit As SourceUnit, ByVal Declaration As Long) As Long
  If (Unit.Nodes(Declaration).Origin <> 0) Then NumberInModule = Unit.Nodes(Declaration).Origin Else NumberInModule = Declaration
End Function

'Returns the IR type a procedure returns: void for a Sub, the type of its value for a Function.
Private Function ReturnType(Unit As SourceUnit, ByVal Procedure As Long) As String
  If (Unit.Nodes(Procedure).Kind = NODE_FUNCTION) Then
    ReturnType = IRType(Unit.Nodes(Unit.Nodes(Procedure).Link).Flags)
  Else
    ReturnType = "void"
  End If
End Function

'Writes a call (CallNode: a NODE_CALL, or a NODE_NAME that calls a Function without arguments) of a
'procedure as part of the statement whose exits are named Prefix, and returns the IR value of a Function's
'value, widened to 128 bits ("" for a Sub). The arguments are already worked out and checked (their
'NODE_ARGUMENTs come before the call). The stack is checked first: when it is nearly
'used up, the call is not made and the statement fails with error 28 (VB6: Out of stack space), so a
'program never crashes from calling too deep. The check reads the address of the caller's frame
'(llvm.stacksave made LLVM's inlining very slow on long chains of calls; measured 2026-12-08), and calls are
'notail, so LLVM cannot turn endless recursion into an endless loop.
Private Function EmitCall(Unit As SourceUnit, State As EmitState, ByVal CallNode As Long, ByVal Procedure As Long, ByVal Prefix As String) As String
  Dim Name As String
  Dim Label As String
  Dim IsMain As Boolean
  Dim Returns As String
  Dim Widen As String
  Dim Arguments As String
  Dim Argument As Long

  If (Unit.Nodes(CallNode).Kind = NODE_CALL) Then
    Argument = Unit.Nodes(CallNode).FirstChild
    Do While (Argument <> 0)
      Arguments = Arguments & ", " & State.Values(Argument)
      Argument = Unit.Nodes(Argument).NextSibling
    Loop
  End If
  Name = NewTemp(State)
  Label = Mid$(Name, 2)
  IsMain = TokenIs(Unit, Unit.Nodes(Procedure).Extra, "main")
  AddLine State, "  " & Name & ".sp = call ptr @llvm.frameaddress.p0(i32 0)"
  AddLine State, "  " & Name & ".at = ptrtoint ptr " & Name & ".sp to i64"
  AddLine State, "  " & Name & ".limitp = getelementptr i8, ptr %ctx, i64 " & CStr(CONTEXT_STACK_LIMIT)
  AddLine State, "  " & Name & ".limit = load i64, ptr " & Name & ".limitp"
  AddLine State, "  " & Name & ".deep = icmp ult i64 " & Name & ".at, " & Name & ".limit"
  AddLine State, "  br i1 " & Name & ".deep, label %" & Prefix & ".stack, label %" & Label & ".call"
  AddLine State, Label & ".call:"
  Returns = ReturnType(Unit, Procedure)
  If (Returns = "void") Then
    AddLine State, "  notail call void " & ProcedureName(Unit, Procedure, IsMain) & "(ptr %ctx" & Arguments & ")"
  Else
    If TypeIsSigned(Unit.Nodes(Unit.Nodes(Procedure).Link).Flags) Then Widen = "sext" Else Widen = "zext"
    AddLine State, "  " & Name & ".value = notail call " & Returns & " " & ProcedureName(Unit, Procedure, IsMain) & "(ptr %ctx" & Arguments & ")"
    AddLine State, "  " & Name & " = " & Widen & " " & Returns & " " & Name & ".value to i128"
    EmitCall = Name
  End If
End Function

'Writes a call statement whose block is Label: its arguments, then the call; any value of a Function is not
'used. A run-time error in an argument skips the call.
Private Sub EmitCallStatement(Unit As SourceUnit, State As EmitState, ByVal Statement As Long, ByVal Label As String)
  EmitExpression Unit, State, Unit.Nodes(Statement).Flags, Unit.Nodes(Statement).Extra, Label
  AddLine State, "  br label %" & Label & ".end"
  EmitErrorExits State, Label, Label & ".end"
  AddLine State, Label & ".end:"
End Sub

'Writes the statements of a procedure in the order of the source. Each statement gets its own block sN, with
'its exits named after it. Ifs are entered and left in this loop through the nodes' parents: no recursion,
'however deeply Ifs are nested. The block that is open when it returns continues after the last statement.
Private Sub EmitStatements(Unit As SourceUnit, State As EmitState, ByVal Procedure As Long)
  Dim Node As Long
  Dim Container As Long
  Dim IfNode As Long
  Dim Number As Long
  Dim Label As String
  Dim LoopEnd As String

  Container = Procedure
  Node = Unit.Nodes(Procedure).FirstChild
  Do
    If (Node = 0) Then
      If (Container = Procedure) Then Exit Do
      If (Unit.Nodes(Container).Kind = NODE_LOOP) Then
        'The loop's statements are done: round again (a For adds its step first).
        Label = State.Values(Container)
        If (Unit.Nodes(Container).Flags = LOOP_FOR) Then
          EmitForNext Unit, State, Container, Label
        Else
          AddLine State, "  br label %" & Label & ".head"
        End If
        AddLine State, Label & ".end:"
        Node = Unit.Nodes(Container).NextSibling
        Container = Unit.Nodes(Container).Parent
      ElseIf (Unit.Nodes(Container).Kind = NODE_CASE) Then
        'The statements of the Case Container are done: start the next Case, or leave the Select Case.
        IfNode = Unit.Nodes(Container).Parent
        Label = State.Values(IfNode)
        AddLine State, "  br label %" & Label & ".end"
        If (Unit.Nodes(Container).NextSibling <> 0) Then
          Container = Unit.Nodes(Container).NextSibling
          Node = EmitCaseStart(Unit, State, Container, Label)
        Else
          AddLine State, Label & ".end:"
          Container = Unit.Nodes(IfNode).Parent
          Node = Unit.Nodes(IfNode).NextSibling
        End If
      Else
        'The statements of the branch Container are done: start the If's next branch, or leave the If.
        IfNode = Unit.Nodes(Container).Parent
        Label = State.Values(IfNode)
        AddLine State, "  br label %" & Label & ".end"
        If (Unit.Nodes(Container).NextSibling <> 0) Then
          Container = Unit.Nodes(Container).NextSibling
          EmitBranchStart Unit, State, Container, Label
          Node = Unit.Nodes(Container).FirstChild
        Else
          AddLine State, Label & ".end:"
          Container = Unit.Nodes(IfNode).Parent
          Node = Unit.Nodes(IfNode).NextSibling
        End If
      End If
    Else
      Number = (Number + 1)
      Label = "s" & CStr(Number)
      AddLine State, "  br label %" & Label
      AddLine State, Label & ":"
      Select Case Unit.Nodes(Node).Kind
        Case NODE_ASSIGNMENT
          EmitAssignment Unit, State, Node, Label
          Node = Unit.Nodes(Node).NextSibling
        Case NODE_IF
          State.Values(Node) = Label
          Container = Unit.Nodes(Node).FirstChild
          AddLine State, "  br label %" & Label & ".b" & CStr(Container)
          EmitBranchStart Unit, State, Container, Label
          Node = Unit.Nodes(Container).FirstChild
        Case NODE_LOOP
          State.Values(Node) = Label
          Container = Node
          If (Unit.Nodes(Node).Flags = LOOP_FOR) Then
            Node = EmitForStart(Unit, State, Node, Label)
          Else
            AddLine State, "  br label %" & Label & ".head"
            AddLine State, Label & ".head:"
            Node = Unit.Nodes(Node).FirstChild
          End If
        Case NODE_SELECT
          'The value is worked out once; a run-time error in it means no Case can match, so it goes to
          'Case Else, or past the block when there is none (LANGUAGE.md).
          State.Values(Node) = Label
          LoopEnd = Label & ".end"
          If (Unit.Nodes(Node).LastChild <> 0) Then
            If (Unit.Nodes(Unit.Nodes(Node).LastChild).Flags = 1) Then LoopEnd = Label & ".c" & CStr(Unit.Nodes(Node).LastChild)
          End If
          Call EmitValue(Unit, State, Node, Label & ".value", LoopEnd)
          If (Unit.Nodes(Node).FirstChild = 0) Then
            AddLine State, "  br label %" & Label & ".end"
            AddLine State, Label & ".end:"
            Node = Unit.Nodes(Node).NextSibling
          Else
            Container = Unit.Nodes(Node).FirstChild
            AddLine State, "  br label %" & Label & ".c" & CStr(Container)
            Node = EmitCaseStart(Unit, State, Container, Label)
          End If
        Case NODE_WHILE_TEST
          LoopEnd = State.Values(Unit.Nodes(Node).Parent) & ".end"
          EmitCondition Unit, State, Node, Label, Label & ".go", LoopEnd, LoopEnd
          AddLine State, Label & ".go:"
          Node = Unit.Nodes(Node).NextSibling
        Case NODE_UNTIL_TEST
          LoopEnd = State.Values(Unit.Nodes(Node).Parent) & ".end"
          EmitCondition Unit, State, Node, Label, LoopEnd, Label & ".go", LoopEnd
          AddLine State, Label & ".go:"
          Node = Unit.Nodes(Node).NextSibling
        Case NODE_CALL_STATEMENT
          EmitCallStatement Unit, State, Node, Label
          Node = Unit.Nodes(Node).NextSibling
        Case NODE_EXIT
          If (Unit.Nodes(Node).Link = Procedure) Then
            AddLine State, "  br label %return"
          Else
            AddLine State, "  br label %" & State.Values(Unit.Nodes(Node).Link) & ".end"
          End If
          AddLine State, Label & ".after:"
          Node = Unit.Nodes(Node).NextSibling
        Case Else
          Node = Unit.Nodes(Node).NextSibling
      End Select
    End If
  Loop
End Sub

'Starts a Case of the Select Case whose block is Label: tries its items in order, and goes on to the Case's
'statements at the first that matches, or to the next Case (or past the Select Case) when none does. A
'run-time error in an item counts as False: the next item is tried. Returns the Case's first statement.
Private Function EmitCaseStart(Unit As SourceUnit, State As EmitState, ByVal CaseNode As Long, ByVal Label As String) As Long
  Dim Name As String
  Dim NextCase As String
  Dim Value As String
  Dim Item As Long
  Dim After As Long
  Dim ItemName As String
  Dim NoMatch As String
  Dim Bound As String
  Dim Test As String

  Name = Label & ".c" & CStr(CaseNode)
  If (Unit.Nodes(CaseNode).NextSibling <> 0) Then
    NextCase = Label & ".c" & CStr(Unit.Nodes(CaseNode).NextSibling)
  Else
    NextCase = Label & ".end"
  End If
  Value = State.Values(Unit.Nodes(Unit.Nodes(CaseNode).Parent).Extra)
  AddLine State, Name & ":"
  Item = Unit.Nodes(CaseNode).FirstChild
  If IsCaseItem(Unit, Item) Then AddLine State, "  br label %" & Label & ".i" & CStr(Item)
  Do While IsCaseItem(Unit, Item)
    After = Unit.Nodes(Item).NextSibling
    If (Unit.Nodes(Item).Kind = NODE_CASE_LOW) Then After = Unit.Nodes(After).NextSibling
    If IsCaseItem(Unit, After) Then NoMatch = Label & ".i" & CStr(After) Else NoMatch = NextCase
    ItemName = Label & ".i" & CStr(Item)
    AddLine State, ItemName & ":"
    Bound = EmitValue(Unit, State, Item, ItemName, NoMatch)
    Test = NewTemp(State)
    If (Unit.Nodes(Item).Kind = NODE_CASE_LOW) Then
      AddLine State, "  " & Test & " = icmp sge i128 " & Value & ", " & Bound
      AddLine State, "  br i1 " & Test & ", label %" & ItemName & ".high, label %" & NoMatch
      AddLine State, ItemName & ".high:"
      Bound = EmitValue(Unit, State, Unit.Nodes(Item).NextSibling, ItemName & ".h", NoMatch)
      Test = NewTemp(State)
      AddLine State, "  " & Test & " = icmp sle i128 " & Value & ", " & Bound
    Else
      AddLine State, "  " & Test & " = icmp " & PredicateOf(Unit.Nodes(Item).Link) & " i128 " & Value & ", " & Bound
    End If
    AddLine State, "  br i1 " & Test & ", label %" & Name & ".then, label %" & NoMatch
    Item = After
  Loop
  If (Unit.Nodes(CaseNode).Flags = 1) Then AddLine State, "  br label %" & Name & ".then"
  AddLine State, Name & ".then:"
  EmitCaseStart = Item
End Function

'Tells whether a node is an item of a Case (0 is none).
Private Function IsCaseItem(Unit As SourceUnit, ByVal Node As Long) As Boolean
  If (Node = 0) Then Exit Function
  Select Case Unit.Nodes(Node).Kind
    Case NODE_CASE_VALUE, NODE_CASE_LOW, NODE_CASE_HIGH
      IsCaseItem = True
  End Select
End Function

'Starts a branch of the If whose block is Label. For If and ElseIf it works out the condition: any value but
'0 goes on to the branch's statements, 0 to the next branch (or past the If). A run-time error in the
'condition counts as False (LANGUAGE.md).
Private Sub EmitBranchStart(Unit As SourceUnit, State As EmitState, ByVal Branch As Long, ByVal Label As String)
  Dim Name As String
  Dim FalseLabel As String

  Name = Label & ".b" & CStr(Branch)
  AddLine State, Name & ":"
  If (Unit.Nodes(Branch).Flags = 0) Then Exit Sub
  If (Unit.Nodes(Branch).NextSibling <> 0) Then
    FalseLabel = Label & ".b" & CStr(Unit.Nodes(Branch).NextSibling)
  Else
    FalseLabel = Label & ".end"
  End If
  EmitCondition Unit, State, Branch, Name, Name & ".then", FalseLabel, FalseLabel
  AddLine State, Name & ".then:"
End Sub

'Works out the condition of Node (its first node in Flags, its top node in Extra) and jumps to TrueLabel
'for any value but 0, else to FalseLabel. A run-time error in it jumps to ErrorLabel: FalseLabel for an If,
'past the whole loop for a loop (LANGUAGE.md). Prefix names its overflow exit. Leaves no block open: the
'caller places one of the labels next.
Private Sub EmitCondition(Unit As SourceUnit, State As EmitState, ByVal Node As Long, ByVal Prefix As String, ByVal TrueLabel As String, ByVal FalseLabel As String, ByVal ErrorLabel As String)
  Dim Test As String

  EmitExpression Unit, State, Unit.Nodes(Node).Flags, Unit.Nodes(Node).Extra, Prefix
  Test = NewTemp(State)
  AddLine State, "  " & Test & " = icmp ne i128 " & State.Values(Unit.Nodes(Node).Extra) & ", 0"
  AddLine State, "  br i1 " & Test & ", label %" & TrueLabel & ", label %" & FalseLabel
  EmitErrorExits State, Prefix, ErrorLabel
End Sub

'Writes the run-time error exits of an expression whose blocks are named Prefix: Prefix.overflow stores
'error 6, Prefix.zero error 11 (division by zero) and Prefix.stack error 28 (out of stack space), then all
'jump to Target. LLVM drops the ones that are not used.
Private Sub EmitErrorExits(State As EmitState, ByVal Prefix As String, ByVal Target As String)
  AddLine State, Prefix & ".overflow:"
  AddLine State, "  store i32 " & CStr(ERROR_OVERFLOW) & ", ptr %ctx"
  AddLine State, "  br label %" & Target
  AddLine State, Prefix & ".zero:"
  AddLine State, "  store i32 " & CStr(ERROR_DIVISION_BY_ZERO) & ", ptr %ctx"
  AddLine State, "  br label %" & Target
  AddLine State, Prefix & ".stack:"
  AddLine State, "  store i32 " & CStr(ERROR_OUT_OF_STACK) & ", ptr %ctx"
  AddLine State, "  br label %" & Target
End Sub

'Writes <target> = <expression> as the statement whose block is Prefix: works out the expression, checks
'that it fits in the target's type and stores it. Any run-time error abandons the statement. The target is a
'variable (also the value of a Function).
Private Sub EmitAssignment(Unit As SourceUnit, State As EmitState, ByVal Statement As Long, ByVal Prefix As String)
  Dim Value As String
  Dim Fits As String
  Dim TargetType As Long
  Dim Target As String

  TargetType = Unit.Nodes(Unit.Nodes(Statement).Link).Flags
  Target = VariableName(Unit, Unit.Nodes(Statement).Link)
  EmitExpression Unit, State, Unit.Nodes(Statement).Flags, Unit.Nodes(Statement).Extra, Prefix
  Value = State.Values(Unit.Nodes(Statement).Extra)
  Fits = NewTemp(State)
  If (TargetType = TYPE_BOOLEAN) Then
    'Any value but 0 becomes True (-1), as in VB6 (measured); nothing can overflow.
    AddLine State, "  " & Fits & ".true = icmp ne i128 " & Value & ", 0"
    AddLine State, "  " & Fits & ".value = select i1 " & Fits & ".true, i16 -1, i16 0"
  Else
    AddLine State, "  " & Fits & ".low = icmp sge i128 " & Value & ", " & TypeSmallest(TargetType)
    AddLine State, "  " & Fits & ".high = icmp sle i128 " & Value & ", " & TypeLargest(TargetType)
    AddLine State, "  " & Fits & " = and i1 " & Fits & ".low, " & Fits & ".high"
    AddLine State, "  br i1 " & Fits & ", label %" & Prefix & ".store, label %" & Prefix & ".overflow"
    AddLine State, Prefix & ".store:"
    AddLine State, "  " & Fits & ".value = trunc i128 " & Value & " to " & IRType(TargetType)
  End If
  AddLine State, "  store " & IRType(TargetType) & " " & Fits & ".value, ptr " & Target
  AddLine State, "  br label %" & Prefix & ".end"
  EmitErrorExits State, Prefix, Prefix & ".end"
  AddLine State, Prefix & ".end:"
End Sub

'Works out the expression nodes First to Top in a loop (children come before their parent) and sets each
'node's IR value. An overflow jumps to the statement's overflow exit, Prefix & ".overflow".
Private Sub EmitExpression(Unit As SourceUnit, State As EmitState, ByVal First As Long, ByVal Top As Long, ByVal Prefix As String)
  Dim Node As Long
  Dim Operation As String

  For Node = First To Top
    Select Case Unit.Nodes(Node).Kind
      Case NODE_NUMBER
        State.Values(Node) = NumberValue(Unit, Node)
      Case NODE_NAME
        If (Unit.Nodes(Unit.Nodes(Node).Link).Kind = NODE_CONST) Then
          State.Values(Node) = WholeToDecimal(Unit.Nodes(Unit.Nodes(Node).Link).Value)
        ElseIf (Unit.Nodes(Unit.Nodes(Node).Link).Kind = NODE_DIM) Then
          If Not IsPassedByReference(Unit, Node, Top) Then EmitLoad Unit, State, Node
        Else
          State.Values(Node) = EmitCall(Unit, State, Node, Unit.Nodes(Node).Link, Prefix)
        End If
      Case NODE_CALL
        State.Values(Node) = EmitCall(Unit, State, Node, Unit.Nodes(Node).Link, Prefix)
      Case NODE_ARGUMENT
        EmitArgument Unit, State, Node, Prefix
      Case NODE_NEGATE
        EmitChecked State, Node, "ssub", "0", State.Values(Unit.Nodes(Node).FirstChild), Prefix
      Case NODE_ADD, NODE_SUBTRACT, NODE_MULTIPLY
        Select Case Unit.Nodes(Node).Kind
          Case NODE_ADD
            Operation = "sadd"
          Case NODE_SUBTRACT
            Operation = "ssub"
          Case Else
            Operation = "smul"
        End Select
        EmitChecked State, Node, Operation, State.Values(Unit.Nodes(Node).FirstChild), State.Values(Unit.Nodes(Node).LastChild), Prefix
      Case NODE_INT_DIVIDE, NODE_MOD
        EmitDivision Unit, State, Node, Prefix
      Case NODE_BOOLEAN
        State.Values(Node) = CStr(Unit.Nodes(Node).Flags)
      Case NODE_COMPARE
        EmitCompare Unit, State, Node
      Case NODE_NOT, NODE_AND, NODE_OR, NODE_XOR, NODE_EQV, NODE_IMP
        EmitLogic Unit, State, Node
    End Select
  Next Node
End Sub

'Tells whether the variable of a name node is passed ByRef itself, so it is not read: its argument is then
'the next node (up to Top, the top of the expression) and passes its address.
Private Function IsPassedByReference(Unit As SourceUnit, ByVal Node As Long, ByVal Top As Long) As Boolean
  If (Node < Top) Then
    If (Unit.Nodes(Node + 1).Kind = NODE_ARGUMENT) Then
      If (Unit.Nodes(Node + 1).FirstChild = Node) Then IsPassedByReference = (Unit.Nodes(Node + 1).Flags = ARGUMENT_BY_REFERENCE)
    End If
  End If
End Function

'Writes a comparison; its value is True (-1) or False (0), as in VB6.
Private Sub EmitCompare(Unit As SourceUnit, State As EmitState, ByVal Node As Long)
  Dim Name As String

  Name = NewTemp(State)
  AddLine State, "  " & Name & " = icmp " & PredicateOf(Unit.Nodes(Node).Flags) & " i128 " & State.Values(Unit.Nodes(Node).FirstChild) & ", " & State.Values(Unit.Nodes(Node).LastChild)
  AddLine State, "  " & Name & ".wide = sext i1 " & Name & " to i128"
  State.Values(Node) = Name & ".wide"
End Sub

'Returns the LLVM icmp predicate of a COMPARE_ value (signed whole numbers).
Private Function PredicateOf(ByVal Comparison As Long) As String
  Select Case Comparison
    Case COMPARE_EQUAL
      PredicateOf = "eq"
    Case COMPARE_NOT_EQUAL
      PredicateOf = "ne"
    Case COMPARE_LESS
      PredicateOf = "slt"
    Case COMPARE_GREATER
      PredicateOf = "sgt"
    Case COMPARE_LESS_OR_EQUAL
      PredicateOf = "sle"
    Case Else
      PredicateOf = "sge"
  End Select
End Function

'Writes Not, And, Or, Xor, Eqv or Imp: bitwise on the whole value, as in VB6 (True is -1, so they work on
'Booleans too). Both sides are always worked out.
Private Sub EmitLogic(Unit As SourceUnit, State As EmitState, ByVal Node As Long)
  Dim Name As String
  Dim LeftValue As String
  Dim RightValue As String

  Name = NewTemp(State)
  LeftValue = State.Values(Unit.Nodes(Node).FirstChild)
  RightValue = State.Values(Unit.Nodes(Node).LastChild)
  Select Case Unit.Nodes(Node).Kind
    Case NODE_NOT
      AddLine State, "  " & Name & " = xor i128 " & LeftValue & ", -1"
    Case NODE_AND
      AddLine State, "  " & Name & " = and i128 " & LeftValue & ", " & RightValue
    Case NODE_OR
      AddLine State, "  " & Name & " = or i128 " & LeftValue & ", " & RightValue
    Case NODE_XOR
      AddLine State, "  " & Name & " = xor i128 " & LeftValue & ", " & RightValue
    Case NODE_EQV
      AddLine State, "  " & Name & ".different = xor i128 " & LeftValue & ", " & RightValue
      AddLine State, "  " & Name & " = xor i128 " & Name & ".different, -1"
    Case NODE_IMP
      AddLine State, "  " & Name & ".not = xor i128 " & LeftValue & ", -1"
      AddLine State, "  " & Name & " = or i128 " & Name & ".not, " & RightValue
  End Select
  State.Values(Node) = Name
End Sub

'Writes one 128-bit operation with an overflow check and sets the node's IR value to its result.
Private Sub EmitChecked(State As EmitState, ByVal Node As Long, ByVal Operation As String, ByVal LeftValue As String, ByVal RightValue As String, ByVal Prefix As String)
  Dim Name As String

  Name = NewTemp(State)
  AddLine State, "  " & Name & ".pair = call {i128, i1} @llvm." & Operation & ".with.overflow.i128(i128 " & LeftValue & ", i128 " & RightValue & ")"
  AddLine State, "  " & Name & " = extractvalue {i128, i1} " & Name & ".pair, 0"
  AddLine State, "  " & Name & ".overflow = extractvalue {i128, i1} " & Name & ".pair, 1"
  AddLine State, "  br i1 " & Name & ".overflow, label %" & Prefix & ".overflow, label %" & Mid$(Name, 2) & ".fine"
  AddLine State, Mid$(Name, 2) & ".fine:"
  State.Values(Node) = Name
End Sub

'Writes an argument: its value, worked out just before, is made the type of its parameter. A value that does
'not fit is error 6 (VB6, measured): the call is not made and the arguments after it are not worked out. For
'a Boolean parameter any value but 0 is True. Sets the node's value to "<type> <value>", ready for the call.
'For a ByRef parameter the address is passed: the variable's own (ARGUMENT_BY_REFERENCE), or else that of a
'copy made for this argument (%c<node>, allocated once at the start of the procedure).
Private Sub EmitArgument(Unit As SourceUnit, State As EmitState, ByVal Node As Long, ByVal Prefix As String)
  Dim Name As String
  Dim Value As String
  Dim TypeCode As Long
  Dim Copy As String

  If (Unit.Nodes(Node).Flags = ARGUMENT_BY_REFERENCE) Then
    State.Values(Node) = "ptr " & VariableName(Unit, Unit.Nodes(Unit.Nodes(Node).FirstChild).Link)
    Exit Sub
  End If
  Name = NewTemp(State)
  Value = State.Values(Unit.Nodes(Node).FirstChild)
  TypeCode = Unit.Nodes(Unit.Nodes(Node).Link).Flags
  If (TypeCode = TYPE_BOOLEAN) Then
    AddLine State, "  " & Name & ".true = icmp ne i128 " & Value & ", 0"
    AddLine State, "  " & Name & " = select i1 " & Name & ".true, i16 -1, i16 0"
  Else
    AddLine State, "  " & Name & ".low = icmp sge i128 " & Value & ", " & TypeSmallest(TypeCode)
    AddLine State, "  " & Name & ".high = icmp sle i128 " & Value & ", " & TypeLargest(TypeCode)
    AddLine State, "  " & Name & ".fits = and i1 " & Name & ".low, " & Name & ".high"
    AddLine State, "  br i1 " & Name & ".fits, label %" & Mid$(Name, 2) & ".pass, label %" & Prefix & ".overflow"
    AddLine State, Mid$(Name, 2) & ".pass:"
    AddLine State, "  " & Name & " = trunc i128 " & Value & " to " & IRType(TypeCode)
  End If
  If (Unit.Nodes(Unit.Nodes(Node).Link).Link = PARAMETER_BYREF) Then
    Copy = "%c" & CStr(Node)
    State.EntryAllocas = State.EntryAllocas & vbLf & "  " & Copy & " = alloca " & IRType(TypeCode)
    AddLine State, "  store " & IRType(TypeCode) & " " & Name & ", ptr " & Copy
    State.Values(Node) = "ptr " & Copy
  Else
    State.Values(Node) = IRType(TypeCode) & " " & Name
  End If
End Sub

'Writes a \ or Mod: division by 0 jumps to the statement's exit Prefix.zero (error 11), a quotient that does
'not fit 128 bits to Prefix.overflow (error 6). The work is done by UBE's own routine @ube.divide, so no
'C library is needed. Sets the node's IR value to the quotient (\) or the remainder (Mod).
Private Sub EmitDivision(Unit As SourceUnit, State As EmitState, ByVal Node As Long, ByVal Prefix As String)
  Dim Name As String
  Dim Divisor As String

  State.UsesDivide = True
  Name = NewTemp(State)
  Divisor = State.Values(Unit.Nodes(Node).LastChild)
  AddLine State, "  " & Name & ".byzero = icmp eq i128 " & Divisor & ", 0"
  AddLine State, "  br i1 " & Name & ".byzero, label %" & Prefix & ".zero, label %" & Mid$(Name, 2) & ".divide"
  AddLine State, Mid$(Name, 2) & ".divide:"
  AddLine State, "  " & Name & ".all = call {i128, i128, i1} @ube.divide(i128 " & State.Values(Unit.Nodes(Node).FirstChild) & ", i128 " & Divisor & ")"
  If (Unit.Nodes(Node).Kind = NODE_MOD) Then
    'The remainder always fits, also for the smallest value Mod -1 (0).
    AddLine State, "  " & Name & " = extractvalue {i128, i128, i1} " & Name & ".all, 1"
  Else
    AddLine State, "  " & Name & " = extractvalue {i128, i128, i1} " & Name & ".all, 0"
    AddLine State, "  " & Name & ".overflow = extractvalue {i128, i128, i1} " & Name & ".all, 2"
    AddLine State, "  br i1 " & Name & ".overflow, label %" & Prefix & ".overflow, label %" & Mid$(Name, 2) & ".fine"
    AddLine State, Mid$(Name, 2) & ".fine:"
  End If
  State.Values(Node) = Name
End Sub

'Writes @ube.divide(a, b), which returns a \ b (cut toward 0), a Mod b (with the sign of a) and whether the
'quotient overflows (only the smallest 128-bit value \ -1). b is never 0. Values that fit 64 bits use the
'processor's division; larger ones a long division of 128 steps on the sizes, signed afterwards.
Private Sub EmitDivideRoutine(State As EmitState)
  Const RESULT As String = "{i128, i128, i1}"

  AddLine State, ""
  AddLine State, "define internal " & RESULT & " @ube.divide(i128 %a, i128 %b) {"
  AddLine State, "entry:"
  AddLine State, "  %byminusone = icmp eq i128 %b, -1"
  AddLine State, "  br i1 %byminusone, label %negate, label %choose"
  AddLine State, "negate:"
  AddLine State, "  %negated = call {i128, i1} @llvm.ssub.with.overflow.i128(i128 0, i128 %a)"
  AddLine State, "  %negated.value = extractvalue {i128, i1} %negated, 0"
  AddLine State, "  %negated.overflow = extractvalue {i128, i1} %negated, 1"
  AddLine State, "  %negated.1 = insertvalue " & RESULT & " undef, i128 %negated.value, 0"
  AddLine State, "  %negated.2 = insertvalue " & RESULT & " %negated.1, i128 0, 1"
  AddLine State, "  %negated.3 = insertvalue " & RESULT & " %negated.2, i1 %negated.overflow, 2"
  AddLine State, "  ret " & RESULT & " %negated.3"
  AddLine State, "choose:"
  AddLine State, "  %a.small = trunc i128 %a to i64"
  AddLine State, "  %a.back = sext i64 %a.small to i128"
  AddLine State, "  %a.fits = icmp eq i128 %a.back, %a"
  AddLine State, "  %b.small = trunc i128 %b to i64"
  AddLine State, "  %b.back = sext i64 %b.small to i128"
  AddLine State, "  %b.fits = icmp eq i128 %b.back, %b"
  AddLine State, "  %both.fit = and i1 %a.fits, %b.fits"
  AddLine State, "  br i1 %both.fit, label %fast, label %slow"
  AddLine State, "fast:"
  AddLine State, "  %fast.q = sdiv i64 %a.small, %b.small"
  AddLine State, "  %fast.r = srem i64 %a.small, %b.small"
  AddLine State, "  %fast.qw = sext i64 %fast.q to i128"
  AddLine State, "  %fast.rw = sext i64 %fast.r to i128"
  AddLine State, "  %fast.1 = insertvalue " & RESULT & " undef, i128 %fast.qw, 0"
  AddLine State, "  %fast.2 = insertvalue " & RESULT & " %fast.1, i128 %fast.rw, 1"
  AddLine State, "  %fast.3 = insertvalue " & RESULT & " %fast.2, i1 false, 2"
  AddLine State, "  ret " & RESULT & " %fast.3"
  AddLine State, "slow:"
  AddLine State, "  %a.negative = icmp slt i128 %a, 0"
  AddLine State, "  %b.negative = icmp slt i128 %b, 0"
  AddLine State, "  %a.minus = sub i128 0, %a"
  AddLine State, "  %b.minus = sub i128 0, %b"
  AddLine State, "  %a.size = select i1 %a.negative, i128 %a.minus, i128 %a"
  AddLine State, "  %b.size = select i1 %b.negative, i128 %b.minus, i128 %b"
  AddLine State, "  br label %step"
  AddLine State, "step:"
  AddLine State, "  %bit = phi i32 [127, %slow], [%bit.next, %step]"
  AddLine State, "  %q = phi i128 [0, %slow], [%q.next, %step]"
  AddLine State, "  %r = phi i128 [0, %slow], [%r.next, %step]"
  AddLine State, "  %bit.wide = zext i32 %bit to i128"
  AddLine State, "  %a.shifted = lshr i128 %a.size, %bit.wide"
  AddLine State, "  %a.bit = and i128 %a.shifted, 1"
  AddLine State, "  %r.shifted = shl i128 %r, 1"
  AddLine State, "  %r.with = or i128 %r.shifted, %a.bit"
  AddLine State, "  %r.enough = icmp uge i128 %r.with, %b.size"
  AddLine State, "  %r.less = sub i128 %r.with, %b.size"
  AddLine State, "  %r.next = select i1 %r.enough, i128 %r.less, i128 %r.with"
  AddLine State, "  %q.one = zext i1 %r.enough to i128"
  AddLine State, "  %q.bit = shl i128 %q.one, %bit.wide"
  AddLine State, "  %q.next = or i128 %q, %q.bit"
  AddLine State, "  %bit.next = sub i32 %bit, 1"
  AddLine State, "  %bit.done = icmp eq i32 %bit, 0"
  AddLine State, "  br i1 %bit.done, label %signs, label %step"
  AddLine State, "signs:"
  AddLine State, "  %q.flip = xor i1 %a.negative, %b.negative"
  AddLine State, "  %q.minus = sub i128 0, %q.next"
  AddLine State, "  %q.signed = select i1 %q.flip, i128 %q.minus, i128 %q.next"
  AddLine State, "  %r.minus = sub i128 0, %r.next"
  AddLine State, "  %r.signed = select i1 %a.negative, i128 %r.minus, i128 %r.next"
  AddLine State, "  %slow.1 = insertvalue " & RESULT & " undef, i128 %q.signed, 0"
  AddLine State, "  %slow.2 = insertvalue " & RESULT & " %slow.1, i128 %r.signed, 1"
  AddLine State, "  %slow.3 = insertvalue " & RESULT & " %slow.2, i1 false, 2"
  AddLine State, "  ret " & RESULT & " %slow.3"
  AddLine State, "}"
End Sub

'Loads the variable a name node refers to and widens it to 128 bits (Byte has no sign).
Private Sub EmitLoad(Unit As SourceUnit, State As EmitState, ByVal Node As Long)
  State.Values(Node) = LoadVariable(Unit, State, Unit.Nodes(Node).Link)
End Sub

'Loads the variable of a Dim node, widened to 128 bits; returns the IR value.
Private Function LoadVariable(Unit As SourceUnit, State As EmitState, ByVal Declaration As Long) As String
  Dim Name As String
  Dim Widen As String

  Name = NewTemp(State)
  If TypeIsSigned(Unit.Nodes(Declaration).Flags) Then Widen = "sext" Else Widen = "zext"
  AddLine State, "  " & Name & " = load " & IRType(Unit.Nodes(Declaration).Flags) & ", ptr " & VariableName(Unit, Declaration)
  AddLine State, "  " & Name & ".wide = " & Widen & " " & IRType(Unit.Nodes(Declaration).Flags) & " " & Name & " to i128"
  LoadVariable = Name & ".wide"
End Function

'Writes the start of a For loop as the statement whose block is Label: works out the start, end and step
'(once, in that order), stores the start in the counter, and enters the loop's head, which goes on while
'the counter has not passed the end. A run-time error in any of the three, or one of them that does not fit
'the counter's type, skips the whole loop and leaves the counter as it was (LANGUAGE.md). Returns the loop's
'first statement.
Private Function EmitForStart(Unit As SourceUnit, State As EmitState, ByVal LoopNode As Long, ByVal Label As String) As Long
  Dim StartNode As Long
  Dim EndNode As Long
  Dim StepNode As Long
  Dim Declaration As Long
  Dim Counter As String
  Dim StartValue As String

  Declaration = Unit.Nodes(LoopNode).Link
  StartNode = Unit.Nodes(LoopNode).FirstChild
  EndNode = Unit.Nodes(StartNode).NextSibling
  StepNode = Unit.Nodes(EndNode).NextSibling
  If (StepNode <> 0) Then
    If (Unit.Nodes(StepNode).Kind <> NODE_FOR_VALUE) Then StepNode = 0
  End If
  StartValue = EmitValue(Unit, State, StartNode, Label & ".start", Label & ".end")
  State.Values(EndNode) = EmitValue(Unit, State, EndNode, Label & ".limit", Label & ".end")
  If (StepNode <> 0) Then
    State.Values(StepNode) = EmitValue(Unit, State, StepNode, Label & ".step", Label & ".end")
    AddLine State, "  %" & Label & ".up = icmp sge i128 " & State.Values(StepNode) & ", 0"
    EmitForStart = Unit.Nodes(StepNode).NextSibling
  Else
    AddLine State, "  %" & Label & ".up = icmp sge i128 1, 0"
    EmitForStart = Unit.Nodes(EndNode).NextSibling
  End If
  EmitCheckFits State, State.Values(EndNode), Unit.Nodes(Declaration).Flags, Label & ".limitfits", Label & ".end"
  If (StepNode <> 0) Then EmitCheckFits State, State.Values(StepNode), Unit.Nodes(Declaration).Flags, Label & ".stepfits", Label & ".end"
  EmitStore Unit, State, StartValue, Declaration, Label & ".first", Label & ".end"
  AddLine State, "  br label %" & Label & ".head"
  AddLine State, Label & ".head:"
  Counter = LoadVariable(Unit, State, Declaration)
  AddLine State, "  %" & Label & ".below = icmp sle i128 " & Counter & ", " & State.Values(EndNode)
  AddLine State, "  %" & Label & ".above = icmp sge i128 " & Counter & ", " & State.Values(EndNode)
  AddLine State, "  %" & Label & ".go = select i1 %" & Label & ".up, i1 %" & Label & ".below, i1 %" & Label & ".above"
  AddLine State, "  br i1 %" & Label & ".go, label %" & Label & ".body, label %" & Label & ".end"
  AddLine State, Label & ".body:"
End Function

'Writes the Next of a For loop: adds the step to the counter and goes back to the head. A counter that
'would not fit its type is error 6 and leaves the loop; the counter keeps its last value (as in VB6).
Private Sub EmitForNext(Unit As SourceUnit, State As EmitState, ByVal LoopNode As Long, ByVal Label As String)
  Dim StepNode As Long
  Dim StepValue As String
  Dim Counter As String

  StepNode = Unit.Nodes(Unit.Nodes(Unit.Nodes(LoopNode).FirstChild).NextSibling).NextSibling
  StepValue = "1"
  If (StepNode <> 0) Then
    If (Unit.Nodes(StepNode).Kind = NODE_FOR_VALUE) Then StepValue = State.Values(StepNode)
  End If
  Counter = LoadVariable(Unit, State, Unit.Nodes(LoopNode).Link)
  AddLine State, "  %" & Label & ".next = add i128 " & Counter & ", " & StepValue
  EmitStore Unit, State, "%" & Label & ".next", Unit.Nodes(LoopNode).Link, Label & ".count", Label & ".end"
  AddLine State, "  br label %" & Label & ".head"
End Sub

'Works out the expression of Node (its first node in Flags, its top node in Extra) and returns its IR
'value. A run-time error in it jumps to ErrorLabel; Prefix names its exits. Leaves the block open.
Private Function EmitValue(Unit As SourceUnit, State As EmitState, ByVal Node As Long, ByVal Prefix As String, ByVal ErrorLabel As String) As String
  EmitExpression Unit, State, Unit.Nodes(Node).Flags, Unit.Nodes(Node).Extra, Prefix
  EmitValue = State.Values(Unit.Nodes(Node).Extra)
  AddLine State, "  br label %" & Prefix & ".ok"
  EmitErrorExits State, Prefix, ErrorLabel
  AddLine State, Prefix & ".ok:"
End Function

'Stores a 128-bit value in the variable of a Dim node when it fits the variable's type; otherwise stores
'error 6 and jumps to ErrorLabel. Prefix names its blocks. Leaves the block after the store open.
Private Sub EmitStore(Unit As SourceUnit, State As EmitState, ByVal Value As String, ByVal Declaration As Long, ByVal Prefix As String, ByVal ErrorLabel As String)
  Dim TypeCode As Long

  TypeCode = Unit.Nodes(Declaration).Flags
  EmitCheckFits State, Value, TypeCode, Prefix, ErrorLabel
  AddLine State, "  %" & Prefix & ".value = trunc i128 " & Value & " to " & IRType(TypeCode)
  AddLine State, "  store " & IRType(TypeCode) & " %" & Prefix & ".value, ptr " & VariableName(Unit, Declaration)
End Sub

'Goes on when a 128-bit value fits a type; otherwise stores error 6 and jumps to ErrorLabel. Prefix names
'its blocks. Leaves the block where it fits open.
Private Sub EmitCheckFits(State As EmitState, ByVal Value As String, ByVal TypeCode As Long, ByVal Prefix As String, ByVal ErrorLabel As String)
  AddLine State, "  %" & Prefix & ".low = icmp sge i128 " & Value & ", " & TypeSmallest(TypeCode)
  AddLine State, "  %" & Prefix & ".high = icmp sle i128 " & Value & ", " & TypeLargest(TypeCode)
  AddLine State, "  %" & Prefix & ".fits = and i1 %" & Prefix & ".low, %" & Prefix & ".high"
  AddLine State, "  br i1 %" & Prefix & ".fits, label %" & Prefix & ".store, label %" & Prefix & ".overflow"
  AddLine State, Prefix & ".overflow:"
  AddLine State, "  store i32 " & CStr(ERROR_OVERFLOW) & ", ptr %ctx"
  AddLine State, "  br label %" & ErrorLabel
  AddLine State, Prefix & ".store:"
End Sub

'Returns the IR name of a variable's memory, made from the number of its Dim node, so any name works: %v for
'a variable of a procedure, @m<unit>.g for one of a module (this one or another), %a for a ByRef parameter
'(the address passed to it).
Private Function VariableName(Unit As SourceUnit, ByVal Declaration As Long) As String
  Dim Parent As Long

  Parent = Unit.Nodes(Declaration).Parent
  If (Unit.Nodes(Declaration).Link = PARAMETER_BYREF) Then
    VariableName = "%a" & CStr(Declaration)
  ElseIf ((Parent = Unit.Root) Or (Unit.Nodes(Parent).Kind = NODE_FOREIGN)) Then
    VariableName = "@" & ModulePrefix(Unit, Declaration) & ".g" & CStr(NumberInModule(Unit, Declaration))
  Else
    VariableName = "%v" & CStr(Declaration)
  End If
End Function

'Returns the IR type of a whole-number type.
Private Function IRType(ByVal TypeCode As Long) As String
  IRType = "i" & CStr(TypeBits(TypeCode))
End Function

'Returns a new %t name for an IR value.
Private Function NewTemp(State As EmitState) As String
  State.Temp = (State.Temp + 1)
  NewTemp = "%t" & CStr(State.Temp)
End Function

'Adds a line to the IR, making room as needed.
Private Sub AddLine(State As EmitState, ByVal Text As String)
  If (State.Count > UBound(State.Lines)) Then ReDim Preserve State.Lines(0 To (State.Count * 2&)) As String
  State.Lines(State.Count) = Text
  State.Count = (State.Count + 1)
End Sub
