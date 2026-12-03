Attribute VB_Name = "NativeIntrinsics"
' Emits identity-bound primitive wrappers from freshly validated declarations and role facts,
' and the procedures that stand for procedures of a library (Declare).

' Selects reviewed private ABI bodies; ordinary source spellings never confer authority.
Public Function TryEmit(ByRef Symbols() As DeclarationBinder.BoundSymbol, ByVal SymbolCount As Long, ByRef Layouts() As AggregateLayout.StorageFact, ByRef Plans() As NativePlanning.NativeSymbolPlan, ByRef Roles() As Long, ByRef Support As ManagedSupport.RolePlan, ByRef State As LLVMWriter.WriterState, ByRef Buffer() As Byte, ByVal Token As Long, ByRef Catalog() As Byte) As Boolean
    Dim Index As Long
    Dim Node As Long
    Dim Role As Long
    Dim Template As Long
    Dim Parameter As Long
    Dim Stride As Long
    Dim LayoutSymbol As Long
    On Error GoTo Failed
    If State.Failed Then Exit Function
    Do While Index < SymbolCount
        If Plans(Index).IsReachable And (Symbols(Index).Kind = SourceParser.FunctionNode Or Symbols(Index).Kind = SourceParser.SubNode) Then
            Node = Symbols(Index).DeclarationNode
            Role = Roles(Node - 1)
            Template = 0
            Stride = 0
            LayoutSymbol = 0
            If Role = PrimitiveRoles.MemoryCollect Then Template = LLVMTemplates.IntrinsicMemoryCollect
            If Role = PrimitiveRoles.VariantTag Then Template = LLVMTemplates.IntrinsicVariantTag
            If Role = PrimitiveRoles.ObjectMonitorTryEnter Then Template = LLVMTemplates.IntrinsicMonitorTryEnter
            If Role = PrimitiveRoles.ObjectMonitorLeave Then Template = LLVMTemplates.IntrinsicMonitorLeave
            If Role = PrimitiveRoles.ObjectMonitorYield Then Template = LLVMTemplates.IntrinsicMonitorYield
            If Role = PrimitiveRoles.ManagedWorkspace Then Template = LLVMTemplates.IntrinsicManagedWorkspace
            If Role = PrimitiveRoles.ArrayLength Then Template = LLVMTemplates.IntrinsicArrayLength
            If Role = PrimitiveRoles.MemoryCopyBytes Then Template = LLVMTemplates.IntrinsicMemoryCopyBytes
            If Role = PrimitiveRoles.ArrayTryResize Then Template = LLVMTemplates.IntrinsicArrayResize
            If Role = PrimitiveRoles.ArrayTryCopy Then Template = LLVMTemplates.IntrinsicArrayCopy
            If Role = PrimitiveRoles.ArrayMove Then Template = LLVMTemplates.IntrinsicArrayMove
            If Role = PrimitiveRoles.ManagedBeginCollection Then Template = LLVMTemplates.IntrinsicManagedBeginCollection
            If Role = PrimitiveRoles.ManagedEndCollection Then Template = LLVMTemplates.IntrinsicManagedEndCollection
            If Role = PrimitiveRoles.ManagedSnapshotCounts Then Template = LLVMTemplates.IntrinsicManagedSnapshotCounts
            If Role = PrimitiveRoles.ManagedAllocationAt Then Template = LLVMTemplates.IntrinsicManagedAllocationAt
            If Role = PrimitiveRoles.ManagedRootAt Then Template = LLVMTemplates.IntrinsicManagedRootAt
            If Role = PrimitiveRoles.ManagedMark Then Template = LLVMTemplates.IntrinsicManagedMark
            If Role = PrimitiveRoles.ManagedMarked Then Template = LLVMTemplates.IntrinsicManagedMarked
            If Role = PrimitiveRoles.ManagedEdgeCount Then Template = LLVMTemplates.IntrinsicManagedEdgeCount
            If Role = PrimitiveRoles.ManagedEdgeAt Then Template = LLVMTemplates.IntrinsicManagedEdgeAt
            If Role = PrimitiveRoles.ManagedSealCollection Then Template = LLVMTemplates.IntrinsicManagedSealCollection
            If Role = PrimitiveRoles.ManagedReclaim Then Template = LLVMTemplates.IntrinsicManagedReclaim
            If Role = PrimitiveRoles.TextByteLength Then Template = LLVMTemplates.IntrinsicTextByteLength
            If Role = PrimitiveRoles.TextScalarLength Then Template = LLVMTemplates.IntrinsicTextScalarLength
            If Role = PrimitiveRoles.TextReadByte Then Template = LLVMTemplates.IntrinsicTextReadByte
            If Role = PrimitiveRoles.TextCreate Then Template = LLVMTemplates.IntrinsicTextCreate
            If Role = PrimitiveRoles.TextWriteByte Then Template = LLVMTemplates.IntrinsicTextWriteByte
            If Role = PrimitiveRoles.TextPublish Then Template = LLVMTemplates.IntrinsicTextPublish: Stride = Support.PublishTextSymbol
            If Role = PrimitiveRoles.TextCommit Then Template = LLVMTemplates.IntrinsicTextCommit
            If Role = PrimitiveRoles.TextCandidateInfo Then Template = LLVMTemplates.IntrinsicTextCandidateInfo
            If Role = PrimitiveRoles.TextReadCandidateByte Then Template = LLVMTemplates.IntrinsicTextReadCandidateByte
            If Role = PrimitiveRoles.TextAbandon Then Template = LLVMTemplates.IntrinsicTextAbandon
            If Role = PrimitiveRoles.FileTryOpen Then Template = LLVMTemplates.IntrinsicFileOpen
            If Role = PrimitiveRoles.FileTryCreateNew Then Template = LLVMTemplates.IntrinsicFileCreateNew
            If Role = PrimitiveRoles.FileTryRead Then Template = LLVMTemplates.IntrinsicFileRead
            If Role = PrimitiveRoles.FileTryWrite Then Template = LLVMTemplates.IntrinsicFileWrite
            If Role = PrimitiveRoles.FileTryClose Then Template = LLVMTemplates.IntrinsicFileClose
            If Role = PrimitiveRoles.LeaseAcquire Then Template = LLVMTemplates.IntrinsicLeaseAcquire
            If Role = PrimitiveRoles.LeaseClose Then Template = LLVMTemplates.IntrinsicLeaseClose
            If Role = PrimitiveRoles.FileTryFlush Then Template = LLVMTemplates.IntrinsicFileFlush
            If Role = PrimitiveRoles.ErrorSet Then Template = LLVMTemplates.IntrinsicErrorSet
            If Role = PrimitiveRoles.SystemReadCommandLine Then Template = LLVMTemplates.IntrinsicSystemCommandLine
            If Role = PrimitiveRoles.SystemWriteStandard Then Template = LLVMTemplates.IntrinsicSystemWrite
            If Role = PrimitiveRoles.FileFinalPath Then Template = LLVMTemplates.IntrinsicFileFinalPath
            If Role = PrimitiveRoles.PathFullPath Then Template = LLVMTemplates.IntrinsicPathFullPath
            If Role = PrimitiveRoles.PathCompareOrdinal Then Template = LLVMTemplates.IntrinsicPathCompareOrdinal
            If Role = PrimitiveRoles.ProcessStart Then Template = LLVMTemplates.IntrinsicProcessStart
            If Role = PrimitiveRoles.ProcessWait Then Template = LLVMTemplates.IntrinsicProcessWait
            If Role = PrimitiveRoles.ProcessTerminate Then Template = LLVMTemplates.IntrinsicProcessTerminate
            If Role = PrimitiveRoles.ProcessClose Then Template = LLVMTemplates.IntrinsicProcessClose
            If Role = PrimitiveRoles.FileOpenDirectory Then Template = LLVMTemplates.IntrinsicFileOpenDirectory
            If Role = PrimitiveRoles.FileIdentity Then Template = LLVMTemplates.IntrinsicFileIdentity
            If Role = PrimitiveRoles.FileLength Then Template = LLVMTemplates.IntrinsicFileLength
            If Role = PrimitiveRoles.FileExchangeNumber Then Template = LLVMTemplates.IntrinsicFileExchangeNumber
            If Role = PrimitiveRoles.FileMove Then Template = LLVMTemplates.IntrinsicFileMove
            If Role = PrimitiveRoles.FileExchangeNumberState Then Template = LLVMTemplates.IntrinsicFileExchangeNumberState
            If Role = PrimitiveRoles.FileOpenForWriting Then Template = LLVMTemplates.IntrinsicFileOpenForWriting
            If Role = PrimitiveRoles.SystemLocaleSign Then Template = LLVMTemplates.IntrinsicSystemLocaleSign
            If Role = PrimitiveRoles.FloatToBits Then Template = LLVMTemplates.IntrinsicFloatToBits
            If Role = PrimitiveRoles.FloatFromBits Then Template = LLVMTemplates.IntrinsicFloatFromBits
            If Role = PrimitiveRoles.SystemExecutablePath Then Template = LLVMTemplates.IntrinsicSystemExecutablePath
            If Role = PrimitiveRoles.SystemMonotonicMilliseconds Then Template = LLVMTemplates.IntrinsicSystemMonotonicMilliseconds
            If Role = PrimitiveRoles.DirectoryCreate Then Template = LLVMTemplates.IntrinsicDirectoryCreate
            If Role = PrimitiveRoles.DirectoryRemove Then Template = LLVMTemplates.IntrinsicDirectoryRemove
            If Role = PrimitiveRoles.FileDelete Then Template = LLVMTemplates.IntrinsicFileDelete
            If Role = PrimitiveRoles.FileReplace Then Template = LLVMTemplates.IntrinsicFileReplace
            If Role = PrimitiveRoles.PathKind Then Template = LLVMTemplates.IntrinsicPathKind
            If Role = PrimitiveRoles.ThreadCurrentId Then Template = LLVMTemplates.IntrinsicThreadCurrentId
            If Role = PrimitiveRoles.ThreadIsAlive Then Template = LLVMTemplates.IntrinsicThreadIsAlive
            If Role = PrimitiveRoles.ThreadWait Then Template = LLVMTemplates.IntrinsicThreadWait
            If Role = PrimitiveRoles.ThreadRequestStop Then Template = LLVMTemplates.IntrinsicThreadRequestStop
            If Role = PrimitiveRoles.ThreadStopRequested Then Template = LLVMTemplates.IntrinsicThreadStopRequested
            If Role = PrimitiveRoles.ThreadYield Then Template = LLVMTemplates.IntrinsicThreadYield
            If Template <> 0 Then
                If Role = PrimitiveRoles.ArrayTryResize Or Role = PrimitiveRoles.ArrayTryCopy Then
                    Parameter = Symbols(Index).FirstParameter
                    Stride = Layouts(Symbols(Parameter - 1).DeclarationNode - 1).ElementCells
                    If Not ManagedLayouts.ValidPublication(Symbols, Layouts, Symbols(Parameter - 1).TypeCode, Symbols(Parameter - 1).TypeSymbol, Stride, Layouts(Symbols(Parameter - 1).DeclarationNode - 1).ManagedReferences) Then
                        State.Failed = True
                        State.Failure = 1
                        Exit Function
                    End If
                    If Layouts(Symbols(Parameter - 1).DeclarationNode - 1).ManagedReferences > 0 Then
                        LayoutSymbol = Symbols(Parameter - 1).TypeSymbol
                        If Role = PrimitiveRoles.ArrayTryResize Then Template = LLVMTemplates.IntrinsicArrayResizeManaged
                        If Role = PrimitiveRoles.ArrayTryCopy Then Template = LLVMTemplates.IntrinsicArrayCopyManaged
                    End If
                End If
                If LLVMFormat.TryFormat(State, Buffer, Token, Catalog, Template, Index + 1, Stride, LayoutSymbol, 0) = False Then Exit Function
            End If
        End If
        Index = Index + 1
    Loop
    TryEmit = True
    Exit Function
Failed:
    State.Failed = True
    State.Failure = 1
    State.ErrorNumber = Err.Number
End Function

' Writes one of the two names of a library procedure as a constant that ends with zero: the library
' in 16-bit units, the procedure in bytes. The binder admitted plain characters only.
Private Function EmitLibraryName(ByRef Nodes() As SourceParser.SyntaxNode, ByRef Expressions() As ExpressionBinder.BoundExpression, ByRef Arena() As Byte, ByVal Used As Long, ByRef State As LLVMWriter.WriterState, ByRef Buffer() As Byte, ByVal Token As Long, ByRef Catalog() As Byte, ByVal Symbol As Long, ByVal Node As Long) As Boolean
    Dim Start As Long
    Dim Count As Long
    Dim Position As Long
    Dim First As Long
    Dim Unit As Long
    Dim Last As Long
    On Error GoTo Failed
    Start = Expressions(Node - 1).ConstantTextStart
    Count = Expressions(Node - 1).ConstantTextLength
    If Start < 0 Or Count < 1 Or Start > Used Then GoTo Failed
    If Count > Used - Start Then GoTo Failed
    First = LLVMTemplates.LibraryNameStart
    Unit = LLVMTemplates.LibraryNameUnit
    Last = LLVMTemplates.LibraryNameEnd
    If Nodes(Node - 1).Value <> 0 Then
        First = LLVMTemplates.LibraryProcedureStart
        Unit = LLVMTemplates.LibraryProcedureByte
        Last = LLVMTemplates.LibraryProcedureEnd
    End If
    If Not LLVMFormat.TryFormat(State, Buffer, Token, Catalog, First, Symbol, Count + 1, 0, 0) Then Exit Function
    Do While Position < Count
        If Not LLVMFormat.TryFormat(State, Buffer, Token, Catalog, Unit, Arena(Start + Position), 0, 0, 0) Then Exit Function
        Position = Position + 1
    Loop
    EmitLibraryName = LLVMFormat.TryLine(State, Buffer, Token, Catalog, Last, 0, 0, 0, 0)
    Exit Function
Failed:
    State.Failed = True
    State.Failure = 1
    State.ErrorNumber = Err.Number
End Function

' Tells whether a parameter of a library procedure receives a number. Every other parameter receives
' an address: a ByRef parameter that of the variable, a ByVal String that of the bytes the caller
' made from the text.
Private Function IsLibraryNumber(ByRef Symbols() As DeclarationBinder.BoundSymbol, ByVal Parameter As Long) As Boolean
    On Error GoTo Failed
    If Symbols(Parameter - 1).PassingMode = SyntaxTokens.KwByVal Then IsLibraryNumber = Symbols(Parameter - 1).TypeCode <> SyntaxTokens.KwString
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Tells whether a parameter of a library procedure is a record (a Type), which is handed over in
' the layout of a library and not as the cells it is kept in.
Private Function IsLibraryRecord(ByRef Symbols() As DeclarationBinder.BoundSymbol, ByVal Parameter As Long) As Boolean
    On Error GoTo Failed
    If Symbols(Parameter - 1).PassingMode = SyntaxTokens.KwByRef Then IsLibraryRecord = ManagedLayouts.IsRecordValue(Symbols(Parameter - 1).TypeCode, Symbols(Parameter - 1).TypeSymbol)
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Clears the bytes of a record from First up to Limit: the room between two values, which no value
' is copied to.
Private Function EmitLibraryPadding(ByRef State As LLVMWriter.WriterState, ByRef Buffer() As Byte, ByVal Token As Long, ByRef Catalog() As Byte, ByVal Parameter As Long, ByVal First As Long, ByVal Limit As Long) As Boolean
    On Error GoTo Failed
    Do While First < Limit
        If Not LLVMFormat.TryLine(State, Buffer, Token, Catalog, LLVMTemplates.LibraryPadding, Parameter, First, 0, 0) Then Exit Function
        First = First + 1
    Loop
    EmitLibraryPadding = True
    Exit Function
Failed:
    State.Failed = True
    State.Failure = 1
    State.ErrorNumber = Err.Number
End Function

' Writes one stage of handing records to a library procedure, for each parameter that is a record.
' Stage 0 makes room in the frame for the record as the library lays it out. Stage 1, before the
' call, copies each value there from its cell and clears the room between the values. Stage 2,
' after the call, copies each value back to its cell at the width of its type, so the caller sees
' what the library wrote.
Private Function EmitLibraryRecords(ByRef Symbols() As DeclarationBinder.BoundSymbol, ByRef State As LLVMWriter.WriterState, ByRef Buffer() As Byte, ByVal Token As Long, ByRef Catalog() As Byte, ByVal Symbol As Long, ByVal Stage As Long) As Boolean
    Dim Parameter As Long
    Dim TypeSymbol As Long
    Dim Cells As Long
    Dim Bytes As Long
    Dim Cell As Long
    Dim Walked As Long
    Dim Offset As Long
    Dim TypeCode As Long
    Dim Place As Long
    Dim Filled As Long
    Dim Size As Long
    Dim Template As Long
    Dim Written As Boolean
    On Error GoTo Failed
    Parameter = Symbols(Symbol - 1).FirstParameter
    Do While Parameter <> 0
        If IsLibraryRecord(Symbols, Parameter) Then
            TypeSymbol = Symbols(Parameter - 1).TypeSymbol
            Bytes = ManagedLayouts.LibraryRecordBytes(Symbols, TypeSymbol, Cells)
            If Bytes = 0 Then GoTo Invalid
            If Stage = 0 Then
                If Not LLVMFormat.TryLine(State, Buffer, Token, Catalog, LLVMTemplates.LibraryRecord, Parameter, Bytes, 0, 0) Then Exit Function
            Else
                Filled = 0
                Cell = 0
                Do While Cell < Cells
                    Walked = 0
                    Offset = 0
                    If Not ManagedLayouts.TryLibraryPlace(Symbols, TypeSymbol, Cell, Walked, Offset, TypeCode, Place, 0) Then GoTo Invalid
                    Size = ManagedLayouts.LibraryBytes(TypeCode)
                    If Stage = 1 Then
                        If Not EmitLibraryPadding(State, Buffer, Token, Catalog, Parameter, Filled, Place) Then Exit Function
                        If Size = 8 Then
                            Written = LLVMFormat.TryLine(State, Buffer, Token, Catalog, LLVMTemplates.LibraryFieldOutWide, Parameter, Cell, Place, 0)
                        Else
                            Written = LLVMFormat.TryLine(State, Buffer, Token, Catalog, LLVMTemplates.LibraryFieldOut, Parameter, Cell, Size * 8&&, Place)
                        End If
                    ElseIf Size = 8 Then
                        Written = LLVMFormat.TryLine(State, Buffer, Token, Catalog, LLVMTemplates.LibraryFieldBackWide, Parameter, Cell, Place, 0)
                    Else
                        ' A Byte has no sign, and the bits of a Single are kept with nothing above them.
                        Template = LLVMTemplates.LibraryFieldBackSigned
                        If TypeCode = SyntaxTokens.KwByte Or TypeCode = SyntaxTokens.KwSingle Then Template = LLVMTemplates.LibraryFieldBackUnsigned
                        Written = LLVMFormat.TryLine(State, Buffer, Token, Catalog, Template, Parameter, Cell, Size * 8&&, Place)
                    End If
                    If Not Written Then Exit Function
                    Filled = Place + Size
                    Cell = Cell + 1
                Loop
                If Stage = 1 Then
                    If Not EmitLibraryPadding(State, Buffer, Token, Catalog, Parameter, Filled, Bytes) Then Exit Function
                End If
            End If
        End If
        Parameter = Symbols(Parameter - 1).NextParameter
    Loop
    EmitLibraryRecords = True
    Exit Function
Invalid:
    ' The binder admits only records that can be handed over.
    State.Failed = True
    State.Failure = 1
    Exit Function
Failed:
    State.Failed = True
    State.Failure = 1
    State.ErrorNumber = Err.Number
End Function

' Writes the procedure that stands for a library procedure. It has the parameters every caller
' passes, finds the entry point (the runtime loads the library at the first call and reports error
' 53 or 453), and hands each value over as the operating system expects it: a whole number or an
' address in 64 bits, a Single or a Double as a floating value, a record in the layout of a library.
Private Function EmitLibraryProcedure(ByRef Symbols() As DeclarationBinder.BoundSymbol, ByRef State As LLVMWriter.WriterState, ByRef Buffer() As Byte, ByVal Token As Long, ByRef Catalog() As Byte, ByVal Symbol As Long) As Boolean
    Dim Parameter As Long
    Dim Template As Long
    Dim TypeCode As Long
    Dim Bits As Long
    Dim Written As Boolean
    On Error GoTo Failed
    If Not LLVMFormat.TryFormat(State, Buffer, Token, Catalog, LLVMTemplates.ProcedureStart, Symbol, 0, 0, 0) Then Exit Function
    If DeclarationBinder.IsInstanceMember(Symbols, Symbol) Then
        If Not LLVMFormat.TryFormat(State, Buffer, Token, Catalog, LLVMTemplates.InstanceParameter, 0, 0, 0, 0) Then Exit Function
    End If
    Parameter = Symbols(Symbol - 1).FirstParameter
    Do While Parameter <> 0
        Template = LLVMTemplates.ReferenceParameter
        If IsLibraryNumber(Symbols, Parameter) Then Template = LLVMTemplates.ValueParameter
        If Not LLVMFormat.TryFormat(State, Buffer, Token, Catalog, Template, Parameter, 0, 0, 0) Then Exit Function
        Parameter = Symbols(Parameter - 1).NextParameter
    Loop
    If Not LLVMFormat.TryLine(State, Buffer, Token, Catalog, LLVMTemplates.ProcedureBody, 0, 0, 0, 0) Then Exit Function
    If Not LLVMFormat.TryLine(State, Buffer, Token, Catalog, LLVMTemplates.LibraryEntry, 0, 0, 0, 0) Then Exit Function
    If Not EmitLibraryRecords(Symbols, State, Buffer, Token, Catalog, Symbol, 0) Then Exit Function
    If Not LLVMFormat.TryLine(State, Buffer, Token, Catalog, LLVMTemplates.LibraryFind, Symbol, 0, 0, 0) Then Exit Function
    If Not EmitLibraryRecords(Symbols, State, Buffer, Token, Catalog, Symbol, 1) Then Exit Function
    Parameter = Symbols(Symbol - 1).FirstParameter
    Do While Parameter <> 0
        If IsLibraryNumber(Symbols, Parameter) Then
            Template = 0
            If Symbols(Parameter - 1).TypeCode = SyntaxTokens.KwDouble Then Template = LLVMTemplates.LibraryDoubleArgument
            If Symbols(Parameter - 1).TypeCode = SyntaxTokens.KwSingle Then Template = LLVMTemplates.LibrarySingleArgument
            If Template <> 0 Then
                If Not LLVMFormat.TryLine(State, Buffer, Token, Catalog, Template, Parameter, 0, 0, 0) Then Exit Function
            End If
        End If
        Parameter = Symbols(Parameter - 1).NextParameter
    Loop
    TypeCode = Symbols(Symbol - 1).TypeCode
    Template = LLVMTemplates.LibraryCallInteger
    If Symbols(Symbol - 1).Kind = SourceParser.SubNode Then Template = LLVMTemplates.LibraryCallNothing
    If TypeCode = SyntaxTokens.KwDouble Then Template = LLVMTemplates.LibraryCallDouble
    If TypeCode = SyntaxTokens.KwSingle Then Template = LLVMTemplates.LibraryCallSingle
    If Not LLVMFormat.TryFormat(State, Buffer, Token, Catalog, Template, 0, 0, 0, 0) Then Exit Function
    Parameter = Symbols(Symbol - 1).FirstParameter
    Do While Parameter <> 0
        If Written Then
            If Not LLVMFormat.TryFormat(State, Buffer, Token, Catalog, LLVMTemplates.LibrarySeparator, 0, 0, 0, 0) Then Exit Function
        End If
        Written = True
        Template = LLVMTemplates.LibraryReferenceValue
        If IsLibraryRecord(Symbols, Parameter) Then Template = LLVMTemplates.LibraryRecordValue
        If IsLibraryNumber(Symbols, Parameter) Then
            Template = LLVMTemplates.LibraryIntegerValue
            If Symbols(Parameter - 1).TypeCode = SyntaxTokens.KwDouble Then Template = LLVMTemplates.LibraryDoubleValue
            If Symbols(Parameter - 1).TypeCode = SyntaxTokens.KwSingle Then Template = LLVMTemplates.LibrarySingleValue
        End If
        If Not LLVMFormat.TryFormat(State, Buffer, Token, Catalog, Template, Parameter, 0, 0, 0) Then Exit Function
        Parameter = Symbols(Parameter - 1).NextParameter
    Loop
    If Not LLVMFormat.TryLine(State, Buffer, Token, Catalog, LLVMTemplates.CallEnd, 0, 0, 0, 0) Then Exit Function
    If Not EmitLibraryRecords(Symbols, State, Buffer, Token, Catalog, Symbol, 2) Then Exit Function
    ' The result is brought to the width of its type: what lies above it is not defined.
    Bits = ConstantValues.IntegerWidth(TypeCode)
    Template = LLVMTemplates.LibraryReturnSigned
    If Symbols(Symbol - 1).Kind = SourceParser.SubNode Then Template = LLVMTemplates.LibraryReturnNothing
    If TypeCode = SyntaxTokens.KwByte Then Template = LLVMTemplates.LibraryReturnByte
    If TypeCode = SyntaxTokens.KwBoolean Then Template = LLVMTemplates.LibraryReturnBoolean
    If TypeCode = SyntaxTokens.KwLongLong Then Template = LLVMTemplates.LibraryReturnLongLong
    If TypeCode = SyntaxTokens.KwDouble Then Template = LLVMTemplates.LibraryReturnDouble
    If TypeCode = SyntaxTokens.KwSingle Then Template = LLVMTemplates.LibraryReturnSingle
    EmitLibraryProcedure = LLVMFormat.TryLine(State, Buffer, Token, Catalog, Template, Bits, 0, 0, 0)
    Exit Function
Failed:
    State.Failed = True
    State.Failure = 1
    State.ErrorNumber = Err.Number
End Function

' Emits each procedure of a library (Declare) that is reached: the place where its entry point is
' kept after the first call, its two names, and the procedure that callers call.
Public Function TryEmitLibraries(ByRef Nodes() As SourceParser.SyntaxNode, ByRef Symbols() As DeclarationBinder.BoundSymbol, ByVal SymbolCount As Long, ByRef Expressions() As ExpressionBinder.BoundExpression, ByRef Plans() As NativePlanning.NativeSymbolPlan, ByRef Arena() As Byte, ByVal Used As Long, ByRef State As LLVMWriter.WriterState, ByRef Buffer() As Byte, ByVal Token As Long, ByRef Catalog() As Byte) As Boolean
    Dim Index As Long
    Dim Child As Long
    On Error GoTo Failed
    If State.Failed Then Exit Function
    Do While Index < SymbolCount
        If Plans(Index).IsReachable Then
            If DeclarationBinder.IsLibraryProcedure(Nodes, Symbols, Index + 1) Then
                If Not LLVMFormat.TryLine(State, Buffer, Token, Catalog, LLVMTemplates.LibraryEntrySlot, Index + 1, 0, 0, 0) Then Exit Function
                Child = Nodes(Symbols(Index).DeclarationNode - 1).FirstChild
                Do While Child <> 0
                    If Nodes(Child - 1).Kind = SourceParser.LibraryNode Then
                        If Not EmitLibraryName(Nodes, Expressions, Arena, Used, State, Buffer, Token, Catalog, Index + 1, Child) Then Exit Function
                    End If
                    Child = Nodes(Child - 1).NextSibling
                Loop
                If Not EmitLibraryProcedure(Symbols, State, Buffer, Token, Catalog, Index + 1) Then Exit Function
            End If
        End If
        Index = Index + 1
    Loop
    TryEmitLibraries = True
    Exit Function
Failed:
    State.Failed = True
    State.Failure = 1
    State.ErrorNumber = Err.Number
End Function
