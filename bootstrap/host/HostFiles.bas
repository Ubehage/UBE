Attribute VB_Name = "HostFiles"
' The compiler's file operations (VB6 host, Target-Design 5.6). Every path is
' Unicode and may be longer than MAX_PATH. Each operation that can fail
' returns a Boolean and, on failure, a message naming the path and the
' Windows reason; none raises a VB6 error for a file problem.
'
' Byte arrays carry a separate byte count, because VB6 has no empty array:
' an empty file is Count 0 with a one-byte array.
Option Explicit

Private Declare Function CreateFileW Lib "kernel32" (ByVal Name As Long, ByVal Access As Long, ByVal Share As Long, ByVal Security As Long, ByVal Disposition As Long, ByVal Flags As Long, ByVal Template As Long) As Long
Private Declare Function ReadFile Lib "kernel32" (ByVal File As Long, ByRef Buffer As Byte, ByVal Count As Long, ByRef Done As Long, ByVal Overlapped As Long) As Long
Private Declare Function WriteFile Lib "kernel32" (ByVal File As Long, ByRef Buffer As Byte, ByVal Count As Long, ByRef Done As Long, ByVal Overlapped As Long) As Long
Private Declare Function GetFileSizeEx Lib "kernel32" (ByVal File As Long, ByRef Size As Long) As Long
Private Declare Function CloseHandle Lib "kernel32" (ByVal Handle As Long) As Long
Private Declare Function GetFileAttributesW Lib "kernel32" (ByVal Name As Long) As Long
Private Declare Function CreateDirectoryW Lib "kernel32" (ByVal Name As Long, ByVal Security As Long) As Long
Private Declare Function GetFullPathNameW Lib "kernel32" (ByVal Name As Long, ByVal Length As Long, ByVal Buffer As Long, ByVal FilePart As Long) As Long
Private Declare Function GetModuleFileNameW Lib "kernel32" (ByVal Module As Long, ByVal Buffer As Long, ByVal Length As Long) As Long
Private Declare Function DeleteFileW Lib "kernel32" (ByVal Name As Long) As Long
Private Declare Function MoveFileExW Lib "kernel32" (ByVal Existing As Long, ByVal Replacement As Long, ByVal Flags As Long) As Long
Private Declare Function FormatMessageW Lib "kernel32" (ByVal Flags As Long, ByVal Source As Long, ByVal MessageId As Long, ByVal LanguageId As Long, ByVal Buffer As Long, ByVal Size As Long, ByVal Arguments As Long) As Long
Private Declare Function GetFileInformationByHandle Lib "kernel32" (ByVal File As Long, ByRef Information As Long) As Long

Private Const GenericRead As Long = &H80000000
Private Const GenericWrite As Long = &H40000000
Private Const ShareRead As Long = 1
Private Const ShareWrite As Long = 2
Private Const ShareDelete As Long = 4
Private Const CreateNew As Long = 1
Private Const OpenExisting As Long = 3
Private Const AttributeNormal As Long = &H80
Private Const AttributeDirectory As Long = &H10
Private Const BackupSemantics As Long = &H2000000
Private Const InvalidAttributes As Long = -1
Private Const InvalidHandle As Long = -1
Private Const MoveReplaceExisting As Long = 1
Private Const MoveWriteThrough As Long = 8
Private Const ErrorFileNotFound As Long = 2
Private Const ErrorPathNotFound As Long = 3
Private Const ErrorAlreadyExists As Long = 183
Private Const MessageFromSystem As Long = &H1000
Private Const MessageIgnoreInserts As Long = &H200
Private Const EnglishUnitedStates As Long = &H409
' Reads and writes go in pieces of this size.
Private Const IoPiece As Long = 16777216
' Paths at least this long get the \\?\ prefix, which lifts MAX_PATH.
Private Const LongPathFrom As Long = 240
Private Const LongestPath As Long = 32768

' Reads a whole file into Bytes(0 To Count - 1).
Public Function ReadAllBytes(Path As String, Bytes() As Byte, Count As Long, Message As String) As Boolean
    Dim Handle As Long
    Dim Size(0 To 1) As Long
    Dim Position As Long
    Dim Piece As Long
    Dim Done As Long
    Count = 0
    Handle = CreateFileW(StrPtr(ApiPath(Path)), GenericRead, ShareRead Or ShareDelete, 0, OpenExisting, AttributeNormal, 0)
    If Handle = InvalidHandle Then
        Message = "cannot open " & Path & ": " & SystemMessage(Err.LastDllError)
        Exit Function
    End If
    If GetFileSizeEx(Handle, Size(0)) = 0 Then
        Message = "cannot read the size of " & Path & ": " & SystemMessage(Err.LastDllError)
        CloseHandle Handle
        Exit Function
    End If
    ' The seed is a 32-bit program: a file of 2 GiB or more cannot be held.
    If Size(1) <> 0 Or Size(0) < 0 Then
        Message = "cannot read " & Path & ": the file is larger than the bootstrap compiler can hold (2 GiB)"
        CloseHandle Handle
        Exit Function
    End If
    If Size(0) = 0 Then
        ReDim Bytes(0 To 0)
    Else
        ReDim Bytes(0 To Size(0) - 1)
    End If
    Position = 0
    Do While Position < Size(0)
        Piece = Size(0) - Position
        If Piece > IoPiece Then Piece = IoPiece
        If ReadFile(Handle, Bytes(Position), Piece, Done, 0) = 0 Then
            Message = "cannot read " & Path & ": " & SystemMessage(Err.LastDllError)
            CloseHandle Handle
            Exit Function
        End If
        ' The file became shorter while it was read.
        If Done = 0 Then Exit Do
        Position = Position + Done
    Loop
    CloseHandle Handle
    Count = Position
    ReadAllBytes = True
End Function

' Writes Bytes(0 To Count - 1) as a new file; refuses when the file exists.
' A file left half-written by a failure is deleted.
Public Function WriteNewFile(Path As String, Bytes() As Byte, ByVal Count As Long, Message As String) As Boolean
    Dim Handle As Long
    Handle = CreateFileW(StrPtr(ApiPath(Path)), GenericWrite, 0, 0, CreateNew, AttributeNormal, 0)
    If Handle = InvalidHandle Then
        Message = "cannot create " & Path & ": " & SystemMessage(Err.LastDllError)
        Exit Function
    End If
    If Not WriteAll(Handle, Bytes, Count, Path, Message) Then
        CloseHandle Handle
        DeleteFileW StrPtr(ApiPath(Path))
        Exit Function
    End If
    If CloseHandle(Handle) = 0 Then
        Message = "cannot finish writing " & Path & ": " & SystemMessage(Err.LastDllError)
        DeleteFileW StrPtr(ApiPath(Path))
        Exit Function
    End If
    WriteNewFile = True
End Function

' Writes Bytes(0 To Count - 1) as the new content of a file, whether or not
' it exists. The bytes go to a temporary file beside it first, which then
' replaces the file, so a failure leaves the old file whole.
Public Function ReplaceFile(Path As String, Bytes() As Byte, ByVal Count As Long, Message As String) As Boolean
    Dim Temporary As String
    Temporary = Path & ".partial"
    DeleteFileW StrPtr(ApiPath(Temporary))
    If Not WriteNewFile(Temporary, Bytes, Count, Message) Then Exit Function
    If Not MoveReplacing(Temporary, Path, Message) Then
        DeleteFileW StrPtr(ApiPath(Temporary))
        Exit Function
    End If
    ReplaceFile = True
End Function

' Moves a file the compiler wrote to Target, replacing a file there in one
' step. On failure both files stay as they were.
Public Function MoveReplacing(Source As String, Target As String, Message As String) As Boolean
    If MoveFileExW(StrPtr(ApiPath(Source)), StrPtr(ApiPath(Target)), MoveReplaceExisting Or MoveWriteThrough) = 0 Then
        Message = "cannot replace " & Target & ": " & SystemMessage(Err.LastDllError)
        Exit Function
    End If
    MoveReplacing = True
End Function

' Writes all bytes to an open file.
Private Function WriteAll(ByVal Handle As Long, Bytes() As Byte, ByVal Count As Long, Path As String, Message As String) As Boolean
    Dim Position As Long
    Dim Piece As Long
    Dim Done As Long
    Position = 0
    Do While Position < Count
        Piece = Count - Position
        If Piece > IoPiece Then Piece = IoPiece
        If WriteFile(Handle, Bytes(Position), Piece, Done, 0) = 0 Then
            Message = "cannot write " & Path & ": " & SystemMessage(Err.LastDllError)
            Exit Function
        End If
        If Done <= 0 Then
            Message = "cannot write " & Path & ": Windows wrote nothing"
            Exit Function
        End If
        Position = Position + Done
    Loop
    WriteAll = True
End Function

' Tells whether a file (not a folder) exists at Path.
Public Function FileExists(Path As String) As Boolean
    Dim Attributes As Long
    Attributes = GetFileAttributesW(StrPtr(ApiPath(Path)))
    If Attributes = InvalidAttributes Then Exit Function
    FileExists = ((Attributes And AttributeDirectory) = 0)
End Function

' Tells whether a folder exists at Path.
Public Function FolderExists(Path As String) As Boolean
    Dim Attributes As Long
    Attributes = GetFileAttributesW(StrPtr(ApiPath(Path)))
    If Attributes = InvalidAttributes Then Exit Function
    FolderExists = ((Attributes And AttributeDirectory) <> 0)
End Function

' Creates a folder and every missing folder above it. It walks up to the
' nearest folder that exists, then creates the missing ones downward, in a
' loop rather than by recursion, so a path of any depth cannot use up VB6's
' stack.
Public Function CreateFolder(Path As String, Message As String) As Boolean
    Dim Full As String
    Dim Missing() As String
    Dim MissingCount As Long
    Dim Folder As String
    Dim Position As Long
    Dim Index As Long
    Dim Failure As Long
    If Not FullPath(Path, Full, Message) Then Exit Function
    If Len(Full) > 3 And Right$(Full, 1) = "\" Then Full = Left$(Full, Len(Full) - 1)
    ReDim Missing(0 To 15)
    Folder = Full
    ' The parent is everything before the last separator; a volume root
    ' ("C:\" or "\\server\share") is never created.
    Do While Not FolderExists(Folder)
        If MissingCount > UBound(Missing) Then ReDim Preserve Missing(0 To 2 * MissingCount - 1)
        Missing(MissingCount) = Folder
        MissingCount = MissingCount + 1
        Position = InStrRev(Folder, "\")
        If Position <= 3 Then Exit Do
        Folder = Left$(Folder, Position - 1)
    Loop
    For Index = MissingCount - 1 To 0 Step -1
        If CreateDirectoryW(StrPtr(ApiPath(Missing(Index))), 0) = 0 Then
            Failure = Err.LastDllError
            If Failure <> ErrorAlreadyExists Or Not FolderExists(Missing(Index)) Then
                Message = "cannot create the folder " & Missing(Index) & ": " & SystemMessage(Failure)
                Exit Function
            End If
        End If
    Next
    CreateFolder = True
End Function

' The full path of Path, relative paths taken from the current folder.
Public Function FullPath(Path As String, Result As String, Message As String) As Boolean
    Dim Buffer As String
    Dim Length As Long
    If Len(Path) = 0 Then
        Message = "an empty path was given"
        Exit Function
    End If
    Length = GetFullPathNameW(StrPtr(Path), 0, 0, 0)
    If Length > 0 Then
        Buffer = String$(Length, vbNullChar)
        Length = GetFullPathNameW(StrPtr(Path), Length, StrPtr(Buffer), 0)
    End If
    If Length <= 0 Or Length > Len(Buffer) Then
        Message = "cannot work out the full path of " & Path & ": " & SystemMessage(Err.LastDllError)
        Exit Function
    End If
    Result = Left$(Buffer, Length)
    FullPath = True
End Function

' The full path of the running executable.
Public Function ExecutablePath() As String
    Dim Buffer As String
    Dim Length As Long
    Buffer = String$(LongestPath, vbNullChar)
    Length = GetModuleFileNameW(0, StrPtr(Buffer), LongestPath)
    If Length > 0 And Length < LongestPath Then ExecutablePath = Left$(Buffer, Length)
End Function

' Tells whether two paths name the same existing file: the same volume and
' the same file index, whatever the spelling (case, short 8.3 names, links).
' False when either does not exist or cannot be opened.
Public Function SameFile(FirstPath As String, SecondPath As String) As Boolean
    Dim First(0 To 12) As Long
    Dim Second(0 To 12) As Long
    If Not FileIdentity(FirstPath, First) Then Exit Function
    If Not FileIdentity(SecondPath, Second) Then Exit Function
    ' BY_HANDLE_FILE_INFORMATION: word 7 is the volume's serial number, words
    ' 11 and 12 the file index.
    SameFile = (First(7) = Second(7) And First(11) = Second(11) And First(12) = Second(12))
End Function

' Reads a file's BY_HANDLE_FILE_INFORMATION (13 words) without reading or
' locking the file.
Private Function FileIdentity(Path As String, Information() As Long) As Boolean
    Dim Handle As Long
    Handle = CreateFileW(StrPtr(ApiPath(Path)), 0, ShareRead Or ShareWrite Or ShareDelete, 0, OpenExisting, BackupSemantics, 0)
    If Handle = InvalidHandle Then Exit Function
    FileIdentity = (GetFileInformationByHandle(Handle, Information(0)) <> 0)
    CloseHandle Handle
End Function

' Deletes a file the compiler wrote. A file that is already gone counts as
' deleted.
Public Function DeleteOwnFile(Path As String, Message As String) As Boolean
    Dim Failure As Long
    If DeleteFileW(StrPtr(ApiPath(Path))) = 0 Then
        Failure = Err.LastDllError
        If Failure <> ErrorFileNotFound And Failure <> ErrorPathNotFound Then
            Message = "cannot delete " & Path & ": " & SystemMessage(Failure)
            Exit Function
        End If
    End If
    DeleteOwnFile = True
End Function

' The path as Windows' wide-character functions take it: a path whose full
' form is long gets the \\?\ prefix, which lifts the 260-character limit. The
' length that counts is the full path's: a short relative path can name a
' long one.
Private Function ApiPath(Path As String) As String
    Dim Full As String
    Dim Ignored As String
    If Left$(Path, 4) = "\\?\" Then
        ApiPath = Path
        Exit Function
    End If
    If Not FullPath(Path, Full, Ignored) Then
        ApiPath = Path
    ElseIf Len(Full) < LongPathFrom Then
        ApiPath = Path
    ElseIf Left$(Full, 2) = "\\" Then
        ApiPath = "\\?\UNC\" & Mid$(Full, 3)
    Else
        ApiPath = "\\?\" & Full
    End If
End Function

' Windows' text for an error code, in English where Windows has it, with
' the code.
Public Function SystemMessage(ByVal Code As Long) As String
    Dim Buffer As String
    Dim Length As Long
    Buffer = String$(1024, vbNullChar)
    Length = FormatMessageW(MessageFromSystem Or MessageIgnoreInserts, 0, Code, EnglishUnitedStates, StrPtr(Buffer), 1024, 0)
    If Length = 0 Then Length = FormatMessageW(MessageFromSystem Or MessageIgnoreInserts, 0, Code, 0, StrPtr(Buffer), 1024, 0)
    Buffer = Left$(Buffer, Length)
    ' Windows ends its texts with a line end and often a full stop.
    Do While Len(Buffer) > 0
        Select Case Right$(Buffer, 1)
        Case vbCr, vbLf, " ", "."
            Buffer = Left$(Buffer, Len(Buffer) - 1)
        Case Else
            Exit Do
        End Select
    Loop
    If Len(Buffer) = 0 Then
        SystemMessage = "Windows error " & Code
    Else
        SystemMessage = Buffer & " (Windows error " & Code & ")"
    End If
End Function
