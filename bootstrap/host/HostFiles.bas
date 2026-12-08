Attribute VB_Name = "HostFiles"
' Files, folders and paths for the VB6 host. Every procedure that can fail
' returns False with a message; path rules of the operating system live here,
' never in shared source.
Option Explicit

Private Type LargeInteger
    Low As Long
    High As Long
End Type

Private Declare Function CreateFileW Lib "kernel32" (ByVal Name As Long, ByVal Access As Long, ByVal ShareMode As Long, ByVal Security As Long, ByVal Disposition As Long, ByVal Flags As Long, ByVal Template As Long) As Long
Private Declare Function ReadFile Lib "kernel32" (ByVal Handle As Long, Buffer As Any, ByVal Count As Long, Done As Long, ByVal Overlapped As Long) As Long
Private Declare Function WriteFile Lib "kernel32" (ByVal Handle As Long, Buffer As Any, ByVal Count As Long, Done As Long, ByVal Overlapped As Long) As Long
Private Declare Function CloseHandle Lib "kernel32" (ByVal Handle As Long) As Long
Private Declare Function GetFileSizeEx Lib "kernel32" (ByVal Handle As Long, Size As LargeInteger) As Long
Private Declare Function GetFileAttributesW Lib "kernel32" (ByVal Name As Long) As Long
Private Declare Function CreateDirectoryW Lib "kernel32" (ByVal Name As Long, ByVal Security As Long) As Long
Private Declare Function DeleteFileW Lib "kernel32" (ByVal Name As Long) As Long
Private Declare Function GetFullPathNameW Lib "kernel32" (ByVal Name As Long, ByVal Length As Long, ByVal Buffer As Long, ByVal FilePart As Long) As Long
Private Declare Function GetModuleFileNameW Lib "kernel32" (ByVal Module As Long, ByVal Buffer As Long, ByVal Length As Long) As Long
Private Declare Function GetLastError Lib "kernel32" () As Long
Private Declare Function FormatMessageW Lib "kernel32" (ByVal Flags As Long, ByVal Source As Long, ByVal MessageId As Long, ByVal LanguageId As Long, ByVal Buffer As Long, ByVal Size As Long, ByVal Arguments As Long) As Long

Private Const GenericRead As Long = &H80000000
Private Const GenericWrite As Long = &H40000000
Private Const FileShareRead As Long = 1
Private Const OpenExisting As Long = 3
Private Const CreateAlways As Long = 2
Private Const InvalidHandle As Long = -1
Private Const InvalidAttributes As Long = -1
Private Const DirectoryAttribute As Long = &H10

' The text Windows gives for its last error.
Public Function SystemMessage() As String
    Dim Code As Long
    Dim Buffer As String
    Dim Length As Long
    Code = GetLastError()
    Buffer = Space$(512)
    Length = FormatMessageW(&H1200, 0, Code, 0, StrPtr(Buffer), 512, 0)
    If Length > 0 Then
        Buffer = Left$(Buffer, Length)
        Do While Len(Buffer) > 0 And (Right$(Buffer, 1) = vbCr Or Right$(Buffer, 1) = vbLf Or Right$(Buffer, 1) = " " Or Right$(Buffer, 1) = ".")
            Buffer = Left$(Buffer, Len(Buffer) - 1)
        Loop
        SystemMessage = Buffer
    Else
        SystemMessage = "Windows error " & CStr(Code)
    End If
End Function

' Reads the whole file. Bytes always has at least one element.
Public Function ReadAllBytes(Path As String, Bytes() As Byte, Count As Long, Message As String) As Boolean
    Dim Handle As Long
    Dim Size As LargeInteger
    Dim Done As Long
    ReadAllBytes = False
    Count = 0
    ReDim Bytes(0 To 0)
    Handle = CreateFileW(StrPtr(Path), GenericRead, FileShareRead, 0, OpenExisting, 0, 0)
    If Handle = InvalidHandle Then
        Message = SystemMessage()
        Exit Function
    End If
    If GetFileSizeEx(Handle, Size) = 0 Then
        Message = SystemMessage()
        CloseHandle Handle
        Exit Function
    End If
    If Size.High <> 0 Or Size.Low < 0 Then
        Message = "the file is too large for the bootstrap compiler"
        CloseHandle Handle
        Exit Function
    End If
    If Size.Low > 0 Then
        ReDim Bytes(0 To Size.Low - 1)
        If ReadFile(Handle, Bytes(0), Size.Low, Done, 0) = 0 Or Done <> Size.Low Then
            Message = SystemMessage()
            CloseHandle Handle
            Exit Function
        End If
    End If
    CloseHandle Handle
    Count = Size.Low
    ReadAllBytes = True
End Function

' Writes Text to a new file (replacing one that exists) as UTF-8.
Public Function WriteTextFile(Path As String, Text As String, Message As String) As Boolean
    Dim Bytes() As Byte
    Dim Count As Long
    Dim Handle As Long
    Dim Done As Long
    WriteTextFile = False
    HostText.EncodeUtf8 Text, Bytes, Count
    Handle = CreateFileW(StrPtr(Path), GenericWrite, 0, 0, CreateAlways, 0, 0)
    If Handle = InvalidHandle Then
        Message = SystemMessage()
        Exit Function
    End If
    If Count > 0 Then
        If WriteFile(Handle, Bytes(0), Count, Done, 0) = 0 Or Done <> Count Then
            Message = SystemMessage()
            CloseHandle Handle
            Exit Function
        End If
    End If
    CloseHandle Handle
    WriteTextFile = True
End Function

Public Function FileExists(Path As String) As Boolean
    Dim Attributes As Long
    Attributes = GetFileAttributesW(StrPtr(Path))
    FileExists = (Attributes <> InvalidAttributes) And ((Attributes And DirectoryAttribute) = 0)
End Function

Public Function FolderExists(Path As String) As Boolean
    Dim Attributes As Long
    Attributes = GetFileAttributesW(StrPtr(Path))
    FolderExists = (Attributes <> InvalidAttributes) And ((Attributes And DirectoryAttribute) <> 0)
End Function

' Creates the folder and the folders above it that are missing.
Public Function CreateFolder(Path As String, Message As String) As Boolean
    Dim Parent As String
    CreateFolder = False
    If FolderExists(Path) Then
        CreateFolder = True
        Exit Function
    End If
    Parent = ParentFolder(Path)
    If Len(Parent) > 0 And Parent <> Path Then
        If Not FolderExists(Parent) Then
            If Not CreateFolder(Parent, Message) Then Exit Function
        End If
    End If
    If CreateDirectoryW(StrPtr(Path), 0) = 0 Then
        If Not FolderExists(Path) Then
            Message = SystemMessage()
            Exit Function
        End If
    End If
    CreateFolder = True
End Function

Public Function DeleteFile(Path As String) As Boolean
    DeleteFile = True
    If FileExists(Path) Then DeleteFile = (DeleteFileW(StrPtr(Path)) <> 0)
End Function

' Path made absolute; a relative path is taken relative to BaseFolder.
Public Function ResolvePath(BaseFolder As String, Path As String) As String
    Dim Combined As String
    If IsAbsolute(Path) Or Len(BaseFolder) = 0 Then
        Combined = Path
    Else
        Combined = JoinPath(BaseFolder, Path)
    End If
    ResolvePath = FullPath(Combined)
End Function

Private Function IsAbsolute(Path As String) As Boolean
    IsAbsolute = False
    If Len(Path) >= 2 Then
        If Mid$(Path, 2, 1) = ":" Then IsAbsolute = True
        If Left$(Path, 2) = "\\" Then IsAbsolute = True
    End If
End Function

Public Function FullPath(Path As String) As String
    Dim Buffer As String
    Dim Length As Long
    Buffer = Space$(1024)
    Length = GetFullPathNameW(StrPtr(Path), 1024, StrPtr(Buffer), 0)
    If Length > 1024 Then
        Buffer = Space$(Length)
        Length = GetFullPathNameW(StrPtr(Path), Length, StrPtr(Buffer), 0)
    End If
    If Length = 0 Then
        FullPath = Path
    Else
        FullPath = Left$(Buffer, Length)
    End If
End Function

Public Function JoinPath(Folder As String, Name As String) As String
    If Len(Folder) = 0 Then
        JoinPath = Name
    ElseIf Right$(Folder, 1) = "\" Or Right$(Folder, 1) = "/" Then
        JoinPath = Folder & Name
    Else
        JoinPath = Folder & "\" & Name
    End If
End Function

' The folder that holds Path ("" when there is none).
Public Function ParentFolder(Path As String) As String
    Dim Index As Long
    For Index = Len(Path) To 1 Step -1
        If Mid$(Path, Index, 1) = "\" Or Mid$(Path, Index, 1) = "/" Then
            If Index = 3 And Mid$(Path, 2, 1) = ":" Then
                ParentFolder = Left$(Path, 3)
                If ParentFolder = Path Then ParentFolder = ""
            Else
                ParentFolder = Left$(Path, Index - 1)
            End If
            Exit Function
        End If
    Next
    ParentFolder = ""
End Function

' The last part of Path, without its folder.
Public Function FileName(Path As String) As String
    Dim Index As Long
    For Index = Len(Path) To 1 Step -1
        If Mid$(Path, Index, 1) = "\" Or Mid$(Path, Index, 1) = "/" Then
            FileName = Mid$(Path, Index + 1)
            Exit Function
        End If
    Next
    FileName = Path
End Function

' The full path of the running compiler.
Public Function ExecutablePath() As String
    Dim Buffer As String
    Dim Length As Long
    Buffer = Space$(1024)
    Length = GetModuleFileNameW(0, StrPtr(Buffer), 1024)
    ExecutablePath = Left$(Buffer, Length)
End Function
