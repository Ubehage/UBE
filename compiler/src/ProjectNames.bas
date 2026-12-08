Attribute VB_Name = "ProjectNames"
' The build's one name table (Target-Design 6.5), made by P6 from the files'
' tables (FileNames) in project order, so that a name has the same NameId in
' every build of the same source. Each file keeps a map from its own NameIds
' to the build's.
'
' P6 runs on one thread; afterwards the table is only read.
'
' Shared source: this module keeps to the profile of Target-Design 5.7.
Option Explicit

' One file's map: per NameId of the file, the build's NameId.
Private Type FileNameMap
    Ids() As Long
    Count As Long
End Type

Private Keys() As String
Private Spellings() As String
Private NameTotal As Long
Private Slots() As Long                 ' NameId + 1, or 0 when free
Private SlotMask As Long
Private Maps() As FileNameMap
Private MapTotal As Long

' Merges the tables of every module, in file order (the project's modules in
' the order of its Source lines, then the library's).
Public Sub MergeNames()
    Dim File As Long
    Dim Name As Long
    Dim Total As Long
    Dim Slot As Long
    MapTotal = SourceLoad.FileCount()
    Erase Maps
    If MapTotal > 0 Then ReDim Maps(0 To MapTotal - 1)
    For File = SourceLoad.FirstModuleIndex() To MapTotal - 1
        Total = Total + FileNames.NameCount(File)
    Next
    Slot = 64
    Do While Slot < 2 * Total + 2
        Slot = Slot * 2
    Loop
    SlotMask = Slot - 1
    ReDim Slots(0 To SlotMask)
    ReDim Keys(0 To 63)
    ReDim Spellings(0 To 63)
    NameTotal = 0
    For File = SourceLoad.FirstModuleIndex() To MapTotal - 1
        Maps(File).Count = FileNames.NameCount(File)
        If Maps(File).Count > 0 Then
            ReDim Maps(File).Ids(0 To Maps(File).Count - 1)
            For Name = 0 To Maps(File).Count - 1
                Maps(File).Ids(Name) = Intern(FileNames.NameKey(File, Name), FileNames.NameHash(File, Name), FileNames.NameSpelling(File, Name))
            Next
        End If
    Next
End Sub

' The build's NameId of a file's NameId, or NoName.
Public Function BuildName(ByVal File As Long, ByVal FileName As Long) As Long
    BuildName = FileNames.NoName
    If FileName < 0 Or File < 0 Or File >= MapTotal Then Exit Function
    If FileName < Maps(File).Count Then BuildName = Maps(File).Ids(FileName)
End Function

' The build's NameId of a token of a file, or NoName for a token that is no word.
Public Function TokenBuildName(ByVal File As Long, ByVal Token As Long) As Long
    TokenBuildName = BuildName(File, FileNames.TokenName(File, Token))
End Function

' The count of names.
Public Function BuildNameCount() As Long
    BuildNameCount = NameTotal
End Function

' A name as first written in the build.
Public Function BuildNameSpelling(ByVal Name As Long) As String
    If Name >= 0 And Name < NameTotal Then BuildNameSpelling = Spellings(Name)
End Function

' The NameId of a spelling, or NoName when no file of the build has the name.
Public Function FindBuildName(Spelling As String) As Long
    Dim Key As String
    Dim Hash As Long
    Dim Slot As Long
    Dim Entry As Long
    FindBuildName = FileNames.NoName
    If NameTotal = 0 Then Exit Function
    Key = FileNames.KeyOf(Spelling, Hash)
    Slot = Hash And SlotMask
    Do
        Entry = Slots(Slot)
        If Entry = 0 Then Exit Function
        If StrComp(Keys(Entry - 1), Key, vbBinaryCompare) = 0 Then
            FindBuildName = Entry - 1
            Exit Function
        End If
        Slot = (Slot + 1) And SlotMask
    Loop
End Function

' Adds a name unless the table has it, and returns its NameId. The table has
' room for twice the names of all files, so it never fills.
Private Function Intern(Key As String, ByVal Hash As Long, Spelling As String) As Long
    Dim Slot As Long
    Dim Entry As Long
    Slot = Hash And SlotMask
    Do
        Entry = Slots(Slot)
        If Entry = 0 Then Exit Do
        If StrComp(Keys(Entry - 1), Key, vbBinaryCompare) = 0 Then
            Intern = Entry - 1
            Exit Function
        End If
        Slot = (Slot + 1) And SlotMask
    Loop
    If NameTotal > UBound(Keys) Then
        ReDim Preserve Keys(0 To 2 * NameTotal - 1)
        ReDim Preserve Spellings(0 To 2 * NameTotal - 1)
    End If
    Keys(NameTotal) = Key
    Spellings(NameTotal) = Spelling
    Slots(Slot) = NameTotal + 1
    Intern = NameTotal
    NameTotal = NameTotal + 1
End Function
