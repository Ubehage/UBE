Attribute VB_Name = "NameLookup"
' The lookup of names (Target-Design 6.6), on the scope index P6 builds
' (Symbols): the first level that has the name wins.
'
' 1. the procedure: its parameters, locals, constants and labels;
' 2. the module (inside a native type's block, the block first);
' 3. the project: the public members of its modules (the library's own modules
'    for a file of the library);
' 4. the standard library;
' 5. the names the compiler supplies (not built yet).
'
' Two public names of one spelling in two modules are ambiguous when used
' unqualified (VB6: "Ambiguous name detected").
'
' The index is complete after P6's BuildScopes and only read afterwards, so any
' thread may look names up.
'
' Shared source: this module keeps to the profile of Target-Design 5.7.
Option Explicit

' What a lookup found.
Public Type LookupResult
    Symbol As Long                  ' the symbol, or NoSymbol
    Ambiguous As Boolean            ' two modules have the name at the level found
    Level As Long                   ' 1 to 4, the level of 6.6
End Type

' Adds every symbol of the build to the index: to its owner's scope; an enum
' member also to the module of its enum; and the public members of the
' modules to the project's or the library's scope.
Public Sub BuildScopes()
    Dim Index As Long
    Dim Symbol As SymbolRecord
    Dim Level As Long
    Dim Owner As SymbolRecord
    For Index = 0 To Symbols.SymbolTotal() - 1
        Symbols.GetSymbol Index, Symbol
        If SourceLoad.FileInLibrary(Symbol.File) Then Level = ScopeLibrary Else Level = ScopeProject
        Select Case Symbol.Kind
        Case SymbolModule, SymbolClass, SymbolForm
            Symbols.AddToScope Level, Symbol.Name, SpaceModule, Index
        Case Else
            If Symbol.Owner <> NoSymbol Then Symbols.AddToScope Symbol.Owner, Symbol.Name, SpaceOf(Symbol.Kind), Index
            If Symbol.Kind = SymbolEnumMember Then
                Symbols.GetSymbol Symbol.Owner, Owner
                If Owner.Owner <> NoSymbol Then Symbols.AddToScope Owner.Owner, Symbol.Name, SpaceValue, Index
                If IsPublicMember(Symbol.Owner) Then Symbols.AddToScope Level, Symbol.Name, SpaceValue, Index
            ElseIf IsPublicMember(Index) Then
                Symbols.AddToScope Level, Symbol.Name, SpaceOf(Symbol.Kind), Index
            End If
        End Select
    Next
End Sub

' The space of names a kind of symbol stands in.
Public Function SpaceOf(ByVal Kind As Long) As Long
    Select Case Kind
    Case SymbolRecordType, SymbolEnumType, SymbolNativeType
        SpaceOf = SpaceType
    Case SymbolLabel
        SpaceOf = SpaceLabel
    Case SymbolEvent
        SpaceOf = SpaceEvent
    Case SymbolModule, SymbolClass, SymbolForm
        SpaceOf = SpaceModule
    Case Else
        SpaceOf = SpaceValue
    End Select
End Function

' Tells whether a member of a module is seen by the whole project: a public
' member of a standard module, and a public Enum of any module. Procedures,
' Declares and the names of types are public unless Private; variables and
' constants only when Public or Global (VB6).
Public Function IsPublicMember(ByVal Index As Long) As Boolean
    Dim Symbol As SymbolRecord
    Dim Owner As Long
    Symbols.GetSymbol Index, Symbol
    Owner = Symbol.Owner
    If Owner = NoSymbol Then Exit Function
    Select Case Symbols.SymbolKindOf(Owner)
    Case SymbolModule
    Case SymbolClass, SymbolForm
        If Symbol.Kind <> SymbolEnumType Then Exit Function
    Case Else
        Exit Function
    End Select
    Select Case Symbol.Kind
    Case SymbolProcedure, SymbolProperty, SymbolDeclare, SymbolOperator, SymbolConvert
        Select Case (Symbol.Flags \ VisibilityUnit) And 15
        Case VisibilityPrivate
        Case Else
            IsPublicMember = True
        End Select
    Case SymbolVariable, SymbolConstant
        Select Case Symbol.Flags And (DeclareWithEvents - 1)
        Case KeywordPublic, KeywordGlobal
            IsPublicMember = True
        End Select
    Case SymbolRecordType, SymbolEnumType, SymbolNativeType
        IsPublicMember = (Symbol.Flags <> KeywordPrivate)
    End Select
End Function

' The module (or class) symbol a symbol belongs to.
Public Function ModuleOf(ByVal Index As Long) As Long
    Dim Symbol As SymbolRecord
    Symbols.GetSymbol Index, Symbol
    ModuleOf = Symbols.FileFirstSymbol(Symbol.File)
End Function

' The procedure (Sub, Function, Property, Operator, Convert, Declare, Event) a
' symbol belongs to, or NoSymbol for a symbol at module level.
Public Function ProcedureOf(ByVal Index As Long) As Long
    Dim Owner As Long
    ProcedureOf = NoSymbol
    Owner = Symbols.SymbolOwnerOf(Index)
    Do While Owner <> NoSymbol
        Select Case Symbols.SymbolKindOf(Owner)
        Case SymbolProcedure, SymbolProperty, SymbolOperator, SymbolConvert, SymbolDeclare, SymbolEvent
            ProcedureOf = Owner
            Exit Function
        End Select
        Owner = Symbols.SymbolOwnerOf(Owner)
    Loop
End Function

' The native type block a symbol stands in, or NoSymbol.
Public Function BlockOf(ByVal Index As Long) As Long
    Dim Owner As Long
    BlockOf = NoSymbol
    Owner = Symbols.SymbolOwnerOf(Index)
    Do While Owner <> NoSymbol
        If Symbols.SymbolKindOf(Owner) = SymbolNativeType Then
            BlockOf = Owner
            Exit Function
        End If
        Owner = Symbols.SymbolOwnerOf(Owner)
    Loop
End Function

' Looks a name up in a space, as seen from symbol From (a declaration whose
' type or value is being worked out, or a statement's procedure). A local of a
' procedure declared after From is not seen yet (VB6 works a procedure's
' constants out in order; probe constants).
Public Sub LookUp(ByVal From As Long, ByVal Name As Long, ByVal Space As Long, Result As LookupResult)
    Dim Procedure As Long
    Dim Block As Long
    Dim Entry As Long
    Dim Found As Long
    Result.Symbol = NoSymbol
    Result.Ambiguous = False
    Result.Level = 0
    If Name = FileNames.NoName Then Exit Sub
    Procedure = ProcedureOf(From)
    If Procedure = NoSymbol Then
        Select Case Symbols.SymbolKindOf(From)
        Case SymbolProcedure, SymbolProperty, SymbolOperator, SymbolConvert, SymbolDeclare, SymbolEvent
            Procedure = From
        End Select
    End If
    If Procedure <> NoSymbol Then
        Entry = Symbols.FindEntry(Procedure, Name, Space)
        Do While Entry >= 0
            Found = Symbols.EntrySymbolOf(Entry)
            If Found < From Or Procedure = From Then
                Result.Symbol = Found
                Result.Level = 1
                Exit Sub
            End If
            Entry = Symbols.NextEntryOf(Entry)
        Loop
    End If
    Block = BlockOf(From)
    If Block = NoSymbol And Symbols.SymbolKindOf(From) = SymbolNativeType Then Block = From
    If Block <> NoSymbol Then
        Found = Symbols.FindInScope(Block, Name, Space)
        If Found <> NoSymbol Then
            Result.Symbol = Found
            Result.Level = 2
            Exit Sub
        End If
    End If
    Found = Symbols.FindInScope(ModuleOf(From), Name, Space)
    If Found <> NoSymbol Then
        Result.Symbol = Found
        Result.Level = 2
        Exit Sub
    End If
    If SourceLoad.FileInLibrary(Symbols.FileOfSymbol(From)) Then
        LookUpShared ScopeLibrary, Name, Space, Result
        If Result.Symbol <> NoSymbol Then Result.Level = 3
    Else
        LookUpShared ScopeProject, Name, Space, Result
        If Result.Symbol <> NoSymbol Then
            Result.Level = 3
            Exit Sub
        End If
        LookUpShared ScopeLibrary, Name, Space, Result
        If Result.Symbol <> NoSymbol Then Result.Level = 4
    End If
End Sub

' A public member of a module (or a member of an Enum) by its name, seen from
' symbol From: a member of From's own module whatever its visibility.
Public Function MemberOf(ByVal Container As Long, ByVal Name As Long, ByVal Space As Long, ByVal From As Long) As Long
    Dim Found As Long
    MemberOf = NoSymbol
    Found = Symbols.FindInScope(Container, Name, Space)
    If Found = NoSymbol Then Exit Function
    Select Case Symbols.SymbolKindOf(Container)
    Case SymbolModule, SymbolClass, SymbolForm
        If Container <> ModuleOf(From) And Not IsPublicMember(Found) Then Exit Function
    End Select
    MemberOf = Found
End Function

' A name at the project's or the library's level: ambiguous when the entries of
' the name are members of more than one module.
Private Sub LookUpShared(ByVal Scope As Long, ByVal Name As Long, ByVal Space As Long, Result As LookupResult)
    Dim Entry As Long
    Dim First As Long
    Entry = Symbols.FindEntry(Scope, Name, Space)
    If Entry < 0 Then Exit Sub
    First = Symbols.EntrySymbolOf(Entry)
    Result.Symbol = First
    Entry = Symbols.NextEntryOf(Entry)
    Do While Entry >= 0
        If ModuleOf(Symbols.EntrySymbolOf(Entry)) <> ModuleOf(First) Then
            Result.Ambiguous = True
            Exit Sub
        End If
        Entry = Symbols.NextEntryOf(Entry)
    Loop
End Sub
