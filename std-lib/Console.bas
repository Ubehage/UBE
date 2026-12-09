Attribute VB_Name = "Console"
'Writing to the console (owner, 2026-12-09: a library module Console). Text goes to standard output: to a
'console as it is (UTF-16, through Platform), to a pipe or a file as UTF-8 made here.
Option Explicit

'Writes Text to standard output, without a line end.
Public Sub WriteText(ByVal Text As String)
  Call ConsoleWrite(Text, False)
End Sub

'Writes Text and a line end (CR LF on Windows) to standard output.
Public Sub WriteLine(ByVal Text As String)
  Call ConsoleWrite(Text, True)
End Sub

'Writes Text, and the system's line end when LineEnd is True. Output that cannot be written (a closed pipe,
'no standard output) is dropped.
Private Sub ConsoleWrite(ByRef Text As String, ByVal LineEnd As Boolean)
  Dim Ending As String

  If PlatformOutputIsConsole() Then
    Call PlatformWriteConsole(ConsoleAddress(Text), Len(Text))
    If LineEnd Then
      Ending = PlatformLineEnd()
      Call PlatformWriteConsole(ConsoleAddress(Ending), Len(Ending))
    End If
  Else
    Call ConsoleWriteUtf8(Text, LineEnd)
  End If
End Sub

'Returns the address of Text's characters (0 when it is empty).
Private Function ConsoleAddress(ByRef Text As String) As LongPtr
  Dim Address As LongPtr

  Call PlatformCopy(VarPtr(Address), VarPtr(Text), LenB(Address))
  ConsoleAddress = Address
End Function

'Writes Text (and the line end) as UTF-8, a piece at a time. A surrogate pair becomes one character of four
'bytes; a surrogate without its other half becomes U+FFFD, the replacement character.
Private Sub ConsoleWriteUtf8(ByRef Text As String, ByVal LineEnd As Boolean)
  Dim Units(0 To 4095) As Integer
  Dim Bytes(0 To 12299) As Byte
  Dim Ending As String
  Dim Part As Long
  Dim Address As LongPtr
  Dim Total As LongLong
  Dim Done As LongLong
  Dim Count As LongLong
  Dim Index As LongLong
  Dim Unit As Long
  Dim High As Long
  Dim Which As Long
  Dim Code As Long
  Dim First As Long
  Dim Second As Long
  Dim Used As Long

  For Part = 1 To 2
    If (Part = 1) Then
      Address = ConsoleAddress(Text)
      Total = Len(Text)
    Else
      If Not LineEnd Then Exit For
      Ending = PlatformLineEnd()
      Address = ConsoleAddress(Ending)
      Total = Len(Ending)
    End If
    Done = 0
    Do While (Done < Total)
      Count = (Total - Done)
      If (Count > 4096) Then Count = 4096
      Call PlatformCopy(VarPtr(Units(0)), (Address + (Done * 2)), (Count * 2))
      For Index = 0 To (Count - 1)
        Unit = (Units(Index) And &HFFFF&)
        'At most two characters come of one unit: a lone high surrogate before it, and the unit itself.
        First = -1
        Second = -1
        If (High <> 0) And (Unit >= &HDC00&) And (Unit <= &HDFFF&) Then
          First = (&H10000 + ((High - &HD800&) * 1024) + (Unit - &HDC00&))
          High = 0
        Else
          If (High <> 0) Then First = &HFFFD&
          High = 0
          If (Unit >= &HD800&) And (Unit <= &HDBFF&) Then
            High = Unit
          ElseIf (Unit >= &HDC00&) And (Unit <= &HDFFF&) Then
            Second = &HFFFD&
          Else
            Second = Unit
          End If
        End If
        For Which = 1 To 2
          If (Which = 1) Then Code = First Else Code = Second
          If (Code >= 0) Then
            If (Code < &H80&) Then
              Bytes(Used) = Code
              Used = (Used + 1)
            ElseIf (Code < &H800&) Then
              Bytes(Used) = (&HC0& Or (Code \ 64))
              Bytes(Used + 1) = (&H80& Or (Code And 63))
              Used = (Used + 2)
            ElseIf (Code < &H10000) Then
              Bytes(Used) = (&HE0& Or (Code \ 4096))
              Bytes(Used + 1) = (&H80& Or ((Code \ 64) And 63))
              Bytes(Used + 2) = (&H80& Or (Code And 63))
              Used = (Used + 3)
            Else
              Bytes(Used) = (&HF0& Or (Code \ 262144))
              Bytes(Used + 1) = (&H80& Or ((Code \ 4096) And 63))
              Bytes(Used + 2) = (&H80& Or ((Code \ 64) And 63))
              Bytes(Used + 3) = (&H80& Or (Code And 63))
              Used = (Used + 4)
            End If
          End If
        Next Which
        If (Used > 12288) Then
          Call PlatformWriteBytes(VarPtr(Bytes(0)), Used)
          Used = 0
        End If
      Next Index
      Done = (Done + Count)
    Loop
  Next Part
  If (High <> 0) Then
    Bytes(Used) = &HEF&
    Bytes(Used + 1) = &HBF&
    Bytes(Used + 2) = &HBD&
    Used = (Used + 3)
  End If
  If (Used > 0) Then Call PlatformWriteBytes(VarPtr(Bytes(0)), Used)
End Sub
