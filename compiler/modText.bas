Attribute VB_Name = "modText"
'Text encoding done by UBE's own code, the same on every system (CLAUDE.md, "Keep it portable").
Option Explicit

'Encodes text as UTF-8 into Bytes and returns the number of bytes. A lone surrogate becomes U+FFFD.
Public Function EncodeUtf8(ByVal Text As String, Bytes() As Byte) As Long
  Dim Length As Long
  Dim Position As Long
  Dim Count As Long
  Dim Code As Long
  Dim NextCode As Long

  Length = Len(Text)
  If (Length = 0) Then
    EncodeUtf8 = 0
    Exit Function
  End If
  ReDim Bytes(0 To ((Length * 3&) - 1&)) As Byte
  Position = 1
  Do While (Position <= Length)
    Code = (AscW(Mid$(Text, Position, 1)) And &HFFFF&)
    If ((Code >= &HD800&) And (Code <= &HDBFF&)) Then
      NextCode = 0
      If (Position < Length) Then NextCode = (AscW(Mid$(Text, (Position + 1), 1)) And &HFFFF&)
      If ((NextCode >= &HDC00&) And (NextCode <= &HDFFF&)) Then
        Code = (&H10000 + ((Code - &HD800&) * &H400&) + (NextCode - &HDC00&))
        Position = (Position + 1)
      Else
        Code = &HFFFD&
      End If
    ElseIf ((Code >= &HDC00&) And (Code <= &HDFFF&)) Then
      Code = &HFFFD&
    End If
    If (Code < &H80&) Then
      Bytes(Count) = Code
      Count = (Count + 1)
    ElseIf (Code < &H800&) Then
      Bytes(Count) = (&HC0& Or (Code \ &H40&))
      Bytes(Count + 1) = (&H80& Or (Code And &H3F&))
      Count = (Count + 2)
    ElseIf (Code < &H10000) Then
      Bytes(Count) = (&HE0& Or (Code \ &H1000&))
      Bytes(Count + 1) = (&H80& Or ((Code \ &H40&) And &H3F&))
      Bytes(Count + 2) = (&H80& Or (Code And &H3F&))
      Count = (Count + 3)
    Else
      Bytes(Count) = (&HF0& Or (Code \ &H40000))
      Bytes(Count + 1) = (&H80& Or ((Code \ &H1000&) And &H3F&))
      Bytes(Count + 2) = (&H80& Or ((Code \ &H40&) And &H3F&))
      Bytes(Count + 3) = (&H80& Or (Code And &H3F&))
      Count = (Count + 4)
    End If
    Position = (Position + 1)
  Loop
  EncodeUtf8 = Count
End Function

'Returns Length code points from Start (from 0) as text; code points above U+FFFF become surrogate pairs.
Public Function CodePointsToText(CodePoints() As Long, ByVal Start As Long, ByVal Length As Long) As String
  Dim Index As Long
  Dim Code As Long
  Dim Text As String
  Dim Size As Long
  Dim Position As Long

  'The text is made at its full size first and filled in, so long texts take linear time.
  For Index = Start To (Start + Length - 1)
    If (CodePoints(Index) >= &H10000) Then Size = (Size + 2) Else Size = (Size + 1)
  Next Index
  Text = String$(Size, " ")
  Position = 1
  For Index = Start To (Start + Length - 1)
    Code = CodePoints(Index)
    If (Code >= &H10000) Then
      Code = (Code - &H10000)
      Mid$(Text, Position, 1) = ChrW$(&HD800& + (Code \ &H400&))
      Mid$(Text, (Position + 1), 1) = ChrW$(&HDC00& + (Code And &H3FF&))
      Position = (Position + 2)
    Else
      Mid$(Text, Position, 1) = ChrW$(Code)
      Position = (Position + 1)
    End If
  Next Index
  CodePointsToText = Text
End Function

'Converts text into code points (from 0) and returns how many; surrogate pairs become one code point.
Public Function TextToCodePoints(ByVal Text As String, CodePoints() As Long) As Long
  Dim Bytes() As Byte
  Dim Units As Long
  Dim Index As Long
  Dim Code As Long
  Dim NextCode As Long
  Dim Count As Long

  Units = Len(Text)
  If (Units = 0) Then Exit Function
  Bytes = Text
  ReDim CodePoints(0 To (Units - 1)) As Long
  Index = 0
  Do While (Index < Units)
    Code = (Bytes(Index * 2&) Or (Bytes((Index * 2&) + 1&) * 256&))
    If ((Code >= &HD800&) And (Code <= &HDBFF&) And ((Index + 1) < Units)) Then
      NextCode = (Bytes((Index + 1) * 2&) Or (Bytes(((Index + 1) * 2&) + 1&) * 256&))
      If ((NextCode >= &HDC00&) And (NextCode <= &HDFFF&)) Then
        Code = (&H10000 + ((Code - &HD800&) * &H400&) + (NextCode - &HDC00&))
        Index = (Index + 1)
      End If
    End If
    CodePoints(Count) = Code
    Count = (Count + 1)
    Index = (Index + 1)
  Loop
  TextToCodePoints = Count
End Function

'Returns a name with A-Z made lower case, for comparing names; nothing else changes (no regional settings).
Public Function FoldName(ByVal Text As String) As String
  Dim Index As Long
  Dim Code As Long

  For Index = 1 To Len(Text)
    Code = AscW(Mid$(Text, Index, 1))
    If ((Code >= 65) And (Code <= 90)) Then Mid$(Text, Index, 1) = ChrW$(Code + 32)
  Next Index
  FoldName = Text
End Function

'Returns a hash of a text, below 2^24, so nothing overflows, for the compiler's tables of names and labels.
'Every character counts in every bit: the remainder by a prime keeps them all (cutting off the high bits
'instead kept only the last few characters, and names with the same ending, as thousands in the Windows API
'declarations have, all met in one slot).
Public Function HashOf(ByVal Text As String) As Long
  Dim Index As Long
  Dim Hash As Long

  Hash = 5381
  For Index = 1 To Len(Text)
    Hash = (((Hash * 31&) + (AscW(Mid$(Text, Index, 1)) And &HFFFF&)) Mod 16777213)
  Next Index
  HashOf = Hash
End Function

'Tells whether a lower-case word is a keyword of VB6 or UBE, which cannot be used as a name.
Public Function IsKeyword(ByVal Folded As String) As Boolean
  Select Case Folded
    Case "and", "as", "asm", "boolean", "byref", "byte", "byval", "call", "callnew", "case", "const", "currency", _
         "date", "declare", "dim", "do", "double", "each", "else", "elseif", "end", "enum", "eqv", "erase", "error", _
         "event", "exit", "false", "for", "friend", "function", "get", "global", "gosub", "goto", "if", "imp", _
         "implements", "in", "integer", "intrinsic", "is", "len", "lenb", "let", "lib", "like", "long", "longlong", "longptr", _
         "loop", "lset", "me", "mod", "native", "new", "next", "not", "nothing", "on", "option", "optional", "or", _
         "paramarray", "preserve", "private", "property", "public", "raiseevent", "redim", "rem", "resume", _
         "return", "rset", "select", "set", "single", "static", "step", "stop", "string", "sub", "synclock", _
         "then", "to", "true", "type", "typeof", "until", "variant", "wend", "while", "with", "withevents", "xor"
      IsKeyword = True
  End Select
End Function

'Returns a code point written as U+XXXX (at least four hex digits).
Public Function CodePointName(ByVal Code As Long) As String
  Dim Digits As String

  Digits = Hex$(Code)
  If (Len(Digits) < 4) Then Digits = (String$((4 - Len(Digits)), "0") & Digits)
  CodePointName = "U+" & Digits
End Function

'Tells whether a code point is invisible or a special space. Such characters are never accepted anywhere in
'UBE source (LANGUAGE.md, "Names and source text"); tab, LF and CR are the only control characters allowed.
Public Function IsInvisible(ByVal Code As Long) As Boolean
  Select Case Code
    Case 9&, 10&, 13&
      IsInvisible = False
    Case 0& To 31&, &H7F& To &HA0&, &HAD&, &H34F&, &H61C&, &H115F&, &H1160&, &H17B4&, &H17B5&, &H180B& To &H180F&, _
         &H2000& To &H200F&, &H2028& To &H202F&, &H205F& To &H206F&, &H3000&, &H3164&, &HFE00& To &HFE0F&, &HFEFF&, _
         &HFFA0&, &HFFF0& To &HFFFB&, &H1D173& To &H1D17A&, &HE0000& To &HE0FFF&
      IsInvisible = True
  End Select
End Function
