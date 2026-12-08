Attribute VB_Name = "Tokens"
' The scanner: turns each file's text into tokens. Line ends (CR LF, LF or
' CR alone), comments, "Rem" and line continuations are handled here; the
' parser sees statement ends as LineEnd and Colon tokens.
Option Explicit

Public Const TokenEndOfFile As Long = 0&
Public Const TokenLineEnd As Long = 1&
Public Const TokenColon As Long = 2&
Public Const TokenName As Long = 3&
Public Const TokenKeyword As Long = 4&
Public Const TokenNumber As Long = 5&
Public Const TokenText As Long = 6&
Public Const TokenOperator As Long = 7&
Public Const TokenInvalid As Long = 8&

' Operators (Value of a TokenOperator).
Public Const OperatorPlus As Long = 1&
Public Const OperatorMinus As Long = 2&
Public Const OperatorStar As Long = 3&
Public Const OperatorSlash As Long = 4&
Public Const OperatorBackslash As Long = 5&
Public Const OperatorCaret As Long = 6&
Public Const OperatorAmpersand As Long = 7&
Public Const OperatorEqual As Long = 8&
Public Const OperatorLess As Long = 9&
Public Const OperatorGreater As Long = 10&
Public Const OperatorLessEqual As Long = 11&
Public Const OperatorGreaterEqual As Long = 12&
Public Const OperatorNotEqual As Long = 13&
Public Const OperatorOpen As Long = 14&
Public Const OperatorClose As Long = 15&
Public Const OperatorComma As Long = 16&
Public Const OperatorDot As Long = 17&
Public Const OperatorSemicolon As Long = 18&
Public Const OperatorBang As Long = 19&
Public Const OperatorHash As Long = 20&

' Type characters after a name or number (Suffix of a token).
Public Const SuffixNone As Long = 0&
Public Const SuffixInteger As Long = 1&
Public Const SuffixLong As Long = 2&
Public Const SuffixLongLong As Long = 3&
Public Const SuffixSingle As Long = 4&
Public Const SuffixDouble As Long = 5&
Public Const SuffixCurrency As Long = 6&
Public Const SuffixString As Long = 7&

' Number tokens: Value is the base (8, 10 or 16), or 0 for a number with a
' point or an exponent. Digits gives where the digits start and how many
' there are.
Public Type TokenRecord
    Kind As Long
    Value As Long
    Suffix As Long
    File As Long
    Start As Long
    Length As Long
    Line As Long
    Column As Long
    DigitsStart As Long
    DigitsLength As Long
End Type

Private Items() As TokenRecord
Private Total As Long
Private FirstOfFile() As Long

' Scanning state of the file in hand.
Private ScanFile As Long
Private Position As Long
Private TextLength As Long
Private LineNumber As Long
Private LineStart As Long
Private AtStatementStart As Boolean

Public Sub ClearTokens()
    Total = 0&
    ReDim Items(0& To 1023&)
    ReDim FirstOfFile(0& To 0&)
End Sub

Public Function TokenKind(ByVal Token As Long) As Long
    TokenKind = Items(Token).Kind
End Function

Public Function TokenValue(ByVal Token As Long) As Long
    TokenValue = Items(Token).Value
End Function

Public Function TokenSuffix(ByVal Token As Long) As Long
    TokenSuffix = Items(Token).Suffix
End Function

Public Function TokenFile(ByVal Token As Long) As Long
    TokenFile = Items(Token).File
End Function

Public Function TokenLine(ByVal Token As Long) As Long
    TokenLine = Items(Token).Line
End Function

Public Function TokenColumn(ByVal Token As Long) As Long
    TokenColumn = Items(Token).Column
End Function

' The token's text as written.
Public Function TokenSpelling(ByVal Token As Long) As String
    TokenSpelling = SourceFiles.TextRange(Items(Token).File, Items(Token).Start, Items(Token).Length)
End Function

' A name token's text without type character or brackets.
Public Function TokenNameText(ByVal Token As Long) As String
    TokenNameText = SourceFiles.TextRange(Items(Token).File, Items(Token).DigitsStart, Items(Token).DigitsLength)
End Function

' A number token's digits (without &H, &O or type character).
Public Function TokenDigits(ByVal Token As Long) As String
    TokenDigits = SourceFiles.TextRange(Items(Token).File, Items(Token).DigitsStart, Items(Token).DigitsLength)
End Function

' The text inside a text token's quotes, with "" made ".
Public Function TokenTextValue(ByVal Token As Long) As String
    Dim Inner As String
    Dim Index As Long
    Dim Result As TextBuilder
    Inner = SourceFiles.TextRange(Items(Token).File, Items(Token).Start + 1&, Items(Token).Length - 2&)
    Index = 1&
    Do While Index <= Len(Inner)
        TextBuffer.TextAppend Result, Mid$(Inner, Index, 1&)
        If Mid$(Inner, Index, 1&) = """" Then Index = Index + 1&
        Index = Index + 1&
    Loop
    TokenTextValue = TextBuffer.TextOf(Result)
End Function

' The first token of a file.
Public Function FileFirstToken(ByVal File As Long) As Long
    FileFirstToken = FirstOfFile(File)
End Function

' Scans one file and appends its tokens; the last is TokenEndOfFile.
Public Sub ScanSourceFile(ByVal File As Long)
    Dim Code As Long
    If File > UBound(FirstOfFile) Then ReDim Preserve FirstOfFile(0& To File)
    FirstOfFile(File) = Total
    ScanFile = File
    Position = 1&
    TextLength = Len(SourceFiles.FileText(File))
    LineNumber = 1&
    LineStart = 1&
    AtStatementStart = True
    Do While Position <= TextLength
        Code = SourceFiles.CharAt(File, Position)
        If Code = 32& Or Code = 9& Then
            Position = Position + 1&
        ElseIf Code = 13& Or Code = 10& Then
            ScanLineEnd
        ElseIf Code = 95& And IsContinuation() Then
            SkipContinuation
        ElseIf Code = 39& Then
            SkipToLineEnd
        ElseIf Code = 58& Then
            AddToken TokenColon, 0&, Position, 1&
            Position = Position + 1&
            AtStatementStart = True
        ElseIf Code = 34& Then
            ScanText
        ElseIf TextTools.IsAsciiLetter(Code) Or TextTools.IsOtherLetter(Code) Then
            ScanName
        ElseIf Code = 91& Then
            ScanBracketName
        ElseIf TextTools.IsDigit(Code) Or (Code = 46& And TextTools.IsDigit(SourceFiles.CharAt(File, Position + 1&))) Then
            ScanNumber
        ElseIf Code = 38& And IsRadixStart() Then
            ScanRadixNumber
        Else
            ScanOperator Code
        End If
    Loop
    AddToken TokenLineEnd, 0&, Position, 0&
    AddToken TokenEndOfFile, 0&, Position, 0&
End Sub

Private Function AddToken(ByVal Kind As Long, ByVal Value As Long, ByVal Start As Long, ByVal Length As Long) As Long
    If Total > UBound(Items) Then ReDim Preserve Items(0& To Total * 2&)
    Items(Total).Kind = Kind
    Items(Total).Value = Value
    Items(Total).Suffix = SuffixNone
    Items(Total).File = ScanFile
    Items(Total).Start = Start
    Items(Total).Length = Length
    Items(Total).Line = LineNumber
    Items(Total).Column = Start - LineStart + 1&
    Items(Total).DigitsStart = Start
    Items(Total).DigitsLength = Length
    AddToken = Total
    Total = Total + 1&
    If Kind <> TokenLineEnd And Kind <> TokenColon Then AtStatementStart = False
End Function

Private Sub ScanLineEnd()
    Dim Code As Long
    Code = SourceFiles.CharAt(ScanFile, Position)
    AddToken TokenLineEnd, 0&, Position, 1&
    Position = Position + 1&
    If Code = 13& And SourceFiles.CharAt(ScanFile, Position) = 10& Then Position = Position + 1&
    LineNumber = LineNumber + 1&
    LineStart = Position
    AtStatementStart = True
End Sub

Private Sub SkipToLineEnd()
    Dim Code As Long
    Do While Position <= TextLength
        Code = SourceFiles.CharAt(ScanFile, Position)
        If Code = 13& Or Code = 10& Then Exit Sub
        Position = Position + 1&
    Loop
End Sub

' True when the "_" at Position follows a space and ends its line.
Private Function IsContinuation() As Boolean
    Dim Look As Long
    Dim Code As Long
    IsContinuation = False
    If Position = LineStart Then Exit Function
    Code = SourceFiles.CharAt(ScanFile, Position - 1&)
    If Code <> 32& And Code <> 9& Then Exit Function
    Look = Position + 1&
    Do
        Code = SourceFiles.CharAt(ScanFile, Look)
        If Code = 32& Or Code = 9& Then
            Look = Look + 1&
        Else
            Exit Do
        End If
    Loop
    IsContinuation = (Code = 13& Or Code = 10& Or Code = -1&)
End Function

Private Sub SkipContinuation()
    Dim Code As Long
    Position = Position + 1&
    Do
        Code = SourceFiles.CharAt(ScanFile, Position)
        If Code = 32& Or Code = 9& Then
            Position = Position + 1&
        Else
            Exit Do
        End If
    Loop
    If Code = 13& Then
        Position = Position + 1&
        If SourceFiles.CharAt(ScanFile, Position) = 10& Then Position = Position + 1&
    ElseIf Code = 10& Then
        Position = Position + 1&
    End If
    LineNumber = LineNumber + 1&
    LineStart = Position
End Sub

Private Sub ScanText()
    Dim Start As Long
    Dim Code As Long
    Start = Position
    Position = Position + 1&
    Do
        Code = SourceFiles.CharAt(ScanFile, Position)
        If Code = -1& Or Code = 13& Or Code = 10& Then
            AddToken TokenInvalid, 0&, Start, Position - Start
            Exit Sub
        End If
        Position = Position + 1&
        If Code = 34& Then
            If SourceFiles.CharAt(ScanFile, Position) = 34& Then
                Position = Position + 1&
            Else
                Exit Do
            End If
        End If
    Loop
    AddToken TokenText, 0&, Start, Position - Start
End Sub

Private Function IsNameCharacter(ByVal Code As Long) As Boolean
    IsNameCharacter = TextTools.IsAsciiLetter(Code) Or TextTools.IsDigit(Code) Or Code = 95& Or TextTools.IsOtherLetter(Code)
End Function

Private Sub ScanName()
    Dim Start As Long
    Dim NameLength As Long
    Dim Token As Long
    Dim Keyword As Long
    Dim WasStatementStart As Boolean
    WasStatementStart = AtStatementStart
    Start = Position
    Do While IsNameCharacter(SourceFiles.CharAt(ScanFile, Position))
        Position = Position + 1&
    Loop
    NameLength = Position - Start
    Keyword = Keywords.KeywordOf(TextTools.AsciiLower(SourceFiles.TextRange(ScanFile, Start, NameLength)))
    If WasStatementStart And NameLength = 3& And TextTools.AsciiLower(SourceFiles.TextRange(ScanFile, Start, 3&)) = "rem" Then
        SkipToLineEnd
        Exit Sub
    End If
    If Keyword <> Keywords.KeywordNone Then
        Token = AddToken(TokenKeyword, Keyword, Start, NameLength)
    Else
        Token = AddToken(TokenName, 0&, Start, NameLength)
    End If
    Items(Token).Suffix = ReadSuffix()
    Items(Token).Length = Position - Start
    Items(Token).DigitsStart = Start
    Items(Token).DigitsLength = NameLength
    ' A statement starts after Then and Else (If c Then Rem note).
    If Keyword = Keywords.KeywordThen Or Keyword = Keywords.KeywordElse Then AtStatementStart = True
End Sub

Private Sub ScanBracketName()
    Dim Start As Long
    Dim Code As Long
    Dim Token As Long
    Start = Position
    Position = Position + 1&
    Do
        Code = SourceFiles.CharAt(ScanFile, Position)
        If Code = -1& Or Code = 13& Or Code = 10& Then
            AddToken TokenInvalid, 0&, Start, Position - Start
            Exit Sub
        End If
        Position = Position + 1&
        If Code = 93& Then Exit Do
    Loop
    Token = AddToken(TokenName, 0&, Start, Position - Start)
    Items(Token).DigitsStart = Start + 1&
    Items(Token).DigitsLength = Position - Start - 2&
    Items(Token).Suffix = ReadSuffix()
    Items(Token).Length = Position - Start
End Sub

' Reads a type character right after a name or number, if there is one. A
' "!" followed by a name is the bang operator, not a type character.
Private Function ReadSuffix() As Long
    Dim Code As Long
    Dim NextCode As Long
    ReadSuffix = SuffixNone
    Code = SourceFiles.CharAt(ScanFile, Position)
    NextCode = SourceFiles.CharAt(ScanFile, Position + 1&)
    Select Case Code
    Case 37&
        ReadSuffix = SuffixInteger
        Position = Position + 1&
    Case 38&
        If NextCode = 38& Then
            ReadSuffix = SuffixLongLong
            Position = Position + 2&
        Else
            ReadSuffix = SuffixLong
            Position = Position + 1&
        End If
    Case 33&
        If Not (TextTools.IsAsciiLetter(NextCode) Or NextCode = 91&) Then
            ReadSuffix = SuffixSingle
            Position = Position + 1&
        End If
    Case 35&
        ReadSuffix = SuffixDouble
        Position = Position + 1&
    Case 64&
        ReadSuffix = SuffixCurrency
        Position = Position + 1&
    Case 36&
        ReadSuffix = SuffixString
        Position = Position + 1&
    End Select
End Function

Private Sub ScanNumber()
    Dim Start As Long
    Dim Code As Long
    Dim IsWhole As Boolean
    Dim Token As Long
    Dim DigitsEnd As Long
    Start = Position
    IsWhole = True
    Do While TextTools.IsDigit(SourceFiles.CharAt(ScanFile, Position))
        Position = Position + 1&
    Loop
    If SourceFiles.CharAt(ScanFile, Position) = 46& Then
        IsWhole = False
        Position = Position + 1&
        Do While TextTools.IsDigit(SourceFiles.CharAt(ScanFile, Position))
            Position = Position + 1&
        Loop
    End If
    Code = SourceFiles.CharAt(ScanFile, Position)
    If Code = 69& Or Code = 101& Or Code = 68& Or Code = 100& Then
        Code = SourceFiles.CharAt(ScanFile, Position + 1&)
        If TextTools.IsDigit(Code) Or ((Code = 43& Or Code = 45&) And TextTools.IsDigit(SourceFiles.CharAt(ScanFile, Position + 2&))) Then
            IsWhole = False
            Position = Position + 2&
            Do While TextTools.IsDigit(SourceFiles.CharAt(ScanFile, Position))
                Position = Position + 1&
            Loop
        End If
    End If
    DigitsEnd = Position
    If IsWhole Then
        Token = AddToken(TokenNumber, 10&, Start, 0&)
    Else
        Token = AddToken(TokenNumber, 0&, Start, 0&)
    End If
    Items(Token).DigitsStart = Start
    Items(Token).DigitsLength = DigitsEnd - Start
    Items(Token).Suffix = ReadSuffix()
    Items(Token).Length = Position - Start
End Sub

' True when the "&" at Position starts &H or &O.
Private Function IsRadixStart() As Boolean
    Dim Code As Long
    Code = SourceFiles.CharAt(ScanFile, Position + 1&)
    IsRadixStart = (Code = 72& Or Code = 104& Or Code = 79& Or Code = 111&)
End Function

Private Sub ScanRadixNumber()
    Dim Start As Long
    Dim Code As Long
    Dim Radix As Long
    Dim Token As Long
    Dim DigitsStart As Long
    Start = Position
    Code = SourceFiles.CharAt(ScanFile, Position + 1&)
    If Code = 72& Or Code = 104& Then Radix = 16& Else Radix = 8&
    Position = Position + 2&
    DigitsStart = Position
    Do While IsNameCharacter(SourceFiles.CharAt(ScanFile, Position))
        Position = Position + 1&
    Loop
    Token = AddToken(TokenNumber, Radix, Start, 0&)
    Items(Token).DigitsStart = DigitsStart
    Items(Token).DigitsLength = Position - DigitsStart
    Items(Token).Suffix = ReadSuffix()
    Items(Token).Length = Position - Start
End Sub

Private Sub ScanOperator(ByVal Code As Long)
    Dim NextCode As Long
    Dim Operator As Long
    Dim Length As Long
    NextCode = SourceFiles.CharAt(ScanFile, Position + 1&)
    Length = 1&
    Select Case Code
    Case 43&: Operator = OperatorPlus
    Case 45&: Operator = OperatorMinus
    Case 42&: Operator = OperatorStar
    Case 47&: Operator = OperatorSlash
    Case 92&: Operator = OperatorBackslash
    Case 94&: Operator = OperatorCaret
    Case 38&: Operator = OperatorAmpersand
    Case 61&: Operator = OperatorEqual
    Case 60&
        If NextCode = 61& Then
            Operator = OperatorLessEqual
            Length = 2&
        ElseIf NextCode = 62& Then
            Operator = OperatorNotEqual
            Length = 2&
        Else
            Operator = OperatorLess
        End If
    Case 62&
        If NextCode = 61& Then
            Operator = OperatorGreaterEqual
            Length = 2&
        Else
            Operator = OperatorGreater
        End If
    Case 40&: Operator = OperatorOpen
    Case 41&: Operator = OperatorClose
    Case 44&: Operator = OperatorComma
    Case 46&: Operator = OperatorDot
    Case 59&: Operator = OperatorSemicolon
    Case 33&: Operator = OperatorBang
    Case 35&: Operator = OperatorHash
    Case Else
        AddToken TokenInvalid, 0&, Position, 1&
        Position = Position + 1&
        Exit Sub
    End Select
    AddToken TokenOperator, Operator, Position, Length
    Position = Position + Length
End Sub
