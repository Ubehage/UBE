Attribute VB_Name = "Symbols"
' The declared names of a build: modules, module variables, procedures,
' Declares, parameters and local variables, with their types, and how a name
' is found from a place in the program (definition 3.10: the nearest wins).
Option Explicit

' Data types of step 1.
Public Const TypeNone As Long = 0&
Public Const TypeByte As Long = 1&
Public Const TypeInteger As Long = 2&
Public Const TypeLong As Long = 3&
Public Const TypeLongLong As Long = 4&
Public Const TypeLongPtr As Long = 5&
Public Const TypeBoolean As Long = 6&

' Kinds of symbols.
Public Const SymbolModule As Long = 1&
Public Const SymbolVariable As Long = 2&
Public Const SymbolProcedure As Long = 3&
Public Const SymbolDeclare As Long = 4&
Public Const SymbolParameter As Long = 5&
Public Const SymbolLocal As Long = 6&

Public Type SymbolRecord
    Kind As Long
    Lower As String          ' the name in lower case
    Spelling As String       ' the name as declared
    Module As Long           ' the module symbol it belongs to (itself for a module)
    Project As Long          ' SourceFiles.ProjectProgram or ProjectLibrary
    Visibility As Long       ' SyntaxTree.VisibilityPrivate or VisibilityPublic
    DataType As Long         ' a variable's type, a function's result type
    Node As Long             ' its declaring node
    Token As Long            ' its name token
    Passing As Long          ' a parameter: SyntaxTree.PassByVal or PassByRef
    FirstParameter As Long   ' a procedure: its first parameter symbol
    NextParameter As Long
    ParameterCount As Long
    IsFunction As Boolean
    Address As String        ' LLVM text of its address (variables, parameters)
    Used As Boolean          ' a Declare that a program calls
    HashNext As Long
End Type

Private Items() As SymbolRecord
Private Total As Long
Private Const BucketCount As Long = 4096&
Private Buckets(0& To 4095&) As Long

' Codes of the messages given here.
Private Const CodeDuplicate As Long = 2001&
Private Const CodeAmbiguous As Long = 2002&
Private Const CodeTypeUnknown As Long = 3001&
Private Const CodeSuffix As Long = 3002&
Private Const CodeNotSupported As Long = 9001&

Public Sub ClearSymbols()
    Dim Index As Long
    ReDim Items(0& To 255&)
    Total = 1&
    For Index = 0& To BucketCount - 1&
        Buckets(Index) = 0&
    Next
End Sub

Public Function SymbolCount() As Long
    SymbolCount = Total
End Function

Private Function HashOf(Lower As String) As Long
    Dim Index As Long
    Dim Hash As Long
    For Index = 1& To Len(Lower)
        Hash = (Hash * 31& + AscW(Mid$(Lower, Index, 1&))) Mod 1048573&
    Next
    HashOf = Hash And (BucketCount - 1&)
End Function

' Adds a symbol. Module-level symbols (modules, variables, procedures,
' Declares) are entered in the name table; parameters and locals are found
' through their procedure.
Public Function AddSymbol(ByVal Kind As Long, ByVal Token As Long, Spelling As String, ByVal Module As Long, ByVal Project As Long) As Long
    Dim Bucket As Long
    If Total > UBound(Items) Then ReDim Preserve Items(0& To Total * 2&)
    Items(Total).Kind = Kind
    Items(Total).Spelling = Spelling
    Items(Total).Lower = TextTools.AsciiLower(Spelling)
    Items(Total).Module = Module
    Items(Total).Project = Project
    Items(Total).Token = Token
    Items(Total).Visibility = SyntaxTree.VisibilityPrivate
    If Kind = SymbolModule Then Items(Total).Module = Total
    If Kind <> SymbolParameter And Kind <> SymbolLocal Then
        Bucket = HashOf(Items(Total).Lower)
        Items(Total).HashNext = Buckets(Bucket)
        Buckets(Bucket) = Total
    End If
    AddSymbol = Total
    Total = Total + 1&
End Function

' ---- reading and changing a symbol ----

Public Function KindOf(ByVal Symbol As Long) As Long
    KindOf = Items(Symbol).Kind
End Function

Public Function LowerOf(ByVal Symbol As Long) As String
    LowerOf = Items(Symbol).Lower
End Function

Public Function SpellingOf(ByVal Symbol As Long) As String
    SpellingOf = Items(Symbol).Spelling
End Function

Public Function ModuleOf(ByVal Symbol As Long) As Long
    ModuleOf = Items(Symbol).Module
End Function

Public Function ProjectOf(ByVal Symbol As Long) As Long
    ProjectOf = Items(Symbol).Project
End Function

Public Function VisibilityOf(ByVal Symbol As Long) As Long
    VisibilityOf = Items(Symbol).Visibility
End Function

Public Sub SetVisibility(ByVal Symbol As Long, ByVal Visibility As Long)
    Items(Symbol).Visibility = Visibility
End Sub

Public Function DataTypeOf(ByVal Symbol As Long) As Long
    DataTypeOf = Items(Symbol).DataType
End Function

Public Sub SetDataType(ByVal Symbol As Long, ByVal DataType As Long)
    Items(Symbol).DataType = DataType
End Sub

Public Function NodeOf(ByVal Symbol As Long) As Long
    NodeOf = Items(Symbol).Node
End Function

Public Sub SetNode(ByVal Symbol As Long, ByVal Node As Long)
    Items(Symbol).Node = Node
End Sub

Public Function TokenOf(ByVal Symbol As Long) As Long
    TokenOf = Items(Symbol).Token
End Function

Public Function PassingOf(ByVal Symbol As Long) As Long
    PassingOf = Items(Symbol).Passing
End Function

Public Sub SetPassing(ByVal Symbol As Long, ByVal Passing As Long)
    Items(Symbol).Passing = Passing
End Sub

Public Function FirstParameterOf(ByVal Symbol As Long) As Long
    FirstParameterOf = Items(Symbol).FirstParameter
End Function

Public Function NextParameterOf(ByVal Symbol As Long) As Long
    NextParameterOf = Items(Symbol).NextParameter
End Function

Public Function ParameterCountOf(ByVal Symbol As Long) As Long
    ParameterCountOf = Items(Symbol).ParameterCount
End Function

' Appends a parameter to a procedure's list.
Public Sub AppendParameter(ByVal Procedure As Long, ByVal Parameter As Long)
    Dim Last As Long
    If Items(Procedure).FirstParameter = 0& Then
        Items(Procedure).FirstParameter = Parameter
    Else
        Last = Items(Procedure).FirstParameter
        Do While Items(Last).NextParameter <> 0&
            Last = Items(Last).NextParameter
        Loop
        Items(Last).NextParameter = Parameter
    End If
    Items(Procedure).ParameterCount = Items(Procedure).ParameterCount + 1&
End Sub

Public Function IsFunctionSymbol(ByVal Symbol As Long) As Boolean
    IsFunctionSymbol = Items(Symbol).IsFunction
End Function

Public Sub SetIsFunction(ByVal Symbol As Long, ByVal Value As Boolean)
    Items(Symbol).IsFunction = Value
End Sub

Public Function AddressText(ByVal Symbol As Long) As String
    AddressText = Items(Symbol).Address
End Function

Public Sub SetAddress(ByVal Symbol As Long, Address As String)
    Items(Symbol).Address = Address
End Sub

Public Function IsUsed(ByVal Symbol As Long) As Boolean
    IsUsed = Items(Symbol).Used
End Function

Public Sub MarkUsed(ByVal Symbol As Long)
    Items(Symbol).Used = True
End Sub

' ---- finding names ----

' The module-level symbol named Lower that is declared in Module, or 0.
Public Function FindInModule(Lower As String, ByVal Module As Long) As Long
    Dim Symbol As Long
    Symbol = Buckets(HashOf(Lower))
    Do While Symbol <> 0&
        If Items(Symbol).Kind <> SymbolModule And Items(Symbol).Module = Module Then
            If Items(Symbol).Lower = Lower Then
                FindInModule = Symbol
                Exit Function
            End If
        End If
        Symbol = Items(Symbol).HashNext
    Loop
    FindInModule = 0&
End Function

' The module named Lower in Project, or 0.
Public Function FindModule(Lower As String, ByVal Project As Long) As Long
    Dim Symbol As Long
    Symbol = Buckets(HashOf(Lower))
    Do While Symbol <> 0&
        If Items(Symbol).Kind = SymbolModule And Items(Symbol).Project = Project Then
            If Items(Symbol).Lower = Lower Then
                FindModule = Symbol
                Exit Function
            End If
        End If
        Symbol = Items(Symbol).HashNext
    Loop
    FindModule = 0&
End Function

' The public module-level symbol named Lower in Project's other modules: 0
' when there is none, -1 when there are several (reported at Token).
Private Function FindPublic(Lower As String, ByVal Project As Long, ByVal Except As Long, ByVal Token As Long) As Long
    Dim Symbol As Long
    Dim Found As Long
    Symbol = Buckets(HashOf(Lower))
    Do While Symbol <> 0&
        If Items(Symbol).Kind <> SymbolModule And Items(Symbol).Project = Project And Items(Symbol).Module <> Except Then
            If Items(Symbol).Visibility = SyntaxTree.VisibilityPublic And Items(Symbol).Lower = Lower Then
                If Found <> 0& Then
                    Diagnostics.ReportToken Token, CodeAmbiguous, "Ambiguous name detected: " & Tokens.TokenNameText(Token)
                    FindPublic = -1&
                    Exit Function
                End If
                Found = Symbol
            End If
        End If
        Symbol = Items(Symbol).HashNext
    Loop
    FindPublic = Found
End Function

' A name used at module level of Module, found as VB6 finds it: the module's
' own names, then the public names of its project's other modules, then its
' project's module names, then (for the program) the library's public names
' and module names. 0 when not found, -1 after an ambiguity was reported.
Public Function FindName(Lower As String, ByVal Module As Long, ByVal Token As Long) As Long
    Dim Found As Long
    Dim Project As Long
    Found = FindInModule(Lower, Module)
    If Found <> 0& Then
        FindName = Found
        Exit Function
    End If
    Project = Items(Module).Project
    Found = FindPublic(Lower, Project, Module, Token)
    If Found = 0& Then Found = FindModule(Lower, Project)
    If Found = 0& And Project = SourceFiles.ProjectProgram Then
        Found = FindPublic(Lower, SourceFiles.ProjectLibrary, 0&, Token)
        If Found = 0& Then Found = FindModule(Lower, SourceFiles.ProjectLibrary)
    End If
    FindName = Found
End Function

' A name after "Module.": the member of that module that the place in
' FromModule may see, or 0.
Public Function FindMember(Lower As String, ByVal Module As Long, ByVal FromModule As Long) As Long
    Dim Found As Long
    Found = FindInModule(Lower, Module)
    If Found <> 0& And Module <> FromModule Then
        If Items(Found).Visibility <> SyntaxTree.VisibilityPublic Then Found = 0&
    End If
    FindMember = Found
End Function

' ---- types ----

' The type a type-name token stands for, or TypeNone after reporting why not.
Public Function TypeFromToken(ByVal Token As Long) As Long
    Dim Lower As String
    TypeFromToken = TypeNone
    If Tokens.TokenKind(Token) = Tokens.TokenKeyword Then
        Select Case Tokens.TokenValue(Token)
        Case Keywords.KeywordByte: TypeFromToken = TypeByte
        Case Keywords.KeywordInteger: TypeFromToken = TypeInteger
        Case Keywords.KeywordLong: TypeFromToken = TypeLong
        Case Keywords.KeywordBoolean: TypeFromToken = TypeBoolean
        Case Keywords.KeywordString, Keywords.KeywordSingle, Keywords.KeywordDouble, Keywords.KeywordCurrency, Keywords.KeywordDate, Keywords.KeywordVariant, Keywords.KeywordObject
            Diagnostics.ReportToken Token, CodeNotSupported, "The type " & Tokens.TokenSpelling(Token) & " is not supported yet"
        Case Else
            Diagnostics.ReportToken Token, CodeTypeUnknown, "Expected: type name"
        End Select
        Exit Function
    End If
    Lower = TextTools.AsciiLower(Tokens.TokenNameText(Token))
    If Lower = "longlong" Then
        TypeFromToken = TypeLongLong
    ElseIf Lower = "longptr" Then
        TypeFromToken = TypeLongPtr
    ElseIf Lower = "any" Then
        Diagnostics.ReportToken Token, CodeNotSupported, "As Any is not supported yet"
    Else
        Diagnostics.ReportToken Token, CodeTypeUnknown, "User-defined type not defined"
    End If
End Function

' The type a type character stands for: TypeNone for none, -1 for one that
' is not supported yet.
Public Function TypeFromSuffix(ByVal Suffix As Long) As Long
    Select Case Suffix
    Case Tokens.SuffixNone: TypeFromSuffix = TypeNone
    Case Tokens.SuffixInteger: TypeFromSuffix = TypeInteger
    Case Tokens.SuffixLong: TypeFromSuffix = TypeLong
    Case Tokens.SuffixLongLong: TypeFromSuffix = TypeLongLong
    Case Else: TypeFromSuffix = -1&
    End Select
End Function

' The type of a declared name: from "As" (TypeToken) or from the name's type
' character. TypeNone after an error was reported.
Public Function DeclaredType(ByVal NameToken As Long, ByVal TypeToken As Long) As Long
    Dim FromSuffix As Long
    Dim FromAs As Long
    DeclaredType = TypeNone
    FromSuffix = TypeFromSuffix(Tokens.TokenSuffix(NameToken))
    If FromSuffix = -1& Then
        Diagnostics.ReportToken NameToken, CodeNotSupported, "This type character is not supported yet"
        Exit Function
    End If
    If TypeToken <> 0& Then
        FromAs = TypeFromToken(TypeToken)
        If FromAs = TypeNone Then Exit Function
        If FromSuffix <> TypeNone And FromSuffix <> FromAs Then
            Diagnostics.ReportToken NameToken, CodeSuffix, "Type-declaration character does not match declared data type"
            Exit Function
        End If
        DeclaredType = FromAs
    ElseIf FromSuffix <> TypeNone Then
        DeclaredType = FromSuffix
    Else
        Diagnostics.ReportToken NameToken, CodeNotSupported, "Variant is not supported yet; give the type with As"
    End If
End Function

' True when a name used with a type character agrees with its declared type.
Public Function SuffixAgrees(ByVal Token As Long, ByVal DataType As Long) As Boolean
    Dim FromSuffix As Long
    FromSuffix = TypeFromSuffix(Tokens.TokenSuffix(Token))
    SuffixAgrees = True
    If FromSuffix = TypeNone Then Exit Function
    If FromSuffix <> DataType Then
        Diagnostics.ReportToken Token, CodeSuffix, "Type-declaration character does not match declared data type"
        SuffixAgrees = False
    End If
End Function

' Reports a name declared twice in one scope.
Public Sub ReportDuplicate(ByVal Token As Long)
    Diagnostics.ReportToken Token, CodeDuplicate, "Duplicate declaration in current scope"
End Sub

' ---- collecting declarations ----

' Enters the module-level declarations of one parsed file, as module
' ModuleSymbol (made by the caller from the file's VB_Name).
Public Sub CollectModule(ByVal ModuleSymbol As Long, ByVal ModuleNode As Long)
    Dim Member As Long
    Dim Declarator As Long
    Dim Symbol As Long
    Dim Project As Long
    Project = Items(ModuleSymbol).Project
    Member = SyntaxTree.ChildA(ModuleNode)
    Do While Member <> 0&
        Select Case SyntaxTree.KindOf(Member)
        Case SyntaxTree.NodeVariables
            Declarator = SyntaxTree.ChildA(Member)
            Do While Declarator <> 0&
                Symbol = NewModuleSymbol(SymbolVariable, SyntaxTree.TokenOf(Declarator), ModuleSymbol, Project)
                If Symbol <> 0& Then
                    Items(Symbol).Node = Declarator
                    Items(Symbol).Visibility = SyntaxTree.ValueOf(Member)
                    Items(Symbol).DataType = DeclaredType(SyntaxTree.TokenOf(Declarator), SyntaxTree.ChildC(Declarator))
                End If
                Declarator = SyntaxTree.NextOf(Declarator)
            Loop
        Case SyntaxTree.NodeProcedure, SyntaxTree.NodeDeclare
            If SyntaxTree.KindOf(Member) = SyntaxTree.NodeProcedure Then
                Symbol = NewModuleSymbol(SymbolProcedure, SyntaxTree.TokenOf(Member), ModuleSymbol, Project)
            Else
                Symbol = NewModuleSymbol(SymbolDeclare, SyntaxTree.TokenOf(Member), ModuleSymbol, Project)
            End If
            If Symbol <> 0& Then CollectProcedure Symbol, Member
        End Select
        Member = SyntaxTree.NextOf(Member)
    Loop
End Sub

Private Function NewModuleSymbol(ByVal Kind As Long, ByVal Token As Long, ByVal Module As Long, ByVal Project As Long) As Long
    Dim Spelling As String
    Spelling = Tokens.TokenNameText(Token)
    If FindInModule(TextTools.AsciiLower(Spelling), Module) <> 0& Then
        ReportDuplicate Token
        NewModuleSymbol = 0&
        Exit Function
    End If
    NewModuleSymbol = AddSymbol(Kind, Token, Spelling, Module, Project)
End Function

Private Sub CollectProcedure(ByVal Symbol As Long, ByVal Node As Long)
    Dim ParameterNode As Long
    Dim Parameter As Long
    Dim Other As Long
    Dim Lower As String
    Items(Symbol).Node = Node
    If SyntaxTree.FlagsOf(Node) = SyntaxTree.VisibilityPrivate Then
        Items(Symbol).Visibility = SyntaxTree.VisibilityPrivate
    Else
        Items(Symbol).Visibility = SyntaxTree.VisibilityPublic
    End If
    If SyntaxTree.ValueOf(Node) = SyntaxTree.ProcedureFunction Then
        Items(Symbol).IsFunction = True
        Items(Symbol).DataType = DeclaredType(SyntaxTree.TokenOf(Node), SyntaxTree.ChildC(Node))
    ElseIf Tokens.TokenSuffix(SyntaxTree.TokenOf(Node)) <> Tokens.SuffixNone Then
        Diagnostics.ReportToken SyntaxTree.TokenOf(Node), CodeSuffix, "Type-declaration character does not match declared data type"
    End If
    ParameterNode = SyntaxTree.ChildA(Node)
    Do While ParameterNode <> 0&
        Lower = TextTools.AsciiLower(Tokens.TokenNameText(SyntaxTree.TokenOf(ParameterNode)))
        Other = Items(Symbol).FirstParameter
        Do While Other <> 0&
            If Items(Other).Lower = Lower Then Exit Do
            Other = Items(Other).NextParameter
        Loop
        If Other <> 0& Then
            ReportDuplicate SyntaxTree.TokenOf(ParameterNode)
        Else
            Parameter = AddSymbol(SymbolParameter, SyntaxTree.TokenOf(ParameterNode), Tokens.TokenNameText(SyntaxTree.TokenOf(ParameterNode)), Items(Symbol).Module, Items(Symbol).Project)
            Items(Parameter).Node = ParameterNode
            Items(Parameter).DataType = DeclaredType(SyntaxTree.TokenOf(ParameterNode), SyntaxTree.ChildC(ParameterNode))
            If SyntaxTree.ValueOf(ParameterNode) = SyntaxTree.PassByVal Then
                Items(Parameter).Passing = SyntaxTree.PassByVal
            Else
                Items(Parameter).Passing = SyntaxTree.PassByRef
            End If
            AppendParameter Symbol, Parameter
        End If
        ParameterNode = SyntaxTree.NextOf(ParameterNode)
    Loop
End Sub
