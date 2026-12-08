Attribute VB_Name = "BindCore"
' P7, Bind (Target-Design 6.2, 6.11): one work item per procedure with a body
' makes its bound tree (BoundTree) from its syntax tree and the tables P6 froze.
' This module holds the work item's state, the lookup of names as a procedure
' sees them, conversions and operators; BindExpressions binds values and
' calls, BindStatements the statements.
'
' VB6's rules, measured (probe compiler\vb6-measurements\probes\binding):
' - A local is seen only after its Dim or Const line (a use above it is
'   "Variable not defined"); a parameter and a label everywhere in the
'   procedure. A local hides a member of the module, the module's member hides
'   a public one of another module, and a private member of another module is
'   not seen ("Sub or Function not defined").
' - Inside a Function, its name without arguments is its result; with
'   arguments it is a call of itself.
' - Every implicit conversion VB6 allows when it builds is a Convert node with
'   OperatorRules' ConversionRule; one it refuses is "Type mismatch". A record
'   converts to nothing but itself.
' - An operator takes OperatorRules' OperatorRule for its operands' kinds and
'   forms; a constant operand is a literal or a Const. Constants are folded.
'
' A work item writes only its own procedure's slots: its tree and its
' problems, reported after the job in the order of the procedures. The tables
' and the trees of P4 and P6 are only read, so any thread may bind.
'
' Shared source: this module keeps to the profile of Target-Design 5.7.
Option Explicit

' A fault found while binding, reported after the job.
Public Type BindProblem
    Code As Long
    Start As Long
    Length As Long
    What As String
End Type

' What a name or a qualified name stands for, before it is used as a value, a
' call or an array: a symbol, or a value already bound (a field, a member of
' the With object).
Public Type BindReference
    Symbol As Long                  ' NoSymbol when Value holds it
    Value As Long                   ' a bound node, or NoBound
    Failed As Boolean               ' a fault was reported
    Undefined As Boolean            ' the name is found nowhere
    Library As Boolean              ' a name of VB6's library the library does not have yet
    Syntax As Long                  ' the node that names it
    NameToken As Long               ' the token of its last name, or -1
End Type

' Everything one procedure's work item works on.
Public Type BindState
    Procedure As Long
    ProcedureKind As Long           ' ProcedureKind; 0 for an Operator
    File As Long
    Module As Long
    Outer As Long                   ' where the lookup goes after the procedure: its block or its module
    Compare As Long                 ' the module's Option Compare
    Text As String                  ' the file's text
    Tree As BoundProcedure
    Problems() As BindProblem
    ProblemCount As Long
    ' The statements open around the one being bound, innermost last: the
    ' syntax kind, a For's counter (or NoSymbol), a With's bound node.
    OpenKinds() As Long
    OpenCounters() As Long
    OpenWith() As Long
    OpenCount As Long
End Type

Private Type ProblemList
    Items() As BindProblem
    Count As Long
End Type

' The procedures with a body, in symbol order, and their problems.
Private Items() As Long
Private ItemTotal As Long
Private ItemProblems() As ProblemList
' The regional settings, read once before the job, for folding constants.
Private Settings As RegionalText

' Lists the procedures to bind and makes room for their trees, before the job.
' Returns the count of work items.
Public Function PrepareBind() As Long
    Dim Index As Long
    Dim Symbol As SymbolRecord
    Erase Items
    ItemTotal = 0
    ReDim Items(0 To 63)
    For Index = 0 To Symbols.SymbolTotal() - 1
        Symbols.GetSymbol Index, Symbol
        If BodyOf(Symbol) <> NoNode Then
            If ItemTotal > UBound(Items) Then ReDim Preserve Items(0 To 2 * ItemTotal - 1)
            Items(ItemTotal) = Index
            ItemTotal = ItemTotal + 1
        End If
    Next
    BoundTree.PrepareBoundTrees ItemTotal
    Erase ItemProblems
    If ItemTotal > 0 Then ReDim ItemProblems(0 To ItemTotal - 1)
    Vb6LibraryNames.PrepareLibraryNames
    HostText.RegionalSettings Settings
    PrepareBind = ItemTotal
End Function

' The body (a Block node) of a procedure's symbol, or NoNode for a symbol
' that has none: no procedure, a Declare, an Event, an Asm or Intrinsic
' procedure.
Public Function BodyOf(Symbol As SymbolRecord) As Long
    Dim Node As SyntaxNode
    Dim Position As Long
    BodyOf = NoNode
    Select Case Symbol.Kind
    Case SymbolProcedure, SymbolProperty, SymbolConvert
        Position = 3
    Case SymbolOperator
        Position = 4
    Case Else
        Exit Function
    End Select
    SyntaxTree.GetNode Symbol.File, Symbol.Node, Node
    If Node.Kind = NodeProcedure Then
        If (Node.Flags And (ProcedureAsm + ProcedureIntrinsic)) <> 0 Then Exit Function
    ElseIf Node.Kind <> NodeOperator Then
        Exit Function
    End If
    If Position < Node.ChildCount Then BodyOf = SyntaxTree.ChildOf(Symbol.File, Node, Position)
End Function

' Binds work item Item: one procedure.
Public Sub BindItem(ByVal Item As Long)
    Dim State As BindState
    Dim Symbol As SymbolRecord
    Dim Problems As ProblemList
    Dim Block As Long
    Symbols.GetSymbol Items(Item), Symbol
    State.Procedure = Items(Item)
    State.File = Symbol.File
    State.Module = NameLookup.ModuleOf(State.Procedure)
    State.Outer = NameLookup.BlockOf(State.Procedure)
    If State.Outer = NoSymbol Then State.Outer = State.Module
    If Symbol.Kind <> SymbolOperator Then State.ProcedureKind = Symbol.Flags And (VisibilityUnit - 1)
    State.Compare = Declarations.ModuleCompare(State.Module)
    State.Text = SourceLoad.FileText(State.File)
    ReDim State.Problems(0 To 3)
    ReDim State.OpenKinds(0 To 15)
    ReDim State.OpenCounters(0 To 15)
    ReDim State.OpenWith(0 To 15)
    BoundTree.StartBoundTree State.Tree, State.Procedure
    Block = BindStatements.BindBlock(State, BodyOf(Symbol))
    State.Tree.Root = Block
    BoundTree.StoreBoundTree Item, State.Tree
    Problems.Items = State.Problems
    Problems.Count = State.ProblemCount
    ItemProblems(Item) = Problems
End Sub

' Adds every procedure's faults to the diagnostics, in the order of the
' procedures.
Public Sub ReportBindProblems()
    Dim Item As Long
    Dim Index As Long
    For Item = 0 To ItemTotal - 1
        For Index = 0 To ItemProblems(Item).Count - 1
            With ItemProblems(Item).Items(Index)
                Diagnostics.AddError .Code, Symbols.FileOfSymbol(Items(Item)), .Start, .Length, .What
            End With
        Next
    Next
End Sub

' The count of uses of parts not built yet in the whole build, and the first
' of them (in the order of the procedures): its text, file and position.
Public Function NotBuiltTotal(What As String, File As Long, Start As Long) As Long
    Dim Item As Long
    Dim Total As Long
    For Item = 0 To ItemTotal - 1
        If BoundTree.NotBuiltCountOf(Item) > 0 Then
            If Total = 0 Then
                What = BoundTree.NotBuiltWhatOf(Item)
                File = Symbols.FileOfSymbol(Items(Item))
                Start = BoundTree.NotBuiltStartOf(Item)
            End If
            Total = Total + BoundTree.NotBuiltCountOf(Item)
        End If
    Next
    NotBuiltTotal = Total
End Function

' ---------------------------------------------------------------------------
' Faults and parts not built yet
' ---------------------------------------------------------------------------

' Records a fault at a syntax node.
Public Sub Report(State As BindState, ByVal Code As Long, ByVal Syntax As Long, What As String)
    Dim Start As Long
    Dim Length As Long
    If Syntax <> NoNode Then
        Start = DeclaredValues.NodeStart(State.File, Syntax)
        Length = DeclaredValues.NodeLength(State.File, Syntax)
    End If
    AddProblem State, Code, Start, Length, What
End Sub

' Records a fault at a token.
Public Sub ReportAtToken(State As BindState, ByVal Code As Long, ByVal TokenIndex As Long, What As String)
    Dim Token As SourceToken
    If TokenIndex < 0 Then Exit Sub
    SourceScan.GetToken State.File, TokenIndex, Token
    AddProblem State, Code, Token.Start, Token.Length, What
End Sub

Private Sub AddProblem(State As BindState, ByVal Code As Long, ByVal Start As Long, ByVal Length As Long, What As String)
    If State.ProblemCount > UBound(State.Problems) Then ReDim Preserve State.Problems(0 To 2 * State.ProblemCount - 1)
    State.Problems(State.ProblemCount).Code = Code
    State.Problems(State.ProblemCount).Start = Start
    State.Problems(State.ProblemCount).Length = Length
    State.Problems(State.ProblemCount).What = What
    State.ProblemCount = State.ProblemCount + 1
End Sub

' A node for a part not built yet, made from syntax node Syntax, with the
' values of its arguments (List, Count); What says what it is.
Public Function NotBuilt(State As BindState, ByVal Syntax As Long, What As String, ByVal List As Long, ByVal Count As Long) As Long
    If State.Tree.NotBuiltCount = 0 Then
        State.Tree.NotBuiltWhat = What
        If Syntax <> NoNode Then State.Tree.NotBuiltStart = DeclaredValues.NodeStart(State.File, Syntax)
    End If
    State.Tree.NotBuiltCount = State.Tree.NotBuiltCount + 1
    NotBuilt = BoundTree.AddBoundNode(State.Tree, BoundNotBuilt, TypeTable.ErrorType(), Syntax, List, Count, NoBound)
    State.Tree.Nodes(NotBuilt).Rule = State.Tree.NotBuiltCount
End Function

' ---------------------------------------------------------------------------
' Nodes and syntax
' ---------------------------------------------------------------------------

' Adds a node to the tree.
Public Function NewNode(State As BindState, ByVal Kind As Long, ByVal TypeId As Long, ByVal Syntax As Long, _
        ByVal First As Long, ByVal Second As Long, ByVal Third As Long) As Long
    NewNode = BoundTree.AddBoundNode(State.Tree, Kind, TypeId, Syntax, First, Second, Third)
End Function

' Child Position of a syntax node, or NoNode.
Public Function ChildAt(State As BindState, Node As SyntaxNode, ByVal Position As Long) As Long
    If Position < Node.ChildCount Then ChildAt = SyntaxTree.ChildOf(State.File, Node, Position) Else ChildAt = NoNode
End Function

' The kind of a syntax node, or 0 for NoNode.
Public Function SyntaxKindOf(State As BindState, ByVal Index As Long) As Long
    Dim Node As SyntaxNode
    If Index = NoNode Then Exit Function
    SyntaxTree.GetNode State.File, Index, Node
    SyntaxKindOf = Node.Kind
End Function

' A token's text.
Public Function TokenText(State As BindState, ByVal TokenIndex As Long) As String
    Dim Token As SourceToken
    SourceScan.GetToken State.File, TokenIndex, Token
    TokenText = Mid$(State.Text, Token.Start + 1, Token.Length)
End Function

' The keyword number of a word token, or 0.
Public Function TokenKeyword(State As BindState, ByVal TokenIndex As Long) As Long
    Dim Token As SourceToken
    SourceScan.GetToken State.File, TokenIndex, Token
    If Token.Kind = TokenWord And (Token.Flags And FlagBracketed) = 0 Then TokenKeyword = Token.Flags And (SuffixUnit - 1)
End Function

' ---------------------------------------------------------------------------
' Names
' ---------------------------------------------------------------------------

' Looks up a name written at token TokenIndex, in a space, as the procedure
' sees it there: its parameters and labels; its locals and constants declared
' above the token; then the module (or the block) and beyond (6.6).
Public Sub LookUpName(State As BindState, ByVal TokenIndex As Long, ByVal Space As Long, Found As LookupResult)
    Dim Name As Long
    Name = ProjectNames.TokenBuildName(State.File, TokenIndex)
    If Name = FileNames.NoName And Space = SpaceLabel Then Name = ProjectNames.FindBuildName(TokenText(State, TokenIndex))
    LookUpBuildName State, Name, TokenIndex, Space, Found
End Sub

' As LookUpName, for a NameId of the build.
Public Sub LookUpBuildName(State As BindState, ByVal Name As Long, ByVal TokenIndex As Long, ByVal Space As Long, Found As LookupResult)
    Dim Entry As Long
    Dim Symbol As Long
    Dim Item As SymbolRecord
    Found.Symbol = NoSymbol
    Found.Ambiguous = False
    Found.Level = 0
    If Name = FileNames.NoName Then Exit Sub
    Entry = Symbols.FindEntry(State.Procedure, Name, Space)
    Do While Entry >= 0
        Symbol = Symbols.EntrySymbolOf(Entry)
        Symbols.GetSymbol Symbol, Item
        Select Case Item.Kind
        Case SymbolVariable, SymbolConstant
            If Item.NameToken < TokenIndex Then
                Found.Symbol = Symbol
                Found.Level = 1
                Exit Sub
            End If
        Case Else
            Found.Symbol = Symbol
            Found.Level = 1
            Exit Sub
        End Select
        Entry = Symbols.NextEntryOf(Entry)
    Loop
    NameLookup.LookUp State.Outer, Name, Space, Found
End Sub

' The parameters of a procedure, a Property or a Declare: the first's symbol
' and their count (they follow the procedure's own symbol).
Public Function ParameterCount(ByVal Procedure As Long, First As Long) As Long
    Dim Index As Long
    First = Procedure + 1
    Index = First
    Do While Index < Symbols.SymbolTotal()
        If Symbols.SymbolOwnerOf(Index) <> Procedure Or Symbols.SymbolKindOf(Index) <> SymbolParameter Then Exit Do
        Index = Index + 1
    Loop
    ParameterCount = Index - First
End Function

' The Property Get, Let or Set (Wanted, a ProcedureKind) of the name of a
' Property symbol, in the same module, or NoSymbol.
Public Function PropertyAccessor(ByVal Accessor As Long, ByVal Wanted As Long) As Long
    Dim Entry As Long
    Dim Symbol As Long
    Dim Item As SymbolRecord
    PropertyAccessor = NoSymbol
    Entry = Symbols.FindEntry(Symbols.SymbolOwnerOf(Accessor), Symbols.SymbolNameOf(Accessor), SpaceValue)
    Do While Entry >= 0
        Symbol = Symbols.EntrySymbolOf(Entry)
        Symbols.GetSymbol Symbol, Item
        If Item.Kind = SymbolProperty And (Item.Flags And (VisibilityUnit - 1)) = Wanted Then
            PropertyAccessor = Symbol
            Exit Function
        End If
        Entry = Symbols.NextEntryOf(Entry)
    Loop
End Function

' The ProcedureKind of a procedure's symbol (Sub, Function, Get, Let, Set,
' Convert), from its flags; ProcedureFunction for an Operator.
Public Function ProcedureKindOf(ByVal Procedure As Long) As Long
    Dim Item As SymbolRecord
    Symbols.GetSymbol Procedure, Item
    If Item.Kind = SymbolOperator Then
        ProcedureKindOf = ProcedureFunction
    Else
        ProcedureKindOf = Item.Flags And (VisibilityUnit - 1)
    End If
End Function

' ---------------------------------------------------------------------------
' Types
' ---------------------------------------------------------------------------

Public Function VariantType() As Long
    VariantType = TypeTable.LibraryTypeOf(LibraryVariant, NoType)
End Function

Public Function IsErrorType(ByVal TypeId As Long) As Boolean
    IsErrorType = (TypeTable.TypeKindOf(TypeId) = TypeError)
End Function

Public Function IsVariantType(ByVal TypeId As Long) As Boolean
    IsVariantType = (TypeTable.TypeKindOf(TypeId) = TypeNative And TypeTable.TypeLibraryOf(TypeId) = LibraryVariant)
End Function

Public Function IsRecordType(ByVal TypeId As Long) As Boolean
    IsRecordType = (TypeTable.TypeKindOf(TypeId) = TypeRecord)
End Function

' A fixed or a dynamic array.
Public Function IsArrayType(ByVal TypeId As Long) As Boolean
    Select Case TypeTable.TypeKindOf(TypeId)
    Case TypeInlineArray
        IsArrayType = True
    Case TypeNative
        IsArrayType = (TypeTable.TypeLibraryOf(TypeId) = LibraryArray)
    End Select
End Function

Public Function IsObjectType(ByVal TypeId As Long) As Boolean
    IsObjectType = (TypeTable.TypeKindOf(TypeId) = TypeNative And TypeTable.TypeLibraryOf(TypeId) = LibraryObject)
End Function

' A native type of a program or of the library, other than the keyword types.
Public Function IsBlockType(ByVal TypeId As Long) As Boolean
    IsBlockType = (TypeTable.TypeKindOf(TypeId) = TypeNative And TypeTable.TypeLibraryOf(TypeId) = LibraryNone)
End Function

' The value kind of a bound node's type.
Public Function NodeKind(State As BindState, ByVal Index As Long) As Long
    NodeKind = TypeTable.ValueKindOf(State.Tree.Nodes(Index).TypeId)
End Function

Public Function NodeType(State As BindState, ByVal Index As Long) As Long
    NodeType = State.Tree.Nodes(Index).TypeId
End Function

Public Function IsPlace(State As BindState, ByVal Index As Long) As Boolean
    IsPlace = ((State.Tree.Nodes(Index).Flags And BoundIsPlace) <> 0)
End Function

Public Sub MarkPlace(State As BindState, ByVal Index As Long, ByVal Place As Boolean)
    If Place Then
        State.Tree.Nodes(Index).Flags = State.Tree.Nodes(Index).Flags Or BoundIsPlace
    Else
        State.Tree.Nodes(Index).Flags = State.Tree.Nodes(Index).Flags And Not BoundIsPlace
    End If
End Sub

' ---------------------------------------------------------------------------
' Constants
' ---------------------------------------------------------------------------

' A constant node of a value; TypeId NoType takes the value's kind.
Public Function ConstantNode(State As BindState, Value As ConstantValue, ByVal TypeId As Long, ByVal Syntax As Long, ByVal Symbol As Long) As Long
    If TypeId = NoType Then TypeId = TypeTable.TypeOfValueKind(Value.Kind)
    ConstantNode = NewNode(State, BoundConstant, TypeId, Syntax, Symbol, NoBound, NoBound)
    State.Tree.Nodes(ConstantNode).Constant = BoundTree.AddBoundValue(State.Tree, Value)
End Function

Public Function IsConstantNode(State As BindState, ByVal Index As Long) As Boolean
    IsConstantNode = (State.Tree.Nodes(Index).Kind = BoundConstant And State.Tree.Nodes(Index).Constant <> NoBound)
End Function

' ---------------------------------------------------------------------------
' Conversions and operators
' ---------------------------------------------------------------------------

' Value converted to type Target as an assignment, a ByVal argument or a
' condition converts it: the node itself when it has that type, else a Convert
' node with ConversionRule's method. A conversion VB6 refuses is "Type
' mismatch", reported at Syntax; the node is then returned as it is.
Public Function ConvertValue(State As BindState, ByVal Value As Long, ByVal Target As Long, ByVal Syntax As Long) As Long
    Dim Source As Long
    Dim FromKind As Long
    Dim ToKind As Long
    Dim Answer As ConversionAnswer
    ConvertValue = Value
    Source = NodeType(State, Value)
    If Source = Target Then Exit Function
    If IsErrorType(Source) Or IsErrorType(Target) Then Exit Function
    If TypeTable.TypeKindOf(Target) = TypeAny Then Exit Function
    If IsRecordType(Source) Or IsRecordType(Target) Or IsArrayType(Source) Or IsArrayType(Target) Then
        Report State, CodeTypeMismatch, Syntax, ""
        Exit Function
    End If
    If IsObjectType(Source) Or IsObjectType(Target) Or IsBlockType(Source) Or IsBlockType(Target) Then
        ConvertValue = NotBuilt(State, Syntax, "conversions of objects and native types", NoBound, 0)
        Exit Function
    End If
    FromKind = TypeTable.ValueKindOf(Source)
    ToKind = TypeTable.ValueKindOf(Target)
    If FromKind = KindNone Or ToKind = KindNone Then
        Report State, CodeTypeMismatch, Syntax, ""
        Exit Function
    End If
    Answer = OperatorRules.ConversionRule(FromKind, ToKind)
    If Not Answer.Allowed Then
        Report State, CodeTypeMismatch, Syntax, ""
        Exit Function
    End If
    ConvertValue = NewNode(State, BoundConvert, Target, Syntax, Value, NoBound, NoBound)
    State.Tree.Nodes(ConvertValue).Rule = Answer.Method
End Function

' An operator on bound operands (Left NoBound for Not and the minus sign),
' with OperatorRule's answer: the operands converted, the result's type, and a
' constant when both operands are constants.
Public Function BindOperator(State As BindState, ByVal Operation As Long, ByVal Left As Long, ByVal Right As Long, ByVal Syntax As Long) As Long
    Dim LeftKind As Long
    Dim RightKind As Long
    Dim Answer As OperatorAnswer
    Dim Kind As Long
    Dim Index As Long
    Dim Status As Long
    Dim LeftValue As ConstantValue
    Dim RightValue As ConstantValue
    Dim Result As ConstantValue
    Dim Foldable As Boolean
    If Left = NoBound Then
        LeftKind = KindNone
        If IsErrorType(NodeType(State, Right)) Then
            BindOperator = Right
            Exit Function
        End If
    Else
        LeftKind = OperandKind(State, Left, Syntax)
        If LeftKind = KindError Then
            BindOperator = ErrorValue(State, Syntax)
            Exit Function
        End If
    End If
    RightKind = OperandKind(State, Right, Syntax)
    If RightKind = KindError Then
        BindOperator = ErrorValue(State, Syntax)
        Exit Function
    End If
    If LeftKind = KindObject Or RightKind = KindObject Then
        BindOperator = NotBuilt(State, Syntax, "operators on objects", NoBound, 0)
        Exit Function
    End If
    Answer = OperatorRules.OperatorRule(Operation, LeftKind, OperandForm(State, Left), RightKind, OperandForm(State, Right), State.Compare)
    If Not Answer.Allowed Then
        Report State, CodeTypeMismatch, Syntax, ""
        BindOperator = ErrorValue(State, Syntax)
        Exit Function
    End If
    ' Constants are folded: a failure the folder finds is VB6's build error;
    ' a value it cannot work out yet stays an operation.
    ' VB6 works out both sides of And and Or: Left is read only when there is one.
    Foldable = IsConstantNode(State, Right)
    If Foldable And Left <> NoBound Then Foldable = IsConstantNode(State, Left)
    If Foldable Then
        If Left <> NoBound Then LeftValue = State.Tree.Values(State.Tree.Nodes(Left).Constant)
        RightValue = State.Tree.Values(State.Tree.Nodes(Right).Constant)
        Status = ConstantFold.FoldOperator(Operation, LeftValue, RightValue, FormConstant, State.Compare, Settings, Result)
        If Status = 0 Then
            BindOperator = ConstantNode(State, Result, NoType, Syntax, NoSymbol)
            Exit Function
        ElseIf Status > 0 Then
            Report State, CodeConstantError + Status, Syntax, ""
            BindOperator = ErrorValue(State, Syntax)
            Exit Function
        End If
    End If
    Kind = Answer.ConvertTo
    If Kind <> KindNone And Kind <> KindVariant Then
        If Left <> NoBound Then Left = ConvertToKind(State, Left, Kind, Syntax)
        Right = ConvertToKind(State, Right, Kind, Syntax)
    End If
    If Left = NoBound Then
        Index = NewNode(State, BoundUnary, TypeTable.TypeOfValueKind(Answer.ResultKind), Syntax, Right, NoBound, NoBound)
    Else
        Index = NewNode(State, BoundBinary, TypeTable.TypeOfValueKind(Answer.ResultKind), Syntax, Left, Right, NoBound)
    End If
    State.Tree.Nodes(Index).Rule = Operation + 256 * Answer.Method
    If Answer.Wide64 Then State.Tree.Nodes(Index).Flags = BoundWide64
    BindOperator = Index
End Function

' The value kind of an operand; a record, an array or a type that holds no
' value is "Type mismatch" and gives KindError.
Private Function OperandKind(State As BindState, ByVal Value As Long, ByVal Syntax As Long) As Long
    Dim TypeId As Long
    TypeId = NodeType(State, Value)
    If IsErrorType(TypeId) Then
        OperandKind = KindError
        Exit Function
    End If
    If IsBlockType(TypeId) Then
        Call NotBuilt(State, Syntax, "operators of native types", NoBound, 0)
        OperandKind = KindError
        Exit Function
    End If
    OperandKind = TypeTable.ValueKindOf(TypeId)
    If OperandKind = KindNone Then
        Report State, CodeTypeMismatch, Syntax, ""
        OperandKind = KindError
    End If
End Function

' Where an operand comes from (OperatorRules.OperandForm).
Private Function OperandForm(State As BindState, ByVal Value As Long) As Long
    If Value = NoBound Then Exit Function
    If IsConstantNode(State, Value) Then
        OperandForm = FormConstant
    ElseIf IsVariantType(NodeType(State, Value)) Then
        OperandForm = FormInVariant
    Else
        OperandForm = FormTyped
    End If
End Function

' Value converted to the type of a value kind, when its kind differs.
Private Function ConvertToKind(State As BindState, ByVal Value As Long, ByVal Kind As Long, ByVal Syntax As Long) As Long
    If NodeKind(State, Value) = Kind Then
        ConvertToKind = Value
    Else
        ConvertToKind = ConvertValue(State, Value, TypeTable.TypeOfValueKind(Kind), Syntax)
    End If
End Function

' A value whose fault was reported: the error type, so nothing more is checked.
Public Function ErrorValue(State As BindState, ByVal Syntax As Long) As Long
    ErrorValue = NewNode(State, BoundConstant, TypeTable.ErrorType(), Syntax, NoSymbol, NoBound, NoBound)
End Function
