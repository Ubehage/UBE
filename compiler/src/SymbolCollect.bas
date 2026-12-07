Attribute VB_Name = "SymbolCollect"
' P5, Collect (Target-Design 6.2, 6.6): one work item per file makes the
' file's name table (FileNames) and its list of symbols (Symbols): the module,
' its members, and each procedure's parameters, locals and labels, wherever in
' the procedure they stand (a local exists from the start of its procedure,
' S1). It then finds the names declared twice in one scope, as VB6 does
' (probe compiler\vb6-measurements\probes\declarations):
'
' - Among the members of a module (and of a native type), a name may be
'   declared once, and the second is "Ambiguous name detected: <name>". VB6
'   takes the members in a fixed order, and reports the one that comes later
'   in that order: first the procedures (Sub, Function, Property, Declare;
'   Property Get, Let and Set of one name are one property, each once), then
'   the enum members (two enums may have a member of the same name), then the
'   variables and constants. The names of Type, Enum and Native Type blocks
'   are apart from these and clash only with each other; so do events. The
'   members of one Type clash with each other. A member twice in one Type or
'   one Enum is reported at the first of the two, with the second's spelling.
' - In a procedure, a parameter, local or constant declared twice is
'   "Duplicate declaration in current scope", reported at the second; a
'   Function's and a Property Get's own name counts as declared there (an
'   Operator's and a Convert's too, whose result is assigned to their name,
'   Target-Design 3.2). Labels and line numbers clash only with each other.
'   The parameters of a Declare and of an Event are not checked, as in VB6.
'
' A work item writes only its own file's slots; ReportCollectProblems adds the
' faults to the diagnostics after the job.
'
' Shared source: this module keeps to the profile of Target-Design 5.7.
Option Explicit

' A fault found while collecting, reported after the job.
Private Type CollectProblem
    Code As Long
    Start As Long
    Length As Long
    What As String
End Type

Private Type ProblemList
    Items() As CollectProblem
    Count As Long
End Type

' Everything one file's work item works on.
Private Type CollectState
    File As Long
    Tokens() As SourceToken
    TokenCount As Long
    Text As String
    Names As NameTable
    List As SymbolList
    ' Per symbol: the last symbol made inside its scope (itself when none).
    Ends() As Long
    Problems As ProblemList
    ' Per name, for the checks: the symbol that holds the name in the scope
    ' whose stamp is in the Stamp array (the scope's symbol + 1), and for a
    ' property the accessors seen (PropertyBit).
    ValueSymbol() As Long
    ValueStamp() As Long
    ValueAccessors() As Long
    TypeStamp() As Long
    LabelStamp() As Long
    EventStamp() As Long
    ' The walk of a procedure's body.
    Pending() As Long
End Type

Private FileProblems() As ProblemList
Private ProblemFileTotal As Long

' Makes room for the names, symbols and faults of FileCount files, before the
' job.
Public Sub PrepareCollect(ByVal FileCount As Long)
    FileNames.PrepareNames FileCount
    Symbols.PrepareSymbols FileCount
    Erase FileProblems
    ProblemFileTotal = FileCount
    If FileCount > 0 Then ReDim FileProblems(0 To FileCount - 1)
End Sub

' Adds every file's faults to the diagnostics, in file order.
Public Sub ReportCollectProblems()
    Dim File As Long
    Dim Index As Long
    For File = 0 To ProblemFileTotal - 1
        For Index = 0 To FileProblems(File).Count - 1
            Diagnostics.AddError FileProblems(File).Items(Index).Code, File, FileProblems(File).Items(Index).Start, _
                FileProblems(File).Items(Index).Length, FileProblems(File).Items(Index).What
        Next
    Next
End Sub

' Collects file File (its tokens from P3 and its tree from P4).
Public Sub CollectFile(ByVal File As Long)
    Dim State As CollectState
    Dim Root As Long
    Dim Node As SyntaxNode
    Dim Index As Long
    Dim Item As Long
    State.File = File
    SourceScan.CopyTokens File, State.Tokens, State.TokenCount
    State.Text = SourceLoad.FileText(File)
    FileNames.BuildNames State.Names, State.Tokens, State.TokenCount, State.Text
    ReDim State.List.Items(0 To 63)
    ReDim State.Ends(0 To 63)
    ReDim State.Problems.Items(0 To 3)
    ReDim State.Pending(0 To 63)
    Root = SyntaxTree.TreeRoot(File)
    AddModuleSymbol State, Root
    If Root <> NoNode Then
        SyntaxTree.GetNode File, Root, Node
        For Index = 0 To Node.ChildCount - 1
            Item = SyntaxTree.ChildOf(File, Node, Index)
            If Item <> NoNode Then CollectModuleItem State, Item, 0
        Next
    End If
    State.Ends(0) = State.List.Count - 1
    LinkScopes State
    CheckScopes State
    FileNames.StoreNames File, State.Names
    Symbols.StoreSymbols File, State.List
    FileProblems(File) = State.Problems
End Sub

' Adds the module's own symbol: a Class for a .cls file, otherwise a Module,
' named by its Attribute VB_Name line, or by its file's name without the
' extension when it has none.
Private Sub AddModuleSymbol(State As CollectState, ByVal Root As Long)
    Dim Shown As String
    Dim Kind As Long
    Dim Spelling As String
    Dim Token As Long
    Dim Position As Long
    Dim Index As Long
    Shown = SourceLoad.FileShownPath(State.File)
    If CompilerCommand.AsciiLower(Right$(Shown, 4)) = ".cls" Then Kind = SymbolClass Else Kind = SymbolModule
    Token = ModuleNameToken(State, Root)
    If Token >= 0 Then
        Spelling = StringValue(State, Token)
    Else
        Spelling = Shown
        For Position = Len(Spelling) To 1 Step -1
            If Mid$(Spelling, Position, 1) = "\" Or Mid$(Spelling, Position, 1) = "/" Then
                Spelling = Mid$(Spelling, Position + 1)
                Exit For
            End If
        Next
        Position = InStr(Spelling, ".")
        If Position > 0 Then Spelling = Left$(Spelling, Position - 1)
    End If
    Index = NewSymbol(State, Kind, 0, Root, NoSymbol)
    State.List.Items(Index).Name = FileNames.AddName(State.Names, Spelling)
    State.List.Items(Index).NameToken = Token
End Sub

' The string token of the module's Attribute VB_Name line, or -1.
Private Function ModuleNameToken(State As CollectState, ByVal Root As Long) As Long
    Dim Node As SyntaxNode
    Dim Item As SyntaxNode
    Dim Part As SyntaxNode
    Dim Index As Long
    Dim Child As Long
    ModuleNameToken = -1
    If Root = NoNode Then Exit Function
    SyntaxTree.GetNode State.File, Root, Node
    For Index = 0 To Node.ChildCount - 1
        Child = SyntaxTree.ChildOf(State.File, Node, Index)
        If Child <> NoNode Then
            SyntaxTree.GetNode State.File, Child, Item
            If Item.Kind = NodeAttribute And Item.ChildCount >= 2 Then Child = SyntaxTree.ChildOf(State.File, Item, 0) Else Child = NoNode
            If Child <> NoNode Then
                SyntaxTree.GetNode State.File, Child, Part
                If Part.FirstToken = Part.LastToken And Part.FirstToken >= 0 And Part.FirstToken < State.TokenCount Then
                    If CompilerCommand.AsciiLower(TokenText(State, Part.FirstToken)) = "vb_name" Then
                        Child = SyntaxTree.ChildOf(State.File, Item, 1)
                        If Child <> NoNode Then
                            SyntaxTree.GetNode State.File, Child, Part
                            If Part.FirstToken = Part.LastToken And Part.FirstToken >= 0 And Part.FirstToken < State.TokenCount Then
                                If State.Tokens(Part.FirstToken).Kind = TokenString Then
                                    ModuleNameToken = Part.FirstToken
                                    Exit Function
                                End If
                            End If
                        End If
                    End If
                End If
            End If
        End If
    Next
End Function

' Collects one item of a module or of a native type, whose symbol is Owner.
Private Sub CollectModuleItem(State As CollectState, ByVal Item As Long, ByVal Owner As Long)
    Dim Node As SyntaxNode
    Dim Index As Long
    Dim Child As Long
    Dim Symbol As Long
    Dim Kind As Long
    SyntaxTree.GetNode State.File, Item, Node
    Select Case Node.Kind
    Case NodeProcedure
        CollectProcedure State, Item, Owner
    Case NodeOperator
        Symbol = AddNamed(State, SymbolOperator, Node.Flags, ChildAt(State, Node, 1), Item, Owner)
        CollectParameters State, ChildAt(State, Node, 2), Symbol
        CollectBody State, ChildAt(State, Node, 4), Symbol
        State.Ends(Symbol) = State.List.Count - 1
    Case NodeVariables
        ' A module's variables, or a native type's field.
        If Owner = 0 Then Kind = SymbolVariable Else Kind = SymbolField
        CollectItems State, Node, 0, Kind, Node.Flags, Owner
    Case NodeConst
        CollectItems State, Node, 0, SymbolConstant, Node.Flags, Owner
    Case NodeTypeBlock
        Symbol = AddNamed(State, SymbolRecordType, Node.Flags, ChildAt(State, Node, 0), Item, Owner)
        CollectItems State, Node, 1, SymbolField, 0, Symbol
        State.Ends(Symbol) = State.List.Count - 1
    Case NodeEnumBlock
        Symbol = AddNamed(State, SymbolEnumType, Node.Flags, ChildAt(State, Node, 0), Item, Owner)
        CollectItems State, Node, 1, SymbolEnumMember, 0, Symbol
        State.Ends(Symbol) = State.List.Count - 1
    Case NodeDeclare
        Symbol = AddNamed(State, SymbolDeclare, Node.Flags, ChildAt(State, Node, 0), Item, Owner)
        CollectParameters State, ChildAt(State, Node, 3), Symbol
        State.Ends(Symbol) = State.List.Count - 1
    Case NodeEvent
        Symbol = AddNamed(State, SymbolEvent, Node.Flags, ChildAt(State, Node, 0), Item, Owner)
        CollectParameters State, ChildAt(State, Node, 1), Symbol
        State.Ends(Symbol) = State.List.Count - 1
    Case NodeNativeType
        Symbol = AddNamed(State, SymbolNativeType, Node.Flags, ChildAt(State, Node, 0), Item, Owner)
        For Index = 1 To Node.ChildCount - 1
            Child = SyntaxTree.ChildOf(State.File, Node, Index)
            If Child <> NoNode Then CollectModuleItem State, Child, Symbol
        Next
        State.Ends(Symbol) = State.List.Count - 1
    Case NodeLiteralBlock
        ' A native type's named literals.
        CollectItems State, Node, 0, SymbolConstant, 0, Owner
    End Select
End Sub

' Collects a Sub, Function, Property or Convert with its parameters and body.
Private Sub CollectProcedure(State As CollectState, ByVal Item As Long, ByVal Owner As Long)
    Dim Node As SyntaxNode
    Dim Kind As Long
    Dim Symbol As Long
    SyntaxTree.GetNode State.File, Item, Node
    Select Case Node.Flags And (VisibilityUnit - 1)
    Case ProcedureGet, ProcedureLet, ProcedureSet
        Kind = SymbolProperty
    Case ProcedureConvert
        Kind = SymbolConvert
    Case Else
        Kind = SymbolProcedure
    End Select
    Symbol = AddNamed(State, Kind, Node.Flags, ChildAt(State, Node, 0), Item, Owner)
    CollectParameters State, ChildAt(State, Node, 1), Symbol
    CollectBody State, ChildAt(State, Node, 3), Symbol
    State.Ends(Symbol) = State.List.Count - 1
End Sub

' Collects the parameters of a Parameters node (or NoNode).
Private Sub CollectParameters(State As CollectState, ByVal Parameters As Long, ByVal Owner As Long)
    Dim Node As SyntaxNode
    Dim Item As SyntaxNode
    Dim Index As Long
    Dim Child As Long
    If Parameters = NoNode Then Exit Sub
    SyntaxTree.GetNode State.File, Parameters, Node
    If Node.Kind <> NodeParameters Then Exit Sub
    For Index = 0 To Node.ChildCount - 1
        Child = SyntaxTree.ChildOf(State.File, Node, Index)
        If Child <> NoNode Then
            SyntaxTree.GetNode State.File, Child, Item
            If Item.Kind = NodeParameter Then Call AddNamed(State, SymbolParameter, Item.Flags, ChildAt(State, Item, 0), Child, Owner)
        End If
    Next
End Sub

' Collects the children from First on of a node whose children are
' declarations with their name as first child (Variable, ConstItem, EnumMember,
' LiteralItem), each a symbol of one kind and flags.
Private Sub CollectItems(State As CollectState, Node As SyntaxNode, ByVal First As Long, ByVal Kind As Long, ByVal Flags As Long, ByVal Owner As Long)
    Dim Item As SyntaxNode
    Dim Index As Long
    Dim Child As Long
    For Index = First To Node.ChildCount - 1
        Child = SyntaxTree.ChildOf(State.File, Node, Index)
        If Child <> NoNode Then
            SyntaxTree.GetNode State.File, Child, Item
            Select Case Item.Kind
            Case NodeVariable, NodeConstItem, NodeEnumMember, NodeLiteralItem
                Call AddNamed(State, Kind, Flags, ChildAt(State, Item, 0), Child, Owner)
            End Select
        End If
    Next
End Sub

' Collects the locals, constants and labels of a procedure's body, in the
' order of the source, wherever they stand in its blocks. The walk has a stack
' of its own and goes only into statements that hold blocks, never into
' expressions.
Private Sub CollectBody(State As CollectState, ByVal Body As Long, ByVal Owner As Long)
    Dim PendingCount As Long
    Dim Item As Long
    Dim Node As SyntaxNode
    Dim Child As SyntaxNode
    Dim Index As Long
    Dim ChildIndex As Long
    Dim Wanted As Boolean
    If Body = NoNode Then Exit Sub
    State.Pending(0) = Body
    PendingCount = 1
    Do While PendingCount > 0
        PendingCount = PendingCount - 1
        Item = State.Pending(PendingCount)
        SyntaxTree.GetNode State.File, Item, Node
        Select Case Node.Kind
        Case NodeVariables
            CollectItems State, Node, 0, SymbolVariable, Node.Flags, Owner
        Case NodeConst
            CollectItems State, Node, 0, SymbolConstant, Node.Flags, Owner
        Case NodeLabel
            Call AddNamed(State, SymbolLabel, 0, Item, Item, Owner)
        Case Else
            If PendingCount + Node.ChildCount > UBound(State.Pending) Then
                ReDim Preserve State.Pending(0 To 2 * (PendingCount + Node.ChildCount))
            End If
            ' The children go on the stack last first, so the first comes out first.
            For Index = Node.ChildCount - 1 To 0 Step -1
                ChildIndex = SyntaxTree.ChildOf(State.File, Node, Index)
                If ChildIndex <> NoNode Then
                    SyntaxTree.GetNode State.File, ChildIndex, Child
                    If Node.Kind = NodeBlock Then
                        ' A statement: a declaration, a label, or one that holds blocks.
                        Select Case Child.Kind
                        Case NodeVariables, NodeConst, NodeLabel, NodeIf, NodeSelect, NodeFor, NodeForEach, NodeDo, NodeWhile, _
                             NodeWith, NodeSyncLock
                            Wanted = True
                        Case Else
                            Wanted = False
                        End Select
                    Else
                        ' A part of a statement that holds blocks.
                        Select Case Child.Kind
                        Case NodeBlock, NodeElseIf, NodeElse, NodeCase
                            Wanted = True
                        Case Else
                            Wanted = False
                        End Select
                    End If
                    If Wanted Then
                        State.Pending(PendingCount) = ChildIndex
                        PendingCount = PendingCount + 1
                    End If
                End If
            Next
        End Select
    Loop
End Sub

' Child Position of a node, or NoNode when it has fewer children.
Private Function ChildAt(State As CollectState, Node As SyntaxNode, ByVal Position As Long) As Long
    If Position < Node.ChildCount Then
        ChildAt = SyntaxTree.ChildOf(State.File, Node, Position)
    Else
        ChildAt = NoNode
    End If
End Function

' Adds a symbol named by a Name node (or a Label node, which names itself) and
' returns its index. A name that could not be parsed gives a symbol with no
' name.
Private Function AddNamed(State As CollectState, ByVal Kind As Long, ByVal Flags As Long, ByVal NameNode As Long, ByVal Node As Long, ByVal Owner As Long) As Long
    Dim Index As Long
    Dim Item As SyntaxNode
    Dim Token As Long
    Index = NewSymbol(State, Kind, Flags, Node, Owner)
    AddNamed = Index
    If NameNode = NoNode Then Exit Function
    SyntaxTree.GetNode State.File, NameNode, Item
    If Item.Kind <> NodeName And Item.Kind <> NodeLabel Then Exit Function
    Token = Item.FirstToken
    If Token < 0 Or Token >= State.TokenCount Or Item.LastToken < Token Then Exit Function
    State.List.Items(Index).NameToken = Token
    If State.Tokens(Token).Kind = TokenWord Then
        State.List.Items(Index).Name = State.Names.TokenNames(Token)
    Else
        ' A line number.
        State.List.Items(Index).Name = FileNames.AddName(State.Names, TokenText(State, Token))
    End If
End Function

' Adds a symbol with no name yet and returns its index.
Private Function NewSymbol(State As CollectState, ByVal Kind As Long, ByVal Flags As Long, ByVal Node As Long, ByVal Owner As Long) As Long
    Dim Index As Long
    Index = State.List.Count
    If Index > UBound(State.List.Items) Then
        ReDim Preserve State.List.Items(0 To 2 * Index - 1)
        ReDim Preserve State.Ends(0 To 2 * Index - 1)
    End If
    State.List.Items(Index).Kind = Kind
    State.List.Items(Index).Flags = Flags
    State.List.Items(Index).Name = FileNames.NoName
    State.List.Items(Index).TypeId = 0
    State.List.Items(Index).Owner = Owner
    State.List.Items(Index).File = State.File
    State.List.Items(Index).Node = Node
    State.List.Items(Index).NameToken = -1
    State.List.Items(Index).Detail = -1
    State.List.Items(Index).NextInScope = NoSymbol
    State.Ends(Index) = Index
    State.List.Count = Index + 1
    NewSymbol = Index
End Function

' Links each symbol to the next of the same owner (NextInScope).
Private Sub LinkScopes(State As CollectState)
    Dim Latest() As Long
    Dim Index As Long
    Dim Owner As Long
    ReDim Latest(0 To State.List.Count - 1)
    For Index = 0 To State.List.Count - 1
        Latest(Index) = NoSymbol
    Next
    For Index = 0 To State.List.Count - 1
        Owner = State.List.Items(Index).Owner
        If Owner <> NoSymbol Then
            If Latest(Owner) <> NoSymbol Then State.List.Items(Latest(Owner)).NextInScope = Index
            Latest(Owner) = Index
        End If
    Next
End Sub

' Checks every scope of the file for names declared twice.
Private Sub CheckScopes(State As CollectState)
    Dim Count As Long
    Dim Index As Long
    Count = State.Names.NameCount
    If Count = 0 Then Count = 1
    ReDim State.ValueSymbol(0 To Count - 1)
    ReDim State.ValueStamp(0 To Count - 1)
    ReDim State.ValueAccessors(0 To Count - 1)
    ReDim State.TypeStamp(0 To Count - 1)
    ReDim State.LabelStamp(0 To Count - 1)
    ReDim State.EventStamp(0 To Count - 1)
    CheckMembers State, 0
    For Index = 1 To State.List.Count - 1
        Select Case State.List.Items(Index).Kind
        Case SymbolNativeType
            CheckMembers State, Index
        Case SymbolRecordType
            CheckFields State, Index
        Case SymbolProcedure, SymbolProperty, SymbolOperator, SymbolConvert
            CheckProcedure State, Index
        End Select
    Next
End Sub

' Checks the members of a module or a native type, in VB6's order.
Private Sub CheckMembers(State As CollectState, ByVal Scope As Long)
    Dim Stamp As Long
    Dim Index As Long
    Dim NameId As Long
    Dim Holder As Long
    Dim Bit As Long
    Dim Owner As Long
    Stamp = Scope + 1
    ' The procedures.
    For Index = Scope + 1 To State.Ends(Scope)
        If State.List.Items(Index).Owner = Scope Then
            Select Case State.List.Items(Index).Kind
            Case SymbolProcedure, SymbolProperty, SymbolDeclare, SymbolOperator, SymbolConvert
                NameId = State.List.Items(Index).Name
                If NameId <> FileNames.NoName Then
                    Bit = PropertyBit(State, Index)
                    If State.ValueStamp(NameId) <> Stamp Then
                        State.ValueStamp(NameId) = Stamp
                        State.ValueSymbol(NameId) = Index
                        State.ValueAccessors(NameId) = Bit
                    ElseIf Bit <> 0 And PropertyBit(State, State.ValueSymbol(NameId)) <> 0 And (State.ValueAccessors(NameId) And Bit) = 0 Then
                        State.ValueAccessors(NameId) = State.ValueAccessors(NameId) Or Bit
                    Else
                        AddAmbiguous State, Index
                    End If
                End If
            End Select
        End If
    Next
    ' The names of types, and the events.
    For Index = Scope + 1 To State.Ends(Scope)
        If State.List.Items(Index).Owner = Scope Then
            NameId = State.List.Items(Index).Name
            If NameId <> FileNames.NoName Then
                Select Case State.List.Items(Index).Kind
                Case SymbolRecordType, SymbolEnumType, SymbolNativeType
                    If State.TypeStamp(NameId) = Stamp Then AddAmbiguous State, Index Else State.TypeStamp(NameId) = Stamp
                Case SymbolEvent
                    If State.EventStamp(NameId) = Stamp Then AddAmbiguous State, Index Else State.EventStamp(NameId) = Stamp
                End Select
            End If
        End If
    Next
    ' The enum members: a member of another enum gives way to the newer one,
    ' so that a member twice in one enum is still found.
    For Index = Scope + 1 To State.Ends(Scope)
        If State.List.Items(Index).Kind = SymbolEnumMember Then
            Owner = State.List.Items(Index).Owner
            NameId = State.List.Items(Index).Name
            If State.List.Items(Owner).Owner = Scope And NameId <> FileNames.NoName Then
                If State.ValueStamp(NameId) <> Stamp Then
                    State.ValueStamp(NameId) = Stamp
                    State.ValueSymbol(NameId) = Index
                    State.ValueAccessors(NameId) = 0
                Else
                    Holder = State.ValueSymbol(NameId)
                    If State.List.Items(Holder).Kind = SymbolEnumMember And State.List.Items(Holder).Owner <> Owner Then
                        State.ValueSymbol(NameId) = Index
                    ElseIf State.List.Items(Holder).Kind = SymbolEnumMember Then
                        ' Twice in one enum: VB6 reports the first.
                        AddAmbiguousAt State, Holder, Index
                    Else
                        AddAmbiguous State, Index
                    End If
                End If
            End If
        End If
    Next
    ' The variables, constants and fields.
    For Index = Scope + 1 To State.Ends(Scope)
        If State.List.Items(Index).Owner = Scope Then
            Select Case State.List.Items(Index).Kind
            Case SymbolVariable, SymbolConstant, SymbolField
                NameId = State.List.Items(Index).Name
                If NameId <> FileNames.NoName Then
                    If State.ValueStamp(NameId) = Stamp Then
                        AddAmbiguous State, Index
                    Else
                        State.ValueStamp(NameId) = Stamp
                        State.ValueSymbol(NameId) = Index
                        State.ValueAccessors(NameId) = 0
                    End If
                End If
            End Select
        End If
    Next
End Sub

' Checks the members of a Type: each name once. VB6 reports a member twice at
' the first of the two.
Private Sub CheckFields(State As CollectState, ByVal Scope As Long)
    Dim Stamp As Long
    Dim Index As Long
    Dim NameId As Long
    Stamp = Scope + 1
    For Index = Scope + 1 To State.Ends(Scope)
        If State.List.Items(Index).Owner = Scope Then
            NameId = State.List.Items(Index).Name
            If NameId <> FileNames.NoName Then
                If State.ValueStamp(NameId) = Stamp Then
                    AddAmbiguousAt State, State.ValueSymbol(NameId), Index
                Else
                    State.ValueStamp(NameId) = Stamp
                    State.ValueSymbol(NameId) = Index
                End If
            End If
        End If
    Next
End Sub

' Checks a procedure's parameters, locals, constants and labels.
Private Sub CheckProcedure(State As CollectState, ByVal Scope As Long)
    Dim Stamp As Long
    Dim Index As Long
    Dim NameId As Long
    Dim Kind As Long
    Stamp = Scope + 1
    ' A procedure whose result is assigned to its name holds that name.
    NameId = State.List.Items(Scope).Name
    If NameId <> FileNames.NoName Then
        Kind = State.List.Items(Scope).Kind
        If Kind = SymbolOperator Or Kind = SymbolConvert Then
            State.ValueStamp(NameId) = Stamp
        Else
            Select Case State.List.Items(Scope).Flags And (VisibilityUnit - 1)
            Case ProcedureFunction, ProcedureGet
                State.ValueStamp(NameId) = Stamp
            End Select
        End If
    End If
    For Index = Scope + 1 To State.Ends(Scope)
        If State.List.Items(Index).Owner = Scope Then
            NameId = State.List.Items(Index).Name
            If NameId <> FileNames.NoName Then
                Select Case State.List.Items(Index).Kind
                Case SymbolParameter, SymbolVariable, SymbolConstant
                    If State.ValueStamp(NameId) = Stamp Then AddDuplicate State, Index Else State.ValueStamp(NameId) = Stamp
                Case SymbolLabel
                    If State.LabelStamp(NameId) = Stamp Then AddDuplicate State, Index Else State.LabelStamp(NameId) = Stamp
                End Select
            End If
        End If
    Next
End Sub

' The bit of a Property's accessor (Get 1, Let 2, Set 4), or 0 for any other
' symbol.
Private Function PropertyBit(State As CollectState, ByVal Index As Long) As Long
    If State.List.Items(Index).Kind <> SymbolProperty Then Exit Function
    Select Case State.List.Items(Index).Flags And (VisibilityUnit - 1)
    Case ProcedureGet
        PropertyBit = 1
    Case ProcedureLet
        PropertyBit = 2
    Case ProcedureSet
        PropertyBit = 4
    End Select
End Function

' Reports "Ambiguous name detected" at a symbol's name, with its spelling there.
Private Sub AddAmbiguous(State As CollectState, ByVal Index As Long)
    AddAmbiguousAt State, Index, Index
End Sub

' Reports "Ambiguous name detected" at the name of symbol At, with the name as
' symbol Spelled writes it (VB6, for a member twice in one Type or Enum, reports
' the first with the second's spelling).
Private Sub AddAmbiguousAt(State As CollectState, ByVal At As Long, ByVal Spelled As Long)
    Dim Token As Long
    Dim SpelledToken As Long
    Token = State.List.Items(At).NameToken
    SpelledToken = State.List.Items(Spelled).NameToken
    If Token < 0 Or SpelledToken < 0 Then Exit Sub
    AddProblem State, CodeAmbiguousName, Token, FileNames.WordName(State.Tokens(SpelledToken), State.Text)
End Sub

' Reports "Duplicate declaration in current scope" at a symbol's name.
Private Sub AddDuplicate(State As CollectState, ByVal Index As Long)
    Dim Token As Long
    Token = State.List.Items(Index).NameToken
    If Token < 0 Then Exit Sub
    AddProblem State, CodeDuplicateDeclaration, Token, ""
End Sub

' Records a fault at a token.
Private Sub AddProblem(State As CollectState, ByVal Code As Long, ByVal Token As Long, What As String)
    If State.Problems.Count > UBound(State.Problems.Items) Then
        ReDim Preserve State.Problems.Items(0 To 2 * State.Problems.Count - 1)
    End If
    State.Problems.Items(State.Problems.Count).Code = Code
    State.Problems.Items(State.Problems.Count).Start = State.Tokens(Token).Start
    State.Problems.Items(State.Problems.Count).Length = State.Tokens(Token).Length
    State.Problems.Items(State.Problems.Count).What = What
    State.Problems.Count = State.Problems.Count + 1
End Sub

' A token's text as written.
Private Function TokenText(State As CollectState, ByVal Token As Long) As String
    TokenText = Mid$(State.Text, State.Tokens(Token).Start + 1, State.Tokens(Token).Length)
End Function

' The value of a string token: the text between its quotes, "" read as ".
Private Function StringValue(State As CollectState, ByVal Token As Long) As String
    Dim Written As String
    Written = TokenText(State, Token)
    If Len(Written) >= 2 And Right$(Written, 1) = """" Then
        Written = Mid$(Written, 2, Len(Written) - 2)
    ElseIf Len(Written) >= 1 Then
        Written = Mid$(Written, 2)
    End If
    StringValue = Replace(Written, """""", """")
End Function
