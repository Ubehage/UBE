Attribute VB_Name = "LlvmWriter"
' Checks the procedures of one module and writes them as LLVM text.
'
' Every whole number is worked out as an i64 (definition 3.6) and checked
' when it is stored. A statement that fails (an overflow, a division by
' zero) jumps to its "fail" label, which is the start of the next statement
' (definition 3.4, rule 2); in a condition it counts as False, and a For line
' that fails skips its loop (rule 3).
Option Explicit

' Codes of the messages given here.
Private Const CodeNotDefined As Long = 2003&
Private Const CodeProcedureNotDefined As Long = 2004&
Private Const CodeMemberNotFound As Long = 2005&
Private Const CodeByRefMismatch As Long = 3004&
Private Const CodeArgumentMissing As Long = 3005&
Private Const CodeArgumentCount As Long = 3006&
Private Const CodeExpectedValue As Long = 3007&
Private Const CodeExpectedArray As Long = 3008&
Private Const CodeExpectedProcedure As Long = 3009&
Private Const CodeAssignToCall As Long = 3010&
Private Const CodeModuleName As Long = 3011&
Private Const CodeForCounter As Long = 3012&
Private Const CodeExit As Long = 1005&
Private Const CodeNotSupported As Long = 9001&

' Kinds of loops on the loop stack.
Private Const LoopFor As Long = 1&
Private Const LoopDo As Long = 2&
Private Const LoopWhile As Long = 3&

' The text being written.
Private Globals As TextBuilder
Private Functions As TextBuilder
Private Externals As TextBuilder
Private Entry As TextBuilder
Private Body As TextBuilder

' The module and procedure in hand.
Private CurrentModule As Long
Private CurrentProcedure As Long
Private TempCount As Long
Private LabelCount As Long
Private Terminated As Boolean
Private FailLabel As String
Private ReturnLabel As String
Private ResultAddress As String

' Parameters and locals of the procedure in hand.
Private LocalSymbols() As Long
Private LocalTotal As Long

' Loops the statement in hand is inside.
Private LoopKinds() As Long
Private LoopExits() As String
Private LoopDepth As Long

' What the module uses from elsewhere, each written once.
Private ExternalMark() As Boolean
Private ImportNames() As String
Private ImportTotal As Long
Private UsesAdd As Boolean
Private UsesSubtract As Boolean
Private UsesMultiply As Boolean

' Writes the LLVM text of one module. MainSymbol is the program's Main and
' ProcessEnd the library's; when Main is in this module, the module also
' gets the program's entry procedure, which calls Main and then ProcessEnd.
Public Function WriteModule(ByVal ModuleSymbol As Long, ByVal ModuleNode As Long, ByVal MainSymbol As Long, ByVal ProcessEnd As Long) As String
    Dim Member As Long
    Dim Declarator As Long
    Dim Symbol As Long
    Dim Result As TextBuilder
    Dim Lower As String

    CurrentModule = ModuleSymbol
    TextBuffer.TextClear Globals
    TextBuffer.TextClear Functions
    TextBuffer.TextClear Externals
    ReDim ExternalMark(0& To Symbols.SymbolCount())
    ReDim ImportNames(0& To 15&)
    ImportTotal = 0&
    UsesAdd = False
    UsesSubtract = False
    UsesMultiply = False
    ReDim LocalSymbols(0& To 15&)
    ReDim LoopKinds(0& To 15&)
    ReDim LoopExits(0& To 15&)

    Member = SyntaxTree.ChildA(ModuleNode)
    Do While Member <> 0&
        Select Case SyntaxTree.KindOf(Member)
        Case SyntaxTree.NodeVariables
            Declarator = SyntaxTree.ChildA(Member)
            Do While Declarator <> 0&
                Lower = TextTools.AsciiLower(Tokens.TokenNameText(SyntaxTree.TokenOf(Declarator)))
                Symbol = Symbols.FindInModule(Lower, ModuleSymbol)
                If Symbol <> 0& Then
                    If Symbols.NodeOf(Symbol) = Declarator Then WriteGlobal Symbol
                End If
                Declarator = SyntaxTree.NextOf(Declarator)
            Loop
        Case SyntaxTree.NodeProcedure
            Lower = TextTools.AsciiLower(Tokens.TokenNameText(SyntaxTree.TokenOf(Member)))
            Symbol = Symbols.FindInModule(Lower, ModuleSymbol)
            If Symbol <> 0& Then
                If Symbols.NodeOf(Symbol) = Member Then WriteProcedure Symbol
            End If
        Case SyntaxTree.NodeDeclare
            CheckDeclare Member
        End Select
        If Diagnostics.TooManyErrors() Then Exit Do
        Member = SyntaxTree.NextOf(Member)
    Loop
    If MainSymbol <> 0& Then
        If Symbols.ModuleOf(MainSymbol) = ModuleSymbol Then WriteEntry MainSymbol, ProcessEnd
    End If

    TextBuffer.TextLine Result, "; UBE module " & Symbols.SpellingOf(ModuleSymbol)
    TextBuffer.TextLine Result, "target triple = ""x86_64-pc-windows-msvc"""
    TextBuffer.TextLine Result, ""
    TextBuffer.TextAppend Result, TextBuffer.TextOf(Globals)
    TextBuffer.TextLine Result, ""
    TextBuffer.TextAppend Result, TextBuffer.TextOf(Functions)
    TextBuffer.TextAppend Result, TextBuffer.TextOf(Externals)
    If UsesAdd Then TextBuffer.TextLine Result, "declare {i64, i1} @llvm.sadd.with.overflow.i64(i64, i64)"
    If UsesSubtract Then TextBuffer.TextLine Result, "declare {i64, i1} @llvm.ssub.with.overflow.i64(i64, i64)"
    If UsesMultiply Then TextBuffer.TextLine Result, "declare {i64, i1} @llvm.smul.with.overflow.i64(i64, i64)"
    WriteModule = TextBuffer.TextOf(Result)
End Function

' ---- names and types in LLVM text ----

' A name as an LLVM quoted name: printable ASCII stays, everything else is
' written as its UTF-8 bytes in \XX form.
Public Function QuotedName(Text As String) As String
    Dim Index As Long
    Dim Code As Long
    Dim Low As Long
    Dim Result As TextBuilder
    TextBuffer.TextAppend Result, """"
    Index = 1&
    Do While Index <= Len(Text)
        Code = AscW(Mid$(Text, Index, 1&)) And 65535&
        If Code >= 55296& And Code <= 56319& And Index < Len(Text) Then
            Low = AscW(Mid$(Text, Index + 1&, 1&)) And 65535&
            If Low >= 56320& And Low <= 57343& Then
                Code = 65536& + (Code - 55296&) * 1024& + (Low - 56320&)
                Index = Index + 1&
            End If
        End If
        If Code >= 32& And Code <= 126& And Code <> 34& And Code <> 92& Then
            TextBuffer.TextAppend Result, ChrW$(Code)
        ElseIf Code < 128& Then
            TextBuffer.TextAppend Result, EscapedByte(Code)
        ElseIf Code < 2048& Then
            TextBuffer.TextAppend Result, EscapedByte(192& + Code \ 64&)
            TextBuffer.TextAppend Result, EscapedByte(128& + (Code And 63&))
        ElseIf Code < 65536& Then
            TextBuffer.TextAppend Result, EscapedByte(224& + Code \ 4096&)
            TextBuffer.TextAppend Result, EscapedByte(128& + ((Code \ 64&) And 63&))
            TextBuffer.TextAppend Result, EscapedByte(128& + (Code And 63&))
        Else
            TextBuffer.TextAppend Result, EscapedByte(240& + Code \ 262144&)
            TextBuffer.TextAppend Result, EscapedByte(128& + ((Code \ 4096&) And 63&))
            TextBuffer.TextAppend Result, EscapedByte(128& + ((Code \ 64&) And 63&))
            TextBuffer.TextAppend Result, EscapedByte(128& + (Code And 63&))
        End If
        Index = Index + 1&
    Loop
    TextBuffer.TextAppend Result, """"
    QuotedName = TextBuffer.TextOf(Result)
End Function

Private Function EscapedByte(ByVal Value As Long) As String
    EscapedByte = "\" & Mid$("0123456789ABCDEF", Value \ 16& + 1&, 1&) & Mid$("0123456789ABCDEF", (Value And 15&) + 1&, 1&)
End Function

' The LLVM name of a module variable or procedure: Module.Name. The dot
' keeps it apart from every name a program can declare (decision 14). The
' library's names start with "lib.", so a program module may share a library
' module's name; the entry is "ube.program.start".
Private Function GlobalName(ByVal Symbol As Long) As String
    Dim Prefix As String
    If Symbols.ProjectOf(Symbol) = SourceFiles.ProjectLibrary Then Prefix = "lib." Else Prefix = ""
    GlobalName = "@" & QuotedName(Prefix & Symbols.SpellingOf(Symbols.ModuleOf(Symbol)) & "." & Symbols.SpellingOf(Symbol))
End Function

' The name a Declare has in its DLL: its Alias, or its own name.
Public Function ImportName(ByVal Symbol As Long) As String
    Dim Node As Long
    Node = Symbols.NodeOf(Symbol)
    If SyntaxTree.ChildE(Node) <> 0& Then
        ImportName = Tokens.TokenTextValue(SyntaxTree.ChildE(Node))
    Else
        ImportName = Symbols.SpellingOf(Symbol)
    End If
End Function

' The DLL a Declare names: "kernel32" means kernel32.dll.
Public Function LibraryFile(ByVal Symbol As Long) As String
    Dim Name As String
    Name = Tokens.TokenTextValue(SyntaxTree.ChildD(Symbols.NodeOf(Symbol)))
    If InStr(Name, ".") = 0& Then Name = Name & ".dll"
    LibraryFile = Name
End Function

' The LLVM type a value of a data type is stored in.
Private Function StorageType(ByVal DataType As Long) As String
    Select Case DataType
    Case Symbols.TypeByte: StorageType = "i8"
    Case Symbols.TypeInteger, Symbols.TypeBoolean: StorageType = "i16"
    Case Symbols.TypeLong: StorageType = "i32"
    Case Else: StorageType = "i64"
    End Select
End Function

' The LLVM result type of a procedure or Declare.
Private Function ResultType(ByVal Procedure As Long) As String
    If Symbols.IsFunctionSymbol(Procedure) Then
        ResultType = StorageType(Symbols.DataTypeOf(Procedure))
    Else
        ResultType = "void"
    End If
End Function

' The LLVM type of a parameter as passed.
Private Function ParameterType(ByVal Parameter As Long) As String
    If Symbols.PassingOf(Parameter) = SyntaxTree.PassByVal Then
        ParameterType = StorageType(Symbols.DataTypeOf(Parameter))
    Else
        ParameterType = "ptr"
    End If
End Function

' The parameter types of a procedure, for a declaration.
Private Function ParameterTypes(ByVal Procedure As Long) As String
    Dim Parameter As Long
    Dim Text As String
    Parameter = Symbols.FirstParameterOf(Procedure)
    Do While Parameter <> 0&
        If Len(Text) > 0& Then Text = Text & ", "
        Text = Text & ParameterType(Parameter)
        Parameter = Symbols.NextParameterOf(Parameter)
    Loop
    ParameterTypes = Text
End Function

' ---- writing instructions ----

Private Function NewTemp() As String
    NewTemp = "%t" & TextTools.LongText(TempCount)
    TempCount = TempCount + 1&
End Function

Private Function NewLabel() As String
    NewLabel = "L" & TextTools.LongText(LabelCount)
    LabelCount = LabelCount + 1&
End Function

' Writes an instruction; after a jump it first opens a new (unreachable)
' block, as LLVM requires.
Private Sub Emit(Text As String)
    Dim Label As String
    If Terminated Then
        Label = NewLabel()
        TextBuffer.TextLine Body, Label & ":"
        Terminated = False
    End If
    TextBuffer.TextLine Body, "  " & Text
End Sub

' Writes an instruction that ends a block.
Private Sub EmitJumpText(Text As String)
    Emit Text
    Terminated = True
End Sub

Private Sub Jump(Label As String)
    If Not Terminated Then
        TextBuffer.TextLine Body, "  br label %" & Label
        Terminated = True
    End If
End Sub

' Starts block Label; the block before falls into it.
Private Sub StartLabel(Label As String)
    If Not Terminated Then TextBuffer.TextLine Body, "  br label %" & Label
    TextBuffer.TextLine Body, Label & ":"
    Terminated = False
End Sub

' Jumps to the statement's fail label when Condition (an i1) is true.
Private Sub FailIf(Condition As String)
    Dim Continue As String
    Continue = NewLabel()
    EmitJumpText "br i1 " & Condition & ", label %" & FailLabel & ", label %" & Continue
    StartLabel Continue
End Sub

' ---- module variables, Declares and the entry ----

Private Sub WriteGlobal(ByVal Symbol As Long)
    Dim Linkage As String
    If Symbols.DataTypeOf(Symbol) = Symbols.TypeNone Then Exit Sub
    If Symbols.VisibilityOf(Symbol) = SyntaxTree.VisibilityPublic Then Linkage = "global " Else Linkage = "internal global "
    TextBuffer.TextLine Globals, GlobalName(Symbol) & " = " & Linkage & StorageType(Symbols.DataTypeOf(Symbol)) & " 0"
End Sub

Private Sub CheckDeclare(ByVal Node As Long)
    Dim AliasToken As Long
    AliasToken = SyntaxTree.ChildE(Node)
    If AliasToken <> 0& Then
        If Left$(Tokens.TokenTextValue(AliasToken), 1&) = "#" Then
            Diagnostics.ReportToken AliasToken, CodeNotSupported, "An ordinal in Alias is not supported yet"
        End If
    End If
End Sub

' The program's start: calls Main, then ends the process with Main's value.
Private Sub WriteEntry(ByVal MainSymbol As Long, ByVal ProcessEnd As Long)
    TextBuffer.TextLine Functions, "define void @""ube.program.start""() {"
    TextBuffer.TextLine Functions, "entry:"
    If Symbols.IsFunctionSymbol(MainSymbol) Then
        TextBuffer.TextLine Functions, "  %code = call i32 " & GlobalName(MainSymbol) & "()"
    Else
        TextBuffer.TextLine Functions, "  call void " & GlobalName(MainSymbol) & "()"
    End If
    If ProcessEnd <> 0& Then
        NoteExternal ProcessEnd
        If Symbols.IsFunctionSymbol(MainSymbol) Then
            TextBuffer.TextLine Functions, "  call void " & GlobalName(ProcessEnd) & "(i32 %code)"
        Else
            TextBuffer.TextLine Functions, "  call void " & GlobalName(ProcessEnd) & "(i32 0)"
        End If
    End If
    TextBuffer.TextLine Functions, "  ret void"
    TextBuffer.TextLine Functions, "}"
    TextBuffer.TextLine Functions, ""
End Sub

' Declares, once per module, a variable or procedure of another module.
Private Sub NoteExternal(ByVal Symbol As Long)
    If Symbols.ModuleOf(Symbol) = CurrentModule Then Exit Sub
    If ExternalMark(Symbol) Then Exit Sub
    ExternalMark(Symbol) = True
    If Symbols.KindOf(Symbol) = Symbols.SymbolVariable Then
        TextBuffer.TextLine Externals, GlobalName(Symbol) & " = external global " & StorageType(Symbols.DataTypeOf(Symbol))
    Else
        TextBuffer.TextLine Externals, "declare " & ResultType(Symbol) & " " & GlobalName(Symbol) & "(" & ParameterTypes(Symbol) & ")"
    End If
End Sub

' Declares, once per module, a DLL procedure, and marks it for the import
' libraries.
Private Sub NoteImport(ByVal Symbol As Long)
    Dim Name As String
    Dim Index As Long
    Symbols.MarkUsed Symbol
    Name = ImportName(Symbol)
    For Index = 0& To ImportTotal - 1&
        If ImportNames(Index) = Name Then Exit Sub
    Next
    If ImportTotal > UBound(ImportNames) Then ReDim Preserve ImportNames(0& To ImportTotal * 2&)
    ImportNames(ImportTotal) = Name
    ImportTotal = ImportTotal + 1&
    TextBuffer.TextLine Externals, "declare dllimport " & ResultType(Symbol) & " @" & QuotedName(Name) & "(" & ParameterTypes(Symbol) & ")"
End Sub

' ---- procedures ----

Private Sub WriteProcedure(ByVal Procedure As Long)
    Dim Node As Long
    Dim Parameter As Long
    Dim Index As Long
    Dim Header As String
    Dim Slot As String
    Dim Value As String
    Dim Linkage As String

    Node = Symbols.NodeOf(Procedure)
    CurrentProcedure = Procedure
    TempCount = 0&
    LabelCount = 0&
    LocalTotal = 0&
    LoopDepth = 0&
    Terminated = False
    TextBuffer.TextClear Entry
    TextBuffer.TextClear Body
    ReturnLabel = "return"

    If Symbols.VisibilityOf(Procedure) = SyntaxTree.VisibilityPublic Then Linkage = "define " Else Linkage = "define internal "
    Header = Linkage & ResultType(Procedure) & " " & GlobalName(Procedure) & "("
    Parameter = Symbols.FirstParameterOf(Procedure)
    Index = 0&
    Do While Parameter <> 0&
        If Index > 0& Then Header = Header & ", "
        Header = Header & ParameterType(Parameter) & " %p" & TextTools.LongText(Index)
        If Symbols.PassingOf(Parameter) = SyntaxTree.PassByVal Then
            Slot = NewSlot(Symbols.DataTypeOf(Parameter), False)
            TextBuffer.TextLine Entry, "  store " & StorageType(Symbols.DataTypeOf(Parameter)) & " %p" & TextTools.LongText(Index) & ", ptr " & Slot
            Symbols.SetAddress Parameter, Slot
        Else
            Symbols.SetAddress Parameter, "%p" & TextTools.LongText(Index)
        End If
        AddLocal Parameter
        Parameter = Symbols.NextParameterOf(Parameter)
        Index = Index + 1&
    Loop
    Header = Header & ") {"
    If Symbols.IsFunctionSymbol(Procedure) Then ResultAddress = NewSlot(Symbols.DataTypeOf(Procedure), True) Else ResultAddress = ""

    TextBuffer.TextLine Body, "body:"
    EmitBlock SyntaxTree.ChildB(Node)
    StartLabel ReturnLabel
    If Symbols.IsFunctionSymbol(Procedure) Then
        Value = NewTemp()
        Emit Value & " = load " & StorageType(Symbols.DataTypeOf(Procedure)) & ", ptr " & ResultAddress
        EmitJumpText "ret " & StorageType(Symbols.DataTypeOf(Procedure)) & " " & Value
    Else
        EmitJumpText "ret void"
    End If

    TextBuffer.TextLine Functions, Header
    TextBuffer.TextLine Functions, "entry:"
    TextBuffer.TextAppend Functions, TextBuffer.TextOf(Entry)
    TextBuffer.TextLine Functions, "  br label %body"
    TextBuffer.TextAppend Functions, TextBuffer.TextOf(Body)
    TextBuffer.TextLine Functions, "}"
    TextBuffer.TextLine Functions, ""
    CurrentProcedure = 0&
End Sub

' A stack slot of a data type, made at the procedure's start; set to 0 when
' Clear is True.
Private Function NewSlot(ByVal DataType As Long, ByVal Clear As Boolean) As String
    Dim Slot As String
    Slot = "%v" & TextTools.LongText(TempCount)
    TempCount = TempCount + 1&
    TextBuffer.TextLine Entry, "  " & Slot & " = alloca " & StorageType(DataType)
    If Clear Then TextBuffer.TextLine Entry, "  store " & StorageType(DataType) & " 0, ptr " & Slot
    NewSlot = Slot
End Function

Private Sub AddLocal(ByVal Symbol As Long)
    If LocalTotal > UBound(LocalSymbols) Then ReDim Preserve LocalSymbols(0& To LocalTotal * 2&)
    LocalSymbols(LocalTotal) = Symbol
    LocalTotal = LocalTotal + 1&
End Sub

' A parameter or local of the procedure in hand named Lower, or 0.
Private Function FindLocal(Lower As String) As Long
    Dim Index As Long
    For Index = LocalTotal - 1& To 0& Step -1&
        If Symbols.LowerOf(LocalSymbols(Index)) = Lower Then
            FindLocal = LocalSymbols(Index)
            Exit Function
        End If
    Next
    FindLocal = 0&
End Function

' ---- statements ----

' A chain of statements. Each statement's fail label is the start of the
' next one.
Private Sub EmitBlock(ByVal First As Long)
    Dim Statement As Long
    Dim NextLabel As String
    Dim Saved As String
    Saved = FailLabel
    Statement = First
    Do While Statement <> 0&
        NextLabel = NewLabel()
        FailLabel = NextLabel
        EmitStatement Statement
        StartLabel NextLabel
        Statement = SyntaxTree.NextOf(Statement)
    Loop
    FailLabel = Saved
End Sub

Private Sub EmitStatement(ByVal Node As Long)
    Select Case SyntaxTree.KindOf(Node)
    Case SyntaxTree.NodeDim: EmitDim Node
    Case SyntaxTree.NodeAssign: EmitAssign Node
    Case SyntaxTree.NodeCall: EmitCallStatement Node
    Case SyntaxTree.NodeIf: EmitIf Node
    Case SyntaxTree.NodeFor: EmitFor Node
    Case SyntaxTree.NodeDo: EmitDo Node
    Case SyntaxTree.NodeWhile: EmitWhile Node
    Case SyntaxTree.NodeExit: EmitExit Node
    End Select
End Sub

Private Sub EmitDim(ByVal Node As Long)
    Dim Declarator As Long
    Dim Token As Long
    Dim Lower As String
    Dim Symbol As Long
    Dim DataType As Long
    Declarator = SyntaxTree.ChildA(Node)
    Do While Declarator <> 0&
        Token = SyntaxTree.TokenOf(Declarator)
        Lower = TextTools.AsciiLower(Tokens.TokenNameText(Token))
        If FindLocal(Lower) <> 0& Or Lower = Symbols.LowerOf(CurrentProcedure) Then
            Symbols.ReportDuplicate Token
        Else
            DataType = Symbols.DeclaredType(Token, SyntaxTree.ChildC(Declarator))
            Symbol = Symbols.AddSymbol(Symbols.SymbolLocal, Token, Tokens.TokenNameText(Token), CurrentModule, Symbols.ProjectOf(CurrentModule))
            Symbols.SetNode Symbol, Declarator
            Symbols.SetDataType Symbol, DataType
            If DataType <> Symbols.TypeNone Then Symbols.SetAddress Symbol, NewSlot(DataType, True)
            AddLocal Symbol
        End If
        Declarator = SyntaxTree.NextOf(Declarator)
    Loop
End Sub

Private Sub EmitAssign(ByVal Node As Long)
    Dim Target As Long
    Dim Symbol As Long
    Dim Address As String
    Dim DataType As Long
    Dim Value As String
    Dim Kind As Long
    Target = SyntaxTree.ChildA(Node)
    If SyntaxTree.KindOf(Target) = SyntaxTree.NodeApply Then
        Diagnostics.ReportToken SyntaxTree.TokenOf(Target), CodeNotSupported, "An array is not supported yet"
        Exit Sub
    End If
    Symbol = ResolveTarget(Target, False)
    If Symbol <= 0& Then Exit Sub
    If Not StorableTarget(Target, Symbol, Address, DataType) Then Exit Sub
    Value = Expression(SyntaxTree.ChildB(Node), Kind)
    StoreValue Address, DataType, Value
End Sub

' Where a name that is stored to (or passed ByRef) lives: its address and
' type. False after an error was reported.
Private Function StorableTarget(ByVal Target As Long, ByVal Symbol As Long, Address As String, DataType As Long) As Boolean
    StorableTarget = False
    Select Case Symbols.KindOf(Symbol)
    Case Symbols.SymbolVariable, Symbols.SymbolLocal, Symbols.SymbolParameter
        If Not Symbols.SuffixAgrees(SyntaxTree.TokenOf(Target), Symbols.DataTypeOf(Symbol)) Then Exit Function
        DataType = Symbols.DataTypeOf(Symbol)
        If DataType = Symbols.TypeNone Then Exit Function
        Address = VariableAddress(Symbol)
        StorableTarget = True
    Case Symbols.SymbolProcedure, Symbols.SymbolDeclare
        If Symbol = CurrentProcedure And SyntaxTree.KindOf(Target) = SyntaxTree.NodeName And Symbols.IsFunctionSymbol(Symbol) Then
            DataType = Symbols.DataTypeOf(Symbol)
            If DataType = Symbols.TypeNone Then Exit Function
            Address = ResultAddress
            StorableTarget = True
        Else
            Diagnostics.ReportToken SyntaxTree.TokenOf(Target), CodeAssignToCall, "Function call on left-hand side of assignment must return Variant or Object"
        End If
    Case Else
        Diagnostics.ReportToken SyntaxTree.TokenOf(Target), CodeModuleName, "Expected variable or procedure, not module"
    End Select
End Function

Private Function VariableAddress(ByVal Symbol As Long) As String
    If Symbols.KindOf(Symbol) = Symbols.SymbolVariable Then
        NoteExternal Symbol
        VariableAddress = GlobalName(Symbol)
    Else
        VariableAddress = Symbols.AddressText(Symbol)
    End If
End Function

Private Sub EmitCallStatement(ByVal Node As Long)
    Dim Target As Long
    Dim Symbol As Long
    Dim Ignored As String
    Dim Kind As Long
    Target = SyntaxTree.ChildA(Node)
    If SyntaxTree.KindOf(Target) <> SyntaxTree.NodeName And SyntaxTree.KindOf(Target) <> SyntaxTree.NodeDot Then
        Diagnostics.ReportToken SyntaxTree.TokenOf(Target), CodeExpectedProcedure, "Expected Sub, Function, or Property"
        Exit Sub
    End If
    Symbol = ResolveTarget(Target, True)
    If Symbol <= 0& Then Exit Sub
    If Symbols.KindOf(Symbol) <> Symbols.SymbolProcedure And Symbols.KindOf(Symbol) <> Symbols.SymbolDeclare Then
        Diagnostics.ReportToken SyntaxTree.TokenOf(Target), CodeExpectedProcedure, "Expected Sub, Function, or Property"
        Exit Sub
    End If
    Ignored = EmitCall(Symbol, SyntaxTree.ChildB(Node), SyntaxTree.TokenOf(Target), Kind)
End Sub

Private Sub EmitIf(ByVal Node As Long)
    Dim ThenLabel As String
    Dim ElseLabel As String
    Dim EndLabel As String
    ThenLabel = NewLabel()
    ElseLabel = NewLabel()
    EndLabel = NewLabel()
    EmitCondition SyntaxTree.ChildA(Node), ThenLabel, ElseLabel, ElseLabel
    StartLabel ThenLabel
    EmitBlock SyntaxTree.ChildB(Node)
    Jump EndLabel
    StartLabel ElseLabel
    EmitBlock SyntaxTree.ChildC(Node)
    StartLabel EndLabel
End Sub

' Works out a condition and jumps to TrueLabel or FalseLabel; a condition
' that fails jumps to FailedLabel.
Private Sub EmitCondition(ByVal Node As Long, TrueLabel As String, FalseLabel As String, FailedLabel As String)
    Dim Saved As String
    Dim Value As String
    Dim Test As String
    Dim Kind As Long
    Saved = FailLabel
    FailLabel = FailedLabel
    Value = Expression(Node, Kind)
    Test = NewTemp()
    Emit Test & " = icmp ne i64 " & Value & ", 0"
    EmitJumpText "br i1 " & Test & ", label %" & TrueLabel & ", label %" & FalseLabel
    FailLabel = Saved
End Sub

Private Sub PushLoop(ByVal Kind As Long, ExitLabel As String)
    If LoopDepth > UBound(LoopKinds) Then
        ReDim Preserve LoopKinds(0& To LoopDepth * 2&)
        ReDim Preserve LoopExits(0& To LoopDepth * 2&)
    End If
    LoopKinds(LoopDepth) = Kind
    LoopExits(LoopDepth) = ExitLabel
    LoopDepth = LoopDepth + 1&
End Sub

Private Sub PopLoop()
    LoopDepth = LoopDepth - 1&
End Sub

' For counter = start To end [Step step]. The end and the step are worked out
' once, before the start (definition 3.12). The loop runs while the counter
' has not passed the end; a step that takes the counter out of its type ends
' the loop and leaves the counter at its last value (decision 13).
Private Sub EmitFor(ByVal Node As Long)
    Dim Counter As Long
    Dim Symbol As Long
    Dim Address As String
    Dim DataType As Long
    Dim EndValue As String
    Dim StepValue As String
    Dim StartValue As String
    Dim Kind As Long
    Dim ExitLabel As String
    Dim HeadLabel As String
    Dim BodyLabel As String
    Dim Saved As String
    Dim Current As String
    Dim Upward As String
    Dim NotAbove As String
    Dim NotBelow As String
    Dim Inside As String
    Dim Following As String

    Counter = SyntaxTree.ChildA(Node)
    Symbol = ResolveTarget(Counter, False)
    If Symbol <= 0& Then Exit Sub
    Select Case Symbols.KindOf(Symbol)
    Case Symbols.SymbolVariable, Symbols.SymbolLocal, Symbols.SymbolParameter
    Case Else
        Diagnostics.ReportToken SyntaxTree.TokenOf(Counter), CodeForCounter, "Invalid For control variable"
        Exit Sub
    End Select
    If Not StorableTarget(Counter, Symbol, Address, DataType) Then Exit Sub

    Saved = FailLabel
    ExitLabel = NewLabel()
    HeadLabel = NewLabel()
    BodyLabel = NewLabel()
    FailLabel = ExitLabel
    EndValue = Expression(SyntaxTree.ChildC(Node), Kind)
    If SyntaxTree.ChildD(Node) <> 0& Then
        StepValue = Expression(SyntaxTree.ChildD(Node), Kind)
    Else
        StepValue = "1"
    End If
    StartValue = Expression(SyntaxTree.ChildB(Node), Kind)
    StoreValue Address, DataType, StartValue

    StartLabel HeadLabel
    Current = LoadValue(Address, DataType)
    Upward = NewTemp()
    Emit Upward & " = icmp sge i64 " & StepValue & ", 0"
    NotAbove = NewTemp()
    Emit NotAbove & " = icmp sle i64 " & Current & ", " & EndValue
    NotBelow = NewTemp()
    Emit NotBelow & " = icmp sge i64 " & Current & ", " & EndValue
    Inside = NewTemp()
    Emit Inside & " = select i1 " & Upward & ", i1 " & NotAbove & ", i1 " & NotBelow
    EmitJumpText "br i1 " & Inside & ", label %" & BodyLabel & ", label %" & ExitLabel

    StartLabel BodyLabel
    PushLoop LoopFor, ExitLabel
    EmitBlock SyntaxTree.ChildE(Node)
    PopLoop

    FailLabel = ExitLabel
    Current = LoadValue(Address, DataType)
    Following = Arithmetic("sadd", Current, StepValue)
    StoreValue Address, DataType, Following
    Jump HeadLabel
    StartLabel ExitLabel
    FailLabel = Saved
End Sub

' Do [While|Until c] ... Loop [While|Until c]. A condition that fails ends
' the loop (definition 3.4, rule 3).
Private Sub EmitDo(ByVal Node As Long)
    Dim TopLabel As String
    Dim BodyLabel As String
    Dim TestLabel As String
    Dim ExitLabel As String
    Dim Test As Long
    TopLabel = NewLabel()
    BodyLabel = NewLabel()
    TestLabel = NewLabel()
    ExitLabel = NewLabel()
    Test = SyntaxTree.ValueOf(Node)
    StartLabel TopLabel
    If Test = SyntaxTree.DoTestWhileFirst Then
        EmitCondition SyntaxTree.ChildA(Node), BodyLabel, ExitLabel, ExitLabel
    ElseIf Test = SyntaxTree.DoTestUntilFirst Then
        EmitCondition SyntaxTree.ChildA(Node), ExitLabel, BodyLabel, ExitLabel
    End If
    StartLabel BodyLabel
    PushLoop LoopDo, ExitLabel
    EmitBlock SyntaxTree.ChildB(Node)
    PopLoop
    StartLabel TestLabel
    If Test = SyntaxTree.DoTestWhileLast Then
        EmitCondition SyntaxTree.ChildA(Node), TopLabel, ExitLabel, ExitLabel
    ElseIf Test = SyntaxTree.DoTestUntilLast Then
        EmitCondition SyntaxTree.ChildA(Node), ExitLabel, TopLabel, ExitLabel
    Else
        Jump TopLabel
    End If
    StartLabel ExitLabel
End Sub

Private Sub EmitWhile(ByVal Node As Long)
    Dim TopLabel As String
    Dim BodyLabel As String
    Dim ExitLabel As String
    TopLabel = NewLabel()
    BodyLabel = NewLabel()
    ExitLabel = NewLabel()
    StartLabel TopLabel
    EmitCondition SyntaxTree.ChildA(Node), BodyLabel, ExitLabel, ExitLabel
    StartLabel BodyLabel
    PushLoop LoopWhile, ExitLabel
    EmitBlock SyntaxTree.ChildB(Node)
    PopLoop
    Jump TopLabel
    StartLabel ExitLabel
End Sub

Private Sub EmitExit(ByVal Node As Long)
    Dim Index As Long
    Dim Wanted As Long
    Select Case SyntaxTree.ValueOf(Node)
    Case Keywords.KeywordSub
        If Symbols.IsFunctionSymbol(CurrentProcedure) Then
            Diagnostics.ReportToken SyntaxTree.TokenOf(Node), CodeExit, "Exit Sub not allowed in Function or Property"
        Else
            Jump ReturnLabel
        End If
    Case Keywords.KeywordFunction
        If Not Symbols.IsFunctionSymbol(CurrentProcedure) Then
            Diagnostics.ReportToken SyntaxTree.TokenOf(Node), CodeExit, "Exit Function not allowed in Sub or Property"
        Else
            Jump ReturnLabel
        End If
    Case Keywords.KeywordLoop
        If LoopDepth = 0& Then
            Diagnostics.ReportToken SyntaxTree.TokenOf(Node), CodeExit, "Exit Loop not within a loop"
        Else
            Jump LoopExits(0&)
        End If
    Case Else
        If SyntaxTree.ValueOf(Node) = Keywords.KeywordFor Then Wanted = LoopFor Else Wanted = LoopDo
        For Index = LoopDepth - 1& To 0& Step -1&
            If LoopKinds(Index) = Wanted Then
                Jump LoopExits(Index)
                Exit Sub
            End If
        Next
        If Wanted = LoopFor Then
            Diagnostics.ReportToken SyntaxTree.TokenOf(Node), CodeExit, "Exit For not within For...Next"
        Else
            Diagnostics.ReportToken SyntaxTree.TokenOf(Node), CodeExit, "Exit Do not within Do...Loop"
        End If
    End Select
End Sub

' ---- names ----

' The symbol a Name or Dot node stands for. 0 or -1 after an error was
' reported. AsProcedure picks VB6's message for a name not found.
Private Function ResolveTarget(ByVal Node As Long, ByVal AsProcedure As Boolean) As Long
    Dim Token As Long
    Dim Lower As String
    Dim Symbol As Long
    Dim Left As Long
    Token = SyntaxTree.TokenOf(Node)
    If SyntaxTree.KindOf(Node) = SyntaxTree.NodeName Then
        Lower = TextTools.AsciiLower(Tokens.TokenNameText(Token))
        Symbol = FindLocal(Lower)
        If Symbol = 0& Then Symbol = Symbols.FindName(Lower, CurrentModule, Token)
        If Symbol = 0& Then
            If AsProcedure Then
                Diagnostics.ReportToken Token, CodeProcedureNotDefined, "Sub or Function not defined"
            Else
                Diagnostics.ReportToken Token, CodeNotDefined, "Variable not defined"
            End If
        End If
        ResolveTarget = Symbol
        Exit Function
    End If
    If SyntaxTree.KindOf(Node) = SyntaxTree.NodeDot Then
        Left = SyntaxTree.ChildA(Node)
        If SyntaxTree.KindOf(Left) = SyntaxTree.NodeName Then
            Lower = TextTools.AsciiLower(Tokens.TokenNameText(SyntaxTree.TokenOf(Left)))
            Symbol = FindLocal(Lower)
            If Symbol = 0& Then Symbol = Symbols.FindName(Lower, CurrentModule, SyntaxTree.TokenOf(Left))
            If Symbol > 0& Then
                If Symbols.KindOf(Symbol) = Symbols.SymbolModule Then
                    Symbol = Symbols.FindMember(TextTools.AsciiLower(Tokens.TokenNameText(Token)), Symbol, CurrentModule)
                    If Symbol = 0& Then Diagnostics.ReportToken Token, CodeMemberNotFound, "Method or data member not found"
                    ResolveTarget = Symbol
                    Exit Function
                End If
            ElseIf Symbol = 0& Then
                Diagnostics.ReportToken SyntaxTree.TokenOf(Left), CodeNotDefined, "Variable not defined"
                ResolveTarget = 0&
                Exit Function
            Else
                ResolveTarget = Symbol
                Exit Function
            End If
        End If
        Diagnostics.ReportToken Token, CodeNotSupported, "A member of an object or record is not supported yet"
        ResolveTarget = 0&
        Exit Function
    End If
    Diagnostics.ReportToken Token, CodeExpectedProcedure, "Expected Sub, Function, or Property"
    ResolveTarget = 0&
End Function

' ---- calls ----

' Calls a procedure or Declare with the arguments chained from First. Gives
' a function's value as an i64 (and its type in Kind), or "0" for a Sub.
Private Function EmitCall(ByVal Procedure As Long, ByVal First As Long, ByVal Token As Long, Kind As Long) As String
    Dim Count As Long
    Dim Argument As Long
    Dim Parameter As Long
    Dim List As String
    Dim Passed As String
    Dim Callee As String
    Dim Result As String

    Kind = Symbols.DataTypeOf(Procedure)
    If Not Symbols.IsFunctionSymbol(Procedure) Then Kind = Symbols.TypeLong
    EmitCall = "0"
    Count = SyntaxTree.ChainLength(First)
    If Count < Symbols.ParameterCountOf(Procedure) Then
        Diagnostics.ReportToken Token, CodeArgumentMissing, "Argument not optional"
        Exit Function
    End If
    If Count > Symbols.ParameterCountOf(Procedure) Then
        Diagnostics.ReportToken Token, CodeArgumentCount, "Wrong number of arguments or invalid property assignment"
        Exit Function
    End If
    Argument = First
    Parameter = Symbols.FirstParameterOf(Procedure)
    Do While Argument <> 0&
        Passed = PassArgument(Argument, Parameter)
        If Len(List) > 0& Then List = List & ", "
        List = List & ParameterType(Parameter) & " " & Passed
        Argument = SyntaxTree.NextOf(Argument)
        Parameter = Symbols.NextParameterOf(Parameter)
    Loop

    If Symbols.KindOf(Procedure) = Symbols.SymbolDeclare Then
        NoteImport Procedure
        Callee = "@" & QuotedName(ImportName(Procedure))
    Else
        NoteExternal Procedure
        Callee = GlobalName(Procedure)
    End If
    If Symbols.IsFunctionSymbol(Procedure) Then
        Result = NewTemp()
        Emit Result & " = call " & ResultType(Procedure) & " " & Callee & "(" & List & ")"
        EmitCall = Widen(Result, Symbols.DataTypeOf(Procedure))
    Else
        Emit "call void " & Callee & "(" & List & ")"
    End If
End Function

' One argument, as the parameter takes it. ByRef: a variable of the
' parameter's type passes its address; any other value goes through a copy
' (decision 12).
Private Function PassArgument(ByVal Argument As Long, ByVal Parameter As Long) As String
    Dim DataType As Long
    Dim Value As String
    Dim Kind As Long
    Dim Symbol As Long
    Dim Address As String
    Dim ArgumentType As Long
    Dim Slot As String
    DataType = Symbols.DataTypeOf(Parameter)
    If Symbols.PassingOf(Parameter) = SyntaxTree.PassByVal Then
        Value = Expression(Argument, Kind)
        PassArgument = Narrow(Value, DataType)
        Exit Function
    End If
    If SyntaxTree.KindOf(Argument) = SyntaxTree.NodeName Or SyntaxTree.KindOf(Argument) = SyntaxTree.NodeDot Then
        Symbol = ResolveTarget(Argument, False)
        If Symbol <= 0& Then
            PassArgument = "null"
            Exit Function
        End If
        If IsStoredName(Argument, Symbol) Then
            If Not StorableTarget(Argument, Symbol, Address, ArgumentType) Then
                PassArgument = "null"
                Exit Function
            End If
            If ArgumentType <> DataType Then
                Diagnostics.ReportToken SyntaxTree.TokenOf(Argument), CodeByRefMismatch, "ByRef argument type mismatch"
                PassArgument = "null"
                Exit Function
            End If
            PassArgument = Address
            Exit Function
        End If
    End If
    Value = Expression(Argument, Kind)
    Slot = NewSlot(DataType, False)
    StoreValue Slot, DataType, Value
    PassArgument = Slot
End Function

' True when a name stands for a stored value: a variable, a parameter, a
' local, or (inside a function) the function's own value.
Private Function IsStoredName(ByVal Node As Long, ByVal Symbol As Long) As Boolean
    Select Case Symbols.KindOf(Symbol)
    Case Symbols.SymbolVariable, Symbols.SymbolLocal, Symbols.SymbolParameter
        IsStoredName = True
    Case Symbols.SymbolProcedure
        IsStoredName = (Symbol = CurrentProcedure) And (SyntaxTree.KindOf(Node) = SyntaxTree.NodeName) And Symbols.IsFunctionSymbol(Symbol)
    Case Else
        IsStoredName = False
    End Select
End Function

' ---- values ----

' Loads a stored value as an i64.
Private Function LoadValue(Address As String, ByVal DataType As Long) As String
    Dim Loaded As String
    Loaded = NewTemp()
    Emit Loaded & " = load " & StorageType(DataType) & ", ptr " & Address
    LoadValue = Widen(Loaded, DataType)
End Function

' A value of a data type's storage made an i64.
Private Function Widen(Value As String, ByVal DataType As Long) As String
    Dim Wide As String
    If StorageType(DataType) = "i64" Then
        Widen = Value
        Exit Function
    End If
    Wide = NewTemp()
    If DataType = Symbols.TypeByte Then
        Emit Wide & " = zext i8 " & Value & " to i64"
    Else
        Emit Wide & " = sext " & StorageType(DataType) & " " & Value & " to i64"
    End If
    Widen = Wide
End Function

' An i64 made a value of a data type's storage; a value outside the type
' fails the statement (error 6 in VB6). A number becomes a Boolean as in
' VB6: anything but 0 is True (-1).
Private Function Narrow(Value As String, ByVal DataType As Long) As String
    Dim Shifted As String
    Dim Outside As String
    Dim Narrowed As String
    Select Case DataType
    Case Symbols.TypeByte
        Outside = NewTemp()
        Emit Outside & " = icmp ugt i64 " & Value & ", 255"
        FailIf Outside
        Narrowed = NewTemp()
        Emit Narrowed & " = trunc i64 " & Value & " to i8"
    Case Symbols.TypeInteger
        Shifted = NewTemp()
        Emit Shifted & " = add i64 " & Value & ", 32768"
        Outside = NewTemp()
        Emit Outside & " = icmp ugt i64 " & Shifted & ", 65535"
        FailIf Outside
        Narrowed = NewTemp()
        Emit Narrowed & " = trunc i64 " & Value & " to i16"
    Case Symbols.TypeLong
        Shifted = NewTemp()
        Emit Shifted & " = add i64 " & Value & ", 2147483648"
        Outside = NewTemp()
        Emit Outside & " = icmp ugt i64 " & Shifted & ", 4294967295"
        FailIf Outside
        Narrowed = NewTemp()
        Emit Narrowed & " = trunc i64 " & Value & " to i32"
    Case Symbols.TypeBoolean
        Outside = NewTemp()
        Emit Outside & " = icmp ne i64 " & Value & ", 0"
        Narrowed = NewTemp()
        Emit Narrowed & " = select i1 " & Outside & ", i16 -1, i16 0"
    Case Else
        Narrowed = Value
    End Select
    Narrow = Narrowed
End Function

Private Sub StoreValue(Address As String, ByVal DataType As Long, Value As String)
    Dim Stored As String
    Stored = Narrow(Value, DataType)
    Emit "store " & StorageType(DataType) & " " & Stored & ", ptr " & Address
End Sub

' ---- expressions ----

' Works out an expression as an i64 and gives its VB6 kind in Kind
' (decision 11). After an error it gives "0".
Private Function Expression(ByVal Node As Long, Kind As Long) As String
    Dim Value As Whole
    Kind = Symbols.TypeLong
    Expression = "0"
    Select Case SyntaxTree.KindOf(Node)
    Case SyntaxTree.NodeNumber
        If NumberLiterals.NumberValue(SyntaxTree.TokenOf(Node), Value, Kind) Then Expression = WholeNumber.WholeToText(Value)
    Case SyntaxTree.NodeBoolean
        Kind = Symbols.TypeBoolean
        If SyntaxTree.ValueOf(Node) <> 0& Then Expression = "-1"
    Case SyntaxTree.NodeParenthesis
        Expression = Expression(SyntaxTree.ChildA(Node), Kind)
    Case SyntaxTree.NodeName, SyntaxTree.NodeDot
        Expression = NameValue(Node, Kind)
    Case SyntaxTree.NodeApply
        Expression = ApplyValue(Node, Kind)
    Case SyntaxTree.NodeUnary
        Expression = UnaryValue(Node, Kind)
    Case SyntaxTree.NodeBinary
        Expression = BinaryValue(Node, Kind)
    Case SyntaxTree.NodeText
        Diagnostics.ReportToken SyntaxTree.TokenOf(Node), CodeNotSupported, "String is not supported yet"
    Case Else
        Diagnostics.ReportToken SyntaxTree.TokenOf(Node), CodeNotSupported, "This expression is not supported yet"
    End Select
End Function

Private Function NameValue(ByVal Node As Long, Kind As Long) As String
    Dim Symbol As Long
    Dim Address As String
    Dim DataType As Long
    NameValue = "0"
    Kind = Symbols.TypeLong
    Symbol = ResolveTarget(Node, False)
    If Symbol <= 0& Then Exit Function
    If IsStoredName(Node, Symbol) Then
        If Not StorableTarget(Node, Symbol, Address, DataType) Then Exit Function
        Kind = DataType
        NameValue = LoadValue(Address, DataType)
        Exit Function
    End If
    Select Case Symbols.KindOf(Symbol)
    Case Symbols.SymbolProcedure, Symbols.SymbolDeclare
        If Not Symbols.IsFunctionSymbol(Symbol) Then
            Diagnostics.ReportToken SyntaxTree.TokenOf(Node), CodeExpectedValue, "Expected Function or variable"
            Exit Function
        End If
        If Not Symbols.SuffixAgrees(SyntaxTree.TokenOf(Node), Symbols.DataTypeOf(Symbol)) Then Exit Function
        NameValue = EmitCall(Symbol, 0&, SyntaxTree.TokenOf(Node), Kind)
    Case Else
        Diagnostics.ReportToken SyntaxTree.TokenOf(Node), CodeModuleName, "Expected variable or procedure, not module"
    End Select
End Function

Private Function ApplyValue(ByVal Node As Long, Kind As Long) As String
    Dim Target As Long
    Dim Symbol As Long
    ApplyValue = "0"
    Kind = Symbols.TypeLong
    Target = SyntaxTree.ChildA(Node)
    If SyntaxTree.KindOf(Target) <> SyntaxTree.NodeName And SyntaxTree.KindOf(Target) <> SyntaxTree.NodeDot Then
        Diagnostics.ReportToken SyntaxTree.TokenOf(Node), CodeExpectedArray, "Expected array"
        Exit Function
    End If
    Symbol = ResolveTarget(Target, True)
    If Symbol <= 0& Then Exit Function
    Select Case Symbols.KindOf(Symbol)
    Case Symbols.SymbolProcedure, Symbols.SymbolDeclare
        If Not Symbols.IsFunctionSymbol(Symbol) Then
            Diagnostics.ReportToken SyntaxTree.TokenOf(Target), CodeExpectedValue, "Expected Function or variable"
            Exit Function
        End If
        If Not Symbols.SuffixAgrees(SyntaxTree.TokenOf(Target), Symbols.DataTypeOf(Symbol)) Then Exit Function
        ApplyValue = EmitCall(Symbol, SyntaxTree.ChildB(Node), SyntaxTree.TokenOf(Target), Kind)
    Case Symbols.SymbolModule
        Diagnostics.ReportToken SyntaxTree.TokenOf(Target), CodeModuleName, "Expected variable or procedure, not module"
    Case Else
        Diagnostics.ReportToken SyntaxTree.TokenOf(Target), CodeExpectedArray, "Expected array"
    End Select
End Function

' The kind of an arithmetic result (decision 11): the wider kind; Boolean
' with a number gives the number's kind, two Booleans an Integer. LongPtr
' counts as LongLong.
Private Function ArithmeticKind(ByVal Left As Long, ByVal Right As Long) As Long
    If Left = Symbols.TypeLongPtr Then Left = Symbols.TypeLongLong
    If Right = Symbols.TypeLongPtr Then Right = Symbols.TypeLongLong
    If Left = Symbols.TypeBoolean And Right = Symbols.TypeBoolean Then
        ArithmeticKind = Symbols.TypeInteger
    ElseIf Left = Symbols.TypeBoolean Then
        ArithmeticKind = Right
    ElseIf Right = Symbols.TypeBoolean Then
        ArithmeticKind = Left
    ElseIf Left > Right Then
        ArithmeticKind = Left
    Else
        ArithmeticKind = Right
    End If
End Function

Private Function LogicalKind(ByVal Left As Long, ByVal Right As Long) As Long
    If Left = Symbols.TypeBoolean And Right = Symbols.TypeBoolean Then
        LogicalKind = Symbols.TypeBoolean
    Else
        LogicalKind = ArithmeticKind(Left, Right)
    End If
End Function

' An overflow-checked operation: "sadd", "ssub" or "smul".
Private Function Arithmetic(Operation As String, Left As String, Right As String) As String
    Dim Pair As String
    Dim Value As String
    Dim Overflow As String
    If Operation = "sadd" Then UsesAdd = True
    If Operation = "ssub" Then UsesSubtract = True
    If Operation = "smul" Then UsesMultiply = True
    Pair = NewTemp()
    Emit Pair & " = call {i64, i1} @llvm." & Operation & ".with.overflow.i64(i64 " & Left & ", i64 " & Right & ")"
    Value = NewTemp()
    Emit Value & " = extractvalue {i64, i1} " & Pair & ", 0"
    Overflow = NewTemp()
    Emit Overflow & " = extractvalue {i64, i1} " & Pair & ", 1"
    FailIf Overflow
    Arithmetic = Value
End Function

' Not, keeping the kind: Not of a Byte is 255 minus it while the value is a
' Byte's (a Byte result outside 0 to 255 is carried as a LongLong).
Private Function NotValue(Value As String, ByVal Kind As Long) As String
    Dim Inside As String
    Dim AsByte As String
    Dim AsWhole As String
    Dim Result As String
    If Kind = Symbols.TypeByte Then
        Inside = NewTemp()
        Emit Inside & " = icmp ule i64 " & Value & ", 255"
        AsByte = NewTemp()
        Emit AsByte & " = sub i64 255, " & Value
        AsWhole = NewTemp()
        Emit AsWhole & " = xor i64 " & Value & ", -1"
        Result = NewTemp()
        Emit Result & " = select i1 " & Inside & ", i64 " & AsByte & ", i64 " & AsWhole
    Else
        Result = NewTemp()
        Emit Result & " = xor i64 " & Value & ", -1"
    End If
    NotValue = Result
End Function

Private Function UnaryValue(ByVal Node As Long, Kind As Long) As String
    Dim Operand As String
    Operand = Expression(SyntaxTree.ChildA(Node), Kind)
    Select Case SyntaxTree.ValueOf(Node)
    Case SyntaxTree.UnaryNegate
        UnaryValue = Arithmetic("ssub", "0", Operand)
        If Kind = Symbols.TypeByte Or Kind = Symbols.TypeBoolean Then Kind = Symbols.TypeInteger
        If Kind = Symbols.TypeLongPtr Then Kind = Symbols.TypeLongLong
    Case SyntaxTree.UnaryNot
        UnaryValue = NotValue(Operand, Kind)
    Case Else
        UnaryValue = Operand
    End Select
End Function

Private Function BinaryValue(ByVal Node As Long, Kind As Long) As String
    Dim Operator As Long
    Dim Left As String
    Dim Right As String
    Dim LeftKind As Long
    Dim RightKind As Long
    Dim Result As String
    Dim Test As String
    Dim Other As String
    Dim Both As String
    Dim Safe As String
    Dim Inverted As String

    Operator = SyntaxTree.ValueOf(Node)
    Kind = Symbols.TypeLong
    BinaryValue = "0"
    Select Case Operator
    Case SyntaxTree.BinaryDivide, SyntaxTree.BinaryPower
        Diagnostics.ReportToken SyntaxTree.TokenOf(Node), CodeNotSupported, "Floating-point arithmetic is not supported yet"
        Exit Function
    Case SyntaxTree.BinaryConcatenate
        Diagnostics.ReportToken SyntaxTree.TokenOf(Node), CodeNotSupported, "String is not supported yet"
        Exit Function
    Case SyntaxTree.BinaryLike
        Diagnostics.ReportToken SyntaxTree.TokenOf(Node), CodeNotSupported, "Like is not supported yet"
        Exit Function
    Case SyntaxTree.BinaryIs
        Diagnostics.ReportToken SyntaxTree.TokenOf(Node), CodeNotSupported, "Is is not supported yet"
        Exit Function
    End Select

    Left = Expression(SyntaxTree.ChildA(Node), LeftKind)
    Right = Expression(SyntaxTree.ChildB(Node), RightKind)
    Select Case Operator
    Case SyntaxTree.BinaryAdd
        Kind = ArithmeticKind(LeftKind, RightKind)
        BinaryValue = Arithmetic("sadd", Left, Right)
    Case SyntaxTree.BinarySubtract
        Kind = ArithmeticKind(LeftKind, RightKind)
        BinaryValue = Arithmetic("ssub", Left, Right)
    Case SyntaxTree.BinaryMultiply
        Kind = ArithmeticKind(LeftKind, RightKind)
        BinaryValue = Arithmetic("smul", Left, Right)
    Case SyntaxTree.BinaryIntegerDivide
        Kind = ArithmeticKind(LeftKind, RightKind)
        Test = NewTemp()
        Emit Test & " = icmp eq i64 " & Right & ", 0"
        FailIf Test
        Test = NewTemp()
        Emit Test & " = icmp eq i64 " & Right & ", -1"
        Other = NewTemp()
        Emit Other & " = icmp eq i64 " & Left & ", -9223372036854775808"
        Both = NewTemp()
        Emit Both & " = and i1 " & Test & ", " & Other
        FailIf Both
        Result = NewTemp()
        Emit Result & " = sdiv i64 " & Left & ", " & Right
        BinaryValue = Result
    Case SyntaxTree.BinaryModulo
        Kind = ArithmeticKind(LeftKind, RightKind)
        Test = NewTemp()
        Emit Test & " = icmp eq i64 " & Right & ", 0"
        FailIf Test
        ' x Mod -1 is 0; dividing by 1 gives that without the trap of the
        ' smallest value divided by -1.
        Test = NewTemp()
        Emit Test & " = icmp eq i64 " & Right & ", -1"
        Safe = NewTemp()
        Emit Safe & " = select i1 " & Test & ", i64 1, i64 " & Right
        Result = NewTemp()
        Emit Result & " = srem i64 " & Left & ", " & Safe
        BinaryValue = Result
    Case SyntaxTree.BinaryEqual
        BinaryValue = Comparison("eq", Left, Right, Kind)
    Case SyntaxTree.BinaryNotEqual
        BinaryValue = Comparison("ne", Left, Right, Kind)
    Case SyntaxTree.BinaryLess
        BinaryValue = Comparison("slt", Left, Right, Kind)
    Case SyntaxTree.BinaryLessEqual
        BinaryValue = Comparison("sle", Left, Right, Kind)
    Case SyntaxTree.BinaryGreater
        BinaryValue = Comparison("sgt", Left, Right, Kind)
    Case SyntaxTree.BinaryGreaterEqual
        BinaryValue = Comparison("sge", Left, Right, Kind)
    Case SyntaxTree.BinaryAnd
        Kind = LogicalKind(LeftKind, RightKind)
        Result = NewTemp()
        Emit Result & " = and i64 " & Left & ", " & Right
        BinaryValue = Result
    Case SyntaxTree.BinaryOr
        Kind = LogicalKind(LeftKind, RightKind)
        Result = NewTemp()
        Emit Result & " = or i64 " & Left & ", " & Right
        BinaryValue = Result
    Case SyntaxTree.BinaryXor
        Kind = LogicalKind(LeftKind, RightKind)
        Result = NewTemp()
        Emit Result & " = xor i64 " & Left & ", " & Right
        BinaryValue = Result
    Case SyntaxTree.BinaryEqv
        Kind = LogicalKind(LeftKind, RightKind)
        Result = NewTemp()
        Emit Result & " = xor i64 " & Left & ", " & Right
        BinaryValue = NotValue(Result, Kind)
    Case SyntaxTree.BinaryImp
        Kind = LogicalKind(LeftKind, RightKind)
        Inverted = NotValue(Left, Kind)
        Result = NewTemp()
        Emit Result & " = or i64 " & Inverted & ", " & Right
        BinaryValue = Result
    End Select
End Function

Private Function Comparison(Condition As String, Left As String, Right As String, Kind As Long) As String
    Dim Test As String
    Dim Result As String
    Kind = Symbols.TypeBoolean
    Test = NewTemp()
    Emit Test & " = icmp " & Condition & " i64 " & Left & ", " & Right
    Result = NewTemp()
    Emit Result & " = sext i1 " & Test & " to i64"
    Comparison = Result
End Function
