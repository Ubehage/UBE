Attribute VB_Name = "SourceScan"
' P3, Scan (Target-Design 6.3): the tokens of one source file's text, one work
' item per file. A token is 12 bytes (Kind, Flags, Start and Length, the start
' a UTF-16 offset from 0). Comments, line continuations and line ends are
' tokens and spaces are the gaps between tokens, so the tokens and the text
' reproduce the file exactly.
'
' The scanner reserves no word (S4, spec 3.14): every word is a Word token with
' its keyword number in Flags (Keywords), and the parser decides. The rules
' measured in VB6: a comment that ends in a space and _ goes on in the next
' line (S2); nothing but spaces may follow a continuation _ (S3); a name has 1
' to 255 characters (S6) and may hold letters outside ASCII (S7); D is an
' exponent letter like E (S11); operator words need no space next to a
' bracket, number or name (E8), which follows from scanning words by their
' characters; # starts a date only if the text up to the next # on the line
' reads as a date (Put #1, , #1/1/2000#). "Asm" alone on a line starts a block
' whose lines become one AsmText token only when a later line of the same
' procedure is "End Asm" (6.3).
'
' A work item writes only its own file's list; the faults it finds are kept
' there and reported by ReportScanProblems after the job.
'
' Shared source: this module keeps to the profile of Target-Design 5.7.
Option Explicit

Public Enum TokenKind
    TokenWord = 1
    TokenNumber = 2
    TokenString = 3
    TokenDate = 4
    TokenComment = 5
    TokenContinuation = 6
    TokenLineEnd = 7
    TokenColon = 8
    TokenAsmText = 9
    TokenInvalid = 10
    TokenOpenParen = 11
    TokenCloseParen = 12
    TokenComma = 13
    TokenDot = 14
    TokenBang = 15
    TokenHash = 16
    TokenAmpersand = 17
    TokenPlus = 18
    TokenMinus = 19
    TokenStar = 20
    TokenSlash = 21
    TokenBackslash = 22
    TokenCaret = 23
    TokenEqual = 24
    TokenLess = 25
    TokenGreater = 26
    TokenLessEqual = 27
    TokenGreaterEqual = 28
    TokenNotEqual = 29
    TokenColonEqual = 30
    TokenSemicolon = 31
    TokenQuestion = 32
    ' A #If, #ElseIf, #Else, #End If or #Const line (P2, Directives), and the
    ' lines of a part #If leaves out, as one token each.
    TokenDirective = 33
    TokenInactiveText = 34
End Enum

' A word's or a number's type suffix, in Flags \ SuffixUnit.
Public Enum TypeSuffix
    SuffixNone = 0
    SuffixInteger = 1               ' %
    SuffixLong = 2                  ' &
    SuffixSingle = 3                ' !
    SuffixDouble = 4                ' #
    SuffixCurrency = 5              ' @
    SuffixString = 6                ' $
    SuffixLongLong = 7              ' &&
End Enum

' The layout of Flags. A word: keyword number + suffix * SuffixUnit, plus
' FlagBracketed for a [name]. A number: its base (0 decimal, 1 hex, 2 octal),
' plus FlagFloating for a point or exponent, FlagExponentD for a D exponent,
' plus suffix * SuffixUnit.
Public Const SuffixUnit As Long = 1024
Public Const FlagBracketed As Long = 16384
Public Const NumberHex As Long = 1
Public Const NumberOctal As Long = 2
Public Const FlagFloating As Long = 4
Public Const FlagExponentD As Long = 8

Public Type SourceToken
    Kind As Integer
    Flags As Integer
    Start As Long
    Length As Long
End Type

' A fault found while scanning, reported after the job.
Public Type ScanProblem
    Code As Long
    Start As Long
    Length As Long
End Type

' The tokens and faults of one file.
Public Type TokenList
    Items() As SourceToken
    Count As Long
    Problems() As ScanProblem
    ProblemCount As Long
End Type

Private Const LongestName As Long = 255

Private Lists() As TokenList
Private ListTotal As Long

' Makes room for the token lists of FileCount files and builds the keyword
' table, before the job runs.
Public Sub PrepareScan(ByVal FileCount As Long)
    Keywords.PrepareKeywords
    Erase Lists
    ListTotal = FileCount
    If FileCount > 0 Then ReDim Lists(0 To FileCount - 1)
End Sub

' Scans the text of file File into its token list. Starts and LineCount are
' the file's line table.
Public Sub ScanText(Text As String, Starts() As Long, ByVal LineCount As Long, ByVal File As Long)
    Dim Position As Long
    Dim Length As Long
    Dim Code As Long
    Dim AtStatement As Boolean
    Dim Finish As Long
    Dim AsmStart As Long
    Dim AsmLength As Long
    Length = Len(Text)
    Lists(File).Count = 0
    Lists(File).ProblemCount = 0
    ReDim Lists(File).Items(0 To 63)
    ReDim Lists(File).Problems(0 To 3)
    AtStatement = True
    AsmStart = -1
    Position = 1
    Do While Position <= Length
        Code = CodeAt(Text, Position)
        ' The body of an Asm procedure, found at its first line (ScanAsmProcedure).
        If Position - 1 = AsmStart Then
            AddToken File, TokenAsmText, 0, AsmStart, AsmLength
            Position = AsmStart + AsmLength + 1
            AsmStart = -1
            AtStatement = True
            Code = -2
        End If
        Select Case Code
        Case -2
            ' Scanning goes on at the line after the assembly.
        Case 32, 9
            Position = Position + 1
        Case 13, 10
            Finish = LineEndAfter(Text, Position)
            AddToken File, TokenLineEnd, 0, Position - 1, Finish - Position
            Position = Finish
            AtStatement = True
        Case 39
            Finish = CommentEnd(Text, Position)
            AddToken File, TokenComment, 0, Position - 1, Finish - Position
            Position = Finish
        Case 34
            Position = ScanString(Text, Position, File)
            AtStatement = False
        Case 35
            Position = ScanHash(Text, Position, File)
            AtStatement = False
        Case 38
            Position = ScanAmpersand(Text, Position, File)
            AtStatement = False
        Case 91
            Position = ScanBracketName(Text, Position, File)
            AtStatement = False
        Case 95
            Position = ScanUnderscore(Text, Position, File)
        Case 48 To 57
            Position = ScanNumber(Text, Position, File)
            AtStatement = False
        Case 46
            Code = CodeAt(Text, Position + 1)
            If Code >= 48 And Code <= 57 Then
                Position = ScanNumber(Text, Position, File)
            Else
                AddToken File, TokenDot, 0, Position - 1, 1
                Position = Position + 1
            End If
            AtStatement = False
        Case Else
            If IsNameStart(Code) Then
                Position = ScanWord(Text, Position, File, AtStatement, Starts, LineCount, AsmStart, AsmLength)
            Else
                Position = ScanOperator(Text, Position, File, AtStatement)
            End If
        End Select
    Loop
End Sub

' The count of tokens of a file.
Public Function TokenCount(ByVal File As Long) As Long
    If File >= 0 And File < ListTotal Then TokenCount = Lists(File).Count
End Function

' Token Index of a file.
Public Sub GetToken(ByVal File As Long, ByVal Index As Long, Token As SourceToken)
    Token = Lists(File).Items(Index)
End Sub

' A copy of a file's tokens, for the parser (P4).
Public Sub CopyTokens(ByVal File As Long, Tokens() As SourceToken, Count As Long)
    Tokens = Lists(File).Items
    Count = Lists(File).Count
End Sub

' Tells whether a line of a file starts with #, the only lines P2 can have work for.
Public Function HasHashLine(ByVal File As Long) As Boolean
    Dim Index As Long
    Dim LineStart As Boolean
    LineStart = True
    For Index = 0 To Lists(File).Count - 1
        Select Case Lists(File).Items(Index).Kind
        Case TokenHash
            If LineStart Then
                HasHashLine = True
                Exit Function
            End If
            LineStart = False
        Case TokenLineEnd
            LineStart = True
        Case Else
            LineStart = False
        End Select
    Next
End Function

' Replaces a file's tokens (P2 puts a directive line and a left-out part in one
' token each).
Public Sub ReplaceTokens(ByVal File As Long, Items() As SourceToken, ByVal Count As Long)
    Lists(File).Items = Items
    Lists(File).Count = Count
End Sub

' Drops the faults found in the text of a file's left-out parts: from
' RangeStarts(i) to before RangeEnds(i), 0-based offsets.
Public Sub DropProblemsInside(ByVal File As Long, RangeStarts() As Long, RangeEnds() As Long, ByVal RangeCount As Long)
    Dim Index As Long
    Dim Range As Long
    Dim Kept As Long
    Dim Inside As Boolean
    For Index = 0 To Lists(File).ProblemCount - 1
        Inside = False
        For Range = 0 To RangeCount - 1
            If Lists(File).Problems(Index).Start >= RangeStarts(Range) And Lists(File).Problems(Index).Start < RangeEnds(Range) Then
                Inside = True
                Exit For
            End If
        Next
        If Not Inside Then
            Lists(File).Problems(Kept) = Lists(File).Problems(Index)
            Kept = Kept + 1
        End If
    Next
    Lists(File).ProblemCount = Kept
End Sub

' Adds the faults the job found in every file to the diagnostics, in file order.
Public Sub ReportScanProblems()
    Dim File As Long
    Dim Index As Long
    For File = 0 To ListTotal - 1
        For Index = 0 To Lists(File).ProblemCount - 1
            Diagnostics.AddError Lists(File).Problems(Index).Code, File, Lists(File).Problems(Index).Start, Lists(File).Problems(Index).Length
        Next
    Next
End Sub

' The UTF-16 code of the character at a position from 1, or -1 beyond the text.
Private Function CodeAt(Text As String, ByVal Position As Long) As Long
    If Position < 1 Or Position > Len(Text) Then
        CodeAt = -1
    Else
        ' AscW gives an Integer, negative from U+8000; as a Long it is made
        ' positive, so that every comparison sees the code point.
        CodeAt = AscW(Mid$(Text, Position, 1))
        If CodeAt < 0 Then CodeAt = CodeAt + 65536
    End If
End Function

' Adds a token.
Private Sub AddToken(ByVal File As Long, ByVal Kind As Long, ByVal Flags As Long, ByVal Start As Long, ByVal Length As Long)
    Dim Count As Long
    Count = Lists(File).Count
    If Count > UBound(Lists(File).Items) Then ReDim Preserve Lists(File).Items(0 To 2 * Count - 1)
    Lists(File).Items(Count).Kind = Kind
    Lists(File).Items(Count).Flags = Flags
    Lists(File).Items(Count).Start = Start
    Lists(File).Items(Count).Length = Length
    Lists(File).Count = Count + 1
End Sub

' Records a fault.
Private Sub AddProblem(ByVal File As Long, ByVal Code As Long, ByVal Start As Long, ByVal Length As Long)
    Dim Count As Long
    Count = Lists(File).ProblemCount
    If Count > UBound(Lists(File).Problems) Then ReDim Preserve Lists(File).Problems(0 To 2 * Count - 1)
    Lists(File).Problems(Count).Code = Code
    Lists(File).Problems(Count).Start = Start
    Lists(File).Problems(Count).Length = Length
    Lists(File).ProblemCount = Count + 1
End Sub

' The position after the line end that starts at Position (CR LF, LF or CR).
Private Function LineEndAfter(Text As String, ByVal Position As Long) As Long
    If CodeAt(Text, Position) = 13 And CodeAt(Text, Position + 1) = 10 Then
        LineEndAfter = Position + 2
    Else
        LineEndAfter = Position + 1
    End If
End Function

' The position of the line end at or after Position, or Len + 1.
Private Function LineEndAt(Text As String, ByVal Position As Long) As Long
    Dim Code As Long
    Do While Position <= Len(Text)
        Code = CodeAt(Text, Position)
        If Code = 13 Or Code = 10 Then Exit Do
        Position = Position + 1
    Loop
    LineEndAt = Position
End Function

' The position after a comment that starts at Position: the end of its line,
' or, when the comment ends in a space or tab and _ (S2), the end of the
' line it continues into, and so on.
Private Function CommentEnd(Text As String, ByVal Position As Long) As Long
    Dim Finish As Long
    Dim Last As Long
    Do
        Finish = LineEndAt(Text, Position)
        Last = Finish - 1
        Do While Last >= Position
            If CodeAt(Text, Last) <> 32 And CodeAt(Text, Last) <> 9 Then Exit Do
            Last = Last - 1
        Loop
        If Last <= Position Or Finish > Len(Text) Then Exit Do
        If CodeAt(Text, Last) <> 95 Then Exit Do
        If CodeAt(Text, Last - 1) <> 32 And CodeAt(Text, Last - 1) <> 9 Then Exit Do
        Position = LineEndAfter(Text, Finish)
    Loop
    CommentEnd = Finish
End Function

' Scans a string literal. A doubled quote stands for one; the line may not end
' inside the string.
Private Function ScanString(Text As String, ByVal Position As Long, ByVal File As Long) As Long
    Dim Index As Long
    Dim Code As Long
    Index = Position + 1
    Do
        Code = CodeAt(Text, Index)
        If Code = -1 Or Code = 13 Or Code = 10 Then
            AddToken File, TokenString, 0, Position - 1, Index - Position
            AddProblem File, CodeStringNotClosed, Position - 1, Index - Position
            ScanString = Index
            Exit Function
        End If
        If Code = 34 Then
            If CodeAt(Text, Index + 1) <> 34 Then Exit Do
            Index = Index + 1
        End If
        Index = Index + 1
    Loop
    AddToken File, TokenString, 0, Position - 1, Index - Position + 1
    ScanString = Index + 1
End Function

' Scans # : a date literal when the text up to the next # on the line reads as
' a date, otherwise the # token.
Private Function ScanHash(Text As String, ByVal Position As Long, ByVal File As Long) As Long
    Dim Index As Long
    Dim Code As Long
    Index = Position + 1
    Do
        Code = CodeAt(Text, Index)
        If Code = -1 Or Code = 13 Or Code = 10 Then Exit Do
        If Code = 35 Then
            If ReadsAsDate(Mid$(Text, Position + 1, Index - Position - 1)) Then
                AddToken File, TokenDate, 0, Position - 1, Index - Position + 1
                ScanHash = Index + 1
                Exit Function
            End If
            Exit Do
        End If
        Index = Index + 1
    Loop
    AddToken File, TokenHash, 0, Position - 1, 1
    ScanHash = Position + 1
End Function

' Tells whether the text between two # reads as a date: it holds a digit, and
' only digits, / - : . , spaces and words that are month names, their first
' three letters, AM, PM, A or P; and it has a / - or : or a month name.
Private Function ReadsAsDate(Inner As String) As Boolean
    Dim Position As Long
    Dim Code As Long
    Dim WordStart As Long
    Dim HasDigit As Boolean
    Dim HasMark As Boolean
    Dim Word As String
    Position = 1
    Do While Position <= Len(Inner)
        Code = AscW(Mid$(Inner, Position, 1))
        If Code >= 48 And Code <= 57 Then
            HasDigit = True
            Position = Position + 1
        ElseIf Code = 47 Or Code = 45 Or Code = 58 Then
            HasMark = True
            Position = Position + 1
        ElseIf Code = 46 Or Code = 44 Or Code = 32 Or Code = 9 Then
            Position = Position + 1
        ElseIf (Code >= 65 And Code <= 90) Or (Code >= 97 And Code <= 122) Then
            WordStart = Position
            Do While Position <= Len(Inner)
                Code = AscW(Mid$(Inner, Position, 1))
                If Not ((Code >= 65 And Code <= 90) Or (Code >= 97 And Code <= 122)) Then Exit Do
                Position = Position + 1
            Loop
            Word = AsciiLower(Mid$(Inner, WordStart, Position - WordStart))
            Select Case Word
            Case "am", "pm", "a", "p"
            Case "january", "february", "march", "april", "may", "june", "july", "august", "september", "october", "november", "december", _
                 "jan", "feb", "mar", "apr", "jun", "jul", "aug", "sep", "oct", "nov", "dec"
                HasMark = True
            Case Else
                Exit Function
            End Select
        Else
            Exit Function
        End If
    Loop
    ReadsAsDate = HasDigit And HasMark
End Function

' Scans & : a hexadecimal (&H) or octal (&O) number, or the & token.
Private Function ScanAmpersand(Text As String, ByVal Position As Long, ByVal File As Long) As Long
    Dim Code As Long
    Dim Index As Long
    Dim Base As Long
    Code = CodeAt(Text, Position + 1)
    If Code = 72 Or Code = 104 Then
        Base = NumberHex
    ElseIf Code = 79 Or Code = 111 Then
        Base = NumberOctal
    End If
    If Base <> 0 Then
        Index = Position + 2
        Do While IsDigitOf(CodeAt(Text, Index), Base)
            Index = Index + 1
        Loop
        If Index > Position + 2 Then
            ScanAmpersand = FinishNumber(Text, Position, Index, Base, File)
            Exit Function
        End If
    ElseIf IsDigitOf(Code, NumberOctal) Then
        ' & followed by octal digits is octal too (&17).
        Index = Position + 1
        Do While IsDigitOf(CodeAt(Text, Index), NumberOctal)
            Index = Index + 1
        Loop
        ScanAmpersand = FinishNumber(Text, Position, Index, NumberOctal, File)
        Exit Function
    End If
    AddToken File, TokenAmpersand, 0, Position - 1, 1
    ScanAmpersand = Position + 1
End Function

' Tells whether a code is a digit of the base (hex or octal).
Private Function IsDigitOf(ByVal Code As Long, ByVal Base As Long) As Boolean
    If Base = NumberHex Then
        IsDigitOf = (Code >= 48 And Code <= 57) Or (Code >= 65 And Code <= 70) Or (Code >= 97 And Code <= 102)
    Else
        IsDigitOf = (Code >= 48 And Code <= 55)
    End If
End Function

' Scans a decimal number: digits, a point and digits, an exponent E or D with
' an optional sign and at least one digit, then a type suffix.
Private Function ScanNumber(Text As String, ByVal Position As Long, ByVal File As Long) As Long
    Dim Index As Long
    Dim Flags As Long
    Dim Code As Long
    Dim After As Long
    Index = Position
    Do While IsDecimalDigit(CodeAt(Text, Index))
        Index = Index + 1
    Loop
    If CodeAt(Text, Index) = 46 Then
        Flags = FlagFloating
        Index = Index + 1
        Do While IsDecimalDigit(CodeAt(Text, Index))
            Index = Index + 1
        Loop
    End If
    Code = CodeAt(Text, Index)
    If Code = 69 Or Code = 101 Or Code = 68 Or Code = 100 Then
        After = Index + 1
        If CodeAt(Text, After) = 43 Or CodeAt(Text, After) = 45 Then After = After + 1
        If IsDecimalDigit(CodeAt(Text, After)) Then
            Flags = Flags Or FlagFloating
            If Code = 68 Or Code = 100 Then Flags = Flags Or FlagExponentD
            Index = After
            Do While IsDecimalDigit(CodeAt(Text, Index))
                Index = Index + 1
            Loop
        End If
    End If
    ScanNumber = FinishNumber(Text, Position, Index, Flags, File)
End Function

' Adds a number token from Position to before Index with its type suffix, if
' one follows. Returns the position after it.
Private Function FinishNumber(Text As String, ByVal Position As Long, ByVal Index As Long, ByVal Flags As Long, ByVal File As Long) As Long
    Dim Suffix As Long
    Dim Size As Long
    Suffix = SuffixAt(Text, Index, Size, False)
    AddToken File, TokenNumber, Flags + Suffix * SuffixUnit, Position - 1, Index + Size - Position
    FinishNumber = Index + Size
End Function

' The type suffix at Position and its size in characters (0 when none). After
' a name, ! followed by a letter or [ is the ! operator, not a suffix.
Private Function SuffixAt(Text As String, ByVal Position As Long, Size As Long, ByVal AfterName As Boolean) As Long
    Dim Code As Long
    Dim NextCode As Long
    Size = 1
    Code = CodeAt(Text, Position)
    Select Case Code
    Case 37
        SuffixAt = SuffixInteger
    Case 38
        If CodeAt(Text, Position + 1) = 38 Then
            SuffixAt = SuffixLongLong
            Size = 2
        Else
            SuffixAt = SuffixLong
        End If
    Case 33
        NextCode = CodeAt(Text, Position + 1)
        If AfterName And (IsNameStart(NextCode) Or NextCode = 91) Then
            Size = 0
        Else
            SuffixAt = SuffixSingle
        End If
    Case 35
        SuffixAt = SuffixDouble
    Case 64
        SuffixAt = SuffixCurrency
    Case 36
        If AfterName Then
            SuffixAt = SuffixString
        Else
            Size = 0
        End If
    Case Else
        Size = 0
    End Select
End Function

' Scans a [name], a name written in brackets. A [ without its ] on the line is
' an invalid character.
Private Function ScanBracketName(Text As String, ByVal Position As Long, ByVal File As Long) As Long
    Dim Index As Long
    Dim Code As Long
    Index = Position + 1
    Do
        Code = CodeAt(Text, Index)
        If Code = -1 Or Code = 13 Or Code = 10 Then Exit Do
        If Code = 93 Then
            If Index > Position + 1 Then
                AddToken File, TokenWord, FlagBracketed, Position - 1, Index - Position + 1
                ScanBracketName = Index + 1
                Exit Function
            End If
            Exit Do
        End If
        Index = Index + 1
    Loop
    AddToken File, TokenInvalid, 0, Position - 1, 1
    AddProblem File, CodeInvalidCharacter, Position - 1, 1
    ScanBracketName = Position + 1
End Function

' Scans _ : a line continuation when only spaces and tabs follow it on its
' line; otherwise an invalid character, with its own message when a comment
' follows (S3).
Private Function ScanUnderscore(Text As String, ByVal Position As Long, ByVal File As Long) As Long
    Dim Index As Long
    Dim Code As Long
    Index = Position + 1
    Do
        Code = CodeAt(Text, Index)
        If Code <> 32 And Code <> 9 Then Exit Do
        Index = Index + 1
    Loop
    If Code = 13 Or Code = 10 Then
        Index = LineEndAfter(Text, Index)
        AddToken File, TokenContinuation, 0, Position - 1, Index - Position
        ScanUnderscore = Index
        Exit Function
    End If
    If Code = -1 Then
        AddToken File, TokenContinuation, 0, Position - 1, Index - Position
        ScanUnderscore = Index
        Exit Function
    End If
    AddToken File, TokenInvalid, 0, Position - 1, 1
    If Code = 39 Then
        AddProblem File, CodeContinuationNotLast, Position - 1, 1
    Else
        AddProblem File, CodeInvalidCharacter, Position - 1, 1
    End If
    ScanUnderscore = Position + 1
End Function

' Scans a word: a name, a keyword, or Rem and its comment at the start of a
' statement, and an Asm block. Returns the position after it.
Private Function ScanWord(Text As String, ByVal Position As Long, ByVal File As Long, AtStatement As Boolean, Starts() As Long, ByVal LineCount As Long, AsmStart As Long, AsmLength As Long) As Long
    Dim Index As Long
    Dim Code As Long
    Dim Suffix As Long
    Dim Size As Long
    Dim Keyword As Long
    Dim Finish As Long
    Dim WasAtStatement As Boolean
    Index = Position + 1
    Do
        Code = CodeAt(Text, Index)
        If Not (IsNameStart(Code) Or IsDecimalDigit(Code) Or Code = 95) Then Exit Do
        Index = Index + 1
    Loop
    If Index - Position > LongestName Then AddProblem File, CodeNameTooLong, Position - 1, Index - Position
    Suffix = SuffixAt(Text, Index, Size, True)
    If Suffix = SuffixNone Then Keyword = Keywords.KeywordNumberOf(AsciiLower(Mid$(Text, Position, Index - Position)))
    WasAtStatement = AtStatement
    If Keyword = KeywordRem And AtStatement Then
        Finish = CommentEnd(Text, Position)
        AddToken File, TokenComment, 0, Position - 1, Finish - Position
        ScanWord = Finish
        Exit Function
    End If
    AddToken File, TokenWord, Keyword + Suffix * SuffixUnit, Position - 1, Index + Size - Position
    ScanWord = Index + Size
    ' A statement may start after Then and Else (If c Then Rem ...).
    AtStatement = (Keyword = KeywordThen Or Keyword = KeywordElse)
    If Keyword = KeywordAsm And WasAtStatement Then
        ScanWord = ScanAsmBlock(Text, Position, Index, File, Starts, LineCount)
        ' After a block, scanning goes on at the start of the End Asm line.
        If ScanWord <> Index Then AtStatement = True
    End If
    If Keyword = KeywordAsm And ScanWord = Index Then FindAsmProcedureBody Text, Index, Starts, LineCount, AsmStart, AsmLength
End Function

' After the word Asm (ending before WordEnd): when Sub or Function follows on
' its line, the lines of the procedure after its Attribute lines and before
' its End Sub or End Function line are its assembly, one AsmText token that
' ScanText emits when it reaches the first of them (AsmStart, a 0-based
' offset, and AsmLength).
Private Sub FindAsmProcedureBody(Text As String, ByVal WordEnd As Long, Starts() As Long, ByVal LineCount As Long, AsmStart As Long, AsmLength As Long)
    Dim Position As Long
    Dim WordStart As Long
    Dim Word As String
    Dim Line As Long
    Dim Column As Long
    Dim First As Long
    Dim Candidate As Long
    Dim LineText As String
    Position = WordEnd
    Do While CodeAt(Text, Position) = 32 Or CodeAt(Text, Position) = 9
        Position = Position + 1
    Loop
    WordStart = Position
    Do While IsNameStart(CodeAt(Text, Position))
        Position = Position + 1
    Loop
    Word = AsciiLower(Mid$(Text, WordStart, Position - WordStart))
    If Word <> "sub" And Word <> "function" Then Exit Sub
    TextDecode.LineAndColumn Starts, LineCount, WordEnd - 1, Line, Column
    ' Line is the header's line from 1, so Starts(Line) starts the next line.
    First = Line
    Do While First < LineCount
        LineText = AsciiLower(TrimBlanks(LineTextAt(Text, Starts, LineCount, First)))
        If Left$(LineText, 10) <> "attribute " And Left$(LineText, 10) <> "attribute" & vbTab Then Exit Do
        First = First + 1
    Loop
    For Candidate = First To LineCount - 1
        LineText = AsciiLower(TrimBlanks(LineTextAt(Text, Starts, LineCount, Candidate)))
        If LineText = "end sub" Or LineText = "end function" Then Exit For
    Next
    If Candidate > LineCount - 1 Or First >= Candidate Then Exit Sub
    AsmStart = Starts(First)
    AsmLength = Starts(Candidate) - Starts(First)
End Sub

' After the word Asm at Position (ending before WordEnd): when it stands alone
' on its line and a later line of the same procedure is "End Asm", the lines
' between become one AsmText token. Returns where scanning goes on.
Private Function ScanAsmBlock(Text As String, ByVal Position As Long, ByVal WordEnd As Long, ByVal File As Long, Starts() As Long, ByVal LineCount As Long) As Long
    Dim Line As Long
    Dim Column As Long
    Dim Candidate As Long
    Dim LineText As String
    Dim BlockStart As Long
    Dim BlockEnd As Long
    Dim LineEnd As Long
    ScanAsmBlock = WordEnd
    TextDecode.LineAndColumn Starts, LineCount, Position - 1, Line, Column
    ' Asm must be alone on its line: only blanks before it and after it.
    If Len(TrimBlanks(Mid$(Text, Starts(Line - 1) + 1, Position - 1 - Starts(Line - 1)))) > 0 Then Exit Function
    LineEnd = LineEndAt(Text, WordEnd)
    If Len(TrimBlanks(Mid$(Text, WordEnd, LineEnd - WordEnd))) > 0 Then Exit Function
    If Line >= LineCount Then Exit Function
    For Candidate = Line To LineCount - 1
        LineText = AsciiLower(TrimBlanks(LineTextAt(Text, Starts, LineCount, Candidate)))
        If LineText = "end asm" Then Exit For
        If LineText = "end sub" Or LineText = "end function" Or LineText = "end property" Then Exit Function
    Next
    If Candidate > LineCount - 1 Then Exit Function
    ' The line end after Asm, then the lines up to End Asm as one token.
    BlockEnd = LineEndAfter(Text, LineEnd)
    AddToken File, TokenLineEnd, 0, LineEnd - 1, BlockEnd - LineEnd
    BlockStart = Starts(Line)
    If Starts(Candidate) > BlockStart Then AddToken File, TokenAsmText, 0, BlockStart, Starts(Candidate) - BlockStart
    ScanAsmBlock = Starts(Candidate) + 1
End Function

' The text of line LineIndex (from 0) without its line end.
Private Function LineTextAt(Text As String, Starts() As Long, ByVal LineCount As Long, ByVal LineIndex As Long) As String
    Dim Finish As Long
    Finish = LineEndAt(Text, Starts(LineIndex) + 1)
    LineTextAt = Mid$(Text, Starts(LineIndex) + 1, Finish - Starts(LineIndex) - 1)
End Function

' Text without spaces and tabs at either end.
Private Function TrimBlanks(Piece As String) As String
    Dim First As Long
    Dim Last As Long
    First = 1
    Last = Len(Piece)
    Do While First <= Last
        If Mid$(Piece, First, 1) <> " " And Mid$(Piece, First, 1) <> vbTab Then Exit Do
        First = First + 1
    Loop
    Do While Last >= First
        If Mid$(Piece, Last, 1) <> " " And Mid$(Piece, Last, 1) <> vbTab Then Exit Do
        Last = Last - 1
    Loop
    If Last >= First Then TrimBlanks = Mid$(Piece, First, Last - First + 1)
End Function

' Scans an operator or a punctuation mark, or an invalid character.
Private Function ScanOperator(Text As String, ByVal Position As Long, ByVal File As Long, AtStatement As Boolean) As Long
    Dim Code As Long
    Dim NextCode As Long
    Dim Kind As Long
    Dim Size As Long
    Code = CodeAt(Text, Position)
    NextCode = CodeAt(Text, Position + 1)
    Size = 1
    AtStatement = False
    Select Case Code
    Case 40
        Kind = TokenOpenParen
    Case 41
        Kind = TokenCloseParen
    Case 44
        Kind = TokenComma
    Case 33
        Kind = TokenBang
    Case 59
        Kind = TokenSemicolon
    Case 63
        Kind = TokenQuestion
    Case 43
        Kind = TokenPlus
    Case 45
        Kind = TokenMinus
    Case 42
        Kind = TokenStar
    Case 47
        Kind = TokenSlash
    Case 92
        Kind = TokenBackslash
    Case 94
        Kind = TokenCaret
    Case 61
        Kind = TokenEqual
    Case 60
        If NextCode = 61 Then
            Kind = TokenLessEqual
            Size = 2
        ElseIf NextCode = 62 Then
            Kind = TokenNotEqual
            Size = 2
        Else
            Kind = TokenLess
        End If
    Case 62
        If NextCode = 61 Then
            Kind = TokenGreaterEqual
            Size = 2
        Else
            Kind = TokenGreater
        End If
    Case 58
        If NextCode = 61 Then
            Kind = TokenColonEqual
            Size = 2
        Else
            Kind = TokenColon
            AtStatement = True
        End If
    Case Else
        Kind = TokenInvalid
        AddProblem File, CodeInvalidCharacter, Position - 1, 1
    End Select
    AddToken File, Kind, 0, Position - 1, Size
    ScanOperator = Position + Size
End Function

' Tells whether a code is a decimal digit.
Private Function IsDecimalDigit(ByVal Code As Long) As Boolean
    IsDecimalDigit = (Code >= 48 And Code <= 57)
End Function

' Tells whether a code may start a name: an ASCII letter, or a letter outside
' ASCII (S7): any character from U+00C0 but U+00D7 and U+00F7, and U+00AA,
' U+00B5 and U+00BA.
Private Function IsNameStart(ByVal Code As Long) As Boolean
    If (Code >= 65 And Code <= 90) Or (Code >= 97 And Code <= 122) Then
        IsNameStart = True
    ElseIf Code >= 192 Then
        IsNameStart = (Code <> 215 And Code <> 247)
    Else
        IsNameStart = (Code = 170 Or Code = 181 Or Code = 186)
    End If
End Function
