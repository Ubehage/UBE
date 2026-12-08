Attribute VB_Name = "Declarations"
' P6, Declare (Target-Design 6.2, 6.5-6.7, 6.10): after the barrier that ends
' P5, on one thread and in project order, the files' names and symbols become
' the build's one name table and one symbol table with the scope index of 6.6;
' each module's options are read; every declaration gets its type; every
' Const, Enum member and Optional default its value (DeclaredValues); and every
' record and native type its layout (TypeLayout). Afterwards the tables are
' frozen.
'
' VB6's rules, measured (probe compiler\vb6-measurements\probes\constants):
' - A declaration's type is its As clause, else its type suffix, else the
'   DefType of its first letter in the module, else Variant. A name with both a
'   suffix and As is refused ("Expected: end of statement"; in a Const
'   "Expected: ="). An untyped Const takes its value's kind, not the DefType.
' - DefType lines stand before every declaration of the module ("Deftype
'   statements must precede declarations").
' - A type's name is a Type, an Enum or a native type of the module, a public
'   one of another module (Two.T qualifies it), or a class; a module is "not a
'   valid type", anything else "User-defined type not defined". As New takes
'   only a class; As Any only a Declare's parameter.
' - String * n takes a number or a constant from 1 on ("Invalid length for
'   fixed-length string"); a fixed array's bounds are constants, the lower
'   bound Option Base when not written, and an upper bound below the lower is
'   "Range has no values". A bound with a fraction is rounded to even.
' - A field of a Type may not have a Type declared further down in the module
'   ("Forward reference to user-defined type"). A record cannot be passed ByVal
'   or be Optional. A public procedure cannot take or return a private Enum
'   (but VB6 lets it take a private Type).
' - A Const may be of a core kind, String, Variant, Currency or Date; As Object
'   and Nothing are "Invalid data type for constant", a type's name "Expected:
'   type name".
'
' Shared source: this module keeps to the profile of Target-Design 5.7.
Option Explicit

' Per file (a module's file): its options.
Private Explicits() As Boolean
Private Compares() As Long
Private Bases() As Long
Private PrivateModules() As Boolean
' Per file, 26 entries: the DefType of each letter A to Z, as a TypeId.
Private DefTypes() As Long
Private FileTotal As Long
Private CachedFile As Long
Private CachedText As String

' P6 for the whole build, after P5.
Public Sub DeclareBuild()
    Dim File As Long
    ProjectNames.MergeNames
    Symbols.MergeSymbols
    NameLookup.BuildScopes
    TypeTable.PrepareTypes
    CachedFile = -1
    CachedText = ""
    FileTotal = SourceLoad.FileCount()
    ReDim Explicits(0 To FileTotal)
    ReDim Compares(0 To FileTotal)
    ReDim Bases(0 To FileTotal)
    ReDim PrivateModules(0 To FileTotal)
    ReDim DefTypes(0 To 26 * (FileTotal + 1))
    For File = SourceLoad.FirstModuleIndex() To FileTotal - 1
        ReadModuleOptions File
    Next
    BindLibraryTypes
    DeclaredValues.PrepareValues
    DeclaredValues.EvaluateConstants
    ResolveTypes
    DeclaredValues.EvaluateDefaults
    TypeLayout.LayOutTypes
    CachedText = ""
End Sub

' The options of the module whose symbol is Module.
Public Function ModuleExplicit(ByVal Module As Long) As Boolean
    ModuleExplicit = Explicits(Symbols.FileOfSymbol(Module))
End Function

Public Function ModuleCompare(ByVal Module As Long) As Long
    ModuleCompare = Compares(Symbols.FileOfSymbol(Module))
End Function

Public Function ModuleBase(ByVal Module As Long) As Long
    ModuleBase = Bases(Symbols.FileOfSymbol(Module))
End Function

Public Function ModuleIsPrivate(ByVal Module As Long) As Boolean
    ModuleIsPrivate = PrivateModules(Symbols.FileOfSymbol(Module))
End Function

' The declared type of a Const or a named literal (its As clause or suffix),
' NoType when it has neither, or ErrorType after a reported fault. A Const may
' be of a core kind, String, Variant, Currency or Date; a named literal of a
' native type also of the block's type.
Public Function ConstantDeclaredType(ByVal Index As Long, ByVal AsNode As Long) As Long
    Dim Symbol As SymbolRecord
    Dim AsItem As SyntaxNode
    Dim TypeId As Long
    Dim Suffix As Long
    Symbols.GetSymbol Index, Symbol
    Suffix = NameSuffix(Symbol)
    If AsNode = NoNode Then
        If Suffix <> SuffixNone Then TypeId = SuffixType(Suffix) Else TypeId = NoType
        If TypeId <> NoType Then Symbols.SetSymbolType Index, TypeId
        ConstantDeclaredType = TypeId
        Exit Function
    End If
    If Suffix <> SuffixNone Then
        ReportAt Symbol.File, AsNode, CodeExpected, "="
        ConstantDeclaredType = TypeTable.ErrorType()
        Symbols.SetSymbolType Index, ConstantDeclaredType
        Exit Function
    End If
    SyntaxTree.GetNode Symbol.File, AsNode, AsItem
    TypeId = TypeTable.ErrorType()
    If AsItem.Kind = NodeAsType Then
        If AsItem.ChildCount >= 2 Then
            If SyntaxTree.ChildOf(Symbol.File, AsItem, 1) <> NoNode Then
                ReportAt Symbol.File, AsNode, CodeInvalidConstantType, ""
                ConstantDeclaredType = TypeId
                Symbols.SetSymbolType Index, TypeId
                Exit Function
            End If
        End If
        TypeId = TypeOfName(Index, Symbol.File, SyntaxTree.ChildOf(Symbol.File, AsItem, 0), False)
    End If
    Select Case TypeTable.TypeKindOf(TypeId)
    Case TypeBoolean To TypeDouble, TypeError
    Case TypeNative
        Select Case TypeTable.TypeLibraryOf(TypeId)
        Case LibraryString, LibraryVariant, LibraryCurrency, LibraryDate
        Case LibraryObject
            ReportAt Symbol.File, AsNode, CodeInvalidConstantType, ""
            TypeId = TypeTable.ErrorType()
        Case LibraryNone
            If Symbols.SymbolKindOf(Symbol.Owner) <> SymbolNativeType Then
                ReportAt Symbol.File, SyntaxTree.ChildOf(Symbol.File, AsItem, 0), CodeExpected, "type name"
                TypeId = TypeTable.ErrorType()
            End If
        Case Else
            ReportAt Symbol.File, AsNode, CodeInvalidConstantType, ""
            TypeId = TypeTable.ErrorType()
        End Select
    Case Else
        ReportAt Symbol.File, SyntaxTree.ChildOf(Symbol.File, AsItem, 0), CodeExpected, "type name"
        TypeId = TypeTable.ErrorType()
    End Select
    Symbols.SetSymbolType Index, TypeId
    ConstantDeclaredType = TypeId
End Function

' Reads a module's Option lines and DefType lines.
Private Sub ReadModuleOptions(ByVal File As Long)
    Dim Root As Long
    Dim Node As SyntaxNode
    Dim Item As SyntaxNode
    Dim Index As Long
    Dim Child As Long
    Dim SeenDeclaration As Boolean
    Dim Letter As Long
    Dim VariantType As Long
    VariantType = TypeTable.LibraryTypeOf(LibraryVariant, NoType)
    For Letter = 0 To 25
        DefTypes(26 * File + Letter) = VariantType
    Next
    Root = SyntaxTree.TreeRoot(File)
    If Root = NoNode Then Exit Sub
    SyntaxTree.GetNode File, Root, Node
    For Index = 0 To Node.ChildCount - 1
        Child = SyntaxTree.ChildOf(File, Node, Index)
        If Child <> NoNode Then
            SyntaxTree.GetNode File, Child, Item
            Select Case Item.Kind
            Case NodeOption
                ReadOption File, Item
            Case NodeDefType
                If SeenDeclaration Then
                    ReportAt File, Child, CodeDefTypeAfterDeclaration, ""
                Else
                    ReadDefType File, Item
                End If
            Case NodeAttribute, NodeHeader, NodeError
            Case Else
                SeenDeclaration = True
            End Select
        End If
    Next
End Sub

' Option Explicit, Base, Compare and Private Module.
Private Sub ReadOption(ByVal File As Long, Item As SyntaxNode)
    Dim Value As SyntaxNode
    Dim Token As SourceToken
    Select Case Item.Flags
    Case KeywordExplicit
        Explicits(File) = True
    Case KeywordPrivate
        PrivateModules(File) = True
    Case KeywordBase, KeywordCompare
        If Item.ChildCount < 1 Then Exit Sub
        If SyntaxTree.ChildOf(File, Item, 0) = NoNode Then Exit Sub
        SyntaxTree.GetNode File, SyntaxTree.ChildOf(File, Item, 0), Value
        If Value.Kind = NodeError Then Exit Sub
        SourceScan.GetToken File, Value.FirstToken, Token
        If Item.Flags = KeywordBase Then
            If TokenText(File, Token) = "1" Then Bases(File) = 1 Else Bases(File) = 0
        ElseIf (Token.Flags And (SuffixUnit - 1)) = KeywordText Then
            Compares(File) = CompareText
        Else
            Compares(File) = CompareBinary
        End If
    End Select
End Sub

' DefInt and the others: the type of each letter of each range.
Private Sub ReadDefType(ByVal File As Long, Item As SyntaxNode)
    Dim TypeId As Long
    Dim Index As Long
    Dim Range As SyntaxNode
    Dim First As SourceToken
    Dim Last As SourceToken
    Dim Low As Long
    Dim High As Long
    Dim Letter As Long
    Select Case Item.Flags
    Case KeywordDefBool: TypeId = TypeBoolean
    Case KeywordDefByte: TypeId = TypeByte
    Case KeywordDefInt: TypeId = TypeInteger
    Case KeywordDefLng: TypeId = TypeLong
    Case KeywordDefSng: TypeId = TypeSingle
    Case KeywordDefDbl: TypeId = TypeDouble
    Case KeywordDefCur: TypeId = TypeTable.LibraryTypeOf(LibraryCurrency, NoType)
    Case KeywordDefDate: TypeId = TypeTable.LibraryTypeOf(LibraryDate, NoType)
    Case KeywordDefStr: TypeId = TypeTable.LibraryTypeOf(LibraryString, NoType)
    Case KeywordDefObj: TypeId = TypeTable.LibraryTypeOf(LibraryObject, NoType)
    Case Else: TypeId = TypeTable.LibraryTypeOf(LibraryVariant, NoType)
    End Select
    For Index = 0 To Item.ChildCount - 1
        If SyntaxTree.ChildOf(File, Item, Index) <> NoNode Then
            SyntaxTree.GetNode File, SyntaxTree.ChildOf(File, Item, Index), Range
            If Range.Kind = NodeLetterRange And Range.LastToken >= Range.FirstToken Then
                SourceScan.GetToken File, Range.FirstToken, First
                SourceScan.GetToken File, Range.LastToken, Last
                Low = LetterOf(TokenText(File, First))
                High = LetterOf(TokenText(File, Last))
                If Low >= 0 And High >= Low Then
                    For Letter = Low To High
                        DefTypes(26 * File + Letter) = TypeId
                    Next
                End If
            End If
        End If
    Next
End Sub

' The letter (0 for A to 25 for Z) a name starts with, or -1.
Private Function LetterOf(Text As String) As Long
    Dim Code As Long
    LetterOf = -1
    If Len(Text) = 0 Then Exit Function
    Code = AscW(Left$(Text, 1))
    If Code >= 97 And Code <= 122 Then Code = Code - 32
    If Code >= 65 And Code <= 90 Then LetterOf = Code - 65
End Function

' Binds the keyword types to the library's blocks: a public Native Type of the
' library named String, Variant, Object, Array, Currency, Date or Link.
Private Sub BindLibraryTypes()
    Dim Index As Long
    Dim Symbol As SymbolRecord
    Dim Library As Long
    For Index = 0 To Symbols.SymbolTotal() - 1
        If Symbols.SymbolKindOf(Index) = SymbolNativeType Then
            Symbols.GetSymbol Index, Symbol
            If SourceLoad.FileInLibrary(Symbol.File) And NameLookup.IsPublicMember(Index) Then
                Select Case CompilerCommand.AsciiLower(ProjectNames.BuildNameSpelling(Symbol.Name))
                Case "string": Library = LibraryString
                Case "variant": Library = LibraryVariant
                Case "object": Library = LibraryObject
                Case "array": Library = LibraryArray
                Case "currency": Library = LibraryCurrency
                Case "date": Library = LibraryDate
                Case "link": Library = LibraryLink
                Case Else: Library = LibraryNone
                End Select
                If Library <> LibraryNone Then TypeTable.SetLibraryBlock Library, Index
            End If
        End If
    Next
End Sub

' Gives every symbol that is no constant its type, and checks the rules of
' parameters and fields.
Private Sub ResolveTypes()
    Dim Index As Long
    Dim Symbol As SymbolRecord
    Dim Node As SyntaxNode
    Dim TypeId As Long
    For Index = 0 To Symbols.SymbolTotal() - 1
        Symbols.GetSymbol Index, Symbol
        TypeId = NoType
        Select Case Symbol.Kind
        Case SymbolClass
            TypeId = TypeTable.SymbolTypeFor(TypeClass, Index)
        Case SymbolRecordType
            TypeId = TypeTable.SymbolTypeFor(TypeRecord, Index)
        Case SymbolEnumType
            TypeId = TypeTable.SymbolTypeFor(TypeEnum, Index)
        Case SymbolNativeType
            TypeId = TypeTable.SymbolTypeFor(TypeNative, Index)
        Case SymbolVariable, SymbolField
            SyntaxTree.GetNode Symbol.File, Symbol.Node, Node
            ' A Variable node: name, bounds or NoNode, as-type or NoNode.
            TypeId = DeclaredType(Index, Symbol, ChildAt(Symbol.File, Node, 2), ChildAt(Symbol.File, Node, 1), False)
            If Symbol.Kind = SymbolField Then CheckFieldOrder Index, Symbol, TypeId, ChildAt(Symbol.File, Node, 2)
        Case SymbolParameter
            TypeId = ParameterType(Index, Symbol)
        Case SymbolProcedure, SymbolProperty, SymbolDeclare, SymbolConvert
            SyntaxTree.GetNode Symbol.File, Symbol.Node, Node
            Select Case Symbol.Flags And (VisibilityUnit - 1)
            Case ProcedureFunction, ProcedureGet
                If Symbol.Kind = SymbolDeclare Then
                    ' A Declare: name, Lib, Alias, parameters, as-type.
                    TypeId = DeclaredType(Index, Symbol, ChildAt(Symbol.File, Node, 4), NoNode, False)
                Else
                    TypeId = DeclaredType(Index, Symbol, ChildAt(Symbol.File, Node, 2), NoNode, False)
                    CheckPublicType Index, Symbol, TypeId, ChildAt(Symbol.File, Node, 2)
                End If
            Case ProcedureConvert
                TypeId = DeclaredType(Index, Symbol, ChildAt(Symbol.File, Node, 2), NoNode, False)
            End Select
        Case SymbolOperator
            SyntaxTree.GetNode Symbol.File, Symbol.Node, Node
            TypeId = DeclaredType(Index, Symbol, ChildAt(Symbol.File, Node, 3), NoNode, False)
        Case Else
            TypeId = Symbol.TypeId
        End Select
        Symbols.SetSymbolType Index, TypeId
    Next
End Sub

' The type of a parameter, and VB6's rules for it.
Private Function ParameterType(ByVal Index As Long, Symbol As SymbolRecord) As Long
    Dim Node As SyntaxNode
    Dim AsNode As Long
    Dim TypeId As Long
    Dim Element As Long
    SyntaxTree.GetNode Symbol.File, Symbol.Node, Node
    ' A Parameter node: name, as-type or NoNode, default or NoNode.
    AsNode = ChildAt(Symbol.File, Node, 1)
    TypeId = DeclaredType(Index, Symbol, AsNode, NoNode, Symbols.SymbolKindOf(Symbol.Owner) = SymbolDeclare)
    If (Symbol.Flags And (ParameterArray + ParameterParamArray)) <> 0 And TypeTable.TypeKindOf(TypeId) <> TypeError Then
        Element = TypeId
        TypeId = TypeTable.ArrayTypeOf(Element)
    End If
    If TypeTable.TypeKindOf(TypeId) = TypeRecord Then
        If (Symbol.Flags And ParameterOptional) <> 0 Then
            ReportAtToken Symbol.File, Symbol.NameToken, CodeInvalidOptionalType
        ElseIf (Symbol.Flags And ParameterByVal) <> 0 Then
            ReportAtToken Symbol.File, Symbol.NameToken, CodeRecordByVal
        End If
    End If
    CheckPublicType Symbol.Owner, Symbol, TypeId, AsNode
    ParameterType = TypeId
End Function

' VB6: a public procedure of a module may not take or return a private Enum.
Private Sub CheckPublicType(ByVal Procedure As Long, Symbol As SymbolRecord, ByVal TypeId As Long, ByVal AsNode As Long)
    Dim Kind As Long
    If AsNode = NoNode Then Exit Sub
    If TypeTable.TypeKindOf(TypeId) <> TypeEnum Then Exit Sub
    Kind = Symbols.SymbolKindOf(Procedure)
    If Kind <> SymbolProcedure And Kind <> SymbolProperty Then Exit Sub
    If Not NameLookup.IsPublicMember(Procedure) Then Exit Sub
    If NameLookup.IsPublicMember(TypeTable.TypeSymbolOf(TypeId)) Then Exit Sub
    ReportAt Symbol.File, AsNode, CodePrivateTypeInPublic, ""
End Sub

' VB6: a field of a Type may not hold a Type declared further down in the
' module, in place or as the element of a fixed array.
Private Sub CheckFieldOrder(ByVal Index As Long, Symbol As SymbolRecord, ByVal TypeId As Long, ByVal AsNode As Long)
    Dim Inner As Long
    If AsNode = NoNode Then Exit Sub
    If Symbols.SymbolKindOf(Symbol.Owner) <> SymbolRecordType Then Exit Sub
    Inner = TypeId
    If TypeTable.TypeKindOf(Inner) = TypeInlineArray Then Inner = TypeTable.TypeElementOf(Inner)
    If TypeTable.TypeKindOf(Inner) <> TypeRecord Then Exit Sub
    If TypeTable.TypeSymbolOf(Inner) <= Symbol.Owner Then Exit Sub
    If Symbols.FileOfSymbol(TypeTable.TypeSymbolOf(Inner)) <> Symbol.File Then Exit Sub
    ReportAt Symbol.File, AsNode, CodeForwardRecordReference, ""
End Sub

' The type of a declaration: its As clause, else its suffix, else the DefType
' of its first letter; with Bounds, a fixed or dynamic array of it.
Private Function DeclaredType(ByVal Index As Long, Symbol As SymbolRecord, ByVal AsNode As Long, ByVal BoundsNode As Long, _
        ByVal AllowAny As Boolean) As Long
    Dim Suffix As Long
    Dim TypeId As Long
    Suffix = NameSuffix(Symbol)
    If AsNode <> NoNode Then
        If Suffix <> SuffixNone Then
            ReportAt Symbol.File, AsNode, CodeExpected, "end of statement"
            DeclaredType = TypeTable.ErrorType()
            Exit Function
        End If
        TypeId = AsType(Index, Symbol.File, AsNode, AllowAny)
    ElseIf Suffix <> SuffixNone Then
        TypeId = SuffixType(Suffix)
    ElseIf Symbol.Name <> FileNames.NoName Then
        TypeId = DefaultType(Symbol.File, ProjectNames.BuildNameSpelling(Symbol.Name))
    Else
        TypeId = TypeTable.ErrorType()
    End If
    If BoundsNode <> NoNode And TypeTable.TypeKindOf(TypeId) <> TypeError Then TypeId = ArrayType(Index, Symbol.File, BoundsNode, TypeId)
    DeclaredType = TypeId
End Function

' The type of the DefType of a name's first letter, Variant when it has none.
Private Function DefaultType(ByVal File As Long, Spelling As String) As Long
    Dim Letter As Long
    Letter = LetterOf(Spelling)
    If Letter < 0 Then
        DefaultType = TypeTable.LibraryTypeOf(LibraryVariant, NoType)
    Else
        DefaultType = DefTypes(26 * File + Letter)
    End If
End Function

' The type a suffix gives.
Private Function SuffixType(ByVal Suffix As Long) As Long
    Select Case Suffix
    Case SuffixInteger: SuffixType = TypeInteger
    Case SuffixLong: SuffixType = TypeLong
    Case SuffixSingle: SuffixType = TypeSingle
    Case SuffixDouble: SuffixType = TypeDouble
    Case SuffixCurrency: SuffixType = TypeTable.LibraryTypeOf(LibraryCurrency, NoType)
    Case SuffixString: SuffixType = TypeTable.LibraryTypeOf(LibraryString, NoType)
    Case SuffixLongLong: SuffixType = TypeLongLong
    Case Else: SuffixType = TypeTable.LibraryTypeOf(LibraryVariant, NoType)
    End Select
End Function

' The type suffix of a symbol's name token.
Private Function NameSuffix(Symbol As SymbolRecord) As Long
    Dim Token As SourceToken
    If Symbol.NameToken < 0 Then Exit Function
    SourceScan.GetToken Symbol.File, Symbol.NameToken, Token
    If Token.Kind = TokenWord Then NameSuffix = (Token.Flags And (FlagBracketed - 1)) \ SuffixUnit
End Function

' The type of an As clause: [New] type [* length] [Of type].
Private Function AsType(ByVal From As Long, ByVal File As Long, ByVal AsNode As Long, ByVal AllowAny As Boolean) As Long
    Dim AsItem As SyntaxNode
    Dim NameNode As Long
    Dim LengthNode As Long
    Dim ElementNode As Long
    Dim TypeId As Long
    Dim Element As Long
    AsType = TypeTable.ErrorType()
    SyntaxTree.GetNode File, AsNode, AsItem
    If AsItem.Kind <> NodeAsType Or AsItem.ChildCount < 3 Then Exit Function
    NameNode = SyntaxTree.ChildOf(File, AsItem, 0)
    LengthNode = SyntaxTree.ChildOf(File, AsItem, 1)
    ElementNode = SyntaxTree.ChildOf(File, AsItem, 2)
    If NameNode = NoNode Then Exit Function
    TypeId = TypeOfName(From, File, NameNode, AllowAny)
    If TypeTable.TypeKindOf(TypeId) = TypeError Then Exit Function
    If (AsItem.Flags And AsNew) <> 0 Then
        Select Case TypeTable.TypeKindOf(TypeId)
        Case TypeBoolean To TypeDouble
            ReportAt File, NameNode, CodeExpected, "identifier"
            Exit Function
        Case TypeNative
            Select Case TypeTable.TypeLibraryOf(TypeId)
            Case LibraryObject
            Case LibraryNone
            Case Else
                ReportAt File, NameNode, CodeExpected, "identifier"
                Exit Function
            End Select
        Case Else
            ReportAt File, NameNode, CodeInvalidNew, ""
            Exit Function
        End Select
    End If
    If LengthNode <> NoNode Then
        If TypeTable.TypeKindOf(TypeId) <> TypeNative Or TypeTable.TypeLibraryOf(TypeId) <> LibraryString Then
            ReportAt File, LengthNode, CodeExpected, "end of statement"
            Exit Function
        End If
        TypeId = FixedTextLength(From, File, LengthNode)
        If TypeTable.TypeKindOf(TypeId) = TypeError Then Exit Function
    End If
    If ElementNode <> NoNode Then
        Element = TypeOfName(From, File, ElementNode, False)
        If TypeTable.TypeKindOf(Element) = TypeError Then Exit Function
        If TypeTable.TypeKindOf(TypeId) <> TypeNative Or TypeTable.TypeLibraryOf(TypeId) <> LibraryNone Then
            ReportAt File, ElementNode, CodeExpected, "end of statement"
            Exit Function
        End If
        TypeId = TypeTable.NativeTypeWith(TypeTable.TypeSymbolOf(TypeId), Element)
    End If
    AsType = TypeId
End Function

' String * n: n is a number or a constant's name, from 1 on.
Private Function FixedTextLength(ByVal From As Long, ByVal File As Long, ByVal LengthNode As Long) As Long
    Dim Item As SyntaxNode
    Dim Token As SourceToken
    Dim Value As ConstantValue
    Dim Length As ConstantValue
    Dim Status As Long
    Dim Count As Long
    FixedTextLength = TypeTable.ErrorType()
    SyntaxTree.GetNode File, LengthNode, Item
    Select Case Item.Kind
    Case NodeLiteral
        SourceScan.GetToken File, Item.FirstToken, Token
        If Token.Kind <> TokenNumber Then
            ReportAt File, LengthNode, CodeExpected, "identifier"
            Exit Function
        End If
    Case NodeName, NodeMember
    Case NodeError
        Exit Function
    Case Else
        ReportAt File, LengthNode, CodeExpected, "identifier"
        Exit Function
    End Select
    Status = DeclaredValues.NodeValue(From, File, LengthNode, Value)
    If Status = 0 Then Status = DeclaredValues.ConvertTo(Value, KindLong, Length)
    If Status = 6 Then
        ReportAt File, LengthNode, CodeInvalidFixedLength, ""
        Exit Function
    End If
    If Status <> 0 Then
        DeclaredValues.ReportValueStatus File, LengthNode, Status
        Exit Function
    End If
    Call WholeToLong(Length.Number, Count)
    If Count < 1 Then
        ReportAt File, LengthNode, CodeInvalidFixedLength, ""
        Exit Function
    End If
    FixedTextLength = TypeTable.FixedTextType(Count)
End Function

' A fixed array (bounds written) or a dynamic array (empty bounds) of Element.
Private Function ArrayType(ByVal From As Long, ByVal File As Long, ByVal BoundsNode As Long, ByVal Element As Long) As Long
    Dim Bounds As SyntaxNode
    Dim Bound As SyntaxNode
    Dim Lower() As Whole
    Dim Upper() As Whole
    Dim Index As Long
    Dim Child As Long
    ArrayType = TypeTable.ErrorType()
    SyntaxTree.GetNode File, BoundsNode, Bounds
    If Bounds.Kind <> NodeBounds Then Exit Function
    If Bounds.ChildCount = 0 Then
        ArrayType = TypeTable.ArrayTypeOf(Element)
        Exit Function
    End If
    ReDim Lower(0 To Bounds.ChildCount - 1)
    ReDim Upper(0 To Bounds.ChildCount - 1)
    For Index = 0 To Bounds.ChildCount - 1
        Child = SyntaxTree.ChildOf(File, Bounds, Index)
        If Child = NoNode Then Exit Function
        SyntaxTree.GetNode File, Child, Bound
        If Bound.Kind <> NodeBound Or Bound.ChildCount < 2 Then Exit Function
        If SyntaxTree.ChildOf(File, Bound, 0) = NoNode Then
            Lower(Index) = WholeFromLong(ModuleBase(NameLookup.ModuleOf(From)))
        ElseIf Not BoundValue(From, File, SyntaxTree.ChildOf(File, Bound, 0), Lower(Index)) Then
            Exit Function
        End If
        If SyntaxTree.ChildOf(File, Bound, 1) = NoNode Then Exit Function
        If Not BoundValue(From, File, SyntaxTree.ChildOf(File, Bound, 1), Upper(Index)) Then Exit Function
        If WholeCompare(Upper(Index), Lower(Index)) < 0 Then
            ReportAt File, Child, CodeRangeNoValues, ""
            Exit Function
        End If
    Next
    ArrayType = TypeTable.InlineArrayType(Element, Bounds.ChildCount, Lower, Upper)
End Function

' A bound of a fixed array: a constant, as a 64-bit whole number rounded to
' even. False after a reported fault.
Private Function BoundValue(ByVal From As Long, ByVal File As Long, ByVal Node As Long, Result As Whole) As Boolean
    Dim Value As ConstantValue
    Dim Converted As ConstantValue
    Dim Status As Long
    Status = DeclaredValues.NodeValue(From, File, Node, Value)
    If Status = 0 Then Status = DeclaredValues.ConvertTo(Value, KindLongLong, Converted)
    If Status <> 0 Then
        DeclaredValues.ReportValueStatus File, Node, Status
        Exit Function
    End If
    Result = Converted.Number
    BoundValue = True
End Function

' The type a TypeName node names: a keyword's type, or a Type, Enum, native type
' or class found by its name, seen from symbol From.
Private Function TypeOfName(ByVal From As Long, ByVal File As Long, ByVal NameNode As Long, ByVal AllowAny As Boolean) As Long
    Dim Item As SyntaxNode
    Dim Token As SourceToken
    Dim Found As LookupResult
    Dim Module As Long
    Dim Member As Long
    Dim Name As Long
    TypeOfName = TypeTable.ErrorType()
    SyntaxTree.GetNode File, NameNode, Item
    If Item.Kind <> NodeTypeName Or Item.LastToken < Item.FirstToken Then Exit Function
    SourceScan.GetToken File, Item.FirstToken, Token
    If Item.FirstToken = Item.LastToken Then
        If (Token.Flags And FlagBracketed) = 0 Then
            Select Case Token.Flags And (SuffixUnit - 1)
            Case KeywordBoolean: TypeOfName = TypeBoolean: Exit Function
            Case KeywordByte: TypeOfName = TypeByte: Exit Function
            Case KeywordInteger: TypeOfName = TypeInteger: Exit Function
            Case KeywordLong: TypeOfName = TypeLong: Exit Function
            Case KeywordLongLong: TypeOfName = TypeLongLong: Exit Function
            Case KeywordLongPtr: TypeOfName = TypeLongPtr: Exit Function
            Case KeywordSingle: TypeOfName = TypeSingle: Exit Function
            Case KeywordDouble: TypeOfName = TypeDouble: Exit Function
            Case KeywordString: TypeOfName = TypeTable.LibraryTypeOf(LibraryString, NoType): Exit Function
            Case KeywordVariant: TypeOfName = TypeTable.LibraryTypeOf(LibraryVariant, NoType): Exit Function
            Case KeywordObject: TypeOfName = TypeTable.LibraryTypeOf(LibraryObject, NoType): Exit Function
            Case KeywordCurrency: TypeOfName = TypeTable.LibraryTypeOf(LibraryCurrency, NoType): Exit Function
            Case KeywordDate: TypeOfName = TypeTable.LibraryTypeOf(LibraryDate, NoType): Exit Function
            Case KeywordAny
                If AllowAny Then
                    TypeOfName = TypeTable.AnyType()
                Else
                    ReportAt File, NameNode, CodeExpected, "New or type name"
                End If
                Exit Function
            End Select
        End If
        Name = ProjectNames.TokenBuildName(File, Item.FirstToken)
        NameLookup.LookUp From, Name, SpaceType, Found
        If Found.Symbol <> NoSymbol And Not Found.Ambiguous Then
            TypeOfName = TypeOfSymbol(Found.Symbol)
            Exit Function
        End If
        If Found.Symbol = NoSymbol Then NameLookup.LookUp From, Name, SpaceModule, Found
        If Found.Symbol = NoSymbol Then
            ReportAt File, NameNode, CodeTypeNotDefined, ""
        ElseIf Found.Ambiguous Then
            ReportAt File, NameNode, CodeAmbiguousName, ProjectNames.BuildNameSpelling(Name)
        Else
            TypeOfName = TypeOfSymbol(Found.Symbol)
            If TypeTable.TypeKindOf(TypeOfName) = TypeError Then ReportAt File, NameNode, CodeModuleNotType, ""
        End If
        Exit Function
    End If
    ' Module.Type: the module, then a type of it.
    NameLookup.LookUp From, ProjectNames.TokenBuildName(File, Item.FirstToken), SpaceModule, Found
    Module = Found.Symbol
    Member = NoSymbol
    If Module <> NoSymbol And Item.LastToken = Item.FirstToken + 2 Then
        Member = NameLookup.MemberOf(Module, ProjectNames.TokenBuildName(File, Item.LastToken), SpaceType, From)
    End If
    If Member = NoSymbol Then
        ReportAt File, NameNode, CodeTypeNotDefined, ""
    Else
        TypeOfName = TypeOfSymbol(Member)
    End If
End Function

' The type a type's or a class's symbol names; ErrorType for a module.
Private Function TypeOfSymbol(ByVal Symbol As Long) As Long
    Select Case Symbols.SymbolKindOf(Symbol)
    Case SymbolRecordType
        TypeOfSymbol = TypeTable.SymbolTypeFor(TypeRecord, Symbol)
    Case SymbolEnumType
        TypeOfSymbol = TypeTable.SymbolTypeFor(TypeEnum, Symbol)
    Case SymbolNativeType
        TypeOfSymbol = TypeTable.SymbolTypeFor(TypeNative, Symbol)
    Case SymbolClass, SymbolForm
        TypeOfSymbol = TypeTable.LibraryTypeOf(LibraryObject, TypeTable.SymbolTypeFor(TypeClass, Symbol))
    Case Else
        TypeOfSymbol = TypeTable.ErrorType()
    End Select
End Function

' Child Position of a node of a file, or NoNode.
Private Function ChildAt(ByVal File As Long, Node As SyntaxNode, ByVal Position As Long) As Long
    If Position < Node.ChildCount Then ChildAt = SyntaxTree.ChildOf(File, Node, Position) Else ChildAt = NoNode
End Function

' Reports a fault at a node.
Private Sub ReportAt(ByVal File As Long, ByVal Node As Long, ByVal Code As Long, First As String)
    Diagnostics.AddError Code, File, DeclaredValues.NodeStart(File, Node), DeclaredValues.NodeLength(File, Node), First
End Sub

' Reports a fault at a token.
Private Sub ReportAtToken(ByVal File As Long, ByVal TokenIndex As Long, ByVal Code As Long)
    Dim Token As SourceToken
    If TokenIndex < 0 Then Exit Sub
    SourceScan.GetToken File, TokenIndex, Token
    Diagnostics.AddError Code, File, Token.Start, Token.Length
End Sub

' A token's text.
Private Function TokenText(ByVal File As Long, Token As SourceToken) As String
    If File <> CachedFile Then
        CachedText = SourceLoad.FileText(File)
        CachedFile = File
    End If
    TokenText = Mid$(CachedText, Token.Start + 1, Token.Length)
End Function
