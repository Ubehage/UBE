Attribute VB_Name = "Strings"
'VB6's strings (VBA.Strings), as UBE library code. A String is the address of its characters (UTF-16, with a
'0 after the last), or 0 for the empty string; the LongLong just before the characters is their number. The
'compiler calls the Private procedures here for every String: a value stored is a new copy (StringCopy), a
'value replaced or a procedure's local String at its end is freed (StringFree). Their memory comes from
'Windows' process heap (the Declares below are the only part tied to Windows).
Option Explicit

Private Declare Function GetProcessHeap Lib "kernel32" () As LongPtr
Private Declare Function HeapAlloc Lib "kernel32" (ByVal Heap As LongPtr, ByVal Flags As Long, ByVal Bytes As LongPtr) As LongPtr
Private Declare Function HeapFree Lib "kernel32" (ByVal Heap As LongPtr, ByVal Flags As Long, ByVal Address As LongPtr) As Long
Private Declare Sub CopyMemory Lib "kernel32" Alias "RtlMoveMemory" (ByVal Destination As LongPtr, ByVal Source As LongPtr, ByVal Length As LongPtr)

'The process heap, found at the first String made.
Private Heap As LongPtr

'Returns a new copy of a String (an empty one stays 0). Without memory for it: error 7 (Out of memory).
Private Function StringCopy(ByVal Text As LongPtr) As LongPtr
  Dim Length As LongLong
  Dim Block As LongPtr

  If (Text = 0) Then Exit Function
  Call CopyMemory(VarPtr(Length), (Text - 8), 8)
  If (Heap = 0) Then Heap = GetProcessHeap()
  Block = HeapAlloc(Heap, 0, ((Length * 2) + 10))
  If (Block = 0) Then Err.Raise 7
  Call CopyMemory(Block, VarPtr(Length), 8)
  Call CopyMemory((Block + 8), Text, ((Length * 2) + 2))
  StringCopy = (Block + 8)
End Function

'Gives back the memory of a String made by StringCopy (0 is nothing to free).
Private Sub StringFree(ByVal Text As LongPtr)
  If (Text <> 0) Then Call HeapFree(Heap, 0, (Text - 8))
End Sub

'Returns the number of characters of a String (VB6: Len).
Private Function StringLength(ByVal Text As LongPtr) As LongLong
  Dim Length As LongLong

  If (Text = 0) Then Exit Function
  Call CopyMemory(VarPtr(Length), (Text - 8), 8)
  StringLength = Length
End Function
