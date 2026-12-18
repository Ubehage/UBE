Attribute VB_Name = "modAsm"
'Inline assembly (Asm ... End Asm, T40; LANGUAGE.md): the assembler's words that are never names of the program
'there (registers, size words, operators), and the text of a block's instructions as LLVM's inline assembly
'takes it, with the program's names replaced by their places and values.
Option Explicit

'Tells whether a word (lower case) is a prefix that the instruction follows on its line (rep movsb).
Public Function IsAsmPrefix(ByVal Folded As String) As Boolean
  Select Case Folded
    Case "rep", "repe", "repz", "repne", "repnz", "lock", "xacquire", "xrelease", "notrack", "bnd"
      IsAsmPrefix = True
  End Select
End Function

'Tells whether a word (lower case) is the assembler's own where an operand stands: a register, a size word or an
'operator. Inside Asm it always means that, never a name of the program.
Public Function IsAsmReserved(ByVal Folded As String) As Boolean
  If IsAsmRegister(Folded) Then
    IsAsmReserved = True
    Exit Function
  End If
  Select Case Folded
    Case "ptr", "byte", "word", "dword", "qword", "tbyte", "oword", "fword", "xmmword", "ymmword", "zmmword", "offset", "short", _
      "near", "far", "and", "or", "xor", "not", "mod", "shl", "shr"
      IsAsmReserved = True
  End Select
End Function

'Tells whether a word (lower case) names a register of x86-64.
Public Function IsAsmRegister(ByVal Folded As String) As Boolean
  Dim Number As Long
  Dim Rest As String

  Select Case Folded
    Case "rax", "rbx", "rcx", "rdx", "rsi", "rdi", "rbp", "rsp", "eax", "ebx", "ecx", "edx", "esi", "edi", "ebp", "esp", _
      "ax", "bx", "cx", "dx", "si", "di", "bp", "sp", "al", "bl", "cl", "dl", "sil", "dil", "bpl", "spl", "ah", "bh", "ch", "dh", _
      "rip", "eip", "ip", "cs", "ds", "es", "fs", "gs", "ss", "st"
      IsAsmRegister = True
      Exit Function
  End Select
  'r8 to r15 (with d, w, b or l), xmm/ymm/zmm 0 to 31, k 0 to 7, mm 0 to 7, st 0 to 7, cr and dr 0 to 15, tmm 0 to
  '7, bnd 0 to 3.
  If (Left$(Folded, 1) = "r") Then
    Rest = Mid$(Folded, 2)
    Select Case Right$(Rest, 1)
      Case "d", "w", "b", "l"
        Rest = Left$(Rest, (Len(Rest) - 1))
    End Select
    Number = RegisterNumber(Rest)
    IsAsmRegister = ((Number >= 8) And (Number <= 15))
    Exit Function
  End If
  Select Case Left$(Folded, 3)
    Case "xmm", "ymm", "zmm"
      Number = RegisterNumber(Mid$(Folded, 4))
      IsAsmRegister = ((Number >= 0) And (Number <= 31))
      Exit Function
    Case "tmm"
      Number = RegisterNumber(Mid$(Folded, 4))
      IsAsmRegister = ((Number >= 0) And (Number <= 7))
      Exit Function
    Case "bnd"
      Number = RegisterNumber(Mid$(Folded, 4))
      IsAsmRegister = ((Number >= 0) And (Number <= 3))
      Exit Function
  End Select
  Select Case Left$(Folded, 2)
    Case "mm", "st"
      Number = RegisterNumber(Mid$(Folded, 3))
      IsAsmRegister = ((Number >= 0) And (Number <= 7))
    Case "cr", "dr"
      Number = RegisterNumber(Mid$(Folded, 3))
      IsAsmRegister = ((Number >= 0) And (Number <= 15))
    Case Else
      If (Left$(Folded, 1) = "k") Then
        Number = RegisterNumber(Mid$(Folded, 2))
        IsAsmRegister = ((Number >= 0) And (Number <= 7))
      End If
  End Select
End Function

'Returns why a word (Folded: lower case; Written: as written) cannot be named after Uses in Asm (T44), or "" when
'it can: a whole register a block may change, rax to r15 but rsp and rbp (the frame), or xmm0 to xmm15.
Public Function AsmUsesProblem(ByVal Folded As String, ByVal Written As String) As String
  Dim Number As Long

  Select Case Folded
    Case "rax", "rbx", "rcx", "rdx", "rsi", "rdi"
      Exit Function
    Case "rsp", "rbp"
      AsmUsesProblem = Written & " holds the procedure's frame: it must be as it was at End Asm, so it cannot be named after Uses."
      Exit Function
  End Select
  If (Left$(Folded, 1) = "r") Then
    Number = RegisterNumber(Mid$(Folded, 2))
    If ((Number >= 8) And (Number <= 15)) Then Exit Function
  ElseIf (Left$(Folded, 3) = "xmm") Then
    Number = RegisterNumber(Mid$(Folded, 4))
    If ((Number >= 0) And (Number <= 15)) Then Exit Function
  End If
  If IsAsmRegister(Folded) Then
    AsmUsesProblem = "Uses names whole registers, rax to r15 and xmm0 to xmm15 (rbx, r12, xmm6); " & Written & " is not one of them."
  Else
    AsmUsesProblem = Written & " is not a register; Uses names the registers the block changes (rbx, r12, xmm6)."
  End If
End Function

'Returns the clobbers (~{rbx},) of the registers an Asm block names after Uses (T44) that Already does not hold
'yet, or "*" for SaveAll, or "" for neither. The parser checked the block's first line (ParseAsm).
Public Function AsmSavedRegisters(Unit As SourceUnit, ByVal AsmToken As Long, ByVal Already As String) As String
  Dim Token As Long
  Dim Clobber As String
  Dim Result As String

  Token = (AsmToken + 1)
  If TokenIs(Unit, Token, "saveall") Then
    AsmSavedRegisters = "*"
    Exit Function
  End If
  If Not TokenIs(Unit, Token, "uses") Then Exit Function
  Do
    Token = (Token + 1)
    If (Unit.Tokens(Token).Kind <> TOKEN_NAME) Then Exit Do
    Clobber = "~{" & TokenFolded(Unit, Token) & "},"
    If ((InStr(Already, Clobber) = 0) And (InStr(Result, Clobber) = 0)) Then Result = Result & Clobber
    Token = (Token + 1)
  Loop While SymbolIs(Unit, Token, ",")
  AsmSavedRegisters = Result
End Function

'Returns the first token of an Asm block's instructions: the one after the line of Asm (and its Uses or SaveAll,
'T44).
Public Function AsmBodyStart(Unit As SourceUnit, ByVal AsmToken As Long) As Long
  Dim Token As Long

  Token = (AsmToken + 1)
  Do While (Unit.Tokens(Token).Kind <> TOKEN_END_OF_LINE)
    If (Unit.Tokens(Token).Kind = TOKEN_END_OF_FILE) Then
      AsmBodyStart = Token
      Exit Function
    End If
    Token = (Token + 1)
  Loop
  AsmBodyStart = (Token + 1)
End Function

'Returns the number that a register's name ends in (one or two digits, no 0 in front of another), or -1.
Private Function RegisterNumber(ByVal Digits As String) As Long
  RegisterNumber = -1
  If ((Len(Digits) < 1) Or (Len(Digits) > 2)) Then Exit Function
  If ((Len(Digits) = 2) And (Left$(Digits, 1) = "0")) Then Exit Function
  If Not IsDigits(Digits) Then Exit Function
  RegisterNumber = CLng(Digits)
End Function

'Tells whether a text is only the digits 0 to 9 (and not empty).
Private Function IsDigits(ByVal Text As String) As Boolean
  Dim Index As Long
  Dim Code As Long

  If (Len(Text) = 0) Then Exit Function
  For Index = 1 To Len(Text)
    Code = AscW(Mid$(Text, Index, 1))
    If ((Code < 48) Or (Code > 57)) Then Exit Function
  Next Index
  IsDigits = True
End Function

'Tells whether a token stands on a line of an Asm block (after its TOKEN_ASM_LINE, before the line's end).
Public Function IsInAsmLine(Unit As SourceUnit, ByVal Token As Long) As Boolean
  Do While (Token > 0)
    Select Case Unit.Tokens(Token).Kind
      Case TOKEN_ASM_LINE
        IsInAsmLine = True
        Exit Function
      Case TOKEN_END_OF_LINE
        Exit Function
    End Select
    Token = (Token - 1)
  Loop
End Function

'Returns the TOKEN_ASM_LINE of the line a token of an Asm block stands on.
Public Function AsmLineOf(Unit As SourceUnit, ByVal Token As Long) As Long
  Do While (Token > 0)
    If (Unit.Tokens(Token).Kind = TOKEN_ASM_LINE) Then Exit Do
    Token = (Token - 1)
  Loop
  AsmLineOf = Token
End Function

'Returns where the [ is in the text that encloses Position on an Asm line (Line: its TOKEN_ASM_LINE), or -1 when
'Position stands outside [ ].
Public Function AsmBracketOpen(Unit As SourceUnit, ByVal Line As Long, ByVal Position As Long) As Long
  Dim Scan As Long

  AsmBracketOpen = -1
  For Scan = Unit.Tokens(Line).Start To (Position - 1)
    Select Case Unit.Text(Scan)
      Case 91&
        AsmBracketOpen = Scan
      Case 93&
        AsmBracketOpen = -1
    End Select
  Next Scan
End Function

'Returns where the ] is that closes the [ at Opening on an Asm line (Line: its TOKEN_ASM_LINE), or the line's end
'when it has none (the assembler then refuses the line).
Public Function AsmBracketClose(Unit As SourceUnit, ByVal Line As Long, ByVal Opening As Long) As Long
  Dim Scan As Long
  Dim Finish As Long

  Finish = (Unit.Tokens(Line).Start + Unit.Tokens(Line).Length)
  For Scan = (Opening + 1) To (Finish - 1)
    If (Unit.Text(Scan) = 93&) Then Exit For
  Next Scan
  AsmBracketClose = Scan
End Function

'Tells whether a variable's name from Start to before Finish stands in the [ ] that open at Opening and close at
'Closing as a part added with + ([R], [R + 8], [rcx + R], [R + rax*4 + 8]): only spaces before it or a + right
'before it, and only spaces after it or a + right after it.
Public Function IsAsmAddedInBrackets(Unit As SourceUnit, ByVal Opening As Long, ByVal Closing As Long, ByVal Start As Long, ByVal Finish As Long) As Boolean
  Dim Before As Long
  Dim After As Long

  Before = LastSign(Unit, (Opening + 1), Start)
  After = FirstSign(Unit, Finish, Closing)
  If ((Before <> 0) And (Before <> 43&)) Then Exit Function
  If ((After <> 0) And (After <> 43&)) Then Exit Function
  IsAsmAddedInBrackets = True
End Function

'Returns the last character from Start to before Finish that is no space or tab, or 0 when there is none.
Private Function LastSign(Unit As SourceUnit, ByVal Start As Long, ByVal Finish As Long) As Long
  Dim Scan As Long

  For Scan = (Finish - 1) To Start Step -1
    If ((Unit.Text(Scan) <> 32&) And (Unit.Text(Scan) <> 9&)) Then
      LastSign = Unit.Text(Scan)
      Exit Function
    End If
  Next Scan
End Function

'Returns the first character from Start to before Finish that is no space or tab, or 0 when there is none.
Private Function FirstSign(Unit As SourceUnit, ByVal Start As Long, ByVal Finish As Long) As Long
  Dim Scan As Long

  For Scan = Start To (Finish - 1)
    If ((Unit.Text(Scan) <> 32&) And (Unit.Text(Scan) <> 9&)) Then
      FirstSign = Unit.Text(Scan)
      Exit Function
    End If
  Next Scan
End Function

'Returns the instructions of an Asm block (AsmToken: its Asm) as the text of LLVM's inline assembly in Intel's
'form, inside the quotes of the IR: its lines joined by \0A, each with a comment that names its unit and line
'token (# ube <unit> <token>), which an error of the assembler shows (modCompiler, AsmErrorPlace); the labels made
'the block's own (.Lube_<name>_${:uid}: each copy of the block LLVM makes has its own). The names of the program
'are replaced, the Count names in the order they are written: Firsts(i) is the first token of the i-th, Lasts(i)
'its last (R.B), Texts(i) what it becomes, a constant's value or a variable's operand ($N). A variable (IsPlace)
'that stands alone gets its size in front (SizeWords(i), "qword ptr ", unless ptr is written before it); in [ ]
'its operand comes before the [ and the rest stays inside, without the + that added it ($N[rax*4 + 8]; $N alone
'when nothing else is in them). Offsets(i) moves a variable's place to the member written (R.B: $N[4], $N[rax*4 + 4]).
Public Function AsmBlockText(Unit As SourceUnit, ByVal AsmToken As Long, Firsts() As Long, Lasts() As Long, Texts() As String, IsPlace() As Boolean, _
  SizeWords() As String, Offsets() As Long, ByVal Count As Long) As String
  Dim Token As Long
  Dim Line As Long
  Dim Argument As Long
  Dim Result As String
  Dim Used As Long
  Dim Starts() As Long
  Dim Ends() As Long
  Dim Replaced() As String
  Dim Openings() As Long
  Dim Moves() As Long
  Dim Spans As Long
  Dim Start As Long
  Dim Finish As Long
  Dim Opening As Long

  Argument = 1
  Token = AsmBodyStart(Unit, AsmToken)
  Do While Not (TokenIs(Unit, Token, "end") And (Unit.Tokens(Token - 1).Kind = TOKEN_END_OF_LINE))
    If (Unit.Tokens(Token).Kind = TOKEN_ASM_LINE) Then
      Line = Token
      Spans = 0
      ReDim Starts(1 To 4) As Long
      ReDim Ends(1 To 4) As Long
      ReDim Replaced(1 To 4) As String
      ReDim Openings(1 To 4) As Long
      ReDim Moves(1 To 4) As Long
      Token = (Token + 1)
      Do While (Unit.Tokens(Token).Kind <> TOKEN_END_OF_LINE)
        Start = TokenSourceStart(Unit, Token)
        If (Unit.Tokens(Token).Kind = TOKEN_ASM_LABEL) Then
          AddSpan Starts, Ends, Replaced, Openings, Moves, Spans, Start, TokenSourceEnd(Unit, Token), ".Lube_" & EscapedText(TokenFolded(Unit, Token)) & "_${:uid}", -1, 0
        ElseIf (Argument <= Count) Then
          If (Firsts(Argument) = Token) Then
            Finish = TokenSourceEnd(Unit, Lasts(Argument))
            Opening = -1
            If IsPlace(Argument) Then Opening = AsmBracketOpen(Unit, Line, Start)
            If (Opening >= 0) Then
              AddSpan Starts, Ends, Replaced, Openings, Moves, Spans, Start, Finish, Texts(Argument), Opening, Offsets(Argument)
            ElseIf (IsPlace(Argument) And Not FollowsPtr(Unit, Line, Start)) Then
              AddSpan Starts, Ends, Replaced, Openings, Moves, Spans, Start, Finish, SizeWords(Argument) & Texts(Argument) & MovedBy(Offsets(Argument)), -1, 0
            ElseIf IsPlace(Argument) Then
              AddSpan Starts, Ends, Replaced, Openings, Moves, Spans, Start, Finish, Texts(Argument) & MovedBy(Offsets(Argument)), -1, 0
            Else
              AddSpan Starts, Ends, Replaced, Openings, Moves, Spans, Start, Finish, Texts(Argument), -1, 0
            End If
            Token = Lasts(Argument)
            Argument = (Argument + 1)
          End If
        End If
        Token = (Token + 1)
      Loop
      If (Used > 0) Then AddText Result, Used, "\0A"
      AddText Result, Used, LinePiece(Unit, Line, Unit.Tokens(Line).Start, (Unit.Tokens(Line).Start + Unit.Tokens(Line).Length), Starts, Ends, Replaced, _
        Openings, Moves, Spans, 0, -1) & " # ube " & CStr(Unit.Index) & " " & CStr(Line)
    End If
    Token = (Token + 1)
  Loop
  AsmBlockText = Left$(Result, Used)
End Function

'Adds Text to the text in Buffer, of which Used characters are used; Buffer grows by doubling, so a long Asm block
'is not copied again for each line.
Private Sub AddText(ByRef Buffer As String, ByRef Used As Long, ByVal Text As String)
  If (Len(Text) = 0) Then Exit Sub
  If ((Used + Len(Text)) > Len(Buffer)) Then Buffer = Buffer & Space$(Len(Buffer) + Len(Text))
  Mid$(Buffer, (Used + 1), Len(Text)) = Text
  Used = (Used + Len(Text))
End Sub

'Adds a span of an Asm line that AsmBlockText replaces: from Start to before Finish it becomes Text; Opening is
'where its [ is for a variable in [ ], else -1, and Move the bytes its place is moved by there (R.B).
Private Sub AddSpan(Starts() As Long, Ends() As Long, Replaced() As String, Openings() As Long, Moves() As Long, ByRef Spans As Long, _
  ByVal Start As Long, ByVal Finish As Long, ByVal Text As String, ByVal Opening As Long, ByVal Move As Long)
  If (Spans = UBound(Starts)) Then
    ReDim Preserve Starts(1 To (Spans * 2)) As Long
    ReDim Preserve Ends(1 To (Spans * 2)) As Long
    ReDim Preserve Replaced(1 To (Spans * 2)) As String
    ReDim Preserve Openings(1 To (Spans * 2)) As Long
    ReDim Preserve Moves(1 To (Spans * 2)) As Long
  End If
  Spans = (Spans + 1)
  Starts(Spans) = Start
  Ends(Spans) = Finish
  Replaced(Spans) = Text
  Openings(Spans) = Opening
  Moves(Spans) = Move
End Sub

'Returns the text of an Asm line (Line: its TOKEN_ASM_LINE) from Start to before Finish, its spans replaced
'(AsmBlockText); without the span Skip (0: none) and the character at DropAt (-1: none). A [ that holds a
'variable's span (where it is not inside [ ] already: Skip is 0) becomes that variable's operand before the rest.
Private Function LinePiece(Unit As SourceUnit, ByVal Line As Long, ByVal Start As Long, ByVal Finish As Long, Starts() As Long, Ends() As Long, _
  Replaced() As String, Openings() As Long, Moves() As Long, ByVal Spans As Long, ByVal Skip As Long, ByVal DropAt As Long) As String
  Dim Position As Long
  Dim Span As Long
  Dim Found As Long
  Dim Closing As Long
  Dim Inside As String
  Dim Result As String

  Position = Start
  Do While (Position < Finish)
    Found = 0
    For Span = 1 To Spans
      If (Skip = 0) Then
        If (Openings(Span) = Position) Then
          Found = Span
          Exit For
        End If
      End If
      If ((Starts(Span) = Position) And (Openings(Span) < 0)) Then
        Found = Span
        Exit For
      End If
      If ((Span = Skip) And (Starts(Span) = Position)) Then
        Found = Span
        Exit For
      End If
    Next Span
    If (Found = 0) Then
      If (Position <> DropAt) Then Result = Result & EscapedText(ChrW$(Unit.Text(Position)))
      Position = (Position + 1)
    ElseIf (Found = Skip) Then
      Position = Ends(Found)
    ElseIf (Openings(Found) = Position) Then
      'A variable in [ ]: its operand, then what else is in them.
      Closing = AsmBracketClose(Unit, Line, Position)
      Inside = LinePiece(Unit, Line, (Position + 1), Closing, Starts, Ends, Replaced, Openings, Moves, Spans, Found, PlusToDrop(Unit, Position, Closing, Starts(Found), Ends(Found)))
      If (Moves(Found) <> 0) Then
        If (Len(Trim$(Inside)) = 0) Then Inside = CStr(Moves(Found)) Else Inside = Inside & " + " & CStr(Moves(Found))
      End If
      If (Len(Trim$(Inside)) = 0) Then
        Result = Result & Replaced(Found)
      Else
        Result = Result & Replaced(Found) & "[" & Inside & "]"
      End If
      Position = (Closing + 1)
    Else
      Result = Result & Replaced(Found)
      Position = Ends(Found)
    End If
  Loop
  LinePiece = Result
End Function

'Returns the text that moves an operand by Offset bytes: "[4]", or "" for none.
Private Function MovedBy(ByVal Offset As Long) As String
  If (Offset <> 0) Then MovedBy = "[" & CStr(Offset) & "]"
End Function

'Returns where the + is that adds a variable (from Start to before Finish) in the [ ] at Opening and Closing:
'right after it, else right before it; -1 when there is none (it stands alone in them).
Private Function PlusToDrop(Unit As SourceUnit, ByVal Opening As Long, ByVal Closing As Long, ByVal Start As Long, ByVal Finish As Long) As Long
  Dim Scan As Long

  PlusToDrop = -1
  For Scan = Finish To (Closing - 1)
    If ((Unit.Text(Scan) <> 32&) And (Unit.Text(Scan) <> 9&)) Then
      If (Unit.Text(Scan) = 43&) Then PlusToDrop = Scan
      Exit For
    End If
  Next Scan
  If (PlusToDrop >= 0) Then Exit Function
  For Scan = (Start - 1) To (Opening + 1) Step -1
    If ((Unit.Text(Scan) <> 32&) And (Unit.Text(Scan) <> 9&)) Then
      If (Unit.Text(Scan) = 43&) Then PlusToDrop = Scan
      Exit For
    End If
  Next Scan
End Function

'Tells whether the word ptr stands right before Position on an Asm line (Line: its TOKEN_ASM_LINE): the size is
'written (dword ptr X).
Private Function FollowsPtr(Unit As SourceUnit, ByVal Line As Long, ByVal Position As Long) As Boolean
  Dim Scan As Long
  Dim First As Long

  First = Unit.Tokens(Line).Start
  Scan = (Position - 1)
  Do While (Scan >= First)
    If ((Unit.Text(Scan) <> 32&) And (Unit.Text(Scan) <> 9&)) Then Exit Do
    Scan = (Scan - 1)
  Loop
  If ((Scan - 2) < First) Then Exit Function
  If (FoldName(ChrW$(Unit.Text(Scan - 2)) & ChrW$(Unit.Text(Scan - 1)) & ChrW$(Unit.Text(Scan))) <> "ptr") Then Exit Function
  If ((Scan - 3) >= First) Then
    Select Case Unit.Text(Scan - 3)
      Case 32&, 9&
      Case Else
        Exit Function
    End Select
  End If
  FollowsPtr = True
End Function

'Returns text of an Asm line as it stands in the IR's quotes of inline assembly: $ { | } are LLVM's own there
'($$ ${ $| $}), a tab is a space. The lexer lets no " \ or other character outside ASCII through (ScanAsmLine).
Private Function EscapedText(ByVal Text As String) As String
  Dim Index As Long
  Dim Character As String

  For Index = 1 To Len(Text)
    Character = Mid$(Text, Index, 1)
    Select Case Character
      Case "$", "{", "|", "}"
        EscapedText = EscapedText & "$" & Character
      Case vbTab
        EscapedText = EscapedText & " "
      Case Else
        EscapedText = EscapedText & Character
    End Select
  Next Index
End Function

'Returns the size word an instruction gets in front of a variable of a type that stands alone ("dword ptr "), or
'"" for a record or Variant, whose size the instruction must say (or its register does).
Public Function AsmSizeWord(ByVal TypeCode As Long) As String
  If (TypeCode = TYPE_RECORD) Then Exit Function
  Select Case TypeBits(TypeCode)
    Case 8
      AsmSizeWord = "byte ptr "
    Case 16
      AsmSizeWord = "word ptr "
    Case 32
      AsmSizeWord = "dword ptr "
    Case 64
      AsmSizeWord = "qword ptr "
    Case 128
      AsmSizeWord = "xmmword ptr "
  End Select
End Function

'Returns the unit and the line token that an error of the assembler names (the comment AsmBlockText puts on each
'line: # ube <unit> <token>) in what LLVM wrote (Output), with the assembler's reason in Reason; False when it names
'none (the error is no Asm line's).
Public Function AsmErrorPlace(ByVal Output As String, ByRef UnitIndex As Long, ByRef Token As Long, ByRef Reason As String) As Boolean
  Dim Found As Long
  Dim Marker As Long
  Dim LineEnd As Long
  Dim Numbers As String
  Dim Gap As Long
  Dim UnitDigits As String
  Dim TokenDigits As String

  Found = InStr(Output, "<inline asm>:")
  If (Found = 0) Then Exit Function
  Found = InStr(Found, Output, "error: ")
  If (Found = 0) Then Exit Function
  LineEnd = InStr(Found, Output, vbLf)
  If (LineEnd = 0) Then Exit Function
  Reason = Mid$(Output, (Found + 7), (LineEnd - Found - 7))
  If (Right$(Reason, 1) = vbCr) Then Reason = Left$(Reason, (Len(Reason) - 1))
  Marker = InStr(LineEnd, Output, "# ube ")
  If (Marker = 0) Then Exit Function
  LineEnd = InStr(Marker, Output, vbLf)
  If (LineEnd = 0) Then LineEnd = (Len(Output) + 1)
  Numbers = Trim$(Replace(Mid$(Output, (Marker + 6), (LineEnd - Marker - 6)), vbCr, ""))
  Gap = InStr(Numbers, " ")
  If (Gap = 0) Then Exit Function
  UnitDigits = Left$(Numbers, (Gap - 1))
  TokenDigits = Mid$(Numbers, (Gap + 1))
  If Not (IsDigits(UnitDigits) And IsDigits(TokenDigits)) Then Exit Function
  If ((Len(UnitDigits) > 9) Or (Len(TokenDigits) > 9)) Then Exit Function
  UnitIndex = CLng(UnitDigits)
  Token = CLng(TokenDigits)
  AsmErrorPlace = True
End Function
