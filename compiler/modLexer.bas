Attribute VB_Name = "modLexer"
'Splits a unit's text into tokens: names, whole numbers, strings, symbols and line ends. Comments are
'skipped. Every character is checked, comments and strings included: invisible ones are refused.
Option Explicit

'Fills the unit's tokens from its text. Stops at the first error, which it records in the unit.
Public Sub ScanTokens(Unit As SourceUnit)
  Dim Position As Long
  Dim Line As Long
  Dim LineStart As Long
  Dim AtLineStart As Boolean
  Dim Code As Long
  Dim Start As Long

  Line = 1
  AtLineStart = True
  Do While (Position < Unit.TextLength)
    Code = Unit.Text(Position)
    Start = Position
    If IsInvisible(Code) Then
      SetError Unit, "The character " & CodePointName(Code) & " is invisible or a special space; it is never allowed in UBE source.", Line, ((Position - LineStart) + 1)
      Exit Sub
    End If
    Select Case Code
      Case 32&, 9&
        Position = (Position + 1)
      Case 13&, 10&
        AddToken Unit, TOKEN_END_OF_LINE, Position, 1, Line, ((Position - LineStart) + 1)
        Position = (Position + 1)
        If (Code = 13&) And (Position < Unit.TextLength) Then
          If (Unit.Text(Position) = 10&) Then Position = (Position + 1)
        End If
        Line = (Line + 1)
        LineStart = Position
        AtLineStart = True
      Case 39&  ' a comment: '
        If Not SkipComment(Unit, Position, Line, LineStart) Then Exit Sub
      Case 34&  ' a string: "
        If Not ScanString(Unit, Position, Line, LineStart) Then Exit Sub
        AtLineStart = False
      Case 48& To 57&
        If Not ScanNumber(Unit, Position, Line, LineStart) Then Exit Sub
        AtLineStart = False
      Case 38&  ' &: hex and octal numbers start with it
        If ((Position + 1) < Unit.TextLength) Then
          Select Case Unit.Text(Position + 1)
            Case 72&, 104&, 79&, 111&  ' H h O o
              SetError Unit, "Hex and octal numbers (&H and &O) are not supported yet.", Line, ((Position - LineStart) + 1)
              Exit Sub
          End Select
        End If
        AddToken Unit, TOKEN_SYMBOL, Position, 1, Line, ((Position - LineStart) + 1)
        Position = (Position + 1)
        AtLineStart = False
      Case 95&  ' _: at the end of a line it continues the line
        If IsLineContinuation(Unit, Position) Then
          SetError Unit, "Line continuation (_ at the end of a line) is not supported yet.", Line, ((Position - LineStart) + 1)
        Else
          SetError Unit, "A name cannot start with _.", Line, ((Position - LineStart) + 1)
        End If
        Exit Sub
      Case 40&, 41&, 42&, 43&, 44&, 45&, 46&, 47&, 58&, 59&, 60&, 61&, 62&, 92&, 94&, 35&  ' ( ) * + , - . / : ; < = > \ ^ #
        AddToken Unit, TOKEN_SYMBOL, Position, 1, Line, ((Position - LineStart) + 1)
        Position = (Position + 1)
        AtLineStart = False
      Case Else
        If IsNameStart(Code) Then
          Do While (Position < Unit.TextLength)
            If Not IsNamePart(Unit.Text(Position)) Then Exit Do
            If IsInvisible(Unit.Text(Position)) Then Exit Do
            Position = (Position + 1)
          Loop
          AddToken Unit, TOKEN_NAME, Start, (Position - Start), Line, ((Start - LineStart) + 1)
          If (AtLineStart And TokenIs(Unit, Unit.TokenCount, "rem")) Then
            Unit.TokenCount = (Unit.TokenCount - 1)
            If Not SkipComment(Unit, Position, Line, LineStart) Then Exit Sub
          Else
            AtLineStart = False
          End If
        Else
          SetError Unit, "The character " & CodePointsToText(Unit.Text, Position, 1) & " (" & CodePointName(Code) & ") cannot be used here.", Line, ((Position - LineStart) + 1)
          Exit Sub
        End If
    End Select
  Loop
  If (Unit.TokenCount > 0) Then
    If (Unit.Tokens(Unit.TokenCount).Kind <> TOKEN_END_OF_LINE) Then AddToken Unit, TOKEN_END_OF_LINE, Position, 0, Line, ((Position - LineStart) + 1)
  End If
  AddToken Unit, TOKEN_END_OF_FILE, Position, 0, Line, ((Position - LineStart) + 1)
End Sub

'Skips a comment up to the line end, checking every character. Returns False after an error.
Private Function SkipComment(Unit As SourceUnit, ByRef Position As Long, ByVal Line As Long, ByVal LineStart As Long) As Boolean
  Dim Code As Long

  Do While (Position < Unit.TextLength)
    Code = Unit.Text(Position)
    If ((Code = 13&) Or (Code = 10&)) Then Exit Do
    If IsInvisible(Code) Then
      SetError Unit, "The character " & CodePointName(Code) & " is invisible or a special space; it is never allowed in UBE source, not even in a comment.", Line, ((Position - LineStart) + 1)
      Exit Function
    End If
    Position = (Position + 1)
  Loop
  SkipComment = True
End Function

'Reads a string in double quotes; "" inside it stands for one quote. Returns False after an error.
Private Function ScanString(Unit As SourceUnit, ByRef Position As Long, ByVal Line As Long, ByVal LineStart As Long) As Boolean
  Dim Start As Long
  Dim Code As Long

  Start = Position
  Position = (Position + 1)
  Do While (Position < Unit.TextLength)
    Code = Unit.Text(Position)
    If ((Code = 13&) Or (Code = 10&)) Then Exit Do
    If IsInvisible(Code) Then
      SetError Unit, "The character " & CodePointName(Code) & " is invisible or a special space; it is never allowed in UBE source, not even in a string.", Line, ((Position - LineStart) + 1)
      Exit Function
    End If
    Position = (Position + 1)
    If (Code = 34&) Then
      If Not IsQuoteAt(Unit, Position) Then
        AddToken Unit, TOKEN_STRING, Start, (Position - Start), Line, ((Start - LineStart) + 1)
        ScanString = True
        Exit Function
      End If
      Position = (Position + 1)
    End If
  Loop
  SetError Unit, "This string has no closing quote.", Line, ((Start - LineStart) + 1)
End Function

'Tells whether there is a double quote at Position (False at the end of the text).
Private Function IsQuoteAt(Unit As SourceUnit, ByVal Position As Long) As Boolean
  If (Position < Unit.TextLength) Then IsQuoteAt = (Unit.Text(Position) = 34&)
End Function

'Reads a whole number written in decimal digits. Returns False after an error.
Private Function ScanNumber(Unit As SourceUnit, ByRef Position As Long, ByVal Line As Long, ByVal LineStart As Long) As Boolean
  Dim Start As Long
  Dim Code As Long

  Start = Position
  Do While (Position < Unit.TextLength)
    Code = Unit.Text(Position)
    If ((Code < 48&) Or (Code > 57&)) Then Exit Do
    Position = (Position + 1)
  Loop
  If (Position < Unit.TextLength) Then
    Code = Unit.Text(Position)
    Select Case Code
      Case 46&, 69&, 101&, 68&, 100&  ' . E e D d
        SetError Unit, "Numbers with a fraction or an exponent are not supported yet.", Line, ((Start - LineStart) + 1)
        Exit Function
      Case 37&, 38&, 33&, 35&, 64&, 94&  ' % & ! # @ ^
        SetError Unit, "Type characters on numbers (such as 42&) are not supported yet.", Line, ((Start - LineStart) + 1)
        Exit Function
      Case Else
        If IsNamePart(Code) And Not IsInvisible(Code) Then
          SetError Unit, "A number cannot be followed directly by a letter.", Line, ((Start - LineStart) + 1)
          Exit Function
        End If
    End Select
  End If
  AddToken Unit, TOKEN_NUMBER, Start, (Position - Start), Line, ((Start - LineStart) + 1)
  ScanNumber = True
End Function

'Tells whether the _ at Position follows a space and ends its line (only spaces and tabs after it).
Private Function IsLineContinuation(Unit As SourceUnit, ByVal Position As Long) As Boolean
  Dim Index As Long

  If (Position = 0) Then Exit Function
  If ((Unit.Text(Position - 1) <> 32&) And (Unit.Text(Position - 1) <> 9&)) Then Exit Function
  For Index = (Position + 1) To (Unit.TextLength - 1)
    Select Case Unit.Text(Index)
      Case 32&, 9&
      Case 13&, 10&
        Exit For
      Case Else
        Exit Function
    End Select
  Next Index
  IsLineContinuation = True
End Function

'Tells whether a code point can start a name: a letter A-Z or a-z, or any character beyond ASCII.
Private Function IsNameStart(ByVal Code As Long) As Boolean
  IsNameStart = (((Code >= 65&) And (Code <= 90&)) Or ((Code >= 97&) And (Code <= 122&)) Or (Code >= 128&))
End Function

'Tells whether a code point can be part of a name: what can start one, a digit or _.
Private Function IsNamePart(ByVal Code As Long) As Boolean
  IsNamePart = (IsNameStart(Code) Or ((Code >= 48&) And (Code <= 57&)) Or (Code = 95&))
End Function
