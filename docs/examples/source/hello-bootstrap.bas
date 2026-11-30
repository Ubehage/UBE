UBE SOURCE 1 MODULE
Attribute UBE_Name = "Hello"

' Writes one line of text to standard output and returns 0 when that worked.
Public Function Main() As Long
    Dim Message As String
    Dim Bytes() As Byte
    Dim Count As Long
    Dim Failure As Long
    Message = "Hello from UBE!"

    ' Standard output takes bytes, so the text is converted to UTF-8 first.
    Text.ToUtf8 Message, Bytes
    Count = BufferPrimitives.ByteStorageLength(Bytes)

    ' Stream 1 is standard output.
    If Not StandardStreams.TryWriteBytes(1, Bytes, 0, Count, Failure) Then
        Main = 1
    End If
End Function
