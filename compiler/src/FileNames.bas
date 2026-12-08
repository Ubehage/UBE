Attribute VB_Name = "FileNames"
' The file-local name tables (Target-Design 6.2, 6.5), made in P5 (Collect),
' one work item per file: every Word token of a file gets the number of its
' name in the file's table, its NameId. Names are compared without regard to
' case (FoldName), without a type suffix (a$ is a) and without brackets ([a]
' is a). P6 merges the tables in project order into the build's one table.
'
' A work item builds its file's table in a variable of its own (BuildNames,
' AddName) and stores it once (StoreNames); afterwards the tables are only
' read.
'
' Shared source: this module keeps to the profile of Target-Design 5.7.
Option Explicit

' No name: a token that is not a word.
Public Const NoName As Long = -1

' One file's names.
Public Type NameTable
    TokenNames() As Long            ' per token: its NameId, or NoName
    Keys() As String                ' per name: its folded spelling
    Hashes() As Long                ' per name: the hash of its key
    Spellings() As String           ' per name: its spelling as first written
    NameCount As Long
    Slots() As Long                 ' the hash index: NameId + 1, or 0 when free
    SlotMask As Long                ' the count of slots less 1 (a power of 2 less 1)
End Type

Private Tables() As NameTable
Private TableTotal As Long

' Makes room for the tables of FileCount files, before P5's job.
Public Sub PrepareNames(ByVal FileCount As Long)
    Erase Tables
    TableTotal = FileCount
    If FileCount > 0 Then ReDim Tables(0 To FileCount - 1)
End Sub

' Stores a file's finished table (P5's work item for that file).
Public Sub StoreNames(ByVal File As Long, Table As NameTable)
    Tables(File) = Table
End Sub

' Adds a name that is not a word token (a module's VB_Name, a line number used
' as a label) and returns its NameId. The table has room for twice as many
' names as the file has tokens, so it never fills.
Public Function AddName(Table As NameTable, Spelling As String) As Long
    AddName = Intern(Table, Spelling)
End Function

' Makes the name table of a file from its tokens and text.
Public Sub BuildNames(Table As NameTable, Tokens() As SourceToken, ByVal TokenCount As Long, Text As String)
    Dim Index As Long
    Dim Spelling As String
    Dim Slots As Long
    Slots = 64
    Do While Slots < 2 * TokenCount + 2
        Slots = Slots * 2
    Loop
    Table.NameCount = 0
    Table.SlotMask = Slots - 1
    ReDim Table.Slots(0 To Table.SlotMask)
    ReDim Table.Keys(0 To 63)
    ReDim Table.Hashes(0 To 63)
    ReDim Table.Spellings(0 To 63)
    If TokenCount > 0 Then
        ReDim Table.TokenNames(0 To TokenCount - 1)
    Else
        ReDim Table.TokenNames(0 To 0)
    End If
    For Index = 0 To TokenCount - 1
        If Tokens(Index).Kind = TokenWord Then
            Spelling = WordName(Tokens(Index), Text)
            Table.TokenNames(Index) = Intern(Table, Spelling)
        Else
            Table.TokenNames(Index) = NoName
        End If
    Next
End Sub

' The NameId of token Index of a file, or NoName.
Public Function TokenName(ByVal File As Long, ByVal Index As Long) As Long
    TokenName = Tables(File).TokenNames(Index)
End Function

' The count of names of a file.
Public Function NameCount(ByVal File As Long) As Long
    If File >= 0 And File < TableTotal Then NameCount = Tables(File).NameCount
End Function

' A name of a file as first written, without suffix or brackets.
Public Function NameSpelling(ByVal File As Long, ByVal Name As Long) As String
    NameSpelling = Tables(File).Spellings(Name)
End Function

' A name of a file in its folded form (FoldName), and its hash: what P6 merges.
Public Function NameKey(ByVal File As Long, ByVal Name As Long) As String
    NameKey = Tables(File).Keys(Name)
End Function

Public Function NameHash(ByVal File As Long, ByVal Name As Long) As Long
    NameHash = Tables(File).Hashes(Name)
End Function

' A spelling's folded form (FoldName) and, in Hash, its hash as the tables keep it.
Public Function KeyOf(Spelling As String, Hash As Long) As String
    KeyOf = FoldedKey(Spelling, Hash)
End Function

' The NameId of a spelling in a file's table, or NoName when the file has no
' such name.
Public Function FindName(ByVal File As Long, Spelling As String) As Long
    Dim Key As String
    Dim Slot As Long
    Dim Entry As Long
    Dim Hash As Long
    Key = FoldedKey(Spelling, Hash)
    Slot = Hash And Tables(File).SlotMask
    Do
        Entry = Tables(File).Slots(Slot)
        If Entry = 0 Then
            FindName = NoName
            Exit Function
        End If
        If StrComp(Tables(File).Keys(Entry - 1), Key, vbBinaryCompare) = 0 Then
            FindName = Entry - 1
            Exit Function
        End If
        Slot = (Slot + 1) And Tables(File).SlotMask
    Loop
End Function

' A word token's name: its text without a type suffix and without brackets.
Public Function WordName(Token As SourceToken, Text As String) As String
    Dim Length As Long
    Dim First As Long
    First = Token.Start + 1
    Length = Token.Length
    Select Case (Token.Flags \ SuffixUnit) And 7
    Case SuffixNone
    Case SuffixLongLong
        Length = Length - 2
    Case Else
        Length = Length - 1
    End Select
    If (Token.Flags And FlagBracketed) <> 0 Then
        First = First + 1
        Length = Length - 2
    End If
    If Length > 0 Then WordName = Mid$(Text, First, Length)
End Function

' A name with its letters made one case, so that two spellings of one name
' give the same text. A to Z become a to z; letters outside ASCII follow
' FoldCode. The rule never depends on the machine's language.
Public Function FoldName(Spelling As String) As String
    Dim Hash As Long
    FoldName = FoldedKey(Spelling, Hash)
End Function

' A name's folded text (FoldName) and, in the same walk over its characters,
' the hash of that text in Hash, from 0 to 2^20 - 1. Each step of the hash
' stays far inside the Long range.
Private Function FoldedKey(Spelling As String, Hash As Long) As String
    Dim Result As String
    Dim Position As Long
    Dim Code As Long
    Result = Spelling
    Hash = 5381
    For Position = 1 To Len(Result)
        Code = AscW(Mid$(Result, Position, 1))
        If Code >= 65 And Code <= 90 Then
            Code = Code + 32
            Mid$(Result, Position, 1) = ChrW$(Code)
        ElseIf Code >= 192 Or Code < 0 Then
            If Code < 0 Then Code = Code + 65536
            If FoldCode(Code) <> Code Then
                Code = FoldCode(Code)
                Mid$(Result, Position, 1) = ChrW$(Code)
            End If
        End If
        Hash = ((Hash * 33) Xor Code) And 1048575
    Next
    FoldedKey = Result
End Function

' A character's code in the one case names are compared in: the lower-case
' letter of each pair VB6 takes as one name. Measured in code page 1252 (probe
' declarations): A to Z, the letters from U+00C0 to U+00DE but U+00D7, and
' S, OE, Z with caron or as a ligature (U+0160, U+0152, U+017D), and Y with
' diaeresis (U+0178). Sharp s, micro and the ordinals have no pair. Letters of
' other code pages are not measured yet and are compared as written.
Private Function FoldCode(ByVal Code As Long) As Long
    Select Case Code
    Case 65 To 90, 192 To 214, 216 To 222
        FoldCode = Code + 32
    Case 352, 338, 381
        FoldCode = Code + 1
    Case 376
        FoldCode = 255
    Case Else
        FoldCode = Code
    End Select
End Function

' Adds a spelling to a table unless its name is there, and returns its NameId.
Private Function Intern(Table As NameTable, Spelling As String) As Long
    Dim Key As String
    Dim Slot As Long
    Dim Entry As Long
    Dim Hash As Long
    Key = FoldedKey(Spelling, Hash)
    Slot = Hash And Table.SlotMask
    Do
        Entry = Table.Slots(Slot)
        If Entry = 0 Then Exit Do
        If StrComp(Table.Keys(Entry - 1), Key, vbBinaryCompare) = 0 Then
            Intern = Entry - 1
            Exit Function
        End If
        Slot = (Slot + 1) And Table.SlotMask
    Loop
    If Table.NameCount > UBound(Table.Keys) Then
        ReDim Preserve Table.Keys(0 To 2 * Table.NameCount - 1)
        ReDim Preserve Table.Hashes(0 To 2 * Table.NameCount - 1)
        ReDim Preserve Table.Spellings(0 To 2 * Table.NameCount - 1)
    End If
    Table.Keys(Table.NameCount) = Key
    Table.Hashes(Table.NameCount) = Hash
    Table.Spellings(Table.NameCount) = Spelling
    Table.Slots(Slot) = Table.NameCount + 1
    Intern = Table.NameCount
    Table.NameCount = Table.NameCount + 1
End Function
