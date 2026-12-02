Attribute VB_Name = "PrimitiveRoles"
' Grants primitive identities only to validated attributed declarations in caller-owned syntax.
Public Const ArrayLength As Long = 1
Public Const MemoryCopyBytes As Long = 2
Public Const ArrayTryResize As Long = 3
Public Const ArrayTryCopy As Long = 4
Public Const FileTryOpen As Long = 5
Public Const FileTryCreateNew As Long = 6
Public Const FileTryRead As Long = 7
Public Const FileTryWrite As Long = 8
Public Const FileTryClose As Long = 9
Public Const FileTryFlush As Long = 10
Public Const ErrorSet As Long = 11
Public Const SystemReadCommandLine As Long = 12
Public Const SystemWriteStandard As Long = 13
Public Const FileFinalPath As Long = 14
Public Const PathFullPath As Long = 15
Public Const PathCompareOrdinal As Long = 16

Public Const ProcessStart As Long = 17
Public Const ProcessWait As Long = 18
Public Const ProcessTerminate As Long = 19
Public Const ProcessClose As Long = 20

Public Const FileOpenDirectory As Long = 21
Public Const FileIdentity As Long = 22
Public Const FileLength As Long = 23
Public Const SystemExecutablePath As Long = 24
Public Const SystemMonotonicMilliseconds As Long = 25

Public Const DirectoryCreate As Long = 26
Public Const DirectoryRemove As Long = 27
Public Const FileDelete As Long = 28
Public Const FileReplace As Long = 29
Public Const PathKind As Long = 30
Public Const ThreadCurrentId As Long = 31
Public Const ThreadIsAlive As Long = 32
Public Const ThreadWait As Long = 33
Public Const ThreadRequestStop As Long = 34
Public Const ThreadStopRequested As Long = 35
Public Const ThreadYield As Long = 36
Public Const ArrayMove As Long = 37
Public Const ManagedBeginCollection As Long = 38
Public Const ManagedEndCollection As Long = 39
Public Const ManagedSnapshotCounts As Long = 40
Public Const ManagedAllocationAt As Long = 41
Public Const ManagedRootAt As Long = 42
Public Const ManagedMark As Long = 43
Public Const ManagedMarked As Long = 44
Public Const ManagedEdgeCount As Long = 45
Public Const ManagedEdgeAt As Long = 46
Public Const ManagedSealCollection As Long = 47
Public Const ManagedReclaim As Long = 48
Public Const TextByteLength As Long = 49
Public Const TextScalarLength As Long = 50
Public Const TextReadByte As Long = 51
Public Const TextCreate As Long = 52
Public Const TextWriteByte As Long = 53
Public Const TextPublish As Long = 54
Public Const TextAbandon As Long = 55
Public Const MemoryCollect As Long = 56
Public Const ManagedWorkspace As Long = 57
Public Const VariantTag As Long = 58
Public Const ObjectMonitorTryEnter As Long = 59
Public Const ObjectMonitorLeave As Long = 60
Public Const ObjectMonitorYield As Long = 61
Public Const LeaseAcquire As Long = 62
Public Const LeaseClose As Long = 63
Public Const TextCandidateInfo As Long = 64
Public Const TextReadCandidateByte As Long = 65
Public Const TextCommit As Long = 66
' Exchanges the token bound to a file number; moves the position of an open file.
Public Const FileExchangeNumber As Long = 67
Public Const FileMove As Long = 68
Public Const FileExchangeNumberState As Long = 69
Public Const FileOpenForWriting As Long = 70
Public Const SystemLocaleSign As Long = 71
Public Const FloatToBits As Long = 72
Public Const FloatFromBits As Long = 73

' Reasons this module reports. The codes are DeclarationBinder's; the numbers are part of the
' compiler's output and tests assert them, so do not renumber them.

' Reasons reported with DeclarationBinder.InvalidUse: a primitive declaration is not written the way the language requires.
Private Const AttributeWithoutIntrinsic As Long = 1
Private Const IntrinsicNeedsOneAttribute As Long = 2
Private Const AttributeNamesOtherProcedure As Long = 3
Private Const IntrinsicHasBody As Long = 4
Private Const RoleSignatureMismatch As Long = 5
Private Const ArrayPairTypeMismatch As Long = 6

' Reasons reported with DeclarationBinder.OutOfStorage: the role map could not be allocated; Err keeps its number.
Private Const RoleStorage As Long = 1

' Reasons reported with DeclarationBinder.Unsupported: the declaration asks for something this compiler does not grant.
Private Const UnknownRole As Long = 1
Private Const ChangedSupportSource As Long = 84
Private Const RoleReservedForSupport As Long = 85

' Reasons reported with DeclarationBinder.InvalidFacts: the syntax handed over by an earlier stage is inconsistent.
Private Const InvalidAttributeSyntax As Long = 1

' Allocates a private zero-filled role map before atomic publication.
Private Intrinsic Function ResizeRoles(ByRef Values() As Long, ByVal Count As Long, ByVal Preserve As Boolean) As Boolean
Attribute ResizeRoles.UBE_Primitive = "Array.TryResize"
End Function

' Selects the catalog spelling of one role. A declaration's own name never confers a role; only this exact spelling does.
Private Function RoleText(ByVal Role As Long) As Long
    If Role = ArrayLength Then RoleText = CompilerText.PrimitiveRoleArrayLength: Exit Function
    If Role = MemoryCopyBytes Then RoleText = CompilerText.PrimitiveRoleMemoryCopyBytes: Exit Function
    If Role = ArrayTryResize Then RoleText = CompilerText.PrimitiveRoleArrayTryResize: Exit Function
    If Role = ArrayTryCopy Then RoleText = CompilerText.PrimitiveRoleArrayTryCopy: Exit Function
    If Role = FileTryOpen Then RoleText = CompilerText.PrimitiveRoleFileTryOpen: Exit Function
    If Role = FileTryCreateNew Then RoleText = CompilerText.PrimitiveRoleFileTryCreateNew: Exit Function
    If Role = FileTryRead Then RoleText = CompilerText.PrimitiveRoleFileTryRead: Exit Function
    If Role = FileTryWrite Then RoleText = CompilerText.PrimitiveRoleFileTryWrite: Exit Function
    If Role = FileTryClose Then RoleText = CompilerText.PrimitiveRoleFileTryClose: Exit Function
    If Role = FileTryFlush Then RoleText = CompilerText.PrimitiveRoleFileTryFlush: Exit Function
    If Role = ErrorSet Then RoleText = CompilerText.PrimitiveRoleErrorSet: Exit Function
    If Role = SystemReadCommandLine Then RoleText = CompilerText.PrimitiveRoleSystemReadCommandLine: Exit Function
    If Role = SystemWriteStandard Then RoleText = CompilerText.PrimitiveRoleSystemWriteStandard: Exit Function
    If Role = FileFinalPath Then RoleText = CompilerText.PrimitiveRoleFileFinalPath: Exit Function
    If Role = PathFullPath Then RoleText = CompilerText.PrimitiveRolePathFullPath: Exit Function
    If Role = PathCompareOrdinal Then RoleText = CompilerText.PrimitiveRolePathCompareOrdinal: Exit Function
    If Role = ProcessStart Then RoleText = CompilerText.PrimitiveRoleProcessStart: Exit Function
    If Role = ProcessWait Then RoleText = CompilerText.PrimitiveRoleProcessWait: Exit Function
    If Role = ProcessTerminate Then RoleText = CompilerText.PrimitiveRoleProcessTerminate: Exit Function
    If Role = ProcessClose Then RoleText = CompilerText.PrimitiveRoleProcessClose: Exit Function
    If Role = FileOpenDirectory Then RoleText = CompilerText.PrimitiveRoleFileOpenDirectory: Exit Function
    If Role = FileIdentity Then RoleText = CompilerText.PrimitiveRoleFileIdentity: Exit Function
    If Role = FileLength Then RoleText = CompilerText.PrimitiveRoleFileLength: Exit Function
    If Role = SystemExecutablePath Then RoleText = CompilerText.PrimitiveRoleSystemExecutablePath: Exit Function
    If Role = SystemMonotonicMilliseconds Then RoleText = CompilerText.PrimitiveRoleSystemMonotonicMilliseconds: Exit Function
    If Role = DirectoryCreate Then RoleText = CompilerText.PrimitiveRoleDirectoryCreate: Exit Function
    If Role = DirectoryRemove Then RoleText = CompilerText.PrimitiveRoleDirectoryRemove: Exit Function
    If Role = FileDelete Then RoleText = CompilerText.PrimitiveRoleFileDelete: Exit Function
    If Role = FileReplace Then RoleText = CompilerText.PrimitiveRoleFileReplace: Exit Function
    If Role = PathKind Then RoleText = CompilerText.PrimitiveRolePathKind: Exit Function
    If Role = ThreadCurrentId Then RoleText = CompilerText.PrimitiveRoleThreadCurrentId: Exit Function
    If Role = ThreadIsAlive Then RoleText = CompilerText.PrimitiveRoleThreadIsAlive: Exit Function
    If Role = ThreadWait Then RoleText = CompilerText.PrimitiveRoleThreadWait: Exit Function
    If Role = ThreadRequestStop Then RoleText = CompilerText.PrimitiveRoleThreadRequestStop: Exit Function
    If Role = ThreadStopRequested Then RoleText = CompilerText.PrimitiveRoleThreadStopRequested: Exit Function
    If Role = ThreadYield Then RoleText = CompilerText.PrimitiveRoleThreadYield: Exit Function
    If Role = ArrayMove Then RoleText = CompilerText.PrimitiveRoleArrayMove: Exit Function
    If Role = ManagedBeginCollection Then RoleText = CompilerText.PrimitiveRoleManagedBeginCollection: Exit Function
    If Role = ManagedEndCollection Then RoleText = CompilerText.PrimitiveRoleManagedEndCollection: Exit Function
    If Role = ManagedSnapshotCounts Then RoleText = CompilerText.PrimitiveRoleManagedSnapshotCounts: Exit Function
    If Role = ManagedAllocationAt Then RoleText = CompilerText.PrimitiveRoleManagedAllocationAt: Exit Function
    If Role = ManagedRootAt Then RoleText = CompilerText.PrimitiveRoleManagedRootAt: Exit Function
    If Role = ManagedMark Then RoleText = CompilerText.PrimitiveRoleManagedMark: Exit Function
    If Role = ManagedMarked Then RoleText = CompilerText.PrimitiveRoleManagedMarked: Exit Function
    If Role = ManagedEdgeCount Then RoleText = CompilerText.PrimitiveRoleManagedEdgeCount: Exit Function
    If Role = ManagedEdgeAt Then RoleText = CompilerText.PrimitiveRoleManagedEdgeAt: Exit Function
    If Role = ManagedSealCollection Then RoleText = CompilerText.PrimitiveRoleManagedSealCollection: Exit Function
    If Role = ManagedReclaim Then RoleText = CompilerText.PrimitiveRoleManagedReclaim: Exit Function
    If Role = TextByteLength Then RoleText = CompilerText.PrimitiveRoleTextByteLength: Exit Function
    If Role = TextScalarLength Then RoleText = CompilerText.PrimitiveRoleTextScalarLength: Exit Function
    If Role = TextReadByte Then RoleText = CompilerText.PrimitiveRoleTextReadByte: Exit Function
    If Role = TextCreate Then RoleText = CompilerText.PrimitiveRoleTextCreate: Exit Function
    If Role = TextWriteByte Then RoleText = CompilerText.PrimitiveRoleTextWriteByte: Exit Function
    If Role = TextPublish Then RoleText = CompilerText.PrimitiveRoleTextPublish: Exit Function
    If Role = TextAbandon Then RoleText = CompilerText.PrimitiveRoleTextAbandon: Exit Function
    If Role = MemoryCollect Then RoleText = CompilerText.PrimitiveRoleMemoryCollect: Exit Function
    If Role = ManagedWorkspace Then RoleText = CompilerText.PrimitiveRoleManagedWorkspace: Exit Function
    If Role = VariantTag Then RoleText = CompilerText.PrimitiveRoleVariantTag: Exit Function
    If Role = ObjectMonitorTryEnter Then RoleText = CompilerText.PrimitiveRoleObjectMonitorTryEnter: Exit Function
    If Role = ObjectMonitorLeave Then RoleText = CompilerText.PrimitiveRoleObjectMonitorLeave: Exit Function
    If Role = ObjectMonitorYield Then RoleText = CompilerText.PrimitiveRoleObjectMonitorYield: Exit Function
    If Role = LeaseAcquire Then RoleText = CompilerText.PrimitiveRoleLeaseAcquire: Exit Function
    If Role = LeaseClose Then RoleText = CompilerText.PrimitiveRoleLeaseClose: Exit Function
    If Role = TextCandidateInfo Then RoleText = CompilerText.PrimitiveRoleTextCandidateInfo: Exit Function
    If Role = TextReadCandidateByte Then RoleText = CompilerText.PrimitiveRoleTextReadCandidateByte: Exit Function
    If Role = FileExchangeNumber Then RoleText = CompilerText.PrimitiveRoleFileExchangeNumber: Exit Function
    If Role = FileMove Then RoleText = CompilerText.PrimitiveRoleFileMove: Exit Function
    If Role = FileExchangeNumberState Then RoleText = CompilerText.PrimitiveRoleFileExchangeNumberState: Exit Function
    If Role = FileOpenForWriting Then RoleText = CompilerText.PrimitiveRoleFileOpenForWriting: Exit Function
    If Role = SystemLocaleSign Then RoleText = CompilerText.PrimitiveRoleSystemLocaleSign: Exit Function
    If Role = FloatToBits Then RoleText = CompilerText.PrimitiveRoleFloatToBits: Exit Function
    If Role = FloatFromBits Then RoleText = CompilerText.PrimitiveRoleFloatFromBits: Exit Function
    If Role = TextCommit Then RoleText = CompilerText.PrimitiveRoleTextCommit: Exit Function
End Function

' Exact arities for managed metadata and packed-text storage roles.
Private Function ManagedParameterCount(ByVal Role As Long) As Long
    If Role = ManagedBeginCollection Then ManagedParameterCount = 2: Exit Function
    If Role = ManagedEndCollection Then ManagedParameterCount = 2: Exit Function
    If Role = ManagedSnapshotCounts Then ManagedParameterCount = 2: Exit Function
    If Role = ManagedAllocationAt Then ManagedParameterCount = 2: Exit Function
    If Role = ManagedRootAt Then ManagedParameterCount = 2: Exit Function
    If Role = ManagedMark Then ManagedParameterCount = 2: Exit Function
    If Role = ManagedMarked Then ManagedParameterCount = 2: Exit Function
    If Role = ManagedEdgeCount Then ManagedParameterCount = 2: Exit Function
    If Role = ManagedEdgeAt Then ManagedParameterCount = 3: Exit Function
    If Role = ManagedSealCollection Then ManagedParameterCount = 0: Exit Function
    If Role = ManagedReclaim Then ManagedParameterCount = 1: Exit Function
    If Role = TextByteLength Then ManagedParameterCount = 1: Exit Function
    If Role = TextScalarLength Then ManagedParameterCount = 1: Exit Function
    If Role = TextReadByte Then ManagedParameterCount = 3: Exit Function
    If Role = TextCreate Then ManagedParameterCount = 3: Exit Function
    If Role = TextWriteByte Then ManagedParameterCount = 3: Exit Function
    If Role = TextPublish Then ManagedParameterCount = 2: Exit Function
    If Role = TextAbandon Then ManagedParameterCount = 1: Exit Function
End Function

' Uses the shared exact scalar/mode signature shapes.
Private Function ManagedParameterShape(ByVal Role As Long, ByVal Position As Long) As Long
    If Role = ManagedBeginCollection Then
        If Position = 1 Then ManagedParameterShape = 4: Exit Function
        If Position = 2 Then ManagedParameterShape = 4: Exit Function
    End If
    If Role = ManagedEndCollection Then
        If Position = 1 Then ManagedParameterShape = 3: Exit Function
        If Position = 2 Then ManagedParameterShape = 3: Exit Function
    End If
    If Role = ManagedSnapshotCounts Then
        If Position = 1 Then ManagedParameterShape = 4: Exit Function
        If Position = 2 Then ManagedParameterShape = 4: Exit Function
    End If
    If Role = ManagedAllocationAt Then
        If Position = 1 Then ManagedParameterShape = 3: Exit Function
        If Position = 2 Then ManagedParameterShape = 6: Exit Function
    End If
    If Role = ManagedRootAt Then
        If Position = 1 Then ManagedParameterShape = 3: Exit Function
        If Position = 2 Then ManagedParameterShape = 6: Exit Function
    End If
    If Role = ManagedMark Then
        If Position = 1 Then ManagedParameterShape = 7: Exit Function
        If Position = 2 Then ManagedParameterShape = 8: Exit Function
    End If
    If Role = ManagedMarked Then
        If Position = 1 Then ManagedParameterShape = 7: Exit Function
        If Position = 2 Then ManagedParameterShape = 8: Exit Function
    End If
    If Role = ManagedEdgeCount Then
        If Position = 1 Then ManagedParameterShape = 7: Exit Function
        If Position = 2 Then ManagedParameterShape = 4: Exit Function
    End If
    If Role = ManagedEdgeAt Then
        If Position = 1 Then ManagedParameterShape = 7: Exit Function
        If Position = 2 Then ManagedParameterShape = 3: Exit Function
        If Position = 3 Then ManagedParameterShape = 6: Exit Function
    End If
    If Role = ManagedReclaim Then
        If Position = 1 Then ManagedParameterShape = 7: Exit Function
    End If
    If Role = TextByteLength Then
        If Position = 1 Then ManagedParameterShape = 9: Exit Function
    End If
    If Role = TextScalarLength Then
        If Position = 1 Then ManagedParameterShape = 9: Exit Function
    End If
    If Role = TextReadByte Then
        If Position = 1 Then ManagedParameterShape = 9: Exit Function
        If Position = 2 Then ManagedParameterShape = 7: Exit Function
        If Position = 3 Then ManagedParameterShape = 10: Exit Function
    End If
    If Role = TextCreate Then
        If Position = 1 Then ManagedParameterShape = 7: Exit Function
        If Position = 2 Then ManagedParameterShape = 7: Exit Function
        If Position = 3 Then ManagedParameterShape = 6: Exit Function
    End If
    If Role = TextWriteByte Then
        If Position = 1 Then ManagedParameterShape = 7: Exit Function
        If Position = 2 Then ManagedParameterShape = 7: Exit Function
        If Position = 3 Then ManagedParameterShape = 11: Exit Function
    End If
    If Role = TextPublish Then
        If Position = 1 Then ManagedParameterShape = 9: Exit Function
        If Position = 2 Then ManagedParameterShape = 7: Exit Function
    End If
    If Role = TextAbandon Then
        If Position = 1 Then ManagedParameterShape = 7: Exit Function
    End If
End Function

' Compares every decoded character including the terminator, so names and hashes cannot confer authority.
Private Function ReadRole(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByVal Count As Long, ByVal Token As Long) As Long
    Dim Role As Long
    Dim Position As Long
    Dim Expected As Long
    Dim Actual As Long
    Dim Text As Long
    On Error GoTo Failed
    Role = 1
    Do While Role <= FloatFromBits
        Position = 0
        Text = RoleText(Role)
        Do
            Expected = CompilerText.Character(Text, Position)
            Actual = SyntaxTokens.SpellingByte(B, T, Token, Count, Position)
            If Expected <> Actual Then Exit Do
            If Expected = -1 Then ReadRole = Role: Exit Function
            Position = Position + 1
        Loop
        Role = Role + 1
    Loop
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Records a declaration-local error without changing a previously published map.
Private Function Reject(ByRef N() As SourceParser.SyntaxNode, ByRef M() As ProjectSyntax.ParsedModule, ByRef D As DeclarationBinder.BindingDiagnostic, ByVal ModuleIndex As Long, ByVal Node As Long, ByVal Code As Long, ByVal Reason As Long) As Boolean
    On Error GoTo Failed
    D.Code = Code
    D.Reason = Reason
    D.ModuleIndex = ModuleIndex
    D.Node = Node
    D.TokenIndex = N(Node - 1).FirstToken
    D.ByteOffset = N(Node - 1).ByteStart - M(ModuleIndex).ByteBase
    D.Utf16Offset = N(Node - 1).Utf16Start
    D.Line = N(Node - 1).Line
    D.Column = N(Node - 1).Column
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Returns exact arity for each reviewed primitive role.
Private Function ParameterCount(ByVal Role As Long) As Long
    If Role = TextCandidateInfo Or Role = TextReadCandidateByte Then ParameterCount = 3: Exit Function
    If Role = TextCommit Then ParameterCount = 2: Exit Function
    If Role = LeaseAcquire Then ParameterCount = 3: Exit Function
    If Role = LeaseClose Then ParameterCount = 2: Exit Function
    If Role = ObjectMonitorTryEnter Or Role = ObjectMonitorLeave Then ParameterCount = 1: Exit Function
    If Role = ObjectMonitorYield Then ParameterCount = 0: Exit Function
    If Role = VariantTag Then ParameterCount = 1: Exit Function
    If Role = MemoryCollect Then ParameterCount = 0: Exit Function
    If Role = ManagedWorkspace Then ParameterCount = 3: Exit Function
    If Role >= ManagedBeginCollection And Role <= TextAbandon Then ParameterCount = ManagedParameterCount(Role): Exit Function
    If Role = ThreadCurrentId Or Role = ThreadStopRequested Or Role = ThreadYield Then ParameterCount = 0: Exit Function
    If Role = ThreadIsAlive Or Role = ThreadRequestStop Then ParameterCount = 1: Exit Function
    If Role = ThreadWait Then ParameterCount = 2: Exit Function
    If Role = DirectoryCreate Then ParameterCount = 2: Exit Function
    If Role = DirectoryRemove Then ParameterCount = 2: Exit Function
    If Role = FileDelete Then ParameterCount = 2: Exit Function
    If Role = FileReplace Then ParameterCount = 3: Exit Function
    If Role = PathKind Then ParameterCount = 3: Exit Function
    If Role = FileOpenDirectory Then ParameterCount = 3: Exit Function
    If Role = FileIdentity Then ParameterCount = 3: Exit Function
    If Role = FileLength Then ParameterCount = 3: Exit Function
    If Role = FileExchangeNumber Or Role = FileExchangeNumberState Or Role = FileOpenForWriting Then ParameterCount = 4: Exit Function
    If Role = SystemLocaleSign Then ParameterCount = 2: Exit Function
    If Role = FloatToBits Or Role = FloatFromBits Then ParameterCount = 3: Exit Function
    If Role = FileMove Then ParameterCount = 5: Exit Function
    If Role = SystemExecutablePath Then ParameterCount = 3: Exit Function
    If Role = SystemMonotonicMilliseconds Then ParameterCount = 2: Exit Function
    If Role = ProcessStart Then ParameterCount = 6: Exit Function
    If Role = ProcessWait Then ParameterCount = 5: Exit Function
    If Role = ProcessTerminate Then ParameterCount = 2: Exit Function
    If Role = ProcessClose Then ParameterCount = 2: Exit Function
    If Role = ArrayLength Or Role = ErrorSet Then ParameterCount = 1: Exit Function
    If Role = ArrayTryCopy Or Role = ArrayMove Or Role = FileTryClose Or Role = FileTryFlush Then ParameterCount = 2: Exit Function
    If Role = ArrayTryResize Or Role = FileTryCreateNew Or Role = SystemReadCommandLine Then ParameterCount = 3: Exit Function
    If Role = MemoryCopyBytes Or Role = FileTryOpen Then ParameterCount = 5: Exit Function
    If Role = FileFinalPath Or Role = PathFullPath Or Role = PathCompareOrdinal Then ParameterCount = 4: Exit Function
    ParameterCount = 6
End Function

' Classifies each formal as generic array, byte array, value Long, reference Long, or value Boolean.
Private Function ParameterShape(ByVal Role As Long, ByVal Position As Long) As Long
    If Role = TextCommit Then ParameterShape = ManagedParameterShape(TextPublish, Position): Exit Function
    If Role = TextCandidateInfo Then
        ParameterShape = 6
        If Position = 1 Then ParameterShape = 7
        Exit Function
    End If
    If Role = TextReadCandidateByte Then
        ParameterShape = 7
        If Position = 3 Then ParameterShape = 10
        Exit Function
    End If
    If Role = LeaseClose Then ParameterShape = 4: Exit Function
    If Role = LeaseAcquire Then
        ParameterShape = 4
        If Position = 1 Then ParameterShape = 2
        Exit Function
    End If
    If Role = ObjectMonitorTryEnter Or Role = ObjectMonitorLeave Then ParameterShape = 7: Exit Function
    If Role = VariantTag Then ParameterShape = 13: Exit Function
    If Role = ManagedWorkspace Then
        If Position = 1 Then ParameterShape = 12: Exit Function
        If Position = 2 Then ParameterShape = 3: Exit Function
        If Position = 3 Then ParameterShape = 5: Exit Function
    End If
    If Role >= ManagedBeginCollection And Role <= TextAbandon Then ParameterShape = ManagedParameterShape(Role, Position): Exit Function
    If Role >= ThreadCurrentId And Role <= ThreadYield Then ParameterShape = 7: Exit Function
    ParameterShape = 3
    If Role = DirectoryCreate Then
        If Position = 1 Then ParameterShape = 2
        If Position = 2 Then ParameterShape = 4
        Exit Function
    End If
    If Role = DirectoryRemove Then
        If Position = 1 Then ParameterShape = 2
        If Position = 2 Then ParameterShape = 4
        Exit Function
    End If
    If Role = FileDelete Then
        If Position = 1 Then ParameterShape = 2
        If Position = 2 Then ParameterShape = 4
        Exit Function
    End If
    If Role = FileReplace Then
        If Position = 1 Then ParameterShape = 2
        If Position = 2 Then ParameterShape = 2
        If Position = 3 Then ParameterShape = 4
        Exit Function
    End If
    If Role = PathKind Then
        If Position = 1 Then ParameterShape = 2
        If Position = 2 Then ParameterShape = 4
        If Position = 3 Then ParameterShape = 4
        Exit Function
    End If
    If Role = FileOpenDirectory Then
        If Position = 1 Then ParameterShape = 2
        If Position = 2 Then ParameterShape = 4
        If Position = 3 Then ParameterShape = 4
        Exit Function
    End If
    If Role = FileIdentity Then
        If Position = 1 Then ParameterShape = 3
        If Position = 2 Then ParameterShape = 2
        If Position = 3 Then ParameterShape = 4
        Exit Function
    End If
    If Role = FileLength Then
        If Position = 1 Then ParameterShape = 3
        If Position = 2 Then ParameterShape = 4
        If Position = 3 Then ParameterShape = 4
        Exit Function
    End If
    If Role = SystemLocaleSign Then
        ParameterShape = 3
        If Position = 2 Then ParameterShape = 4
        Exit Function
    End If
    If Role = FloatToBits Then
        ParameterShape = 3
        If Position = 1 Then ParameterShape = 14
        If Position = 3 Then ParameterShape = 6
        Exit Function
    End If
    If Role = FloatFromBits Then
        ParameterShape = 3
        If Position = 1 Then ParameterShape = 7
        If Position = 3 Then ParameterShape = 15
        Exit Function
    End If
    If Role = FileOpenForWriting Then
        ParameterShape = 4
        If Position = 1 Then ParameterShape = 2
        If Position = 2 Then ParameterShape = 3
        Exit Function
    End If
    If Role = FileExchangeNumber Or Role = FileExchangeNumberState Then
        ParameterShape = 3
        If Position = 4 Then ParameterShape = 4
        Exit Function
    End If
    If Role = FileMove Then
        ParameterShape = 3
        If Position >= 4 Then ParameterShape = 4
        Exit Function
    End If
    If Role = SystemExecutablePath Then
        If Position = 1 Then ParameterShape = 2
        If Position = 2 Then ParameterShape = 4
        If Position = 3 Then ParameterShape = 4
        Exit Function
    End If
    If Role = SystemMonotonicMilliseconds Then
        If Position = 1 Then ParameterShape = 6
        If Position = 2 Then ParameterShape = 4
        Exit Function
    End If
    If Role = ProcessStart Then
        If Position = 1 Then ParameterShape = 2
        If Position = 2 Then ParameterShape = 2
        If Position = 3 Then ParameterShape = 2
        If Position = 4 Then ParameterShape = 3
        If Position = 5 Then ParameterShape = 4
        If Position = 6 Then ParameterShape = 4
        Exit Function
    End If
    If Role = ProcessWait Then
        If Position = 1 Then ParameterShape = 3
        If Position = 2 Then ParameterShape = 3
        If Position = 3 Then ParameterShape = 4
        If Position = 4 Then ParameterShape = 4
        If Position = 5 Then ParameterShape = 4
        Exit Function
    End If
    If Role = ProcessTerminate Then
        If Position = 1 Then ParameterShape = 3
        If Position = 2 Then ParameterShape = 4
        Exit Function
    End If
    If Role = ProcessClose Then
        If Position = 1 Then ParameterShape = 4
        If Position = 2 Then ParameterShape = 4
        Exit Function
    End If
    If Role = ArrayLength Or Role = ArrayTryCopy Or Role = ArrayMove Then ParameterShape = 1: Exit Function
    If Role = ArrayTryResize Then
        If Position = 1 Then ParameterShape = 1
        If Position = 3 Then ParameterShape = 5
        Exit Function
    End If
    If Role = MemoryCopyBytes Then
        If Position = 1 Or Position = 3 Then ParameterShape = 2
        Exit Function
    End If
    If Role = FileTryOpen Then
        If Position = 1 Then ParameterShape = 2
        If Position >= 3 Then ParameterShape = 4
        Exit Function
    End If
    If Role = FileTryCreateNew Or Role = SystemReadCommandLine Then
        ParameterShape = 4
        If Position = 1 Then ParameterShape = 2
        Exit Function
    End If
    If Role = FileTryRead Or Role = FileTryWrite Or Role = SystemWriteStandard Then
        If Position = 2 Then ParameterShape = 2
        If Position >= 5 Then ParameterShape = 4
        Exit Function
    End If
    If Role = FileFinalPath Then
        If Position = 2 Then ParameterShape = 2
        If Position >= 3 Then ParameterShape = 4
        Exit Function
    End If
    If Role = PathFullPath Or Role = PathCompareOrdinal Then
        ParameterShape = 4
        If Position <= 2 Then ParameterShape = 2
        Exit Function
    End If
    If Role = FileTryClose Then ParameterShape = 4: Exit Function
    If Role = FileTryFlush And Position = 2 Then ParameterShape = 4
End Function

' Checks mode, scalar or nominal identity, rank, and the rank-only array declaration form.
Private Function MatchesParameter(ByRef N() As SourceParser.SyntaxNode, ByRef A() As DeclarationBinder.BoundSymbol, ByVal Symbol As Long, ByVal Shape As Long) As Boolean
    Dim Child As Long
    Dim ExpectedType As Long
    Dim ExpectedMode As Long
    On Error GoTo Failed
    If Shape = 1 Or Shape = 2 Or Shape = 12 Then
        If A(Symbol - 1).PassingMode <> SyntaxTokens.KwByref Then Exit Function
        If A(Symbol - 1).ArrayRank <> 1 Then Exit Function
        Child = N(A(Symbol - 1).DeclarationNode - 1).FirstChild
        If Child = 0 Then Exit Function
        If N(Child - 1).Kind <> SourceParser.ArrayShapeNode Or N(Child - 1).Value <> 2 Then Exit Function
        If N(Child - 1).FirstChild <> 0 Or N(Child - 1).LastChild <> 0 Then Exit Function
        If Shape = 2 Then
            If A(Symbol - 1).TypeCode <> SyntaxTokens.KwByte Or A(Symbol - 1).TypeSymbol <> 0 Then Exit Function
        End If
        If Shape = 12 Then
            If A(Symbol - 1).TypeCode <> SyntaxTokens.KwLonglong Or A(Symbol - 1).TypeSymbol <> 0 Then Exit Function
        End If
        MatchesParameter = True
        Exit Function
    End If
    If A(Symbol - 1).ArrayRank <> 0 Or A(Symbol - 1).TypeSymbol <> 0 Then Exit Function
    ExpectedType = SyntaxTokens.KwLong
    ExpectedMode = SyntaxTokens.KwByval
    If Shape = 4 Then ExpectedMode = SyntaxTokens.KwByref
    If Shape = 7 Then ExpectedType = SyntaxTokens.KwLonglong
    If Shape = 5 Then ExpectedType = SyntaxTokens.KwBoolean
    If Shape = 6 Then ExpectedType = SyntaxTokens.KwLonglong: ExpectedMode = SyntaxTokens.KwByref
    If Shape = 8 Then ExpectedType = SyntaxTokens.KwBoolean: ExpectedMode = SyntaxTokens.KwByref
    If Shape = 9 Then ExpectedType = SyntaxTokens.KwString: ExpectedMode = SyntaxTokens.KwByref
    If Shape = 10 Then ExpectedType = SyntaxTokens.KwByte: ExpectedMode = SyntaxTokens.KwByref
    If Shape = 11 Then ExpectedType = SyntaxTokens.KwByte
    If Shape = 13 Then ExpectedType = SyntaxTokens.KwVariant
    If Shape = 14 Then ExpectedType = SyntaxTokens.KwDouble
    If Shape = 15 Then ExpectedType = SyntaxTokens.KwDouble: ExpectedMode = SyntaxTokens.KwByref
    MatchesParameter = A(Symbol - 1).TypeCode = ExpectedType And A(Symbol - 1).PassingMode = ExpectedMode
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Validates one signature after declaration resolution has established nominal and parameter identities.
Private Function MatchesSignature(ByRef N() As SourceParser.SyntaxNode, ByRef A() As DeclarationBinder.BoundSymbol, ByVal Symbol As Long, ByVal Role As Long) As Boolean
    Dim ExpectedType As Long
    Dim Parameter As Long
    Dim Position As Long
    On Error GoTo Failed
    If A(Symbol - 1).Kind <> SourceParser.FunctionNode Then Exit Function
    If A(Symbol - 1).TypeSymbol <> 0 Or A(Symbol - 1).ArrayRank <> 0 Then Exit Function
    ExpectedType = SyntaxTokens.KwBoolean
    If Role = TextByteLength Or Role = TextScalarLength Then ExpectedType = SyntaxTokens.KwLonglong
    If Role = ThreadCurrentId Then ExpectedType = SyntaxTokens.KwLonglong
    If Role = ArrayLength Then ExpectedType = SyntaxTokens.KwLong
    If Role = VariantTag Then ExpectedType = SyntaxTokens.KwLong
    If A(Symbol - 1).TypeCode <> ExpectedType Then Exit Function
    If A(Symbol - 1).ParameterCount <> ParameterCount(Role) Then Exit Function
    Parameter = A(Symbol - 1).FirstParameter
    Position = 1
    Do While Parameter <> 0
        If MatchesParameter(N, A, Parameter, ParameterShape(Role, Position)) = False Then Exit Function
        Parameter = A(Parameter - 1).NextParameter
        Position = Position + 1
    Loop
    MatchesSignature = Position = ParameterCount(Role) + 1
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Validates metadata and publishes only declaration-node identities, never call-site authority.
Private Function BindProcedure(ByRef B() As Byte, ByRef T() As SourceScanner.SourceToken, ByRef N() As SourceParser.SyntaxNode, ByRef M() As ProjectSyntax.ParsedModule, ByRef C As ProjectSyntax.ProjectCounts, ByRef A() As DeclarationBinder.BoundSymbol, ByVal Symbol As Long, ByRef Candidate() As Long, ByRef D As DeclarationBinder.BindingDiagnostic) As Boolean
    Dim Node As Long
    Dim Child As Long
    Dim AttributeNode As Long
    Dim AttributeCount As Long
    Dim BodyCount As Long
    Dim Role As Long
    Dim First As Long
    Dim Second As Long
    Dim ModuleIndex As Long
    On Error GoTo Failed
    Node = A(Symbol - 1).DeclarationNode
    ModuleIndex = A(Symbol - 1).ModuleIndex
    Child = N(Node - 1).FirstChild
    Do While Child <> 0
        If N(Child - 1).Kind = SourceParser.PrimitiveNode Then
            AttributeCount = AttributeCount + 1
            AttributeNode = Child
        End If
        If N(Node - 1).IsIntrinsic And N(Child - 1).Kind = SourceParser.BodyNode Then
            BodyCount = BodyCount + 1
            If N(Child - 1).FirstChild <> 0 Then BindProcedure = Reject(N, M, D, ModuleIndex, Child, DeclarationBinder.InvalidUse, IntrinsicHasBody): Exit Function
        End If
        Child = N(Child - 1).NextSibling
    Loop
    If N(Node - 1).IsIntrinsic = False Then
        If AttributeCount <> 0 Then BindProcedure = Reject(N, M, D, ModuleIndex, AttributeNode, DeclarationBinder.InvalidUse, AttributeWithoutIntrinsic): Exit Function
        BindProcedure = True
        Exit Function
    End If
    If AttributeCount <> 1 Then BindProcedure = Reject(N, M, D, ModuleIndex, Node, DeclarationBinder.InvalidUse, IntrinsicNeedsOneAttribute): Exit Function
    If BodyCount <> 1 Then BindProcedure = Reject(N, M, D, ModuleIndex, Node, DeclarationBinder.InvalidUse, IntrinsicHasBody): Exit Function
    If N(AttributeNode - 1).NameToken < 0 Or N(AttributeNode - 1).TypeFirstToken < 0 Then BindProcedure = Reject(N, M, D, ModuleIndex, AttributeNode, DeclarationBinder.InvalidFacts, InvalidAttributeSyntax): Exit Function
    If SyntaxTokens.TokenCode(B, T, N(AttributeNode - 1).NameToken, C.TokenCount) <> SyntaxTokens.CodeString Then BindProcedure = Reject(N, M, D, ModuleIndex, AttributeNode, DeclarationBinder.InvalidFacts, InvalidAttributeSyntax): Exit Function
    If N(AttributeNode - 1).TypeFirstToken <> N(AttributeNode - 1).TypeLastToken Then BindProcedure = Reject(N, M, D, ModuleIndex, AttributeNode, DeclarationBinder.InvalidFacts, InvalidAttributeSyntax): Exit Function
    If SyntaxTokens.SameIdentifier(B, T, N(AttributeNode - 1).TypeFirstToken, A(Symbol - 1).NameToken, C.TokenCount) = False Then BindProcedure = Reject(N, M, D, ModuleIndex, AttributeNode, DeclarationBinder.InvalidUse, AttributeNamesOtherProcedure): Exit Function
    Role = ReadRole(B, T, C.TokenCount, N(AttributeNode - 1).NameToken)
    If Role = 0 Then BindProcedure = Reject(N, M, D, ModuleIndex, AttributeNode, DeclarationBinder.Unsupported, UnknownRole): Exit Function
    If MatchesSignature(N, A, Symbol, Role) = False Then BindProcedure = Reject(N, M, D, ModuleIndex, Node, DeclarationBinder.InvalidUse, RoleSignatureMismatch): Exit Function
    If Role = ArrayTryCopy Or Role = ArrayMove Then
        First = A(Symbol - 1).FirstParameter
        Second = A(First - 1).NextParameter
        If A(First - 1).TypeCode <> A(Second - 1).TypeCode Or A(First - 1).TypeSymbol <> A(Second - 1).TypeSymbol Then BindProcedure = Reject(N, M, D, ModuleIndex, Node, DeclarationBinder.InvalidUse, ArrayPairTypeMismatch): Exit Function
    End If
    Candidate(Node - 1) = Role
    BindProcedure = True
    Exit Function
Failed:
    Err.Raise Err.Number
End Function

' Re-derives declarations and atomically publishes reviewed primitive roles over validated project syntax.
Public Function TryBindPrimitives(ByRef Bytes() As Byte, ByRef Tokens() As SourceScanner.SourceToken, ByRef Nodes() As SourceParser.SyntaxNode, ByRef Modules() As ProjectSyntax.ParsedModule, ByRef Counts As ProjectSyntax.ProjectCounts, ByRef PackageName() As Byte, ByVal IsExecutable As Boolean, ByRef Roles() As Long, ByRef RoleCount As Long, ByRef Diagnostic As DeclarationBinder.BindingDiagnostic) As Boolean
    Dim Symbols() As DeclarationBinder.BoundSymbol
    Dim SymbolCount As Long
    Dim EntrySymbol As Long
    Dim Candidate() As Long
    Dim Index As Long
    Dim Parent As Long
    Dim Role As Long
    Dim ModuleIndex As Long
    On Error GoTo StorageFailure
    RoleCount = 0
    If Not ManagedSourceAssets.ValidateProject(Bytes, Modules, Counts, ModuleIndex) Then
        Index = 0
        If ModuleIndex >= 0 And ModuleIndex < Counts.ModuleCount Then Index = Modules(ModuleIndex).RootNode
        TryBindPrimitives = Reject(Nodes, Modules, Diagnostic, ModuleIndex, Index, DeclarationBinder.Unsupported, ChangedSupportSource)
        Exit Function
    End If
    If DeclarationBinder.TryBindDeclarations(Bytes, Tokens, Nodes, Modules, Counts, PackageName, IsExecutable, Symbols, SymbolCount, EntrySymbol, Diagnostic) = False Then Exit Function
    Index = 1
    Do While Index <= Counts.NodeCount
        If Nodes(Index - 1).Kind = SourceParser.PrimitiveNode Then
            Parent = Nodes(Index - 1).Parent
            If Parent = 0 Then GoTo InvalidPlacement
            If Nodes(Parent - 1).Kind <> SourceParser.SubNode And Nodes(Parent - 1).Kind <> SourceParser.FunctionNode Then GoTo InvalidPlacement
        End If
        Index = Index + 1
    Loop
    If ResizeRoles(Candidate, Counts.NodeCount, False) = False Then GoTo StorageFailure
    Index = 1
    Do While Index <= SymbolCount
        If Symbols(Index - 1).Kind = SourceParser.SubNode Or Symbols(Index - 1).Kind = SourceParser.FunctionNode Then
            If BindProcedure(Bytes, Tokens, Nodes, Modules, Counts, Symbols, Index, Candidate, Diagnostic) = False Then Exit Function
        End If
        Index = Index + 1
    Loop
    Index = 1
    Do While Index <= SymbolCount
        Parent = Symbols(Index - 1).DeclarationNode
        Role = Candidate(Parent - 1)
        If Role = ManagedBeginCollection Or Role = ManagedEndCollection Or Role = ManagedSealCollection Or Role = ManagedReclaim Or Role = ManagedWorkspace Or Role = ObjectMonitorTryEnter Or Role = ObjectMonitorLeave Or Role = TextCommit Then
            ModuleIndex = Symbols(Index - 1).ModuleIndex
            If Modules(ModuleIndex).LookupDomain <> 1 Then TryBindPrimitives = Reject(Nodes, Modules, Diagnostic, ModuleIndex, Parent, DeclarationBinder.Unsupported, RoleReservedForSupport): Exit Function
        End If
        Index = Index + 1
    Loop
    Roles = Candidate
    RoleCount = Counts.NodeCount
    TryBindPrimitives = True
    Exit Function
InvalidPlacement:
    ModuleIndex = 0
    Do While ModuleIndex < Counts.ModuleCount
        If Index > Modules(ModuleIndex).NodeBase And Index <= Modules(ModuleIndex).NodeBase + Modules(ModuleIndex).NodeCount Then
            TryBindPrimitives = Reject(Nodes, Modules, Diagnostic, ModuleIndex, Index, DeclarationBinder.InvalidFacts, InvalidAttributeSyntax)
            Exit Function
        End If
        ModuleIndex = ModuleIndex + 1
    Loop
StorageFailure:
    RoleCount = 0
    Diagnostic.Code = DeclarationBinder.OutOfStorage
    Diagnostic.Reason = RoleStorage
    Diagnostic.ModuleIndex = -1
    Diagnostic.Node = 0
    Diagnostic.TokenIndex = -1
    Diagnostic.ByteOffset = 0
    Diagnostic.Utf16Offset = 1
    Diagnostic.Line = 1
    Diagnostic.Column = 1
End Function
