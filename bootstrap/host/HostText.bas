Attribute VB_Name = "HostText"
' Text in Windows code pages, for the VB6 host. UTF-8 source text is decoded
' by the compiler's own shared code; this module serves the code pages and
' writes UTF-8 for files and pipes.
Option Explicit

Private Declare Function MultiByteToWideChar Lib "kernel32" (ByVal CodePage As Long, ByVal Flags As Long, ByVal Source As Long, ByVal SourceLength As Long, ByVal Target As Long, ByVal TargetLength As Long) As Long
Private Declare Function WideCharToMultiByte Lib "kernel32" (ByVal CodePage As Long, ByVal Flags As Long, ByVal Source As Long, ByVal SourceLength As Long, ByVal Target As Long, ByVal TargetLength As Long, ByVal DefaultChar As Long, ByVal UsedDefault As Long) As Long

Private Const CodePageUtf8 As Long = 65001

' Decodes Count bytes from Bytes(First) in the Windows code page CodePage
' (0: the machine's code page). False with a message when it cannot.
Public Function DecodeCodePage(Bytes() As Byte, ByVal First As Long, ByVal Count As Long, ByVal CodePage As Long, Text As String, Message As String) As Boolean
    Dim Length As Long
    DecodeCodePage = False
    Text = ""
    If Count = 0 Then
        DecodeCodePage = True
        Exit Function
    End If
    Length = MultiByteToWideChar(CodePage, 0, VarPtr(Bytes(First)), Count, 0, 0)
    If Length = 0 Then
        Message = "the text is not in code page " & CStr(CodePage)
        Exit Function
    End If
    Text = Space$(Length)
    MultiByteToWideChar CodePage, 0, VarPtr(Bytes(First)), Count, StrPtr(Text), Length
    DecodeCodePage = True
End Function

' Text as UTF-8 bytes.
Public Sub EncodeUtf8(Text As String, Bytes() As Byte, Count As Long)
    Count = 0
    If Len(Text) = 0 Then
        ReDim Bytes(0 To 0)
        Exit Sub
    End If
    Count = WideCharToMultiByte(CodePageUtf8, 0, StrPtr(Text), Len(Text), 0, 0, 0, 0)
    ReDim Bytes(0 To Count)
    WideCharToMultiByte CodePageUtf8, 0, StrPtr(Text), Len(Text), VarPtr(Bytes(0)), Count, 0, 0
End Sub
