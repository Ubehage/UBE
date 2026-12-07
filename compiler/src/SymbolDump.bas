Attribute VB_Name = "SymbolDump"
' /dump:symbols (Target-Design 5.11, 9.3 "pass dumps"): the symbols P5 collected
' from the project's own source files, as text, for tests. Library files are
' left out, unless the project is the library itself. Each file starts with a
' line "== <path>"; each symbol is one line in the order of the source,
' indented two spaces per owner: "<kind>[(<flags>)] <name> <line>:<column>",
' the position being the name's. A module named by its file, not by an
' Attribute VB_Name line, shows "(file name)" in place of a position; a
' symbol whose name could not be parsed shows "?".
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
    Dim Depths() As Long
    Dim Index As Long
    Dim Symbol As SymbolRecord
    Dim Text As String
    Count = Symbols.SymbolCount(File)
    If Count = 0 Then Exit Sub
    Text = SourceLoad.FileText(File)
    ReDim Depths(0 To Count - 1)
    For Index = 0 To Count - 1
        Symbols.GetSymbol File, Index, Symbol
        ' An owner always comes before its members.
        If Symbol.Owner <> NoSymbol Then Depths(Index) = Depths(Symbol.Owner) + 1
        TextBuffer.AppendLine Builder, Space$(2 * Depths(Index)) & SymbolLine(File, Symbol, Text)
    Next
End Sub

' A symbol's line: kind, flags, name and the position of the name.
Private Function SymbolLine(ByVal File As Long, Symbol As SymbolRecord, Text As String) As String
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
        Spelling = FileNames.NameSpelling(File, Symbol.Name)
    End If
    SymbolLine = Label & " " & Spelling
    If Symbol.NameToken >= 0 Then
        SourceScan.GetToken File, Symbol.NameToken, Token
        SourceLoad.FilePosition File, Token.Start, Line, Column
        SymbolLine = SymbolLine & " " & Line & ":" & Column
    ElseIf Symbol.Kind = SymbolModule Or Symbol.Kind = SymbolClass Then
        SymbolLine = SymbolLine & " (file name)"
    End If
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
