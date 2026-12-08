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

'The IR being written for one unit.
Private Type EmitState
  Lines() As String
  Count As Long
  Values() As String     'per node: the IR value of an expression node (a constant or %name)
  Temp As Long           'the last number used for a %t name
End Type

'Returns the LLVM IR of the program's Main procedure. Function Main returns an i32; Sub Main returns nothing.
Public Function EmitProgram(Unit As SourceUnit, ByVal MainNode As Long) As String
  Dim State As EmitState
  Dim Statement As Long
  Dim Number As Long

  ReDim State.Lines(0 To 63) As String
  ReDim State.Values(1 To Unit.NodeCount) As String
  AddLine State, "declare {i128, i1} @llvm.sadd.with.overflow.i128(i128, i128)"
  AddLine State, "declare {i128, i1} @llvm.ssub.with.overflow.i128(i128, i128)"
  AddLine State, "declare {i128, i1} @llvm.smul.with.overflow.i128(i128, i128)"
  AddLine State, ""
  If (Unit.Nodes(MainNode).Kind = NODE_FUNCTION) Then
    AddLine State, "define i32 " & IR_MAIN_NAME & "(ptr %ctx) {"
    AddLine State, "entry:"
    AddLine State, "  %Main = alloca i32"
    AddLine State, "  store i32 0, ptr %Main"
  Else
    AddLine State, "define void " & IR_MAIN_NAME & "(ptr %ctx) {"
    AddLine State, "entry:"
  End If
  AddLine State, "  br label %s1"
  Statement = Unit.Nodes(MainNode).FirstChild
  Number = 1
  Do While (Statement <> 0)
    AddLine State, "s" & CStr(Number) & ":"
    If (Unit.Nodes(Statement).Kind = NODE_ASSIGNMENT) Then EmitAssignment Unit, State, Statement, Number
    AddLine State, "  br label %s" & CStr(Number + 1)
    Statement = Unit.Nodes(Statement).NextSibling
    Number = (Number + 1)
  Loop
  AddLine State, "s" & CStr(Number) & ":"
  If (Unit.Nodes(MainNode).Kind = NODE_FUNCTION) Then
    AddLine State, "  %result = load i32, ptr %Main"
    AddLine State, "  ret i32 %result"
  Else
    AddLine State, "  ret void"
  End If
  AddLine State, "}"
  ReDim Preserve State.Lines(0 To (State.Count - 1)) As String
  EmitProgram = Join(State.Lines, vbLf) & vbLf
End Function

'Writes Main = <expression> as statement Number: works out the expression, checks that it fits in a Long
'and stores it. Any overflow abandons the statement (error 6). Ends by jumping to the next statement.
Private Sub EmitAssignment(Unit As SourceUnit, State As EmitState, ByVal Statement As Long, ByVal Number As Long)
  Dim Prefix As String
  Dim Value As String
  Dim Fits As String

  Prefix = "s" & CStr(Number)
  EmitExpression Unit, State, Unit.Nodes(Statement).Flags, Unit.Nodes(Statement).Extra, Prefix
  Value = State.Values(Unit.Nodes(Statement).Extra)
  Fits = NewTemp(State)
  AddLine State, "  " & Fits & ".low = icmp sge i128 " & Value & ", -2147483648"
  AddLine State, "  " & Fits & ".high = icmp sle i128 " & Value & ", 2147483647"
  AddLine State, "  " & Fits & " = and i1 " & Fits & ".low, " & Fits & ".high"
  AddLine State, "  br i1 " & Fits & ", label %" & Prefix & ".store, label %" & Prefix & ".overflow"
  AddLine State, Prefix & ".store:"
  AddLine State, "  " & Fits & ".value = trunc i128 " & Value & " to i32"
  AddLine State, "  store i32 " & Fits & ".value, ptr %Main"
  AddLine State, "  br label %" & Prefix & ".end"
  AddLine State, Prefix & ".overflow:"
  AddLine State, "  store i32 " & CStr(ERROR_OVERFLOW) & ", ptr %ctx"
  AddLine State, "  br label %" & Prefix & ".end"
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
        State.Values(Node) = NumberText(Unit, Node)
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
    End Select
  Next Node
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
