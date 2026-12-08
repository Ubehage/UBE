Attribute VB_Name = "SymbolDump"
' /dump:symbols (Target-Design 5.11, 9.3 "pass dumps"): the build's symbols
' after P6, as text, for tests. Library files are left out, unless the project
' is the library itself. Each file starts with a line "== <path>"; each symbol
' is one line in the order of the source, indented two spaces per owner:
' "<kind>[(<flags>)] <name> <line>:<column>", the position being the name's. A
' module named by its file, not by an Attribute VB_Name line, shows "(file
' name)" in place of a position; a symbol whose name could not be parsed
' shows "?". P6's results follow:
' - " As <type>" for a symbol with a type; "?" for a type that failed.
' - " size <n> align <n>" for a Type or a native type, "size ?" when unknown;
'   " offset <n>" for a field of a laid-out type.
' - " = <kind> <text>" for a symbol with a value, and " bits=<hex>" after a
'   number: its bits as the type holds them (two's complement of the type's
'   width, IEEE bits, Currency's ten-thousandths), so a test can compare them
'   with VB6's. A text is written in quotes. Numbers use "." as the decimal
'   sign, whatever the regional settings.
'
' Shared source: this module keeps to the profile of Target-Design 5.7.
Option Explicit

' Writes the dump to the standard output.
Public Sub WriteSymbolDump()
    Dim Builder As TextBuilder
    Dim File As Long
    For File = SourceLoad.FirstModuleIndex() To SourceLoad.FileCount() - 1
        If Not SourceLoad.FileInLibrary(File) Then
            TextBuffer.AppendLine Builder, "== " & SourceLoad.FileShownPath(File)
            DumpSymbols Builder, File
        End If
    Next
    HostConsole.WriteOut TextBuffer.BuiltText(Builder)
End Sub

' Writes one file's symbols.
Private Sub DumpSymbols(Builder As TextBuilder, ByVal File As Long)
    Dim Count As Long
    Dim First As Long
    Dim Depths() As Long
    Dim Index As Long
    Dim Symbol As SymbolRecord
    Dim Text As String
    Count = Symbols.FileSymbolCount(File)
    If Count = 0 Then Exit Sub
    First = Symbols.FileFirstSymbol(File)
    Text = SourceLoad.FileText(File)
    ReDim Depths(0 To Count - 1)
    For Index = 0 To Count - 1
        Symbols.GetSymbol First + Index, Symbol
        ' An owner always comes before its members, in the same file.
        If Symbol.Owner <> NoSymbol Then Depths(Index) = Depths(Symbol.Owner - First) + 1
        TextBuffer.AppendLine Builder, Space$(2 * Depths(Index)) & SymbolLine(File, First + Index, Symbol, Text)
    Next
End Sub

' A symbol's line: kind, flags, name, the position of the name, and P6's
' results.
Private Function SymbolLine(ByVal File As Long, ByVal Index As Long, Symbol As SymbolRecord, Text As String) As String
    Dim Label As String
    Dim Flags As String
    Dim Spelling As String
    Dim Token As SourceToken
    Dim Line As Long
    Dim Column As Long
    Label = KindName(Symbol.Kind)
    Flags = FlagsText(Symbol)
    If Len(Flags) > 0 Then Label = Label & "(" & Flags & ")"
    If Symbol.Name = FileNames.NoName Then
        Spelling = "?"
    ElseIf Symbol.NameToken >= 0 And Symbol.Kind <> SymbolModule And Symbol.Kind <> SymbolClass Then
        SourceScan.GetToken File, Symbol.NameToken, Token
        If Token.Kind = TokenWord Then
            Spelling = FileNames.WordName(Token, Text)
        Else
            Spelling = Mid$(Text, Token.Start + 1, Token.Length)
        End If
    Else
        Spelling = ProjectNames.BuildNameSpelling(Symbol.Name)
    End If
    SymbolLine = Label & " " & Spelling
    If Symbol.NameToken >= 0 Then
        SourceScan.GetToken File, Symbol.NameToken, Token
        SourceLoad.FilePosition File, Token.Start, Line, Column
        SymbolLine = SymbolLine & " " & Line & ":" & Column
    ElseIf Symbol.Kind = SymbolModule Or Symbol.Kind = SymbolClass Then
        SymbolLine = SymbolLine & " (file name)"
    End If
    SymbolLine = SymbolLine & DeclaredText(Index, Symbol)
End Function

' P6's results of a symbol: its type, its layout, its value.
Private Function DeclaredText(ByVal Index As Long, Symbol As SymbolRecord) As String
    Dim Text As String
    Dim Size As Whole
    Dim Align As Long
    Dim Offset As Whole
    Dim Value As ConstantValue
    Select Case Symbol.Kind
    Case SymbolRecordType, SymbolNativeType
        If Symbol.TypeId <> NoType Then
            If TypeLayout.TypeSize(Symbol.TypeId, Size, Align) Then
                Text = " size " & WholeToText(Size) & " align " & Align
            Else
                Text = " size ?"
            End If
        End If
    Case SymbolModule, SymbolClass, SymbolForm, SymbolEnumType, SymbolLabel, SymbolLibrary
    Case Else
        If Symbol.TypeId <> NoType Then Text = " As " & TypeTable.TypeText(Symbol.TypeId)
    End Select
    If Symbol.Kind = SymbolField Then
        If TypeLayout.FieldOffset(Index, Offset) Then Text = Text & " offset " & WholeToText(Offset)
    End If
    If DeclaredValues.HasValue(Index) Then
        DeclaredValues.GetValue Index, Value
        Text = Text & " = " & ValueText(Value)
    End If
    DeclaredText = Text
End Function

' A value as the dump writes it: its kind, its text and its bits.
Private Function ValueText(Value As ConstantValue) As String
    Dim Settings As RegionalText
    Dim Text As String
    Dim Width As Long
    Select Case Value.Kind
    Case KindString
        ValueText = "String """ & Replace(Value.Text, """", """""") & """"
        Exit Function
    Case KindEmpty
        ValueText = "Empty"
        Exit Function
    Case KindNull
        ValueText = "Null"
        Exit Function
    Case KindBoolean: ValueText = "Boolean": Width = 4
    Case KindByte: ValueText = "Byte": Width = 2
    Case KindInteger: ValueText = "Integer": Width = 4
    Case KindLong: ValueText = "Long": Width = 8
    Case KindLongLong: ValueText = "LongLong": Width = 16
    Case KindLongPtr: ValueText = "LongPtr": Width = 16
    Case KindSingle: ValueText = "Single": Width = 8
    Case KindDouble: ValueText = "Double": Width = 16
    Case KindCurrency: ValueText = "Currency": Width = 16
    Case KindDate: ValueText = "Date": Width = 16
    Case KindDecimal: ValueText = "Decimal"
    Case Else
        ValueText = "Kind" & Value.Kind
        Exit Function
    End Select
    ' Neutral settings: "." as the decimal sign; a date as its bits only.
    Settings.DecimalSeparator = "."
    If Value.Kind <> KindDate Then
        If ConstantText.ValueToText(Value, Settings, Text) = 0 Then ValueText = ValueText & " " & Text
    End If
    If Width > 0 And Not Value.Beyond64 Then ValueText = ValueText & " bits=" & Right$(String$(16, "0") & WholeToHex(Value.Number), Width)
End Function
' A symbol kind's name.
Private Function KindName(ByVal Kind As Long) As String
    Select Case Kind
    Case SymbolModule: KindName = "Module"
    Case SymbolClass: KindName = "Class"
    Case SymbolForm: KindName = "Form"
    Case SymbolProcedure: KindName = "Procedure"
    Case SymbolProperty: KindName = "Property"
    Case SymbolOperator: KindName = "Operator"
    Case SymbolConvert: KindName = "Convert"
    Case SymbolVariable: KindName = "Variable"
    Case SymbolParameter: KindName = "Parameter"
    Case SymbolConstant: KindName = "Constant"
    Case SymbolEnumType: KindName = "EnumType"
    Case SymbolEnumMember: KindName = "EnumMember"
    Case SymbolRecordType: KindName = "RecordType"
    Case SymbolNativeType: KindName = "NativeType"
    Case SymbolField: KindName = "Field"
    Case SymbolDeclare: KindName = "Declare"
    Case SymbolEvent: KindName = "Event"
    Case SymbolLabel: KindName = "Label"
    Case SymbolLibrary: KindName = "Library"
    Case Else: KindName = "Kind" & Kind
    End Select
End Function

' A symbol's flags in words, or "".
Private Function FlagsText(Symbol As SymbolRecord) As String
    Dim Flags As Long
    Dim Words As String
    Flags = Symbol.Flags
    Select Case Symbol.Kind
    Case SymbolProcedure, SymbolProperty, SymbolOperator, SymbolConvert, SymbolDeclare
        Select Case Flags And (VisibilityUnit - 1)
        Case ProcedureSub: Words = "Sub"
        Case ProcedureFunction: Words = "Function"
        Case ProcedureGet: Words = "Get"
        Case ProcedureLet: Words = "Let"
        Case ProcedureSet: Words = "Set"
        End Select
        Select Case (Flags \ VisibilityUnit) And 15
        Case VisibilityPublic: Words = SyntaxDump.WithWord(Words, "Public")
        Case VisibilityPrivate: Words = SyntaxDump.WithWord(Words, "Private")
        Case VisibilityFriend: Words = SyntaxDump.WithWord(Words, "Friend")
        Case VisibilityGlobal: Words = SyntaxDump.WithWord(Words, "Global")
        End Select
        If (Flags And ProcedureStatic) <> 0 Then Words = SyntaxDump.WithWord(Words, "Static")
        If (Flags And ProcedureAsm) <> 0 Then Words = SyntaxDump.WithWord(Words, "Asm")
        If (Flags And ProcedureIntrinsic) <> 0 Then Words = SyntaxDump.WithWord(Words, "Intrinsic")
    Case SymbolVariable
        Words = Keywords.KeywordSpelling(Flags And (DeclareWithEvents - 1))
        If (Flags And DeclareWithEvents) <> 0 Then Words = SyntaxDump.WithWord(Words, "WithEvents")
    Case SymbolConstant, SymbolRecordType, SymbolEnumType, SymbolNativeType, SymbolField
        If Flags <> 0 Then Words = Keywords.KeywordSpelling(Flags)
    Case SymbolParameter
        If (Flags And ParameterOptional) <> 0 Then Words = SyntaxDump.WithWord(Words, "Optional")
        If (Flags And ParameterByVal) <> 0 Then Words = SyntaxDump.WithWord(Words, "ByVal")
        If (Flags And ParameterByRef) <> 0 Then Words = SyntaxDump.WithWord(Words, "ByRef")
        If (Flags And ParameterParamArray) <> 0 Then Words = SyntaxDump.WithWord(Words, "ParamArray")
        If (Flags And ParameterArray) <> 0 Then Words = SyntaxDump.WithWord(Words, "Array")
    End Select
    FlagsText = Words
End Function
