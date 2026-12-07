Attribute VB_Name = "Symbols"
' The symbols of the build (Target-Design 6.6). P5 (SymbolCollect) makes each
' file's list of symbols, one work item per file: the module, its members,
' and each procedure's parameters, locals and labels, in the order of the
' source. A symbol's Name is then a NameId of the file's table (FileNames) and
' its Owner an index in the same list. P6 merges the lists in project order
' into the build's one symbol table and fills in the types.
'
' A work item writes only its own file's list; afterwards the lists are only
' read.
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

' A symbol. Flags, by kind: a procedure's, a Property's, an Operator's, a
' Convert's and a Declare's are its syntax node's flags (SyntaxTree); a
' variable's are the keyword of its statement (Dim, Static, Public, Private,
' Global) plus DeclareWithEvents; a parameter's its node's flags; a constant's,
' a type's and a native type's field's the keyword of its visibility, or 0.
Public Type SymbolRecord
    Kind As Integer
    Flags As Integer
    Name As Long                    ' a NameId, or FileNames.NoName
    TypeId As Long                  ' P6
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

' Makes room for the lists of FileCount files, before P5's job.
Public Sub PrepareSymbols(ByVal FileCount As Long)
    Erase Lists
    ListTotal = FileCount
    If FileCount > 0 Then ReDim Lists(0 To FileCount - 1)
End Sub

' Stores a file's finished list (P5's work item for that file).
Public Sub StoreSymbols(ByVal File As Long, List As SymbolList)
    Lists(File) = List
End Sub

' The count of symbols of a file.
Public Function SymbolCount(ByVal File As Long) As Long
    If File >= 0 And File < ListTotal Then SymbolCount = Lists(File).Count
End Function

' Symbol Index of a file.
Public Sub GetSymbol(ByVal File As Long, ByVal Index As Long, Symbol As SymbolRecord)
    Symbol = Lists(File).Items(Index)
End Sub
