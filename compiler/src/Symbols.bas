Attribute VB_Name = "Symbols"
' The symbols of the build (Target-Design 6.6). P5 (SymbolCollect) makes each
' file's list of symbols, one work item per file: the module, its members,
' and each procedure's parameters, locals and labels, in the order of the
' source. A symbol's Name is then a NameId of the file's table (FileNames) and
' its Owner an index in the same list.
'
' P6 merges the lists in project order into the build's one symbol table
' (MergeSymbols): every Name becomes a NameId of the build's table
' (ProjectNames), every Owner and NextInScope an index of the one table. It
' then fills in the types and details, and builds the scope index the lookup
' of 6.6 reads: per scope (a module, a procedure, a Type, an Enum, a Native
' Type, the project, the library) and per space of names, the symbols of a
' name.
'
' A P5 work item writes only its own file's list; P6 runs on one thread;
' afterwards the table is only read.
'
' Shared source: this module keeps to the profile of Target-Design 5.7.
Option Explicit

' No symbol: the owner of a module.
Public Const NoSymbol As Long = -1

Public Enum SymbolKind
    SymbolModule = 1
    SymbolClass = 2
    SymbolForm = 3
    SymbolProcedure = 4             ' Sub or Function
    SymbolProperty = 5              ' one Property Get, Let or Set
    SymbolOperator = 6
    SymbolConvert = 7
    SymbolVariable = 8
    SymbolParameter = 9
    SymbolConstant = 10             ' Const, and a named literal of a native type
    SymbolEnumType = 11
    SymbolEnumMember = 12
    SymbolRecordType = 13
    SymbolNativeType = 14
    SymbolField = 15                ' a member of a Type or a field of a native type
    SymbolDeclare = 16
    SymbolEvent = 17
    SymbolLabel = 18                ' a line label or line number
    SymbolLibrary = 19
End Enum

' The spaces of names of a scope: VB6 keeps the names of types, of labels and
' of events apart from the others (probe declarations); module names stand in
' their own space at the project's level.
Public Enum NameSpace
    SpaceValue = 0
    SpaceType = 1
    SpaceLabel = 2
    SpaceEvent = 3
    SpaceModule = 4
End Enum

' The scopes that are no symbol: the public names of the project's modules,
' and of the library's.
Public Const ScopeProject As Long = -2
Public Const ScopeLibrary As Long = -3

' A symbol. Flags, by kind: a procedure's, a Property's, an Operator's, a
' Convert's and a Declare's are its syntax node's flags (SyntaxTree); a
' variable's are the keyword of its statement (Dim, Static, Public, Private,
' Global) plus DeclareWithEvents; a parameter's its node's flags; a constant's,
' a type's and a native type's field's the keyword of its visibility, or 0.
Public Type SymbolRecord
    Kind As Integer
    Flags As Integer
    Name As Long                    ' a NameId, or FileNames.NoName
    TypeId As Long                  ' P6: TypeTable's id, 0 when it has none
    Owner As Long                   ' the symbol it is a member of, or NoSymbol
    File As Long
    Node As Long                    ' the declaring node of the file's tree
    NameToken As Long               ' the token that names it, or -1
    Detail As Long                  ' an index in a table of its kind, or -1
    NextInScope As Long             ' the next symbol of the same owner, or NoSymbol
End Type

' One file's symbols.
Public Type SymbolList
    Items() As SymbolRecord
    Count As Long
End Type

Private Lists() As SymbolList
Private ListTotal As Long

' The build's table (P6).
Private Items() As SymbolRecord
Private ItemTotal As Long
Private FileFirst() As Long
Private FileItems() As Long

' The scope index: entries of (scope, name, space, symbol), those of one key
' chained in the order they were added.
Private EntryScope() As Long
Private EntryName() As Long
Private EntrySpace() As Long
Private EntrySymbol() As Long
Private EntryNext() As Long
Private EntryLast() As Long             ' of a key's first entry: its last
Private EntryTotal As Long
Private Slots() As Long                 ' entry + 1, or 0 when free
Private SlotMask As Long

' Makes room for the lists of FileCount files, before P5's job.
Public Sub PrepareSymbols(ByVal FileCount As Long)
    Erase Lists
    ListTotal = FileCount
    If FileCount > 0 Then ReDim Lists(0 To FileCount - 1)
    Erase Items
    ItemTotal = 0
End Sub

' Stores a file's finished list (P5's work item for that file).
Public Sub StoreSymbols(ByVal File As Long, List As SymbolList)
    Lists(File) = List
End Sub

' Merges the files' lists, in file order, into the build's table, after
' ProjectNames.MergeNames. The files' lists are dropped.
Public Sub MergeSymbols()
    Dim File As Long
    Dim Index As Long
    Dim Base As Long
    Dim Total As Long
    Dim Slot As Long
    ReDim FileFirst(0 To ListTotal)
    ReDim FileItems(0 To ListTotal)
    For File = 0 To ListTotal - 1
        Total = Total + Lists(File).Count
    Next
    If Total > 0 Then ReDim Items(0 To Total - 1) Else ReDim Items(0 To 0)
    For File = 0 To ListTotal - 1
        FileFirst(File) = Base
        FileItems(File) = Lists(File).Count
        For Index = 0 To Lists(File).Count - 1
            Items(Base + Index) = Lists(File).Items(Index)
            With Items(Base + Index)
                .Name = ProjectNames.BuildName(File, .Name)
                If .Owner <> NoSymbol Then .Owner = .Owner + Base
                If .NextInScope <> NoSymbol Then .NextInScope = .NextInScope + Base
            End With
        Next
        Base = Base + Lists(File).Count
    Next
    ItemTotal = Total
    Erase Lists
    Slot = 64
    Do While Slot < 8 * Total + 2
        Slot = Slot * 2
    Loop
    SlotMask = Slot - 1
    ReDim Slots(0 To SlotMask)
    ReDim EntryScope(0 To 63)
    ReDim EntryName(0 To 63)
    ReDim EntrySpace(0 To 63)
    ReDim EntrySymbol(0 To 63)
    ReDim EntryNext(0 To 63)
    ReDim EntryLast(0 To 63)
    EntryTotal = 0
End Sub

' The count of symbols of the build.
Public Function SymbolTotal() As Long
    SymbolTotal = ItemTotal
End Function

' The first symbol of a file (its module) and the count of its symbols.
Public Function FileFirstSymbol(ByVal File As Long) As Long
    If File >= 0 And File < ListTotal Then FileFirstSymbol = FileFirst(File)
End Function

Public Function FileSymbolCount(ByVal File As Long) As Long
    If File >= 0 And File < ListTotal Then FileSymbolCount = FileItems(File)
End Function

' Symbol Index of the build.
Public Sub GetSymbol(ByVal Index As Long, Symbol As SymbolRecord)
    Symbol = Items(Index)
End Sub

Public Function SymbolKindOf(ByVal Index As Long) As Long
    SymbolKindOf = Items(Index).Kind
End Function

Public Function SymbolNameOf(ByVal Index As Long) As Long
    SymbolNameOf = Items(Index).Name
End Function

Public Function SymbolFlagsOf(ByVal Index As Long) As Long
    SymbolFlagsOf = Items(Index).Flags
End Function

Public Function SymbolOwnerOf(ByVal Index As Long) As Long
    SymbolOwnerOf = Items(Index).Owner
End Function

Public Function FileOfSymbol(ByVal Index As Long) As Long
    FileOfSymbol = Items(Index).File
End Function

Public Function SymbolTypeOf(ByVal Index As Long) As Long
    SymbolTypeOf = Items(Index).TypeId
End Function

Public Function SymbolDetailOf(ByVal Index As Long) As Long
    SymbolDetailOf = Items(Index).Detail
End Function

' P6 fills in a symbol's type and detail.
Public Sub SetSymbolType(ByVal Index As Long, ByVal TypeId As Long)
    Items(Index).TypeId = TypeId
End Sub

Public Sub SetSymbolDetail(ByVal Index As Long, ByVal Detail As Long)
    Items(Index).Detail = Detail
End Sub

' Adds a symbol to the index under a name in a space of a scope.
Public Sub AddToScope(ByVal Scope As Long, ByVal Name As Long, ByVal Space As Long, ByVal Symbol As Long)
    Dim Slot As Long
    Dim Entry As Long
    Dim Size As Long
    If Name = FileNames.NoName Then Exit Sub
    Slot = KeySlot(Scope, Name, Space, Entry)
    If EntryTotal > UBound(EntryScope) Then
        Size = 2 * EntryTotal
        ReDim Preserve EntryScope(0 To Size - 1)
        ReDim Preserve EntryName(0 To Size - 1)
        ReDim Preserve EntrySpace(0 To Size - 1)
        ReDim Preserve EntrySymbol(0 To Size - 1)
        ReDim Preserve EntryNext(0 To Size - 1)
        ReDim Preserve EntryLast(0 To Size - 1)
    End If
    EntryScope(EntryTotal) = Scope
    EntryName(EntryTotal) = Name
    EntrySpace(EntryTotal) = Space
    EntrySymbol(EntryTotal) = Symbol
    EntryNext(EntryTotal) = -1
    EntryLast(EntryTotal) = EntryTotal
    If Entry < 0 Then
        ' The table has room for twice the entries it can get: 8 per symbol.
        If EntryTotal * 2 >= SlotMask Then Exit Sub
        Slots(Slot) = EntryTotal + 1
    Else
        EntryNext(EntryLast(Entry)) = EntryTotal
        EntryLast(Entry) = EntryTotal
    End If
    EntryTotal = EntryTotal + 1
End Sub

' The first entry of a name in a space of a scope, or -1.
Public Function FindEntry(ByVal Scope As Long, ByVal Name As Long, ByVal Space As Long) As Long
    Dim Entry As Long
    FindEntry = -1
    If Name = FileNames.NoName Or EntryTotal = 0 Then Exit Function
    Call KeySlot(Scope, Name, Space, Entry)
    FindEntry = Entry
End Function

' The symbol of an entry, and the next entry of the same key, or -1.
Public Function EntrySymbolOf(ByVal Entry As Long) As Long
    EntrySymbolOf = EntrySymbol(Entry)
End Function

Public Function NextEntryOf(ByVal Entry As Long) As Long
    NextEntryOf = EntryNext(Entry)
End Function

' The first symbol of a name in a space of a scope, or NoSymbol.
Public Function FindInScope(ByVal Scope As Long, ByVal Name As Long, ByVal Space As Long) As Long
    Dim Entry As Long
    Entry = FindEntry(Scope, Name, Space)
    If Entry < 0 Then FindInScope = NoSymbol Else FindInScope = EntrySymbol(Entry)
End Function

' The slot of a key: the slot that holds its first entry (Entry its index) or
' the free slot where it goes (Entry -1).
Private Function KeySlot(ByVal Scope As Long, ByVal Name As Long, ByVal Space As Long, Entry As Long) As Long
    Dim Slot As Long
    Dim Found As Long
    Slot = ((((Scope + 3) And 1048575) * 1021) Xor ((Name And 1048575) * 3) Xor Space) And SlotMask
    Do
        Found = Slots(Slot) - 1
        If Found < 0 Then
            Entry = -1
            KeySlot = Slot
            Exit Function
        End If
        If EntryScope(Found) = Scope And EntryName(Found) = Name And EntrySpace(Found) = Space Then
            Entry = Found
            KeySlot = Slot
            Exit Function
        End If
        Slot = (Slot + 1) And SlotMask
    Loop
End Function
