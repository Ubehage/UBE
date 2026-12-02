Attribute VB_Name = "FilePrimitives"
' Declares counted file operations at the portable target boundary.

' Opens a bounded regular byte file and returns its explicit resource owner.
Public Intrinsic Function TryOpen(ByRef PathUtf8() As Byte, ByVal MaximumBytes As Long, ByRef Token As Long, ByRef Length As Long, ByRef Failure As Long) As Boolean
Attribute TryOpen.UBE_Primitive = "File.TryOpen"
End Function

' Creates a new writable byte file exclusively, preserving any existing file.
Public Intrinsic Function TryCreateNew(ByRef PathUtf8() As Byte, ByRef Token As Long, ByRef Failure As Long) As Boolean
Attribute TryCreateNew.UBE_Primitive = "File.TryCreateNew"
End Function

' Reads one bounded chunk, publishing destination bytes only after successful I/O.
Public Intrinsic Function TryRead(ByVal Token As Long, ByRef Destination() As Byte, ByVal Start As Long, ByVal Count As Long, ByRef ReadCount As Long, ByRef Failure As Long) As Boolean
Attribute TryRead.UBE_Primitive = "File.TryRead"
End Function

' Writes one bounded chunk and reports only confirmed progress.
Public Intrinsic Function TryWrite(ByVal Token As Long, ByRef Source() As Byte, ByVal Start As Long, ByVal Count As Long, ByRef WrittenCount As Long, ByRef Failure As Long) As Boolean
Attribute TryWrite.UBE_Primitive = "File.TryWrite"
End Function

' Flushes a writable owner without closing it.
Public Intrinsic Function TryFlush(ByVal Token As Long, ByRef Failure As Long) As Boolean
Attribute TryFlush.UBE_Primitive = "File.TryFlush"
End Function

' Closes an explicit owner; failed release retains the token for retry.
Public Intrinsic Function TryClose(ByRef Token As Long, ByRef Failure As Long) As Boolean
Attribute TryClose.UBE_Primitive = "File.TryClose"
End Function

' Obtains physical path spelling from the same owned file handle without reopening it.
Public Intrinsic Function TryFinalPath(ByVal Token As Long, ByRef Destination() As Byte, ByRef Count As Long, ByRef Failure As Long) As Boolean
Attribute TryFinalPath.UBE_Primitive = "File.TryFinalPath"
End Function

' Opens an explicit metadata-only directory owner without enumerating its contents.
Public Intrinsic Function TryOpenDirectory(ByRef PathUtf8() As Byte, ByRef Token As Long, ByRef Failure As Long) As Boolean
Attribute TryOpenDirectory.UBE_Primitive = "File.TryOpenDirectory"
End Function

' Copies twelve opaque physical identity bytes from an existing file or directory owner.
Public Intrinsic Function TryIdentity(ByVal Token As Long, ByRef IdentityBytes() As Byte, ByRef Failure As Long) As Boolean
Attribute TryIdentity.UBE_Primitive = "File.TryIdentity"
End Function

' Queries bounded current byte length without changing the owner's file position.
Public Intrinsic Function TryLength(ByVal Token As Long, ByRef Length As Long, ByRef Failure As Long) As Boolean
Attribute TryLength.UBE_Primitive = "File.TryLength"
End Function

' Exchanges the token bound to a file number from 1 to 512: when the number holds Expected it is given
' Replacement and the result is True. Found receives what the number held either way. Zero is no token.
' The exchange is atomic, so of two threads that bind one free number only one succeeds.
Public Intrinsic Function TryExchangeNumber(ByVal Number As Long, ByVal Expected As Long, ByVal Replacement As Long, ByRef Found As Long) As Boolean
Attribute TryExchangeNumber.UBE_Primitive = "File.TryExchangeNumber"
End Function

' Moves the position of an open file by Offset bytes from its start (Origin 0), from where it is (1) or
' from its end (2), and reports the new position from the start. A position past 2147483647 is refused.
Public Intrinsic Function TryMove(ByVal Token As Long, ByVal Offset As Long, ByVal Origin As Long, ByRef Position As Long, ByRef Failure As Long) As Boolean
Attribute TryMove.UBE_Primitive = "File.TryMove"
End Function

' Exchanges the state cell of a file number from 1 to 512, as TryExchangeNumber exchanges its token.
' The cell is one value that the library keeps for the number while it is open; zero when never set.
Public Intrinsic Function TryExchangeNumberState(ByVal Number As Long, ByVal Expected As Long, ByVal Replacement As Long, ByRef Found As Long) As Boolean
Attribute TryExchangeNumberState.UBE_Primitive = "File.TryExchangeNumberState"
End Function

' Opens a file for writing and creates it when it does not exist. An existing file is emptied when
' Keep is zero and left as it is otherwise; the position is at the start either way. A file that is
' open anywhere else is refused with FileFailures.FileInUse, as TryOpen and TryCreateNew refuse a
' file that is open in a way that does not allow them. When Keep is 2 the file can be read as well
' as written, and others may open it for reading and writing at the same time.
Public Intrinsic Function TryOpenForWriting(ByRef PathUtf8() As Byte, ByVal Keep As Long, ByRef Token As Long, ByRef Failure As Long) As Boolean
Attribute TryOpenForWriting.UBE_Primitive = "File.TryOpenForWriting"
End Function

' Deletes one named file, reporting confirmed absence distinctly from other refusal.
Public Intrinsic Function TryDelete(ByRef PathUtf8() As Byte, ByRef Failure As Long) As Boolean
Attribute TryDelete.UBE_Primitive = "File.TryDelete"
End Function

' Replaces a destination by a same-volume move with durable completion, never by cross-volume copying.
Public Intrinsic Function TryReplace(ByRef SourceUtf8() As Byte, ByRef DestinationUtf8() As Byte, ByRef Failure As Long) As Boolean
Attribute TryReplace.UBE_Primitive = "File.TryReplace"
End Function

' Records a recoverable error and returns usable False without raising.
Public Intrinsic Function SetError(ByVal Number As Long) As Boolean
Attribute SetError.UBE_Primitive = "Error.Set"
End Function
