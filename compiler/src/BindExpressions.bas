Attribute VB_Name = "BindExpressions"
' P7 (Target-Design 6.11): binds values, places, calls and assignments of one
' procedure (BindCore holds the state).
'
' VB6's rules, measured (probe compiler\vb6-measurements\probes\binding):
' - A name not found is "Variable not defined" as a value or a place, "Sub or
'   Function not defined" when called or given arguments. Qualified, a name
'   is looked up first as a value, then as an Enum, then as a module (E.A,
'   Two.V); a member not found, or private to its module, is "Method or data
'   member not found". A qualifier on a value that is no record, object or
'   Variant is "Invalid qualifier".
' - A Sub used as a value, or assigned to, is "Expected Function or variable";
'   a Function assigned to outside itself is "Function call on left-hand side
'   of assignment must return Variant or Object"; a Const or an Enum member
'   assigned to is "Assignment to constant not permitted"; a variable called
'   is "Expected Sub, Function, or Property". A Property read without a Get is
'   "Invalid use of property", assigned without a Let "Can't assign to
'   read-only property".
' - Arguments: too many is "Wrong number of arguments or invalid property
'   assignment"; a parameter neither given nor Optional "Argument not
'   optional"; a named argument that names no parameter "Named argument not
'   found", one named twice "Named argument already specified", one naming the
'   ParamArray "Argument in ParamArray may not be named". An Optional one may
'   be left out anywhere.
' - ByRef: a variable, a field or an element of another type than the
'   parameter's is "ByRef argument type mismatch" (a Variant parameter takes
'   any); anything else (a constant, an expression, a value in parentheses) is
'   passed as a copy converted to the parameter's type, but a record must be a
'   place ("Variable required - can't assign to this expression").
' - a(i): an array's element (the count of indexes of a fixed array must be its
'   rank: "Wrong number of dimensions"), a call, or "Expected array" for a
'   value of another type. An index out of a fixed array's bounds is an error
'   only when the program runs.
' - Assignments: to a fixed array "Can't assign to array"; between a record and
'   anything but the same record "Type mismatch"; Set to anything but an
'   object or a Variant "Object required".
'
' Shared source: this module keeps to the profile of Target-Design 5.7.
Option Explicit

' ---------------------------------------------------------------------------
' Values
' ---------------------------------------------------------------------------

' Binds an expression as a value.
Public Function BindValue(State As BindState, ByVal Syntax As Long) As Long
    Dim Node As SyntaxNode
    Dim Ref As BindReference
    Dim Left As Long
    Dim Right As Long
    If Syntax = NoNode Then
        BindValue = ErrorValue(State, Syntax)
        Exit Function
    End If
    SyntaxTree.GetNode State.File, Syntax, Node
    Select Case Node.Kind
    Case NodeLiteral
        BindValue = BindLiteral(State, Syntax, Node)
    Case NodeName, NodeMember
        ResolveReference State, Syntax, Ref
        BindValue = ValueOfReference(State, Ref, NoNode, 0, Syntax)
    Case NodeIndex
        BindValue = BindIndex(State, Syntax, Node)
    Case NodeParenthesis
        BindValue = BindValue(State, ChildAt(State, Node, 0))
        MarkPlace State, BindValue, False
    Case NodeUnary
        Right = BindValue(State, ChildAt(State, Node, 0))
        If Node.Flags = OperatorAdd Then
            BindValue = Right
            MarkPlace State, BindValue, False
        Else
            BindValue = BindOperator(State, Node.Flags, NoBound, Right, Syntax)
        End If
    Case NodeBinary
        Left = BindValue(State, ChildAt(State, Node, 0))
        Right = BindValue(State, ChildAt(State, Node, 1))
        BindValue = BindOperator(State, Node.Flags, Left, Right, Syntax)
    Case NodeNew
        BindValue = NotBuilt(State, Syntax, "New", NoBound, 0)
    Case NodeTypeOf
        BindValue = NotBuilt(State, Syntax, "TypeOf", NoBound, 0)
    Case NodeAddressOf
        BindValue = NotBuilt(State, Syntax, "AddressOf", NoBound, 0)
    Case NodeCallNew
        BindValue = NotBuilt(State, Syntax, "CallNew", NoBound, 0)
    Case Else
        ' NodeError: the parser reported it.
        BindValue = ErrorValue(State, Syntax)
    End Select
End Function

' A literal: its value, of the kind it is written as.
Private Function BindLiteral(State As BindState, ByVal Syntax As Long, Node As SyntaxNode) As Long
    Dim Token As SourceToken
    Dim Value As ConstantValue
    Dim Status As Long
    SourceScan.GetToken State.File, Node.FirstToken, Token
    Status = ConstantText.LiteralTokenValue(Token, Mid$(State.Text, Token.Start + 1, Token.Length), Value)
    Select Case Status
    Case 0
        BindLiteral = ConstantNode(State, Value, NoType, Syntax, NoSymbol)
    Case ErrorInvalidObject
        BindLiteral = NotBuilt(State, Syntax, "Nothing", NoBound, 0)
    Case FoldNotBuilt
        BindLiteral = NotBuilt(State, Syntax, "this literal", NoBound, 0)
    Case Else
        Report State, CodeConstantError + Status, Syntax, ""
        BindLiteral = ErrorValue(State, Syntax)
    End Select
End Function

' The value a reference stands for, given the arguments ArgParent's children
' from FirstArg on (ArgParent NoNode: none written).
Private Function ValueOfReference(State As BindState, Ref As BindReference, ByVal ArgParent As Long, ByVal FirstArg As Long, _
        ByVal Syntax As Long) As Long
    Dim Symbol As SymbolRecord
    If Ref.Failed Then
        ValueOfReference = ErrorValue(State, Syntax)
        Exit Function
    End If
    If Ref.Value <> NoBound Then
        If ArgParent = NoNode Then
            ValueOfReference = Ref.Value
        Else
            ValueOfReference = IndexValue(State, Ref.Value, ArgParent, FirstArg, Syntax)
        End If
        Exit Function
    End If
    If Ref.Library Then
        ValueOfReference = LibraryUse(State, Ref, ArgParent, FirstArg, Syntax)
        Exit Function
    End If
    If Ref.Undefined Then
        If ArgParent <> NoNode Then
            ReportAtToken State, CodeProcedureNotDefined, Ref.NameToken, ""
        Else
            ReportAtToken State, CodeVariableNotDefined, Ref.NameToken, ""
        End If
        ValueOfReference = ErrorValue(State, Syntax)
        Exit Function
    End If
    Symbols.GetSymbol Ref.Symbol, Symbol
    Select Case Symbol.Kind
    Case SymbolVariable, SymbolParameter
        ValueOfReference = NewNode(State, BoundVariable, Symbol.TypeId, Ref.Syntax, Ref.Symbol, NoBound, NoBound)
        MarkPlace State, ValueOfReference, True
        If ArgParent <> NoNode Then ValueOfReference = IndexValue(State, ValueOfReference, ArgParent, FirstArg, Syntax)
    Case SymbolConstant, SymbolEnumMember
        ValueOfReference = NamedConstant(State, Ref.Symbol, Symbol, Ref.Syntax)
        If ArgParent <> NoNode Then ValueOfReference = IndexValue(State, ValueOfReference, ArgParent, FirstArg, Syntax)
    Case SymbolProcedure, SymbolProperty, SymbolDeclare, SymbolOperator, SymbolConvert
        If Ref.Symbol = State.Procedure And ArgParent = NoNode And IsFunctionLike(State.Procedure) Then
            ValueOfReference = NewNode(State, BoundResult, Symbol.TypeId, Ref.Syntax, Ref.Symbol, NoBound, NoBound)
            MarkPlace State, ValueOfReference, True
        Else
            ValueOfReference = BindCall(State, Ref.Symbol, ArgParent, FirstArg, NoBound, Syntax, True)
        End If
    Case Else
        ReportAtToken State, CodeExpectedFunctionOrVariable, Ref.NameToken, ""
        ValueOfReference = ErrorValue(State, Syntax)
    End Select
End Function

' The value of a Const or an Enum member, as P6 worked it out.
Private Function NamedConstant(State As BindState, ByVal Index As Long, Symbol As SymbolRecord, ByVal Syntax As Long) As Long
    Dim Value As ConstantValue
    Dim TypeId As Long
    If Not DeclaredValues.HasValue(Index) Then
        ' Its failure was reported by P6.
        NamedConstant = ErrorValue(State, Syntax)
        Exit Function
    End If
    DeclaredValues.GetValue Index, Value
    TypeId = Symbol.TypeId
    If Symbol.Kind = SymbolEnumMember Or IsErrorType(TypeId) Then TypeId = NoType
    NamedConstant = ConstantNode(State, Value, TypeId, Syntax, Index)
End Function

' Tells whether a procedure has a result its own name holds inside it.
Private Function IsFunctionLike(ByVal Procedure As Long) As Boolean
    Select Case ProcedureKindOf(Procedure)
    Case ProcedureFunction, ProcedureGet, ProcedureConvert
        IsFunctionLike = True
    End Select
End Function

' A name of VB6's library the library does not have yet: its arguments are
' bound, and the use is a part not built yet.
Private Function LibraryUse(State As BindState, Ref As BindReference, ByVal ArgParent As Long, ByVal FirstArg As Long, _
        ByVal Syntax As Long) As Long
    Dim List As Long
    Dim Count As Long
    BindArgumentValues State, ArgParent, FirstArg, List, Count
    LibraryUse = NotBuilt(State, Syntax, TokenText(State, Ref.NameToken), List, Count)
End Function

' Binds the values of arguments, as they are, into a list.
Private Sub BindArgumentValues(State As BindState, ByVal ArgParent As Long, ByVal FirstArg As Long, List As Long, Count As Long)
    Dim Node As SyntaxNode
    Dim Argument As SyntaxNode
    Dim Values() As Long
    Dim Index As Long
    Dim Child As Long
    List = NoBound
    Count = 0
    If ArgParent = NoNode Then Exit Sub
    SyntaxTree.GetNode State.File, ArgParent, Node
    If Node.ChildCount <= FirstArg Then Exit Sub
    ReDim Values(0 To Node.ChildCount - FirstArg - 1)
    For Index = FirstArg To Node.ChildCount - 1
        Child = ChildAt(State, Node, Index)
        Values(Count) = NoBound
        If Child <> NoNode Then
            SyntaxTree.GetNode State.File, Child, Argument
            If Argument.Kind = NodeArgument Then
                Values(Count) = BindValue(State, ChildAt(State, Argument, 1))
            End If
        End If
        Count = Count + 1
    Next
    List = BoundTree.AddBoundList(State.Tree, Values, Count)
End Sub

' ---------------------------------------------------------------------------
' Names and members
' ---------------------------------------------------------------------------

' Finds what a Name or Member node stands for.
Public Sub ResolveReference(State As BindState, ByVal Syntax As Long, Ref As BindReference)
    Dim Node As SyntaxNode
    Dim NameNode As SyntaxNode
    Dim Found As LookupResult
    Dim Container As Long
    Dim Base As Long
    Ref.Symbol = NoSymbol
    Ref.Value = NoBound
    Ref.Failed = False
    Ref.Undefined = False
    Ref.Library = False
    Ref.Syntax = Syntax
    Ref.NameToken = -1
    SyntaxTree.GetNode State.File, Syntax, Node
    If Node.Kind = NodeName Then
        Ref.NameToken = Node.FirstToken
        ResolveName State, Ref
        Exit Sub
    End If
    If Node.Kind <> NodeMember Or Node.ChildCount < 2 Then
        Ref.Failed = True
        Exit Sub
    End If
    SyntaxTree.GetNode State.File, ChildAt(State, Node, 1), NameNode
    If NameNode.Kind <> NodeName Then
        Ref.Failed = True
        Exit Sub
    End If
    Ref.NameToken = NameNode.FirstToken
    If (Node.Flags And MemberBang) <> 0 Then
        If ChildAt(State, Node, 0) <> NoNode Then Call BindValue(State, ChildAt(State, Node, 0))
        Ref.Value = NotBuilt(State, Syntax, "! members", NoBound, 0)
        Exit Sub
    End If
    If ChildAt(State, Node, 0) = NoNode Then
        ' .name inside With.
        If Not InnermostWith(State, Base) Then
            Report State, CodeUnqualifiedReference, Syntax, ""
            Ref.Failed = True
            Exit Sub
        End If
        Base = NewNode(State, BoundWithObject, NodeType(State, Base), Syntax, Base, NoBound, NoBound)
        MarkPlace State, Base, True
        MemberOfValue State, Base, Ref
        Exit Sub
    End If
    If Not ResolveQualifier(State, ChildAt(State, Node, 0), Container, Base) Then
        Ref.Failed = True
        Exit Sub
    End If
    If Base <> NoBound Then
        MemberOfValue State, Base, Ref
        Exit Sub
    End If
    ' A member of an Enum or of a module.
    Ref.Symbol = NameLookup.MemberOf(Container, ProjectNames.TokenBuildName(State.File, Ref.NameToken), SpaceValue, State.Procedure)
    If Ref.Symbol = NoSymbol Then
        ReportAtToken State, CodeMemberNotFound, Ref.NameToken, ""
        Ref.Failed = True
    End If
End Sub

' A plain name.
Private Sub ResolveName(State As BindState, Ref As BindReference)
    Dim Found As LookupResult
    Dim Spelling As String
    LookUpName State, Ref.NameToken, SpaceValue, Found
    If Found.Ambiguous Then
        ReportAtToken State, CodeAmbiguousName, Ref.NameToken, ProjectNames.BuildNameSpelling(ProjectNames.TokenBuildName(State.File, Ref.NameToken))
        Ref.Failed = True
        Exit Sub
    End If
    If Found.Symbol <> NoSymbol Then
        Ref.Symbol = Found.Symbol
        Exit Sub
    End If
    Select Case TokenKeyword(State, Ref.NameToken)
    Case KeywordWasError
        Ref.Value = NewNode(State, BoundWasError, TypeBoolean, Ref.Syntax, NoBound, NoBound, NoBound)
        Exit Sub
    Case KeywordMe
        If Symbols.SymbolKindOf(State.Module) = SymbolModule Then
            ReportAtToken State, CodeInvalidMe, Ref.NameToken, ""
            Ref.Failed = True
        Else
            Ref.Value = NotBuilt(State, Ref.Syntax, "Me", NoBound, 0)
        End If
        Exit Sub
    End Select
    Spelling = TokenText(State, Ref.NameToken)
    If Vb6LibraryNames.IsVb6LibraryName(Spelling) Then
        Ref.Library = True
    Else
        Ref.Undefined = True
    End If
End Sub

' What a qualifier stands for: a module or an Enum (Container), or a value
' (Base). Returns False after a reported fault or a part not built.
Private Function ResolveQualifier(State As BindState, ByVal Syntax As Long, Container As Long, Base As Long) As Boolean
    Dim Node As SyntaxNode
    Dim NameNode As SyntaxNode
    Dim Found As LookupResult
    Dim Ref As BindReference
    Dim Inner As Long
    Dim InnerBase As Long
    Dim Name As Long
    Container = NoSymbol
    Base = NoBound
    SyntaxTree.GetNode State.File, Syntax, Node
    Select Case Node.Kind
    Case NodeName
        LookUpName State, Node.FirstToken, SpaceValue, Found
        If Found.Symbol = NoSymbol And Not Found.Ambiguous Then
            Select Case TokenKeyword(State, Node.FirstToken)
            Case KeywordMe, KeywordWasError
            Case Else
                LookUpName State, Node.FirstToken, SpaceType, Found
                If Found.Symbol <> NoSymbol Then
                    If Symbols.SymbolKindOf(Found.Symbol) <> SymbolEnumType Then Found.Symbol = NoSymbol
                End If
                If Found.Symbol = NoSymbol Then LookUpName State, Node.FirstToken, SpaceModule, Found
                If Found.Symbol <> NoSymbol And Not Found.Ambiguous Then
                    Container = Found.Symbol
                    ResolveQualifier = True
                    Exit Function
                End If
                If Found.Symbol = NoSymbol Then
                    If Vb6LibraryNames.IsVb6LibraryName(TokenText(State, Node.FirstToken)) Then
                        Call NotBuilt(State, Syntax, TokenText(State, Node.FirstToken), NoBound, 0)
                    Else
                        ReportAtToken State, CodeVariableNotDefined, Node.FirstToken, ""
                    End If
                    Exit Function
                End If
            End Select
        End If
        ResolveReference State, Syntax, Ref
        Base = ValueOfReference(State, Ref, NoNode, 0, Syntax)
        ResolveQualifier = Not Ref.Failed
    Case NodeMember
        If (Node.Flags And (MemberBang + MemberOfWith)) = 0 And Node.ChildCount >= 2 Then
            If Not ResolveQualifier(State, ChildAt(State, Node, 0), Inner, InnerBase) Then Exit Function
            If InnerBase = NoBound Then
                SyntaxTree.GetNode State.File, ChildAt(State, Node, 1), NameNode
                Name = ProjectNames.TokenBuildName(State.File, NameNode.FirstToken)
                ' Two.E: an Enum of a module.
                If Symbols.SymbolKindOf(Inner) <> SymbolEnumType Then
                    Container = NameLookup.MemberOf(Inner, Name, SpaceType, State.Procedure)
                    If Container <> NoSymbol Then
                        If Symbols.SymbolKindOf(Container) = SymbolEnumType Then
                            ResolveQualifier = True
                            Exit Function
                        End If
                        Container = NoSymbol
                    End If
                End If
            End If
        End If
        ResolveReference State, Syntax, Ref
        Base = ValueOfReference(State, Ref, NoNode, 0, Syntax)
        ResolveQualifier = Not Ref.Failed
    Case Else
        Base = BindValue(State, Syntax)
        ResolveQualifier = True
    End Select
    If ResolveQualifier Then
        If IsErrorType(NodeType(State, Base)) Then ResolveQualifier = False
    End If
End Function

' A member of a value: a field of a record; of an object or a Variant, a part
' not built yet; of anything else "Invalid qualifier".
Private Sub MemberOfValue(State As BindState, ByVal Base As Long, Ref As BindReference)
    Dim TypeId As Long
    Dim Field As Long
    TypeId = NodeType(State, Base)
    If IsErrorType(TypeId) Then
        Ref.Failed = True
    ElseIf IsRecordType(TypeId) Then
        Field = Symbols.FindInScope(TypeTable.TypeSymbolOf(TypeId), ProjectNames.TokenBuildName(State.File, Ref.NameToken), SpaceValue)
        If Field = NoSymbol Then
            ReportAtToken State, CodeMemberNotFound, Ref.NameToken, ""
            Ref.Failed = True
        Else
            Ref.Value = NewNode(State, BoundField, Symbols.SymbolTypeOf(Field), Ref.Syntax, Base, Field, NoBound)
            MarkPlace State, Ref.Value, IsPlace(State, Base)
        End If
    ElseIf IsObjectType(TypeId) Or IsVariantType(TypeId) Or IsBlockType(TypeId) Then
        Ref.Value = NotBuilt(State, Ref.Syntax, "members of objects", NoBound, 0)
    Else
        Report State, CodeInvalidQualifier, Ref.Syntax, ""
        Ref.Failed = True
    End If
End Sub

' The object of the innermost open With.
Private Function InnermostWith(State As BindState, Base As Long) As Boolean
    Dim Index As Long
    For Index = State.OpenCount - 1 To 0 Step -1
        If State.OpenKinds(Index) = NodeWith Then
            Base = State.OpenWith(Index)
            InnermostWith = True
            Exit Function
        End If
    Next
End Function

' ---------------------------------------------------------------------------
' Indexes and calls
' ---------------------------------------------------------------------------

' target(arguments): an array's element or a call.
Private Function BindIndex(State As BindState, ByVal Syntax As Long, Node As SyntaxNode) As Long
    Dim Target As Long
    Dim Ref As BindReference
    Dim Base As Long
    Target = ChildAt(State, Node, 0)
    Select Case SyntaxKindOf(State, Target)
    Case NodeName, NodeMember
        ResolveReference State, Target, Ref
        BindIndex = ValueOfReference(State, Ref, Syntax, 1, Syntax)
    Case Else
        Base = BindValue(State, Target)
        BindIndex = IndexValue(State, Base, Syntax, 1, Syntax)
    End Select
End Function

' An element of an array value. A Variant, an object or a native type is not
' built yet; any other value is "Expected array".
Private Function IndexValue(State As BindState, ByVal Base As Long, ByVal ArgParent As Long, ByVal FirstArg As Long, _
        ByVal Syntax As Long) As Long
    Dim TypeId As Long
    Dim Item As TypeRecord
    Dim Node As SyntaxNode
    Dim Argument As SyntaxNode
    Dim Indexes() As Long
    Dim Count As Long
    Dim Index As Long
    Dim Child As Long
    Dim Value As Long
    Dim List As Long
    TypeId = NodeType(State, Base)
    If IsErrorType(TypeId) Then
        BindArgumentValues State, ArgParent, FirstArg, List, Count
        IndexValue = ErrorValue(State, Syntax)
        Exit Function
    End If
    If Not IsArrayType(TypeId) Then
        If IsVariantType(TypeId) Or IsObjectType(TypeId) Or IsBlockType(TypeId) Then
            BindArgumentValues State, ArgParent, FirstArg, List, Count
            IndexValue = NotBuilt(State, Syntax, "indexes of a Variant or an object", List, Count)
        Else
            Report State, CodeExpectedArray, Syntax, ""
            IndexValue = ErrorValue(State, Syntax)
        End If
        Exit Function
    End If
    SyntaxTree.GetNode State.File, ArgParent, Node
    If Node.ChildCount > FirstArg Then ReDim Indexes(0 To Node.ChildCount - FirstArg - 1) Else ReDim Indexes(0 To 0)
    For Index = FirstArg To Node.ChildCount - 1
        Child = ChildAt(State, Node, Index)
        Value = NoBound
        If Child <> NoNode Then
            SyntaxTree.GetNode State.File, Child, Argument
            If Argument.Kind = NodeArgument Then
                Value = BindValue(State, ChildAt(State, Argument, 1))
                Value = ConvertValue(State, Value, TypeLong, ChildAt(State, Argument, 1))
            End If
        End If
        Indexes(Count) = Value
        Count = Count + 1
    Next
    If TypeTable.TypeKindOf(TypeId) = TypeInlineArray Then
        TypeTable.GetType TypeId, Item
        If Count <> Item.Rank Then
            Report State, CodeWrongDimensions, Syntax, ""
            IndexValue = ErrorValue(State, Syntax)
            Exit Function
        End If
    End If
    List = BoundTree.AddBoundList(State.Tree, Indexes, Count)
    IndexValue = NewNode(State, BoundElement, TypeTable.TypeElementOf(TypeId), Syntax, Base, List, Count)
    MarkPlace State, IndexValue, True
End Function

' A call of a procedure, a Property or a Declare with the arguments
' ArgParent's children from FirstArg on (ArgParent NoNode: none). LastValue,
' when not NoBound, is the value a Property Let or Set is given, for its last
' parameter. AsValue: the call's result is used.
Public Function BindCall(State As BindState, ByVal Procedure As Long, ByVal ArgParent As Long, ByVal FirstArg As Long, _
        ByVal LastValue As Long, ByVal Syntax As Long, ByVal AsValue As Boolean) As Long
    Dim Callee As SymbolRecord
    Dim Node As SyntaxNode
    Dim Argument As SyntaxNode
    Dim NameNode As SyntaxNode
    Dim FirstParameter As Long
    Dim Count As Long
    Dim Takes As Long
    Dim Slots() As Long
    Dim Given() As Boolean
    Dim Extra() As Long
    Dim ExtraCount As Long
    Dim Position As Long
    Dim Index As Long
    Dim Child As Long
    Dim Target As Long
    Dim Name As Long
    Dim Reported As Boolean
    Dim HasParamArray As Boolean
    Symbols.GetSymbol Procedure, Callee
    If Callee.Kind = SymbolProperty And AsValue Then
        Procedure = PropertyAccessor(Procedure, ProcedureGet)
        If Procedure = NoSymbol Then
            Report State, CodeInvalidProperty, Syntax, ""
            BindCall = ErrorValue(State, Syntax)
            Exit Function
        End If
        Symbols.GetSymbol Procedure, Callee
    End If
    If AsValue And ProcedureKindOf(Procedure) = ProcedureSub Then
        Report State, CodeExpectedFunctionOrVariable, Syntax, ""
        BindCall = ErrorValue(State, Syntax)
        Exit Function
    End If
    Count = ParameterCount(Procedure, FirstParameter)
    Takes = Count
    If LastValue <> NoBound And Count > 0 Then Takes = Count - 1
    If Count > 0 Then
        HasParamArray = ((Symbols.SymbolFlagsOf(FirstParameter + Count - 1) And ParameterParamArray) <> 0)
        ReDim Slots(0 To Count - 1)
        ReDim Given(0 To Count - 1)
        For Index = 0 To Count - 1
            Slots(Index) = NoBound
        Next
    Else
        ReDim Slots(0 To 0)
        ReDim Given(0 To 0)
    End If
    ReDim Extra(0 To 7)
    If ArgParent <> NoNode Then
        SyntaxTree.GetNode State.File, ArgParent, Node
        For Index = FirstArg To Node.ChildCount - 1
            Child = ChildAt(State, Node, Index)
            If Child = NoNode Then
                Argument.Kind = NodeMissingArgument
            Else
                SyntaxTree.GetNode State.File, Child, Argument
            End If
            If Argument.Kind = NodeArgument And (Argument.Flags And ArgumentNamed) <> 0 Then
                ' name:=value.
                SyntaxTree.GetNode State.File, ChildAt(State, Argument, 0), NameNode
                Name = ProjectNames.TokenBuildName(State.File, NameNode.FirstToken)
                Target = -1
                For Position = 0 To Takes - 1
                    If Symbols.SymbolNameOf(FirstParameter + Position) = Name Then
                        Target = Position
                        Exit For
                    End If
                Next
                If Target < 0 Then
                    ReportAtToken State, CodeNamedArgumentNotFound, NameNode.FirstToken, ""
                    Reported = True
                ElseIf (Symbols.SymbolFlagsOf(FirstParameter + Target) And ParameterParamArray) <> 0 Then
                    ReportAtToken State, CodeNamedParamArray, NameNode.FirstToken, ""
                    Reported = True
                ElseIf Given(Target) Then
                    ReportAtToken State, CodeNamedArgumentTwice, NameNode.FirstToken, ""
                    Reported = True
                Else
                    Slots(Target) = ArgumentFor(State, FirstParameter + Target, Child, Argument)
                    Given(Target) = True
                End If
            Else
                Position = Index - FirstArg
                If HasParamArray And Position >= Takes - 1 Then
                    ' The rest go to the ParamArray, each as a Variant.
                    If Argument.Kind = NodeArgument Then
                        If ExtraCount > UBound(Extra) Then ReDim Preserve Extra(0 To 2 * ExtraCount - 1)
                        Extra(ExtraCount) = ConvertValue(State, BindValue(State, ChildAt(State, Argument, 1)), VariantType(), Child)
                        ExtraCount = ExtraCount + 1
                    End If
                ElseIf Position >= Takes Then
                    If Not Reported Then Report State, CodeWrongArgumentCount, Syntax, ""
                    Reported = True
                    If Argument.Kind = NodeArgument Then Call BindValue(State, ChildAt(State, Argument, 1))
                ElseIf Argument.Kind = NodeArgument Then
                    Slots(Position) = ArgumentFor(State, FirstParameter + Position, Child, Argument)
                    Given(Position) = True
                End If
            End If
        Next
    End If
    For Position = 0 To Count - 1
        If Position = Takes Then
            Slots(Position) = ConvertValue(State, LastValue, Symbols.SymbolTypeOf(FirstParameter + Position), Syntax)
        ElseIf Not Given(Position) Then
            If HasParamArray And Position = Count - 1 Then
                Slots(Position) = NewNode(State, BoundParamArray, Symbols.SymbolTypeOf(FirstParameter + Position), Syntax, _
                    BoundTree.AddBoundList(State.Tree, Extra, ExtraCount), ExtraCount, NoBound)
            ElseIf (Symbols.SymbolFlagsOf(FirstParameter + Position) And ParameterOptional) <> 0 Then
                Slots(Position) = NewNode(State, BoundMissing, Symbols.SymbolTypeOf(FirstParameter + Position), Syntax, _
                    FirstParameter + Position, NoBound, NoBound)
            ElseIf Not Reported Then
                Report State, CodeArgumentNotOptional, Syntax, ""
                Reported = True
            End If
        End If
    Next
    If Reported Then
        BindCall = ErrorValue(State, Syntax)
        Exit Function
    End If
    BindCall = NewNode(State, BoundCall, Callee.TypeId, Syntax, Procedure, BoundTree.AddBoundList(State.Tree, Slots, Count), Count)
End Function

' The argument passed to a parameter: ByVal, the value converted to its type;
' ByRef, a place of its type, or a copy of anything else.
Private Function ArgumentFor(State As BindState, ByVal Parameter As Long, ByVal Syntax As Long, Argument As SyntaxNode) As Long
    Dim Item As SymbolRecord
    Dim ValueSyntax As Long
    Dim Value As Long
    Dim Wanted As Long
    Dim Given As Long
    Symbols.GetSymbol Parameter, Item
    Wanted = Item.TypeId
    ValueSyntax = ChildAt(State, Argument, 1)
    Value = BindValue(State, ValueSyntax)
    If (Item.Flags And ParameterByVal) <> 0 Or (Argument.Flags And ArgumentByVal) <> 0 Then
        ArgumentFor = ConvertValue(State, Value, Wanted, ValueSyntax)
        Exit Function
    End If
    ArgumentFor = Value
    Given = NodeType(State, Value)
    If TypeTable.TypeKindOf(Wanted) = TypeAny Or IsErrorType(Wanted) Or IsErrorType(Given) Then Exit Function
    If IsPlace(State, Value) Then
        If Given = Wanted Or IsVariantType(Wanted) Then Exit Function
        If SameByReference(Given, Wanted) Then Exit Function
        ReportAtToken State, CodeByRefMismatch, FirstTokenOf(State, ValueSyntax), ""
        Exit Function
    End If
    ' A copy. VB6 copies a record a function returns, but refuses a record
    ' variable that brackets made a value: "P (R)" (probe binding).
    If IsRecordType(Wanted) And State.Tree.Nodes(Value).Kind <> BoundCall Then
        Report State, CodeVariableRequired, ValueSyntax, ""
    ElseIf IsArrayType(Wanted) Then
        If Not SameByReference(Given, Wanted) Then ReportAtToken State, CodeByRefMismatch, FirstTokenOf(State, ValueSyntax), ""
    Else
        ArgumentFor = NewNode(State, BoundTemporary, Wanted, ValueSyntax, ConvertValue(State, Value, Wanted, ValueSyntax), NoBound, NoBound)
    End If
End Function

' Tells whether a place of type Given may be passed ByRef as type Wanted: an
' Enum as a Long and back, a fixed-length string as a String, an array of the
' same element.
Private Function SameByReference(ByVal Given As Long, ByVal Wanted As Long) As Boolean
    Dim GivenKind As Long
    Dim WantedKind As Long
    GivenKind = TypeTable.TypeKindOf(Given)
    WantedKind = TypeTable.TypeKindOf(Wanted)
    If (GivenKind = TypeEnum Or GivenKind = TypeLong) And (WantedKind = TypeEnum Or WantedKind = TypeLong) Then
        SameByReference = True
    ElseIf GivenKind = TypeFixedText And TypeTable.TypeLibraryOf(Wanted) = LibraryString Then
        SameByReference = True
    ElseIf IsArrayType(Given) And IsArrayType(Wanted) Then
        SameByReference = (TypeTable.TypeElementOf(Given) = TypeTable.TypeElementOf(Wanted))
    End If
End Function

' The first token of a syntax node.
Private Function FirstTokenOf(State As BindState, ByVal Syntax As Long) As Long
    Dim Node As SyntaxNode
    FirstTokenOf = -1
    If Syntax = NoNode Then Exit Function
    SyntaxTree.GetNode State.File, Syntax, Node
    FirstTokenOf = Node.FirstToken
End Function

' ---------------------------------------------------------------------------
' Call statements and assignments
' ---------------------------------------------------------------------------

' A call statement: target [arguments], or Call target(arguments).
Public Function BindCallStatement(State As BindState, ByVal Syntax As Long, Node As SyntaxNode) As Long
    Dim Callee As Long
    Dim CalleeNode As SyntaxNode
    Dim Ref As BindReference
    Dim ArgParent As Long
    Dim FirstArg As Long
    Dim Value As Long
    Dim Kind As Long
    Callee = ChildAt(State, Node, 0)
    ArgParent = Syntax
    FirstArg = 1
    SyntaxTree.GetNode State.File, Callee, CalleeNode
    If CalleeNode.Kind = NodeIndex And Node.ChildCount = 1 Then
        ' P(a, b) with Call, or P(a) without.
        ArgParent = Callee
        Callee = ChildAt(State, CalleeNode, 0)
        SyntaxTree.GetNode State.File, Callee, CalleeNode
    End If
    If (Node.Flags And CallPrintList) <> 0 Then
        ResolveReference State, Callee, Ref
        Value = NotBuilt(State, Syntax, "Print", NoBound, 0)
        BindCallStatement = NewNode(State, BoundCallStatement, NoType, Syntax, Value, NoBound, NoBound)
        Exit Function
    End If
    Select Case CalleeNode.Kind
    Case NodeName, NodeMember
        ResolveReference State, Callee, Ref
    Case Else
        Value = BindValue(State, Callee)
        ReportAtToken State, CodeExpectedProcedure, CalleeNode.FirstToken, ""
        BindCallStatement = NoBound
        Exit Function
    End Select
    If Ref.Failed Then
        Value = ErrorValue(State, Syntax)
    ElseIf Ref.Library Then
        Value = LibraryUse(State, Ref, ArgParent, FirstArg, Syntax)
    ElseIf Ref.Undefined Then
        ReportAtToken State, CodeProcedureNotDefined, Ref.NameToken, ""
        Value = ErrorValue(State, Syntax)
    ElseIf Ref.Value <> NoBound Then
        If IsErrorType(NodeType(State, Ref.Value)) Then
            Value = Ref.Value
        Else
            ReportAtToken State, CodeExpectedProcedure, Ref.NameToken, ""
            Value = ErrorValue(State, Syntax)
        End If
    Else
        Kind = Symbols.SymbolKindOf(Ref.Symbol)
        Select Case Kind
        Case SymbolProcedure, SymbolDeclare, SymbolOperator, SymbolConvert
            Value = BindCall(State, Ref.Symbol, ArgParent, FirstArg, NoBound, Syntax, False)
        Case SymbolProperty
            Value = BindCall(State, Ref.Symbol, ArgParent, FirstArg, NoBound, Syntax, True)
        Case Else
            ReportAtToken State, CodeExpectedProcedure, Ref.NameToken, ""
            Value = ErrorValue(State, Syntax)
        End Select
    End If
    BindCallStatement = NewNode(State, BoundCallStatement, NoType, Syntax, Value, NoBound, NoBound)
End Function

' An assignment: [Let | Set | LSet | RSet] place = value.
Public Function BindAssignment(State As BindState, ByVal Syntax As Long, Node As SyntaxNode) As Long
    Dim Target As Long
    Dim TargetNode As SyntaxNode
    Dim Ref As BindReference
    Dim Rule As Long
    Dim Place As Long
    Dim Value As Long
    Dim ArgParent As Long
    Dim Symbol As SymbolRecord
    Dim Accessor As Long
    Dim Invocation As Long
    Rule = Node.Flags
    If Rule = 0 Then Rule = AssignLet
    Target = ChildAt(State, Node, 0)
    SyntaxTree.GetNode State.File, Target, TargetNode
    Value = BindValue(State, ChildAt(State, Node, 1))
    ArgParent = NoNode
    If TargetNode.Kind = NodeIndex Then
        ArgParent = Target
        Target = ChildAt(State, TargetNode, 0)
        SyntaxTree.GetNode State.File, Target, TargetNode
    End If
    Place = NoBound
    Select Case TargetNode.Kind
    Case NodeName, NodeMember
        ResolveReference State, Target, Ref
    Case Else
        Place = BindValue(State, Target)
        If ArgParent <> NoNode Then Place = IndexValue(State, Place, ArgParent, 1, ArgParent)
        Ref.Failed = Not IsPlace(State, Place)
        If Ref.Failed And Not IsErrorType(NodeType(State, Place)) Then Report State, CodeVariableRequired, Target, ""
    End Select
    If Place = NoBound Then
        If Ref.Failed Then
            ' Reported.
        ElseIf Ref.Library Then
            Invocation = LibraryUse(State, Ref, ArgParent, 1, Syntax)
            BindAssignment = NewNode(State, BoundCallStatement, NoType, Syntax, Invocation, NoBound, NoBound)
            Exit Function
        ElseIf Ref.Undefined Then
            If ArgParent <> NoNode Then
                ReportAtToken State, CodeProcedureNotDefined, Ref.NameToken, ""
            Else
                ReportAtToken State, CodeVariableNotDefined, Ref.NameToken, ""
            End If
        ElseIf Ref.Value <> NoBound Then
            Place = Ref.Value
            If ArgParent <> NoNode Then Place = IndexValue(State, Place, ArgParent, 1, ArgParent)
        Else
            Symbols.GetSymbol Ref.Symbol, Symbol
            Select Case Symbol.Kind
            Case SymbolVariable, SymbolParameter
                Place = NewNode(State, BoundVariable, Symbol.TypeId, Target, Ref.Symbol, NoBound, NoBound)
                MarkPlace State, Place, True
                If ArgParent <> NoNode Then Place = IndexValue(State, Place, ArgParent, 1, ArgParent)
            Case SymbolConstant, SymbolEnumMember
                Report State, CodeAssignToConstant, Target, ""
            Case SymbolProperty
                If Rule = AssignSet Then
                    Accessor = PropertyAccessor(Ref.Symbol, ProcedureSet)
                Else
                    Accessor = PropertyAccessor(Ref.Symbol, ProcedureLet)
                End If
                If Accessor = NoSymbol Then
                    Report State, CodeReadOnlyProperty, Target, ""
                Else
                    Invocation = BindCall(State, Accessor, ArgParent, 1, Value, Syntax, False)
                    BindAssignment = NewNode(State, BoundCallStatement, NoType, Syntax, Invocation, NoBound, NoBound)
                    Exit Function
                End If
            Case SymbolProcedure, SymbolDeclare, SymbolOperator, SymbolConvert
                If Ref.Symbol = State.Procedure And ArgParent = NoNode And IsFunctionLike(Ref.Symbol) Then
                    Place = NewNode(State, BoundResult, Symbol.TypeId, Target, Ref.Symbol, NoBound, NoBound)
                    MarkPlace State, Place, True
                ElseIf ProcedureKindOf(Ref.Symbol) = ProcedureSub Then
                    Report State, CodeExpectedFunctionOrVariable, Target, ""
                Else
                    Report State, CodeAssignToFunction, Target, ""
                End If
            Case Else
                Report State, CodeExpectedFunctionOrVariable, Target, ""
            End Select
        End If
    End If
    If Place = NoBound Then
        BindAssignment = NoBound
        Exit Function
    End If
    If Not IsErrorType(NodeType(State, Place)) Then Value = AssignedValue(State, Rule, Place, Value, Syntax)
    BindAssignment = NewNode(State, BoundAssign, NoType, Syntax, Place, Value, NoBound)
    State.Tree.Nodes(BindAssignment).Rule = Rule
End Function

' The value an assignment stores, converted to the place's type.
Private Function AssignedValue(State As BindState, ByVal Rule As Long, ByVal Place As Long, ByVal Value As Long, ByVal Syntax As Long) As Long
    Dim TypeId As Long
    Dim Given As Long
    TypeId = NodeType(State, Place)
    Given = NodeType(State, Value)
    AssignedValue = Value
    If IsErrorType(Given) Then Exit Function
    Select Case Rule
    Case AssignSet
        If IsObjectType(TypeId) Or IsVariantType(TypeId) Then
            AssignedValue = NotBuilt(State, Syntax, "Set", NoBound, 0)
        Else
            Report State, CodeObjectRequired, Syntax, ""
        End If
    Case AssignLSet, AssignRSet
        If IsRecordType(TypeId) Then
            If Not IsRecordType(Given) Then Report State, CodeTypeMismatch, Syntax, ""
        Else
            AssignedValue = ConvertValue(State, Value, TypeTable.LibraryTypeOf(LibraryString, NoType), Syntax)
        End If
    Case Else
        If TypeTable.TypeKindOf(TypeId) = TypeInlineArray Then
            Report State, CodeAssignToArray, Syntax, ""
        ElseIf IsArrayType(TypeId) Then
            ' A whole array into a dynamic array of the same element.
            If Not IsArrayType(Given) Or TypeTable.TypeElementOf(Given) <> TypeTable.TypeElementOf(TypeId) Then
                Report State, CodeTypeMismatch, Syntax, ""
            End If
        ElseIf IsObjectType(TypeId) Then
            AssignedValue = NotBuilt(State, Syntax, "default members of objects", NoBound, 0)
        Else
            AssignedValue = ConvertValue(State, Value, TypeId, Syntax)
        End If
    End Select
End Function
