Attribute VB_Name = "DeclaredValues"
' The values P6 works out (Target-Design 6.10): every Const, Enum member, named
' literal and Optional default, and the constant expressions in a declaration's
' type (the length of String * n, the bounds of a fixed array). The ordinary
' constant folder (ConstantFold, ConstantText) does the arithmetic; this module
' finds the names and decides the order.
'
' VB6's rules, measured (probe compiler\vb6-measurements\probes\constants):
' - A constant's value may name only constants and enum members, plainly or
'   qualified by their module or Enum (E.A, Two.J); a variable, a parameter or a
'   function is "Constant expression required", and so is a constant of the
'   same module declared further down (VB6 reads a module in order). A local
'   constant declared further down is not known yet ("Variable not defined").
' - Two modules whose constants need each other are "Circular dependencies
'   between modules", reported at the one that closes the circle.
' - An Enum member without a value is the one before plus 1, from 0; after
'   2147483647 it is -2147483648 (VB6 does not refuse it). With a value it is
'   that value as a Long.
' - A typed Const and an Optional default are converted to their type; an
'   untyped Const keeps the kind of its value (language-spec 3.10: a whole
'   number beyond 64 bits becomes the nearest Double). DefType does not type a
'   Const.
' A constant whose value fails is reported once; a constant that needs it is
' then unknown without a second message.
'
' The work is done on one thread, and constants are worked out with a stack of
' their own, so a long chain of constants never deepens the call stack.
'
' Shared source: this module keeps to the profile of Target-Design 5.7.
Option Explicit

' Statuses beside 0 and the folder's: a constant must be worked out first
' (Needed), and a failure that was reported already.
Private Const StatusNeeds As Long = -10
Private Const StatusReported As Long = -11

Private Const StateNone As Long = 0
Private Const StateWorking As Long = 1
Private Const StateDone As Long = 2
Private Const StateFailed As Long = 3

Private States() As Long
Private Values() As ConstantValue
Private ValueTotal As Long
Private Settings As RegionalText
Private Pending() As Long
Private PendingCount As Long
Private CachedFile As Long
Private CachedText As String

' Makes room for the values of the build's symbols and reads the regional
' settings once (6.10).
Public Sub PrepareValues()
    Dim Total As Long
    Total = Symbols.SymbolTotal()
    If Total < 1 Then Total = 1
    ReDim States(0 To Total - 1)
    ReDim Values(0 To 63)
    ValueTotal = 0
    ReDim Pending(0 To 63)
    PendingCount = 0
    CachedFile = -1
    CachedText = ""
    HostText.RegionalSettings Settings
End Sub

' Works out every Const, Enum member and named literal of the build.
Public Sub EvaluateConstants()
    Dim Index As Long
    For Index = 0 To Symbols.SymbolTotal() - 1
        Select Case Symbols.SymbolKindOf(Index)
        Case SymbolConstant, SymbolEnumMember
            EvaluateChain Index
        End Select
    Next
End Sub

' Works out the default of every Optional parameter, after the parameters'
' types are known.
Public Sub EvaluateDefaults()
    Dim Index As Long
    Dim Symbol As SymbolRecord
    Dim Node As SyntaxNode
    Dim Default As Long
    Dim Value As ConstantValue
    Dim Final As ConstantValue
    Dim Status As Long
    Dim Target As Long
    For Index = 0 To Symbols.SymbolTotal() - 1
        If Symbols.SymbolKindOf(Index) = SymbolParameter Then
            Symbols.GetSymbol Index, Symbol
            Default = NoNode
            If (Symbol.Flags And ParameterOptional) <> 0 Then
                SyntaxTree.GetNode Symbol.File, Symbol.Node, Node
                If Node.ChildCount > 2 Then Default = SyntaxTree.ChildOf(Symbol.File, Node, 2)
            End If
            If Default <> NoNode Then
                Target = TypeTable.ValueKindOf(Symbol.TypeId)
                If Target <> KindNone And Target <> KindError Then
                    Status = NodeValue(Index, Symbol.File, Default, Value)
                    If Status = ErrorInvalidObject And (Target = KindObject Or Target = KindVariant) Then
                        ' Nothing, the default of an object.
                        Final = ConstantFold.KindOnlyConstant(KindObject)
                        Status = 0
                    ElseIf Status = 0 Then
                        If Target = KindVariant Or Target = KindObject Then
                            ' VB6 builds any constant as an object's default.
                            ConstantFold.FinishUntypedConstant Value
                            Final = Value
                        Else
                            Status = ConstantFold.FoldConversion(Value, Target, Settings, Final)
                        End If
                    End If
                    Finish Index, Status, Final, Symbol.File, Default
                End If
            End If
        End If
    Next
End Sub

' Tells whether a symbol has a value, and gives it.
Public Function HasValue(ByVal Symbol As Long) As Boolean
    If Symbol >= 0 And Symbol <= UBound(States) Then HasValue = (States(Symbol) = StateDone)
End Function

Public Sub GetValue(ByVal Symbol As Long, Value As ConstantValue)
    Value = Values(Symbols.SymbolDetailOf(Symbol))
End Sub

' The value of a constant expression in a declaration, seen from symbol From
' (whose declaration holds it): returns 0, the folder's failure, or -11 when
' the failure was reported already. Constants it names are worked out first.
Public Function NodeValue(ByVal From As Long, ByVal File As Long, ByVal Node As Long, Value As ConstantValue) As Long
    Dim Needed As Long
    Dim Status As Long
    Do
        Status = ValueOfNode(From, File, Node, Value, Needed)
        If Status <> StatusNeeds Then Exit Do
        EvaluateChain Needed
    Loop
    NodeValue = Status
End Function

' Reports a failure of NodeValue (or of a conversion after it) at a node,
' unless it was reported already.
Public Sub ReportValueStatus(ByVal File As Long, ByVal Node As Long, ByVal Status As Long)
    Dim Item As SyntaxNode
    Dim First As SourceToken
    Dim Last As SourceToken
    Dim Code As Long
    Dim What As String
    If Status = 0 Or Status = StatusReported Then Exit Sub
    SyntaxTree.GetNode File, Node, Item
    SourceScan.GetToken File, Item.FirstToken, First
    If Item.LastToken >= Item.FirstToken Then SourceScan.GetToken File, Item.LastToken, Last Else Last = First
    Select Case Status
    Case FoldNotBuilt
        Code = CodeConstantNotBuilt
        ' The folder names no operation: Decimal arithmetic, Option Compare Text,
        ' the regional words for True and False.
        What = "this operation"
    Case FoldNotConstant
        Code = CodeConstantRequired
    Case Else
        Code = CodeConstantError + Status
    End Select
    Diagnostics.AddError Code, File, First.Start, Last.Start + Last.Length - First.Start, What
End Sub

' Converts a value to a kind with the settings the build read once.
Public Function ConvertTo(Value As ConstantValue, ByVal Target As Long, Result As ConstantValue) As Long
    ConvertTo = ConstantFold.FoldConversion(Value, Target, Settings, Result)
End Function

' The status that says a failure was reported already.
Public Function ReportedStatus() As Long
    ReportedStatus = StatusReported
End Function

' Works out constant Start, and first every constant it needs, on a stack.
Private Sub EvaluateChain(ByVal Start As Long)
    Dim Current As Long
    Dim Needed As Long
    If States(Start) <> StateNone Then Exit Sub
    States(Start) = StateWorking
    PushPending Start
    Do While PendingCount > 0
        Current = Pending(PendingCount - 1)
        If TryEvaluate(Current, Needed) = StatusNeeds Then
            States(Needed) = StateWorking
            PushPending Needed
        Else
            PendingCount = PendingCount - 1
        End If
    Loop
End Sub

Private Sub PushPending(ByVal Symbol As Long)
    If PendingCount > UBound(Pending) Then ReDim Preserve Pending(0 To 2 * PendingCount)
    Pending(PendingCount) = Symbol
    PendingCount = PendingCount + 1
End Sub

' Works out a Const, a named literal or an Enum member. Returns StatusNeeds with
' Needed when another constant must be worked out first; otherwise the symbol
' is finished, with its value or a reported failure.
Private Function TryEvaluate(ByVal Index As Long, Needed As Long) As Long
    Dim Symbol As SymbolRecord
    Dim Node As SyntaxNode
    Dim AsNode As Long
    Dim ValueNode As Long
    Dim TypeId As Long
    Dim Target As Long
    Dim Value As ConstantValue
    Dim Final As ConstantValue
    Dim Status As Long
    Symbols.GetSymbol Index, Symbol
    SyntaxTree.GetNode Symbol.File, Symbol.Node, Node
    If Symbol.Kind = SymbolEnumMember Then
        TryEvaluate = TryEnumMember(Index, Symbol, Node, Needed)
        Exit Function
    End If
    ' A ConstItem or a LiteralItem: name, as-type or NoNode, value.
    AsNode = ChildAt(Symbol.File, Node, 1)
    ValueNode = ChildAt(Symbol.File, Node, 2)
    TypeId = Declarations.ConstantDeclaredType(Index, AsNode)
    If TypeId = TypeTable.ErrorType() Or ValueNode = NoNode Then
        Finish Index, StatusReported, Final, Symbol.File, NoNode
        Exit Function
    End If
    Status = ValueOfNode(Index, Symbol.File, ValueNode, Value, Needed)
    If Status = StatusNeeds Then
        TryEvaluate = StatusNeeds
        Exit Function
    End If
    If Status = ErrorInvalidObject Then
        ' Nothing: no constant holds an object.
        Diagnostics.AddError CodeInvalidConstantType, Symbol.File, NodeStart(Symbol.File, ValueNode), NodeLength(Symbol.File, ValueNode)
        Status = StatusReported
    ElseIf Status = 0 Then
        If TypeId = NoType Then
            ConstantFold.FinishUntypedConstant Value
            Final = Value
            Symbols.SetSymbolType Index, TypeTable.TypeOfValueKind(Value.Kind)
        Else
            Target = TypeTable.ValueKindOf(TypeId)
            If Target = KindVariant Then
                ConstantFold.FinishUntypedConstant Value
                Final = Value
            ElseIf Target = KindNone Then
                ' A named literal of a native type: its conversions come with S3.
                Diagnostics.AddError CodeConstantNotBuilt, Symbol.File, NodeStart(Symbol.File, ValueNode), _
                    NodeLength(Symbol.File, ValueNode), "a literal of a native type"
                Status = StatusReported
            Else
                Status = ConstantFold.FoldConversion(Value, Target, Settings, Final)
            End If
        End If
    End If
    Finish Index, Status, Final, Symbol.File, ValueNode
End Function

' An Enum member: its value as a Long, or the member before plus 1.
Private Function TryEnumMember(ByVal Index As Long, Symbol As SymbolRecord, Node As SyntaxNode, Needed As Long) As Long
    Dim ValueNode As Long
    Dim Previous As Long
    Dim Value As ConstantValue
    Dim Final As ConstantValue
    Dim Status As Long
    Dim Number As Whole
    ValueNode = ChildAt(Symbol.File, Node, 1)
    Symbols.SetSymbolType Index, TypeTable.SymbolTypeFor(TypeEnum, Symbol.Owner)
    If ValueNode = NoNode Then
        ' The member before is the symbol before, unless this is the first.
        Previous = Index - 1
        If Symbols.SymbolOwnerOf(Previous) <> Symbol.Owner Then Previous = NoSymbol
        If Previous <> NoSymbol Then
            Select Case States(Previous)
            Case StateNone
                Needed = Previous
                TryEnumMember = StatusNeeds
                Exit Function
            Case StateDone
                Number = Values(Symbols.SymbolDetailOf(Previous)).Number
                If WholeCompare(Number, WholeFromLong(2147483647)) = 0 Then
                    Number = WholeFromLong(-2147483647 - 1)
                Else
                    Call WholeAdd(Number, WholeFromLong(1), Number)
                End If
            Case Else
                Status = StatusReported
            End Select
        Else
            Number = WholeFromLong(0)
        End If
        Final = ConstantFold.WholeConstant(KindLong, Number)
    Else
        Status = ValueOfNode(Index, Symbol.File, ValueNode, Value, Needed)
        If Status = StatusNeeds Then
            TryEnumMember = StatusNeeds
            Exit Function
        End If
        If Status = 0 Then Status = ConstantFold.FoldConversion(Value, KindLong, Settings, Final)
    End If
    Finish Index, Status, Final, Symbol.File, ValueNode
End Function

' Ends the work on a symbol: keeps its value, or reports its failure at a node.
Private Sub Finish(ByVal Index As Long, ByVal Status As Long, Value As ConstantValue, ByVal File As Long, ByVal Node As Long)
    If Status = 0 Then
        If ValueTotal > UBound(Values) Then ReDim Preserve Values(0 To 2 * ValueTotal - 1)
        Values(ValueTotal) = Value
        Symbols.SetSymbolDetail Index, ValueTotal
        ValueTotal = ValueTotal + 1
        States(Index) = StateDone
    Else
        If Node <> NoNode Then ReportValueStatus File, Node, Status
        States(Index) = StateFailed
        If Symbols.SymbolTypeOf(Index) = NoType Then Symbols.SetSymbolType Index, TypeTable.ErrorType()
    End If
End Sub

' The value of an expression node, as seen from symbol From. Returns 0, the
' folder's failure, StatusReported, or StatusNeeds with Needed.
Private Function ValueOfNode(ByVal From As Long, ByVal File As Long, ByVal Index As Long, Value As ConstantValue, Needed As Long) As Long
    Dim Item As SyntaxNode
    Dim Token As SourceToken
    Dim Left As ConstantValue
    Dim Right As ConstantValue
    Dim Status As Long
    SyntaxTree.GetNode File, Index, Item
    Select Case Item.Kind
    Case NodeLiteral
        SourceScan.GetToken File, Item.FirstToken, Token
        ValueOfNode = ConstantText.LiteralTokenValue(Token, TokenText(File, Token), Value)
    Case NodeName
        ValueOfNode = NamedValue(From, File, Item.FirstToken, Value, Needed)
    Case NodeMember
        ValueOfNode = MemberValue(From, File, Item, Value, Needed)
    Case NodeParenthesis
        ValueOfNode = ValueOfNode(From, File, SyntaxTree.ChildOf(File, Item, 0), Value, Needed)
    Case NodeUnary
        Status = ValueOfNode(From, File, SyntaxTree.ChildOf(File, Item, 0), Right, Needed)
        If Status = 0 Then
            If Item.Flags = OperatorAdd Then
                Value = Right
            Else
                Status = ConstantFold.FoldOperator(Item.Flags, Left, Right, FormConstant, CompareOf(From), Settings, Value)
            End If
        End If
        ValueOfNode = Status
    Case NodeBinary
        Status = ValueOfNode(From, File, SyntaxTree.ChildOf(File, Item, 0), Left, Needed)
        If Status = 0 Then Status = ValueOfNode(From, File, SyntaxTree.ChildOf(File, Item, 1), Right, Needed)
        If Status = 0 Then Status = ConstantFold.FoldOperator(Item.Flags, Left, Right, FormConstant, CompareOf(From), Settings, Value)
        ValueOfNode = Status
    Case NodeError
        ValueOfNode = StatusReported
    Case Else
        ' A call (Len("a") is no constant in VB6), New, TypeOf, AddressOf.
        ValueOfNode = FoldNotConstant
    End Select
End Function

' The value of a plain name.
Private Function NamedValue(ByVal From As Long, ByVal File As Long, ByVal TokenIndex As Long, Value As ConstantValue, Needed As Long) As Long
    Dim Found As LookupResult
    Dim Token As SourceToken
    Dim Name As Long
    Name = ProjectNames.TokenBuildName(File, TokenIndex)
    NameLookup.LookUp From, Name, SpaceValue, Found
    SourceScan.GetToken File, TokenIndex, Token
    If Found.Symbol = NoSymbol Then
        If Declarations.ModuleExplicit(NameLookup.ModuleOf(From)) Then
            Diagnostics.AddError CodeVariableNotDefined, File, Token.Start, Token.Length
        Else
            Diagnostics.AddError CodeConstantRequired, File, Token.Start, Token.Length
        End If
        NamedValue = StatusReported
    ElseIf Found.Ambiguous Then
        Diagnostics.AddError CodeAmbiguousName, File, Token.Start, Token.Length, ProjectNames.BuildNameSpelling(Name)
        NamedValue = StatusReported
    Else
        NamedValue = SymbolValue(From, File, Token, Found.Symbol, Value, Needed)
    End If
End Function

' The value of a qualified name: a member of an Enum or of a module.
Private Function MemberValue(ByVal From As Long, ByVal File As Long, Item As SyntaxNode, Value As ConstantValue, Needed As Long) As Long
    Dim Container As Long
    Dim NameNode As SyntaxNode
    Dim Token As SourceToken
    Dim Found As Long
    If Item.ChildCount < 2 Then
        MemberValue = FoldNotConstant
        Exit Function
    End If
    If SyntaxTree.ChildOf(File, Item, 0) = NoNode Or (Item.Flags And MemberBang) <> 0 Then
        ' .name inside With, or !name.
        MemberValue = FoldNotConstant
        Exit Function
    End If
    Container = ContainerOf(From, File, SyntaxTree.ChildOf(File, Item, 0))
    If Container = NoSymbol Then
        MemberValue = StatusReported
        Exit Function
    End If
    SyntaxTree.GetNode File, SyntaxTree.ChildOf(File, Item, 1), NameNode
    SourceScan.GetToken File, NameNode.FirstToken, Token
    Found = NameLookup.MemberOf(Container, ProjectNames.TokenBuildName(File, NameNode.FirstToken), SpaceValue, From)
    If Found = NoSymbol Then
        Diagnostics.AddError CodeMemberNotFound, File, Token.Start, Token.Length
        MemberValue = StatusReported
    Else
        MemberValue = SymbolValue(From, File, Token, Found, Value, Needed)
    End If
End Function

' The module or Enum a qualifier names (Two, E, Two.E), or NoSymbol after a
' reported failure.
Private Function ContainerOf(ByVal From As Long, ByVal File As Long, ByVal Index As Long) As Long
    Dim Item As SyntaxNode
    Dim Token As SourceToken
    Dim Found As LookupResult
    Dim Name As Long
    Dim Outer As Long
    Dim NameNode As SyntaxNode
    ContainerOf = NoSymbol
    SyntaxTree.GetNode File, Index, Item
    Select Case Item.Kind
    Case NodeName
        Name = ProjectNames.TokenBuildName(File, Item.FirstToken)
        SourceScan.GetToken File, Item.FirstToken, Token
        NameLookup.LookUp From, Name, SpaceType, Found
        If Found.Symbol <> NoSymbol Then
            If Symbols.SymbolKindOf(Found.Symbol) <> SymbolEnumType Then Found.Symbol = NoSymbol
        End If
        If Found.Symbol = NoSymbol Then NameLookup.LookUp From, Name, SpaceModule, Found
        If Found.Symbol = NoSymbol Then
            Diagnostics.AddError CodeVariableNotDefined, File, Token.Start, Token.Length
        ElseIf Found.Ambiguous Then
            Diagnostics.AddError CodeAmbiguousName, File, Token.Start, Token.Length, ProjectNames.BuildNameSpelling(Name)
        Else
            ContainerOf = Found.Symbol
        End If
    Case NodeMember
        If Item.ChildCount < 2 Then Exit Function
        If SyntaxTree.ChildOf(File, Item, 0) = NoNode Then Exit Function
        Outer = ContainerOf(From, File, SyntaxTree.ChildOf(File, Item, 0))
        If Outer = NoSymbol Then Exit Function
        SyntaxTree.GetNode File, SyntaxTree.ChildOf(File, Item, 1), NameNode
        SourceScan.GetToken File, NameNode.FirstToken, Token
        ContainerOf = NameLookup.MemberOf(Outer, ProjectNames.TokenBuildName(File, NameNode.FirstToken), SpaceType, From)
        If ContainerOf = NoSymbol Then Diagnostics.AddError CodeMemberNotFound, File, Token.Start, Token.Length
    Case Else
        Diagnostics.AddError CodeConstantRequired, File, NodeStart(File, Index), NodeLength(File, Index)
    End Select
End Function

' The value of the symbol a name found, used at Token.
Private Function SymbolValue(ByVal From As Long, ByVal File As Long, Token As SourceToken, ByVal Found As Long, _
        Value As ConstantValue, Needed As Long) As Long
    Select Case Symbols.SymbolKindOf(Found)
    Case SymbolConstant, SymbolEnumMember
    Case Else
        Diagnostics.AddError CodeConstantRequired, File, Token.Start, Token.Length
        SymbolValue = StatusReported
        Exit Function
    End Select
    If Found >= From And NameLookup.ModuleOf(Found) = NameLookup.ModuleOf(From) Then
        ' Declared further down in the same module.
        Diagnostics.AddError CodeConstantRequired, File, Token.Start, Token.Length
        SymbolValue = StatusReported
        Exit Function
    End If
    Select Case States(Found)
    Case StateDone
        Value = Values(Symbols.SymbolDetailOf(Found))
    Case StateNone
        Needed = Found
        SymbolValue = StatusNeeds
    Case StateWorking
        ReportCircle From
        SymbolValue = StatusReported
    Case Else
        SymbolValue = StatusReported
    End Select
End Function

' Reports two modules whose constants need each other, at From's name.
Private Sub ReportCircle(ByVal From As Long)
    Dim Symbol As SymbolRecord
    Dim Token As SourceToken
    Symbols.GetSymbol From, Symbol
    If Symbol.NameToken < 0 Then Exit Sub
    SourceScan.GetToken Symbol.File, Symbol.NameToken, Token
    Diagnostics.AddError CodeCircularModules, Symbol.File, Token.Start, Token.Length
End Sub

' The Option Compare of From's module.
Private Function CompareOf(ByVal From As Long) As Long
    CompareOf = Declarations.ModuleCompare(NameLookup.ModuleOf(From))
End Function

' Child Position of a node of a file, or NoNode.
Private Function ChildAt(ByVal File As Long, Node As SyntaxNode, ByVal Position As Long) As Long
    If Position < Node.ChildCount Then ChildAt = SyntaxTree.ChildOf(File, Node, Position) Else ChildAt = NoNode
End Function

' A token's text.
Private Function TokenText(ByVal File As Long, Token As SourceToken) As String
    If File <> CachedFile Then
        CachedText = SourceLoad.FileText(File)
        CachedFile = File
    End If
    TokenText = Mid$(CachedText, Token.Start + 1, Token.Length)
End Function

' Where a node's text starts, and its length.
Public Function NodeStart(ByVal File As Long, ByVal Index As Long) As Long
    Dim Item As SyntaxNode
    Dim Token As SourceToken
    SyntaxTree.GetNode File, Index, Item
    SourceScan.GetToken File, Item.FirstToken, Token
    NodeStart = Token.Start
End Function

Public Function NodeLength(ByVal File As Long, ByVal Index As Long) As Long
    Dim Item As SyntaxNode
    Dim First As SourceToken
    Dim Last As SourceToken
    SyntaxTree.GetNode File, Index, Item
    SourceScan.GetToken File, Item.FirstToken, First
    If Item.LastToken >= Item.FirstToken Then
        SourceScan.GetToken File, Item.LastToken, Last
        NodeLength = Last.Start + Last.Length - First.Start
    Else
        NodeLength = First.Length
    End If
End Function
