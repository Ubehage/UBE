Attribute VB_Name = "modSource"
'Turns a source file's bytes into code points: UTF-8 when the file has the UTF-8 mark or is valid UTF-8,
'otherwise the machine's code page (LANGUAGE.md, "Names and source text").
Option Explicit

'Fills the unit's text from the file's bytes. Records an error in the unit when it cannot.
Public Sub DecodeSource(Unit As SourceUnit, Bytes() As Byte, ByVal Count As Long)
  Dim BadByte As Long
  Dim Line As Long
  Dim Column As Long

  If (Count >= 3) Then
    If ((Bytes(0) = &HEF) And (Bytes(1) = &HBB) And (Bytes(2) = &HBF)) Then
      BadByte = DecodeUtf8(Bytes, 3, Count, Unit.Text, Unit.TextLength)
      If (BadByte >= 0) Then
        PlaceOfIndex Unit, Unit.TextLength, Line, Column
        SetError Unit, "The file starts with the UTF-8 mark, but this is not valid UTF-8 (byte " & CStr(BadByte + 1) & " of the file).", Line, Column
      End If
      Exit Sub
    End If
  End If
  If (DecodeUtf8(Bytes, 0, Count, Unit.Text, Unit.TextLength) >= 0) Then
    Unit.TextLength = TextToCodePoints(HostCodePageToText(Bytes, Count), Unit.Text)
  End If
End Sub

'Decodes UTF-8 from byte Start up to Count into code points (from 0) and sets Length. Returns -1, or the
'number of the first byte that is not valid UTF-8 (overlong forms, surrogates and values above U+10FFFF
'are not valid); then the code points before it are kept.
Private Function DecodeUtf8(Bytes() As Byte, ByVal Start As Long, ByVal Count As Long, CodePoints() As Long, ByRef Length As Long) As Long
  Dim Position As Long
  Dim Lead As Long
  Dim Needed As Long
  Dim Smallest As Long
  Dim Code As Long
  Dim Index As Long
  Dim Follow As Long

  Length = 0
  ReDim CodePoints(0 To (Count - Start)) As Long
  Position = Start
  Do While (Position < Count)
    Lead = Bytes(Position)
    If (Lead < &H80&) Then
      Code = Lead
      Needed = 0
    ElseIf ((Lead And &HE0&) = &HC0&) Then
      Code = (Lead And &H1F&)
      Needed = 1
      Smallest = &H80&
    ElseIf ((Lead And &HF0&) = &HE0&) Then
      Code = (Lead And &HF&)
      Needed = 2
      Smallest = &H800&
    ElseIf ((Lead And &HF8&) = &HF0&) Then
      Code = (Lead And &H7&)
      Needed = 3
      Smallest = &H10000
    Else
      DecodeUtf8 = Position
      Exit Function
    End If
    If (Needed > 0) Then
      If ((Position + Needed) >= Count) Then
        DecodeUtf8 = Position
        Exit Function
      End If
      For Index = 1 To Needed
        Follow = Bytes(Position + Index)
        If ((Follow And &HC0&) <> &H80&) Then
          DecodeUtf8 = Position
          Exit Function
        End If
        Code = ((Code * &H40&) Or (Follow And &H3F&))
      Next Index
      If ((Code < Smallest) Or (Code > &H10FFFF) Or ((Code >= &HD800&) And (Code <= &HDFFF&))) Then
        DecodeUtf8 = Position
        Exit Function
      End If
    End If
    CodePoints(Length) = Code
    Length = (Length + 1)
    Position = (Position + Needed + 1)
  Loop
  DecodeUtf8 = -1
End Function

'Finds the line and column of a code point index in the unit's text. CR LF, LF and CR end a line.
Public Sub PlaceOfIndex(Unit As SourceUnit, ByVal TextIndex As Long, ByRef Line As Long, ByRef Column As Long)
  Dim Index As Long
  Dim LineStart As Long

  Line = 1
  For Index = 0 To (TextIndex - 1)
    If (Unit.Text(Index) = 10&) Then
      Line = (Line + 1)
      LineStart = (Index + 1)
    ElseIf (Unit.Text(Index) = 13&) Then
      If ((Index + 1) < TextIndex) Then
        If (Unit.Text(Index + 1) = 10&) Then Index = (Index + 1)
      End If
      Line = (Line + 1)
      LineStart = (Index + 1)
    End If
  Next Index
  Column = ((TextIndex - LineStart) + 1)
End Sub
