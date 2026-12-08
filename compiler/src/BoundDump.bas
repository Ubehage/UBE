Attribute VB_Name = "BoundDump"
' /dump:bound (Target-Design 5.11, 9.3 "pass dumps"): the bound trees of P7,
' as text, for tests. Library files are left out, unless the project is the
' library itself. Each file starts with a line "== <path>"; each procedure
' with a body follows in the order of the source, as a line "<kind> <name>
' <line>:<column>", and its tree below it, each node a line indented two
' spaces more than its parent:
' "<kind>[(<detail>)][ <name>][ As <type>] <line>:<column>", the position
' being that of the syntax the node was made from. The detail is a
' constant's value (as /dump:symbols writes it), a conversion's method, an
' operator and Wide64, an assignment's word, an Exit's word, a statement
' form's kind; the name is the symbol a node names. A list entry that is
' absent is the line "-".
'
' Shared source: this module keeps to the profile of Target-Design 5.7.
Option Explicit

' Writes the dump to the standard output.
Public Sub WriteBoundDump()
    Dim Builder As TextBuilder
    Dim File As Long
    Dim Item As Long
    Dim Count As Long
    Dim Procedure As Long
    Count = BoundTree.BoundTreeCount()
    For File = SourceLoad.FirstModuleIndex() To SourceLoad.FileCount() - 1
        If Not SourceLoad.FileInLibrary(File) Then
            TextBuffer.AppendLine Builder, "== " & SourceLoad.FileShownPath(File)
            For Item = 0 To Count - 1
                Procedure = BoundTree.BoundProcedureOf(Item)
                If Symbols.FileOfSymbol(Procedure) = File Then
                    TextBuffer.AppendLine Builder, ProcedureLine(File, Procedure)
                    DumpNode Builder, File, Item, BoundTree.BoundRootOf(Item), 1
                End If
            Next
        End If
    Next
    HostConsole.WriteOut TextBuffer.BuiltText(Builder)
End Sub

' A procedure's heading line.
Private Function ProcedureLine(ByVal File As Long, ByVal Procedure As Long) As String
    Dim Symbol As SymbolRecord
    Dim Token As SourceToken
    Dim Line As Long
    Dim Column As Long
    Dim Kind As String
    Symbols.GetSymbol Procedure, Symbol
    Select Case Symbol.Kind
    Case SymbolOperator: Kind = "Operator"
    Case SymbolConvert: Kind = "Convert"
    Case Else
        Select Case Symbol.Flags And (VisibilityUnit - 1)
        Case ProcedureSub: Kind = "Sub"
        Case ProcedureFunction: Kind = "Function"
        Case ProcedureGet: Kind = "Property Get"
        Case ProcedureLet: Kind = "Property Let"
        Case ProcedureSet: Kind = "Property Set"
        Case Else: Kind = "Procedure"
        End Select
    End Select
    ProcedureLine = Kind & " " & SymbolName(Procedure)
    If Symbol.NameToken >= 0 Then
        SourceScan.GetToken File, Symbol.NameToken, Token
        SourceLoad.FilePosition File, Token.Start, Line, Column
        ProcedureLine = ProcedureLine & " " & Line & ":" & Column
    End If
End Function

' Writes a node and, below it, its operands and lists. The depth of a tree is
' that of its syntax, which the parser limits.
Private Sub DumpNode(Builder As TextBuilder, ByVal File As Long, ByVal Item As Long, ByVal Index As Long, ByVal Depth As Long)
    Dim Node As BoundNode
    If Index = NoBound Then
        TextBuffer.AppendLine Builder, Space$(2 * Depth) & "-"
        Exit Sub
    End If
    BoundTree.GetBoundNode Item, Index, Node
    TextBuffer.AppendLine Builder, Space$(2 * Depth) & NodeLine(File, Item, Node)
    Select Case Node.Kind
    Case BoundField, BoundConvert, BoundUnary, BoundWithObject, BoundTemporary, BoundCallStatement, BoundErrorStatement
        DumpNode Builder, File, Item, Node.First, Depth + 1
    Case BoundBinary, BoundWhile, BoundWith, BoundSyncLock, BoundAssign
        DumpNode Builder, File, Item, Node.First, Depth + 1
        DumpNode Builder, File, Item, Node.Second, Depth + 1
    Case BoundIf, BoundDo, BoundForEach, BoundCaseTest
        DumpNode Builder, File, Item, Node.First, Depth + 1
        DumpNode Builder, File, Item, Node.Second, Depth + 1
        If Node.Kind <> BoundCaseTest Or Node.Second <> NoBound Then DumpNode Builder, File, Item, Node.Third, Depth + 1
    Case BoundElement
        DumpNode Builder, File, Item, Node.First, Depth + 1
        DumpList Builder, File, Item, Node.Second, Node.Third, Depth + 1
    Case BoundCall, BoundOnGoTo
        If Node.Kind = BoundOnGoTo Then DumpNode Builder, File, Item, Node.First, Depth + 1
        If Node.Kind = BoundCall Then DumpList Builder, File, Item, Node.Second, Node.Third, Depth + 1
    Case BoundParamArray, BoundNotBuilt, BoundBlock, BoundReDim, BoundErase, BoundStatementForm
        DumpList Builder, File, Item, Node.First, Node.Second, Depth + 1
    Case BoundSelect
        DumpNode Builder, File, Item, Node.First, Depth + 1
        DumpList Builder, File, Item, Node.Second, Node.Third, Depth + 1
    Case BoundCase
        DumpList Builder, File, Item, Node.First, Node.Second, Depth + 1
        DumpNode Builder, File, Item, Node.Third, Depth + 1
    Case BoundFor
        DumpNode Builder, File, Item, Node.First, Depth + 1
        DumpList Builder, File, Item, Node.Second, 3, Depth + 1
        DumpNode Builder, File, Item, Node.Third, Depth + 1
    Case BoundReDimItem
        DumpNode Builder, File, Item, Node.First, Depth + 1
        DumpList Builder, File, Item, Node.Second, 2 * Node.Third, Depth + 1
    End Select
End Sub

Private Sub DumpList(Builder As TextBuilder, ByVal File As Long, ByVal Item As Long, ByVal First As Long, ByVal Count As Long, ByVal Depth As Long)
    Dim Index As Long
    For Index = 0 To Count - 1
        DumpNode Builder, File, Item, BoundTree.BoundListEntry(Item, First + Index), Depth
    Next
End Sub

' A node's line.
Private Function NodeLine(ByVal File As Long, ByVal Item As Long, Node As BoundNode) As String
    Dim Text As String
    Dim Detail As String
    Dim Value As ConstantValue
    Dim Index As Long
    Dim Line As Long
    Dim Column As Long
    Text = KindText(Node.Kind)
    Select Case Node.Kind
    Case BoundConstant
        If Node.Constant <> NoBound Then
            BoundTree.GetBoundValue Item, Node.Constant, Value
            Detail = SymbolDump.ValueText(Value)
        Else
            Detail = "?"
        End If
    Case BoundConvert
        Detail = ConversionText(Node.Rule)
    Case BoundBinary, BoundUnary
        Detail = OperatorText(Node.Rule And 255)
        If (Node.Flags And BoundWide64) <> 0 Then Detail = Detail & ", Wide64"
    Case BoundAssign
        Select Case Node.Rule
        Case AssignSet: Detail = "Set"
        Case AssignLSet: Detail = "LSet"
        Case AssignRSet: Detail = "RSet"
        Case Else: Detail = "Let"
        End Select
    Case BoundExit
        Detail = Keywords.KeywordSpelling(Node.Rule)
    Case BoundStatementForm
        Detail = "node " & Node.Rule
    Case BoundOnError, BoundResume, BoundDo, BoundCaseTest, BoundCase, BoundReDim, BoundOnGoTo
        If Node.Rule <> 0 Then Detail = "flags " & Node.Rule
    End Select
    If Len(Detail) > 0 Then Text = Text & "(" & Detail & ")"
    Select Case Node.Kind
    Case BoundConstant, BoundVariable, BoundResult, BoundCall, BoundGoTo, BoundGoSub, BoundLabel, BoundOnError, BoundResume, BoundMissing
        If Node.First >= 0 Then Text = Text & " " & SymbolName(Node.First)
    Case BoundField
        Text = Text & " " & SymbolName(Node.Second)
    Case BoundNotBuilt
        Text = Text & " " & SyntaxText(File, Node.Syntax)
    End Select
    If Node.Kind = BoundOnGoTo Then
        For Index = 0 To Node.Third - 1
            Text = Text & " " & SymbolName(BoundTree.BoundListEntry(Item, Node.Second + Index))
        Next
    End If
    If Node.TypeId <> NoType Then Text = Text & " As " & TypeTable.TypeText(Node.TypeId)
    If Node.Syntax <> NoNode Then
        SourceLoad.FilePosition File, DeclaredValues.NodeStart(File, Node.Syntax), Line, Column
        Text = Text & " " & Line & ":" & Column
    End If
    NodeLine = Text
End Function

' A symbol's name as first written, "?" for none.
Private Function SymbolName(ByVal Symbol As Long) As String
    If Symbol < 0 Then
        SymbolName = "?"
    ElseIf Symbols.SymbolNameOf(Symbol) = FileNames.NoName Then
        SymbolName = "?"
    Else
        SymbolName = ProjectNames.BuildNameSpelling(Symbols.SymbolNameOf(Symbol))
    End If
End Function

' The source text of a syntax node, its lines joined by spaces.
Private Function SyntaxText(ByVal File As Long, ByVal Syntax As Long) As String
    Dim Text As String
    If Syntax = NoNode Then Exit Function
    Text = Mid$(SourceLoad.FileText(File), DeclaredValues.NodeStart(File, Syntax) + 1, DeclaredValues.NodeLength(File, Syntax))
    Text = Replace(Text, vbCrLf, " ", 1, -1, vbBinaryCompare)
    Text = Replace(Text, vbLf, " ", 1, -1, vbBinaryCompare)
    SyntaxText = Replace(Text, vbCr, " ", 1, -1, vbBinaryCompare)
End Function

Private Function KindText(ByVal Kind As Long) As String
    Select Case Kind
    Case BoundConstant: KindText = "Constant"
    Case BoundVariable: KindText = "Variable"
    Case BoundResult: KindText = "Result"
    Case BoundField: KindText = "Field"
    Case BoundElement: KindText = "Element"
    Case BoundCall: KindText = "Call"
    Case BoundConvert: KindText = "Convert"
    Case BoundBinary: KindText = "Binary"
    Case BoundUnary: KindText = "Unary"
    Case BoundWasError: KindText = "WasError"
    Case BoundWithObject: KindText = "WithObject"
    Case BoundTemporary: KindText = "Temporary"
    Case BoundMissing: KindText = "Missing"
    Case BoundParamArray: KindText = "ParamArray"
    Case BoundNotBuilt: KindText = "NotBuilt"
    Case BoundBlock: KindText = "Block"
    Case BoundAssign: KindText = "Assign"
    Case BoundCallStatement: KindText = "CallStatement"
    Case BoundIf: KindText = "If"
    Case BoundSelect: KindText = "Select"
    Case BoundCase: KindText = "Case"
    Case BoundCaseTest: KindText = "CaseTest"
    Case BoundFor: KindText = "For"
    Case BoundForEach: KindText = "ForEach"
    Case BoundDo: KindText = "Do"
    Case BoundWhile: KindText = "While"
    Case BoundWith: KindText = "With"
    Case BoundSyncLock: KindText = "SyncLock"
    Case BoundGoTo: KindText = "GoTo"
    Case BoundGoSub: KindText = "GoSub"
    Case BoundOnGoTo: KindText = "OnGoTo"
    Case BoundReturn: KindText = "Return"
    Case BoundExit: KindText = "Exit"
    Case BoundStop: KindText = "Stop"
    Case BoundEnd: KindText = "End"
    Case BoundLabel: KindText = "Label"
    Case BoundOnError: KindText = "OnError"
    Case BoundResume: KindText = "Resume"
    Case BoundErrorStatement: KindText = "ErrorStatement"
    Case BoundReDim: KindText = "ReDim"
    Case BoundReDimItem: KindText = "ReDimItem"
    Case BoundErase: KindText = "Erase"
    Case BoundStatementForm: KindText = "StatementForm"
    Case BoundAsm: KindText = "Asm"
    Case Else: KindText = "Kind" & Kind
    End Select
End Function

Private Function ConversionText(ByVal Method As Long) As String
    Select Case Method
    Case ConvertSame: ConversionText = "Same"
    Case ConvertExact: ConversionText = "Exact"
    Case ConvertRangeChecked: ConversionText = "RangeChecked"
    Case ConvertRoundToEven: ConversionText = "RoundToEven"
    Case ConvertFloatRound: ConversionText = "FloatRound"
    Case ConvertScaled: ConversionText = "Scaled"
    Case ConvertToDecimal: ConversionText = "ToDecimal"
    Case ConvertToDate: ConversionText = "ToDate"
    Case ConvertToBoolean: ConversionText = "ToBoolean"
    Case ConvertFromBoolean: ConversionText = "FromBoolean"
    Case ConvertParseText: ConversionText = "ParseText"
    Case ConvertFormatText: ConversionText = "FormatText"
    Case ConvertEmpty: ConversionText = "Empty"
    Case ConvertToVariant: ConversionText = "ToVariant"
    Case ConvertFromVariant: ConversionText = "FromVariant"
    Case ConvertDefaultMember: ConversionText = "DefaultMember"
    Case ConvertObjectReference: ConversionText = "ObjectReference"
    Case ConvertAlwaysFails: ConversionText = "AlwaysFails"
    Case Else: ConversionText = "Method" & Method
    End Select
End Function

Private Function OperatorText(ByVal Operation As Long) As String
    Select Case Operation
    Case OperatorAdd: OperatorText = "Add"
    Case OperatorSubtract: OperatorText = "Subtract"
    Case OperatorMultiply: OperatorText = "Multiply"
    Case OperatorDivide: OperatorText = "Divide"
    Case OperatorIntegerDivide: OperatorText = "IntegerDivide"
    Case OperatorModulo: OperatorText = "Mod"
    Case OperatorPower: OperatorText = "Power"
    Case OperatorJoin: OperatorText = "Join"
    Case OperatorEqual: OperatorText = "Equal"
    Case OperatorNotEqual: OperatorText = "NotEqual"
    Case OperatorLess: OperatorText = "Less"
    Case OperatorGreater: OperatorText = "Greater"
    Case OperatorLessEqual: OperatorText = "LessEqual"
    Case OperatorGreaterEqual: OperatorText = "GreaterEqual"
    Case OperatorLike: OperatorText = "Like"
    Case OperatorIs: OperatorText = "Is"
    Case OperatorAnd: OperatorText = "And"
    Case OperatorOr: OperatorText = "Or"
    Case OperatorXor: OperatorText = "Xor"
    Case OperatorEqv: OperatorText = "Eqv"
    Case OperatorImp: OperatorText = "Imp"
    Case OperatorNot: OperatorText = "Not"
    Case OperatorNegate: OperatorText = "Negate"
    Case Else: OperatorText = "Operator" & Operation
    End Select
End Function
