Attribute VB_Name = "SyntaxDump"
' /dump:syntax (Target-Design 5.11, 9.3 "pass dumps"): the syntax trees of the
' project's own source files as text, for tests. Library files are left out,
' unless the project is the library itself. Each file starts with a line
' "== <path>"; each node is one line, indented two spaces per level:
' "<kind>[(<flags>)] <line>:<column>", and for a node without children its
' text (CR, LF, tab and \ written \r, \n, \t, \\). An absent optional child is
' a line "none". The tree is walked with a stack of its own, not by
' recursion, so its depth never meets the seed's stack.
'
' Shared source: this module keeps to the profile of Target-Design 5.7.
Option Explicit

' Writes the dump to the standard output.
Public Sub WriteSyntaxDump()
    Dim Builder As TextBuilder
    Dim File As Long
    For File = SourceLoad.FirstModuleIndex() To SourceLoad.FileCount() - 1
        If Not SourceLoad.FileInLibrary(File) Then
            TextBuffer.AppendLine Builder, "== " & SourceLoad.FileShownPath(File)
            DumpTree Builder, File
        End If
    Next
    HostConsole.WriteOut TextBuffer.BuiltText(Builder)
End Sub

' Writes one file's tree.
Private Sub DumpTree(Builder As TextBuilder, ByVal File As Long)
    Dim Pending() As Long
    Dim Depths() As Long
    Dim PendingCount As Long
    Dim Node As Long
    Dim Depth As Long
    Dim Item As SyntaxNode
    Dim Index As Long
    Dim Text As String
    Node = SyntaxTree.TreeRoot(File)
    If Node = NoNode Then Exit Sub
    Text = SourceLoad.FileText(File)
    ReDim Pending(0 To 63)
    ReDim Depths(0 To 63)
    Pending(0) = Node
    Depths(0) = 0
    PendingCount = 1
    Do While PendingCount > 0
        PendingCount = PendingCount - 1
        Node = Pending(PendingCount)
        Depth = Depths(PendingCount)
        If Node = NoNode Then
            TextBuffer.AppendLine Builder, Space$(2 * Depth) & "none"
        Else
            SyntaxTree.GetNode File, Node, Item
            TextBuffer.AppendLine Builder, Space$(2 * Depth) & NodeLine(File, Item, Text)
            ' The children go on the stack last first, so the first comes out first.
            If PendingCount + Item.ChildCount > UBound(Pending) Then
                ReDim Preserve Pending(0 To 2 * (PendingCount + Item.ChildCount))
                ReDim Preserve Depths(0 To 2 * (PendingCount + Item.ChildCount))
            End If
            For Index = Item.ChildCount - 1 To 0 Step -1
                Pending(PendingCount) = SyntaxTree.ChildOf(File, Item, Index)
                Depths(PendingCount) = Depth + 1
                PendingCount = PendingCount + 1
            Next
        End If
    Loop
End Sub

' A node's line: kind, flags, position, and the text of a node without children.
Private Function NodeLine(ByVal File As Long, Item As SyntaxNode, Text As String) As String
    Dim Line As Long
    Dim Column As Long
    Dim Offset As Long
    Dim Finish As Long
    Dim Token As SourceToken
    Dim Label As String
    Dim Flags As String
    If Item.FirstToken < SourceScan.TokenCount(File) Then
        SourceScan.GetToken File, Item.FirstToken, Token
        Offset = Token.Start
    Else
        Offset = Len(Text)
    End If
    SourceLoad.FilePosition File, Offset, Line, Column
    Label = KindName(Item.Kind)
    Flags = FlagsText(Item)
    If Len(Flags) > 0 Then Label = Label & "(" & Flags & ")"
    NodeLine = Label & " " & Line & ":" & Column
    If Item.ChildCount = 0 And Item.LastToken >= Item.FirstToken Then
        SourceScan.GetToken File, Item.LastToken, Token
        Finish = Token.Start + Token.Length
        NodeLine = NodeLine & " " & TextBuffer.EscapedText(Mid$(Text, Offset + 1, Finish - Offset))
    End If
End Function

' A node kind's name.
Private Function KindName(ByVal Kind As Long) As String
    Select Case Kind
    Case NodeModule: KindName = "Module"
    Case NodeProcedure: KindName = "Procedure"
    Case NodeParameters: KindName = "Parameters"
    Case NodeParameter: KindName = "Parameter"
    Case NodeAsType: KindName = "AsType"
    Case NodeTypeName: KindName = "TypeName"
    Case NodeBlock: KindName = "Block"
    Case NodeLabel: KindName = "Label"
    Case NodeAssignment: KindName = "Assignment"
    Case NodeCallStatement: KindName = "Call"
    Case NodeIf: KindName = "If"
    Case NodeElseIf: KindName = "ElseIf"
    Case NodeElse: KindName = "Else"
    Case NodeSelect: KindName = "Select"
    Case NodeCase: KindName = "Case"
    Case NodeCaseTest: KindName = "CaseTest"
    Case NodeFor: KindName = "For"
    Case NodeForEach: KindName = "ForEach"
    Case NodeNext: KindName = "Next"
    Case NodeDo: KindName = "Do"
    Case NodeWhile: KindName = "While"
    Case NodeWith: KindName = "With"
    Case NodeGoTo: KindName = "GoTo"
    Case NodeGoSub: KindName = "GoSub"
    Case NodeReturn: KindName = "Return"
    Case NodeOnGoTo: KindName = "OnGoTo"
    Case NodeExit: KindName = "Exit"
    Case NodeStop: KindName = "Stop"
    Case NodeEnd: KindName = "End"
    Case NodeVariables: KindName = "Variables"
    Case NodeVariable: KindName = "Variable"
    Case NodeBounds: KindName = "Bounds"
    Case NodeBound: KindName = "Bound"
    Case NodeConst: KindName = "Const"
    Case NodeConstItem: KindName = "ConstItem"
    Case NodeError: KindName = "Error"
    Case NodeAttribute: KindName = "Attribute"
    Case NodeOption: KindName = "Option"
    Case NodeLiteral: KindName = "Literal"
    Case NodeName: KindName = "Name"
    Case NodeMember: KindName = "Member"
    Case NodeIndex: KindName = "Index"
    Case NodeArgument: KindName = "Argument"
    Case NodeMissingArgument: KindName = "MissingArgument"
    Case NodeBinary: KindName = "Binary"
    Case NodeUnary: KindName = "Unary"
    Case NodeParenthesis: KindName = "Parenthesis"
    Case NodeNew: KindName = "New"
    Case NodeTypeOf: KindName = "TypeOf"
    Case NodeAddressOf: KindName = "AddressOf"
    Case NodeHeader: KindName = "Header"
    Case NodeTypeBlock: KindName = "Type"
    Case NodeEnumBlock: KindName = "Enum"
    Case NodeEnumMember: KindName = "EnumMember"
    Case NodeDeclare: KindName = "Declare"
    Case NodeEvent: KindName = "Event"
    Case NodeImplements: KindName = "Implements"
    Case NodeDefType: KindName = "DefType"
    Case NodeLetterRange: KindName = "LetterRange"
    Case NodeOnError: KindName = "OnError"
    Case NodeResume: KindName = "Resume"
    Case NodeErrorStatement: KindName = "ErrorStatement"
    Case NodeReDim: KindName = "ReDim"
    Case NodeReDimItem: KindName = "ReDimItem"
    Case NodeErase: KindName = "Erase"
    Case NodeRaiseEvent: KindName = "RaiseEvent"
    Case NodeOpen: KindName = "Open"
    Case NodeClose: KindName = "Close"
    Case NodePrintFile: KindName = "PrintFile"
    Case NodeInputFile: KindName = "InputFile"
    Case NodeLineInput: KindName = "LineInput"
    Case NodeGetPut: KindName = "GetPut"
    Case NodeSeek: KindName = "Seek"
    Case NodeLock: KindName = "Lock"
    Case NodeWidth: KindName = "Width"
    Case NodeRename: KindName = "Rename"
    Case NodeOutputList: KindName = "OutputList"
    Case NodeOutputItem: KindName = "OutputItem"
    Case NodeSpc: KindName = "Spc"
    Case NodeTab: KindName = "Tab"
    Case NodeAsmBlock: KindName = "AsmBlock"
    Case NodeAsmText: KindName = "AsmText"
    Case NodeNativeType: KindName = "NativeType"
    Case NodeNativeOption: KindName = "NativeOption"
    Case NodeOperator: KindName = "Operator"
    Case NodeOperatorSymbol: KindName = "OperatorSymbol"
    Case NodeLiteralBlock: KindName = "LiteralBlock"
    Case NodeLiteralItem: KindName = "LiteralItem"
    Case NodeSyncLock: KindName = "SyncLock"
    Case NodeCallNew: KindName = "CallNew"
    Case Else: KindName = "Kind" & Kind
    End Select
End Function

' A node's flags in words, or "".
Private Function FlagsText(Item As SyntaxNode) As String
    Dim Flags As Long
    Dim Words As String
    Flags = Item.Flags
    Select Case Item.Kind
    Case NodeProcedure, NodeDeclare, NodeOperator
        Select Case Flags And (VisibilityUnit - 1)
        Case ProcedureSub: Words = "Sub"
        Case ProcedureFunction: Words = "Function"
        Case ProcedureGet: Words = "Property Get"
        Case ProcedureLet: Words = "Property Let"
        Case ProcedureSet: Words = "Property Set"
        Case ProcedureConvert: Words = "Convert"
        End Select
        Select Case (Flags \ VisibilityUnit) And 15
        Case VisibilityPublic: Words = Words & " Public"
        Case VisibilityPrivate: Words = Words & " Private"
        Case VisibilityFriend: Words = Words & " Friend"
        Case VisibilityGlobal: Words = Words & " Global"
        End Select
        If (Flags And ProcedureStatic) <> 0 Then Words = Words & " Static"
        If (Flags And ProcedureAsm) <> 0 Then Words = Words & " Asm"
        If (Flags And ProcedureIntrinsic) <> 0 Then Words = Words & " Intrinsic"
    Case NodeBinary, NodeUnary
        Words = OperatorText(Flags)
    Case NodeAssignment
        Select Case Flags
        Case AssignLet: Words = "Let"
        Case AssignSet: Words = "Set"
        Case AssignLSet: Words = "LSet"
        Case AssignRSet: Words = "RSet"
        End Select
    Case NodeCallStatement
        If (Flags And CallWithKeyword) <> 0 Then Words = "Call"
        If (Flags And CallPrintList) <> 0 Then Words = "Print"
    Case NodeIf
        If Flags = IfOnOneLine Then Words = "OneLine"
    Case NodeCase
        If Flags = CaseElse Then Words = "Else"
    Case NodeCaseTest
        If Flags = CaseRange Then
            Words = "Range"
        ElseIf (Flags And 15) = CaseCompare Then
            Words = "Is " & OperatorText(Flags \ 16)
        End If
    Case NodeFor, NodeForEach
        If Flags = ForSharedNext Then Words = "SharedNext"
    Case NodeDo
        If (Flags And DoWhileFirst) <> 0 Then Words = "While first"
        If (Flags And DoUntilFirst) <> 0 Then Words = "Until first"
        If (Flags And DoWhileLast) <> 0 Then Words = "While last"
        If (Flags And DoUntilLast) <> 0 Then Words = "Until last"
    Case NodeOnGoTo
        If Flags = OnGoSub Then Words = "GoSub"
    Case NodeExit, NodeOption, NodeDefType, NodePrintFile, NodeGetPut, NodeLock, NodeConst, NodeTypeBlock, NodeEnumBlock, _
         NodeNativeType, NodeNativeOption
        If Flags <> 0 Then Words = Keywords.KeywordSpelling(Flags)
    Case NodeVariables
        Words = Keywords.KeywordSpelling(Flags And (DeclareWithEvents - 1))
        If (Flags And DeclareWithEvents) <> 0 Then Words = Words & " WithEvents"
    Case NodeMember
        If (Flags And MemberBang) <> 0 Then Words = "!"
        If (Flags And MemberOfWith) <> 0 Then Words = WithWord(Words, "With")
    Case NodeArgument
        If (Flags And ArgumentNamed) <> 0 Then Words = "Named"
        If (Flags And ArgumentByVal) <> 0 Then Words = WithWord(Words, "ByVal")
    Case NodeParameter
        If (Flags And ParameterOptional) <> 0 Then Words = WithWord(Words, "Optional")
        If (Flags And ParameterByVal) <> 0 Then Words = WithWord(Words, "ByVal")
        If (Flags And ParameterByRef) <> 0 Then Words = WithWord(Words, "ByRef")
        If (Flags And ParameterParamArray) <> 0 Then Words = WithWord(Words, "ParamArray")
        If (Flags And ParameterArray) <> 0 Then Words = WithWord(Words, "Array")
    Case NodeAsType
        If Flags = AsNew Then Words = "New"
    Case NodeOnError
        If (Flags And OnErrorLocal) <> 0 Then Words = "Local"
        If (Flags And OnErrorGoTo) <> 0 Then Words = WithWord(Words, "GoTo")
        If (Flags And OnErrorResumeNext) <> 0 Then Words = WithWord(Words, "Resume Next")
    Case NodeResume
        If Flags = ResumeNext Then Words = "Next"
    Case NodeReDim
        If Flags = ReDimPreserve Then Words = "Preserve"
    Case NodeOutputItem
        If Flags = OutputSemicolon Then Words = ";"
        If Flags = OutputComma Then Words = ","
    End Select
    FlagsText = Words
End Function

' An operator as written.
Private Function OperatorText(ByVal Operator As Long) As String
    Select Case Operator
    Case OperatorImp: OperatorText = "Imp"
    Case OperatorEqv: OperatorText = "Eqv"
    Case OperatorXor: OperatorText = "Xor"
    Case OperatorOr: OperatorText = "Or"
    Case OperatorAnd: OperatorText = "And"
    Case OperatorNot: OperatorText = "Not"
    Case OperatorEqual: OperatorText = "="
    Case OperatorNotEqual: OperatorText = "<>"
    Case OperatorLess: OperatorText = "<"
    Case OperatorGreater: OperatorText = ">"
    Case OperatorLessEqual: OperatorText = "<="
    Case OperatorGreaterEqual: OperatorText = ">="
    Case OperatorLike: OperatorText = "Like"
    Case OperatorIs: OperatorText = "Is"
    Case OperatorJoin: OperatorText = "&"
    Case OperatorAdd: OperatorText = "+"
    Case OperatorSubtract: OperatorText = "-"
    Case OperatorModulo: OperatorText = "Mod"
    Case OperatorIntegerDivide: OperatorText = "\"
    Case OperatorMultiply: OperatorText = "*"
    Case OperatorDivide: OperatorText = "/"
    Case OperatorNegate: OperatorText = "-"
    Case OperatorPower: OperatorText = "^"
    End Select
End Function

' Words with one more word, a space between them.
Private Function WithWord(Words As String, Word As String) As String
    If Len(Words) = 0 Then
        WithWord = Word
    Else
        WithWord = Words & " " & Word
    End If
End Function
