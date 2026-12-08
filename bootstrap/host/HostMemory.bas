Attribute VB_Name = "HostMemory"
' Small helpers of the VB6 host for reading memory that Windows hands back.
Option Explicit

Private Declare Sub RtlMoveMemory Lib "kernel32" (Destination As Any, ByVal Source As Long, ByVal Length As Long)
Private Declare Function lstrlenW Lib "kernel32" (ByVal Text As Long) As Long

' Copies Length bytes from the address Source into the Long Target.
Public Sub CopyToLong(Target As Long, ByVal Source As Long, ByVal Length As Long)
    RtlMoveMemory Target, Source, Length
End Sub

' The zero-ended UTF-16 text at Address.
Public Function TextAt(ByVal Address As Long) As String
    Dim Length As Long
    If Address = 0 Then
        TextAt = ""
        Exit Function
    End If
    Length = lstrlenW(Address)
    TextAt = Space$(Length)
    If Length > 0 Then RtlMoveMemory ByVal StrPtr(TextAt), Address, Length * 2
End Function
