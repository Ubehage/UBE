Attribute VB_Name = "CompilerText"
' The fixed ASCII texts of the compiler: messages, tool arguments, file names and reserved spellings.
' Generated from compiler/text/catalog.json by bootstrap/tools/compiler-text.ps1. Edit the catalog, not this file.
' Each text is stored as LongLong words of seven characters; the first character is the lowest byte of its word.

Public Const MessageUsageError As Long = 1
Public Const MessageLoadError As Long = 2
Public Const MessageAssetError As Long = 3
Public Const MessageOutputError As Long = 4
Public Const MessageCompileError As Long = 5
Public Const MessageBackendError As Long = 6
Public Const MessagePublicationError As Long = 7
Public Const MessageCleanupError As Long = 8
Public Const MessageInternalError As Long = 9
Public Const MessageCleanupWarning As Long = 10
Public Const MessageDebugInformationWarning As Long = 11
Public Const MessageCancelledError As Long = 12
Public Const MessageDetails As Long = 13
Public Const MessageOutputConflict As Long = 14
Public Const MessageEmitSucceeded As Long = 15
Public Const MessageBuildSucceeded As Long = 16
Public Const MessageImportToolLabel As Long = 17
Public Const MessageClangLabel As Long = 18
Public Const MessageTruncated As Long = 19
Public Const MessageUnavailable As Long = 20

Public Const AssetPathTemplates As Long = 21
Public Const AssetPathRuntime As Long = 22
Public Const AssetPathImportDefinition As Long = 23
Public Const AssetPathManagedSupport As Long = 24
Public Const AssetPathLibrary As Long = 25

Public Const ToolPathDefaultClang As Long = 26

Public Const ToolArgumentTarget As Long = 27
Public Const ToolArgumentLinker As Long = 28
Public Const ToolArgumentNoStandardLibrary As Long = 29
Public Const ToolArgumentLanguageSwitch As Long = 30
Public Const ToolArgumentIRLanguage As Long = 31
Public Const ToolArgumentNativeLanguage As Long = 32
Public Const ToolArgumentOutputSwitch As Long = 33
Public Const ToolArgumentExecutableOptions As Long = 34
Public Const ToolArgumentMachineSwitch As Long = 35
Public Const ToolArgumentMachine As Long = 36
Public Const ToolArgumentDefinitionSwitch As Long = 37
Public Const ToolArgumentLibrarySwitch As Long = 38

Public Const StageLeafInputIR As Long = 39
Public Const StageLeafExecutable As Long = 40
Public Const StageLeafImportDefinition As Long = 41
Public Const StageLeafImportLibrary As Long = 42
Public Const StageLeafImportLog As Long = 43
Public Const StageLeafCompilerLog As Long = 44
Public Const StageLeafEmissionPrefix As Long = 45
Public Const StageLeafEmissionSuffix As Long = 46
Public Const StageLeafStagePrefix As Long = 47

Public Const SourceHeaderVersion As Long = 48
Public Const SourceHeaderClass As Long = 49
Public Const SourceHeaderBegin As Long = 50
Public Const SourceHeaderVbName As Long = 51

Public Const FileWordOutput As Long = 52
Public Const FileWordAppend As Long = 53
Public Const FileWordSpc As Long = 54
Public Const FileWordTab As Long = 55
Public Const FileWordBinary As Long = 56
Public Const FileWordRandom As Long = 57
Public Const FileWordAccess As Long = 58
Public Const FileWordRead As Long = 59
Public Const FileWordLen As Long = 60

Public Const SupportNameConcat As Long = 61
Public Const SupportNameCompareBinary As Long = 62
Public Const SupportNameFromInteger As Long = 63
Public Const SupportNameFromBoolean As Long = 64
Public Const SupportNameToInteger As Long = 65
Public Const SupportNameToBoolean As Long = 66
Public Const SupportNameFromUtf8 As Long = 67
Public Const SupportNameCollect As Long = 68
Public Const SupportNameShownFloating As Long = 69
Public Const SupportNameToFloating As Long = 70
Public Const SupportNameEvaluate As Long = 71
Public Const SupportNameEnter As Long = 72
Public Const SupportNameText As Long = 73
Public Const SupportNameManagedMemory As Long = 74
Public Const SupportNameBinaryFloatPower As Long = 75
Public Const SupportNameMonitorSupport As Long = 76
Public Const SupportNameTextPublication As Long = 77
Public Const SupportNamePublish As Long = 78
Public Const SupportNameNumberedFiles As Long = 79
Public Const SupportNameOpenInput As Long = 80
Public Const SupportNameCloseNumber As Long = 81
Public Const SupportNameCloseAll As Long = 82
Public Const SupportNameReadLine As Long = 83
Public Const SupportNameOpenOutput As Long = 84
Public Const SupportNameOpenAppend As Long = 85
Public Const SupportNamePrintValue As Long = 86
Public Const SupportNamePrintZone As Long = 87
Public Const SupportNamePrintSpaces As Long = 88
Public Const SupportNamePrintColumn As Long = 89
Public Const SupportNamePrintLineEnd As Long = 90
Public Const SupportNamePrintNothing As Long = 91
Public Const SupportNameWriteValue As Long = 92
Public Const SupportNameWriteComma As Long = 93
Public Const SupportNameInputValue As Long = 94
Public Const SupportNameOpenBinary As Long = 95
Public Const SupportNameOpenBinaryRead As Long = 96
Public Const SupportNameOpenBinaryWrite As Long = 97
Public Const SupportNameOpenRandom As Long = 98
Public Const SupportNameOpenRandomDefault As Long = 99
Public Const SupportNameGetNext As Long = 100
Public Const SupportNameGetAt As Long = 101
Public Const SupportNamePutNext As Long = 102
Public Const SupportNamePutAt As Long = 103
Public Const SupportNameSeekTo As Long = 104
Public Const SupportNameSeekPosition As Long = 105
Public Const SupportNameVariantOperators As Long = 106
Public Const SupportNameBinary As Long = 107
Public Const SupportNameUnary As Long = 108

Public Const PrimitiveRoleArrayLength As Long = 109
Public Const PrimitiveRoleMemoryCopyBytes As Long = 110
Public Const PrimitiveRoleArrayTryResize As Long = 111
Public Const PrimitiveRoleArrayTryCopy As Long = 112
Public Const PrimitiveRoleFileTryOpen As Long = 113
Public Const PrimitiveRoleFileTryCreateNew As Long = 114
Public Const PrimitiveRoleFileTryRead As Long = 115
Public Const PrimitiveRoleFileTryWrite As Long = 116
Public Const PrimitiveRoleFileTryClose As Long = 117
Public Const PrimitiveRoleFileTryFlush As Long = 118
Public Const PrimitiveRoleErrorSet As Long = 119
Public Const PrimitiveRoleSystemReadCommandLine As Long = 120
Public Const PrimitiveRoleSystemWriteStandard As Long = 121
Public Const PrimitiveRoleFileFinalPath As Long = 122
Public Const PrimitiveRolePathFullPath As Long = 123
Public Const PrimitiveRolePathCompareOrdinal As Long = 124
Public Const PrimitiveRoleProcessStart As Long = 125
Public Const PrimitiveRoleProcessWait As Long = 126
Public Const PrimitiveRoleProcessTerminate As Long = 127
Public Const PrimitiveRoleProcessClose As Long = 128
Public Const PrimitiveRoleFileOpenDirectory As Long = 129
Public Const PrimitiveRoleFileIdentity As Long = 130
Public Const PrimitiveRoleFileLength As Long = 131
Public Const PrimitiveRoleFileExchangeNumber As Long = 132
Public Const PrimitiveRoleFileMove As Long = 133
Public Const PrimitiveRoleFileExchangeNumberState As Long = 134
Public Const PrimitiveRoleFileOpenForWriting As Long = 135
Public Const PrimitiveRoleSystemLocaleSign As Long = 136
Public Const PrimitiveRoleFloatToBits As Long = 137
Public Const PrimitiveRoleFloatFromBits As Long = 138
Public Const PrimitiveRoleSystemExecutablePath As Long = 139
Public Const PrimitiveRoleSystemMonotonicMilliseconds As Long = 140
Public Const PrimitiveRoleDirectoryCreate As Long = 141
Public Const PrimitiveRoleDirectoryRemove As Long = 142
Public Const PrimitiveRoleFileDelete As Long = 143
Public Const PrimitiveRoleFileReplace As Long = 144
Public Const PrimitiveRolePathKind As Long = 145
Public Const PrimitiveRoleThreadCurrentId As Long = 146
Public Const PrimitiveRoleThreadIsAlive As Long = 147
Public Const PrimitiveRoleThreadWait As Long = 148
Public Const PrimitiveRoleThreadRequestStop As Long = 149
Public Const PrimitiveRoleThreadStopRequested As Long = 150
Public Const PrimitiveRoleThreadYield As Long = 151
Public Const PrimitiveRoleArrayMove As Long = 152
Public Const PrimitiveRoleManagedBeginCollection As Long = 153
Public Const PrimitiveRoleManagedEndCollection As Long = 154
Public Const PrimitiveRoleManagedSnapshotCounts As Long = 155
Public Const PrimitiveRoleManagedAllocationAt As Long = 156
Public Const PrimitiveRoleManagedRootAt As Long = 157
Public Const PrimitiveRoleManagedMark As Long = 158
Public Const PrimitiveRoleManagedMarked As Long = 159
Public Const PrimitiveRoleManagedEdgeCount As Long = 160
Public Const PrimitiveRoleManagedEdgeAt As Long = 161
Public Const PrimitiveRoleManagedSealCollection As Long = 162
Public Const PrimitiveRoleManagedReclaim As Long = 163
Public Const PrimitiveRoleTextByteLength As Long = 164
Public Const PrimitiveRoleTextScalarLength As Long = 165
Public Const PrimitiveRoleTextReadByte As Long = 166
Public Const PrimitiveRoleTextCreate As Long = 167
Public Const PrimitiveRoleTextWriteByte As Long = 168
Public Const PrimitiveRoleTextPublish As Long = 169
Public Const PrimitiveRoleTextAbandon As Long = 170
Public Const PrimitiveRoleMemoryCollect As Long = 171
Public Const PrimitiveRoleManagedWorkspace As Long = 172
Public Const PrimitiveRoleVariantTag As Long = 173
Public Const PrimitiveRoleObjectMonitorTryEnter As Long = 174
Public Const PrimitiveRoleObjectMonitorLeave As Long = 175
Public Const PrimitiveRoleObjectMonitorYield As Long = 176
Public Const PrimitiveRoleLeaseAcquire As Long = 177
Public Const PrimitiveRoleLeaseClose As Long = 178
Public Const PrimitiveRoleTextCandidateInfo As Long = 179
Public Const PrimitiveRoleTextReadCandidateByte As Long = 180
Public Const PrimitiveRoleTextCommit As Long = 181

Public Const TextCount As Long = 181
Private Const BytesPerWord As Long = 7

' MessageUsageError: UBE: E_USAGE: expected --emit-llvm <project.UBE> <output.ll> or --build <project.UBE> <output.exe> [--clang <path>]
Private Function MessageUsageErrorWord(ByVal Index As Long) As LongLong
    If Index = 0 Then MessageUsageErrorWord = 26816127506399829&&: Exit Function
    If Index = 1 Then MessageUsageErrorWord = 9071268477358933&&: Exit Function
    If Index = 2 Then MessageUsageErrorWord = 28556942900230245&&: Exit Function
    If Index = 3 Then MessageUsageErrorWord = 29675153871675492&&: Exit Function
    If Index = 4 Then MessageUsageErrorWord = 9127554647338356&&: Exit Function
    If Index = 5 Then MessageUsageErrorWord = 27977530505064508&&: Exit Function
    If Index = 6 Then MessageUsageErrorWord = 9075666441285236&&: Exit Function
    If Index = 7 Then MessageUsageErrorWord = 32780223149076284&&: Exit Function
    If Index = 8 Then MessageUsageErrorWord = 32210331621944366&&: Exit Function
    If Index = 9 Then MessageUsageErrorWord = 30515250363968800&&: Exit Function
    If Index = 10 Then MessageUsageErrorWord = 29958884831273060&&: Exit Function
    If Index = 11 Then MessageUsageErrorWord = 19494707012068197&&: Exit Function
    If Index = 12 Then MessageUsageErrorWord = 31653245117800510&&: Exit Function
    If Index = 13 Then MessageUsageErrorWord = 17563016324084853&&: Exit Function
    If Index = 14 Then MessageUsageErrorWord = 27422245956442912&&: Exit Function
    If Index = 15 Then MessageUsageErrorWord = 32758231971424110&&: Exit Function
    If Index = 16 Then MessageUsageErrorWord = 6110824&&: Exit Function
End Function

' MessageLoadError: UBE: E_LOAD: cannot load the ordered source project
Private Function MessageLoadErrorWord(ByVal Index As Long) As LongLong
    If Index = 0 Then MessageLoadErrorWord = 26816127506399829&&: Exit Function
    If Index = 1 Then MessageLoadErrorWord = 27901457319677772&&: Exit Function
    If Index = 2 Then MessageLoadErrorWord = 30434981942554209&&: Exit Function
    If Index = 3 Then MessageLoadErrorWord = 28543820616720751&&: Exit Function
    If Index = 4 Then MessageLoadErrorWord = 28554752450260768&&: Exit Function
    If Index = 5 Then MessageLoadErrorWord = 27991871400910948&&: Exit Function
    If Index = 6 Then MessageLoadErrorWord = 28545999541641317&&: Exit Function
    If Index = 7 Then MessageLoadErrorWord = 29795&&: Exit Function
End Function

' MessageAssetError: UBE: E_ASSET: cannot load compiler support beside the executable
Private Function MessageAssetErrorWord(ByVal Index As Long) As LongLong
    If Index = 0 Then MessageAssetErrorWord = 26816127506399829&&: Exit Function
    If Index = 1 Then MessageAssetErrorWord = 9071332869493569&&: Exit Function
    If Index = 2 Then MessageAssetErrorWord = 9135221197660515&&: Exit Function
    If Index = 3 Then MessageAssetErrorWord = 31352713189093228&&: Exit Function
    If Index = 4 Then MessageAssetErrorWord = 9132979190853741&&: Exit Function
    If Index = 5 Then MessageAssetErrorWord = 32776920251790707&&: Exit Function
    If Index = 6 Then MessageAssetErrorWord = 28539376718144032&&: Exit Function
    If Index = 7 Then MessageAssetErrorWord = 33888187019981856&&: Exit Function
    If Index = 8 Then MessageAssetErrorWord = 30507468189950821&&: Exit Function
    If Index = 9 Then MessageAssetErrorWord = 101&&: Exit Function
End Function

' MessageOutputError: UBE: E_OUTPUT: cannot prepare a safe output destination
Private Function MessageOutputErrorWord(ByVal Index As Long) As LongLong
    If Index = 0 Then MessageOutputErrorWord = 26816127506399829&&: Exit Function
    If Index = 1 Then MessageOutputErrorWord = 16418274045875535&&: Exit Function
    If Index = 2 Then MessageOutputErrorWord = 32773617387397920&&: Exit Function
    If Index = 3 Then MessageOutputErrorWord = 32195282711244832&&: Exit Function
    If Index = 4 Then MessageOutputErrorWord = 28817594716856421&&: Exit Function
    If Index = 5 Then MessageOutputErrorWord = 33056217763881061&&: Exit Function
    If Index = 6 Then MessageOutputErrorWord = 29682911525740660&&: Exit Function
    If Index = 7 Then MessageOutputErrorWord = 121424789660014&&: Exit Function
End Function

' MessageCompileError: UBE: E_COMPILE: source compilation failed
Private Function MessageCompileErrorWord(ByVal Index As Long) As LongLong
    If Index = 0 Then MessageCompileErrorWord = 26816127506399829&&: Exit Function
    If Index = 1 Then MessageCompileErrorWord = 19505651156602691&&: Exit Function
    If Index = 2 Then MessageCompileErrorWord = 27991871400910906&&: Exit Function
    If Index = 3 Then MessageCompileErrorWord = 29678487877132389&&: Exit Function
    If Index = 4 Then MessageCompileErrorWord = 9128624044401004&&: Exit Function
    If Index = 5 Then MessageCompileErrorWord = 110386773320038&&: Exit Function
End Function

' MessageBackendError: UBE: E_BACKEND: native tool or output validation failed
Private Function MessageBackendErrorWord(ByVal Index As Long) As LongLong
    If Index = 0 Then MessageBackendErrorWord = 26816127506399829&&: Exit Function
    If Index = 1 Then MessageBackendErrorWord = 19226357938733378&&: Exit Function
    If Index = 2 Then MessageBackendErrorWord = 33329995823587386&&: Exit Function
    If Index = 3 Then MessageBackendErrorWord = 9126425121792101&&: Exit Function
    If Index = 4 Then MessageBackendErrorWord = 31653245115986543&&: Exit Function
    If Index = 5 Then MessageBackendErrorWord = 29674038404084853&&: Exit Function
    If Index = 6 Then MessageBackendErrorWord = 9128624044400996&&: Exit Function
    If Index = 7 Then MessageBackendErrorWord = 110386773320038&&: Exit Function
End Function

' MessagePublicationError: UBE: E_OUTPUT: cannot publish the completed output
Private Function MessagePublicationErrorWord(ByVal Index As Long) As LongLong
    If Index = 0 Then MessagePublicationErrorWord = 26816127506399829&&: Exit Function
    If Index = 1 Then MessagePublicationErrorWord = 16418274045875535&&: Exit Function
    If Index = 2 Then MessagePublicationErrorWord = 32773617387397920&&: Exit Function
    If Index = 3 Then MessagePublicationErrorWord = 32485536550973472&&: Exit Function
    If Index = 4 Then MessagePublicationErrorWord = 27901642610581608&&: Exit Function
    If Index = 5 Then MessagePublicationErrorWord = 28556951607602543&&: Exit Function
    If Index = 6 Then MessagePublicationErrorWord = 33056217763881060&&: Exit Function
    If Index = 7 Then MessagePublicationErrorWord = 116&&: Exit Function
End Function

' MessageCleanupError: UBE: E_CLEANUP: temporary resource cleanup failed
Private Function MessageCleanupErrorWord(ByVal Index As Long) As LongLong
    If Index = 0 Then MessageCleanupErrorWord = 26816127506399829&&: Exit Function
    If Index = 1 Then MessageCleanupErrorWord = 22611792727723075&&: Exit Function
    If Index = 2 Then MessageCleanupErrorWord = 31367337570738234&&: Exit Function
    If Index = 3 Then MessageCleanupErrorWord = 28554456449835378&&: Exit Function
    If Index = 4 Then MessageCleanupErrorWord = 9118677051207539&&: Exit Function
    If Index = 5 Then MessageCleanupErrorWord = 31654314332482659&&: Exit Function
    If Index = 6 Then MessageCleanupErrorWord = 28259013969929760&&: Exit Function
End Function

' MessageInternalError: UBE: E_INTERNAL: compiler request failed
Private Function MessageInternalErrorWord(ByVal Index As Long) As LongLong
    If Index = 0 Then MessageInternalErrorWord = 26816127506399829&&: Exit Function
    If Index = 1 Then MessageInternalErrorWord = 18381988743630409&&: Exit Function
    If Index = 2 Then MessageInternalErrorWord = 31645522563447372&&: Exit Function
    If Index = 3 Then MessageInternalErrorWord = 28554456331545705&&: Exit Function
    If Index = 4 Then MessageInternalErrorWord = 28746132148811121&&: Exit Function
    If Index = 5 Then MessageInternalErrorWord = 431198333281&&: Exit Function
End Function

' MessageCleanupWarning: UBE: W_CLEANUP: output is complete; temporary cleanup failed
Private Function MessageCleanupWarningWord(ByVal Index As Long) As LongLong
    If Index = 0 Then MessageCleanupWarningWord = 26835918715699797&&: Exit Function
    If Index = 1 Then MessageCleanupWarningWord = 22611792727723075&&: Exit Function
    If Index = 2 Then MessageCleanupWarningWord = 33056217763881018&&: Exit Function
    If Index = 3 Then MessageCleanupWarningWord = 31352713441255540&&: Exit Function
    If Index = 4 Then MessageCleanupWarningWord = 16718574218145901&&: Exit Function
    If Index = 5 Then MessageCleanupWarningWord = 32210676007400480&&: Exit Function
    If Index = 6 Then MessageCleanupWarningWord = 28548145650168417&&: Exit Function
    If Index = 7 Then MessageCleanupWarningWord = 27415362252664417&&: Exit Function
    If Index = 8 Then MessageCleanupWarningWord = 1684368489&&: Exit Function
End Function

' MessageDebugInformationWarning: UBE: W_DEBUG_UNAVAILABLE: debug information unavailable
Private Function MessageDebugInformationWarningWord(ByVal Index As Long) As LongLong
    If Index = 0 Then MessageDebugInformationWarningWord = 26835918715699797&&: Exit Function
    If Index = 1 Then MessageDebugInformationWarningWord = 24030132998128964&&: Exit Function
    If Index = 2 Then MessageDebugInformationWarningWord = 18379750998688078&&: Exit Function
    If Index = 3 Then MessageDebugInformationWarningWord = 28539062227127362&&: Exit Function
    If Index = 4 Then MessageDebugInformationWarningWord = 28831845418759522&&: Exit Function
    If Index = 5 Then MessageDebugInformationWarningWord = 31359670986568303&&: Exit Function
    If Index = 6 Then MessageDebugInformationWarningWord = 27433233578008686&&: Exit Function
    If Index = 7 Then MessageDebugInformationWarningWord = 111516181425257&&: Exit Function
End Function

' MessageCancelledError: UBE: E_CANCELLED: compilation stopped
Private Function MessageCancelledErrorWord(ByVal Index As Long) As LongLong
    If Index = 0 Then MessageCancelledErrorWord = 26816127506399829&&: Exit Function
    If Index = 1 Then MessageCancelledErrorWord = 21475958595666243&&: Exit Function
    If Index = 2 Then MessageCancelledErrorWord = 30803243994596421&&: Exit Function
    If Index = 3 Then MessageCancelledErrorWord = 31359670986500464&&: Exit Function
    If Index = 4 Then MessageCancelledErrorWord = 31648821388976238&&: Exit Function
    If Index = 5 Then MessageCancelledErrorWord = 25701&&: Exit Function
End Function

' MessageDetails:  (operation/code/reason 
Private Function MessageDetailsWord(ByVal Index As Long) As LongLong
    If Index = 0 Then MessageDetailsWord = 27428852744529952&&: Exit Function
    If Index = 1 Then MessageDetailsWord = 31352777782290804&&: Exit Function
    If Index = 2 Then MessageDetailsWord = 32476710657025380&&: Exit Function
    If Index = 3 Then MessageDetailsWord = 2125423&&: Exit Function
End Function

' MessageOutputConflict:  Output is reserved or changed; wait for other builds to finish, then retry or choose another output.
Private Function MessageOutputConflictWord(ByVal Index As Long) As LongLong
    If Index = 0 Then MessageOutputConflictWord = 32780223149068064&&: Exit Function
    If Index = 1 Then MessageOutputConflictWord = 32481163166837024&&: Exit Function
    If Index = 2 Then MessageOutputConflictWord = 31279337985962597&&: Exit Function
    If Index = 3 Then MessageOutputConflictWord = 29113287243407474&&: Exit Function
    If Index = 4 Then MessageOutputConflictWord = 29662036824384613&&: Exit Function
    If Index = 5 Then MessageOutputConflictWord = 31279398282207348&&: Exit Function
    If Index = 6 Then MessageOutputConflictWord = 33040463772870772&&: Exit Function
    If Index = 7 Then MessageOutputConflictWord = 31371405138619497&&: Exit Function
    If Index = 8 Then MessageOutputConflictWord = 29400294239069728&&: Exit Function
    If Index = 9 Then MessageOutputConflictWord = 9128581077934124&&: Exit Function
    If Index = 10 Then MessageOutputConflictWord = 31279428398245234&&: Exit Function
    If Index = 11 Then MessageOutputConflictWord = 32492146605105266&&: Exit Function
    If Index = 12 Then MessageOutputConflictWord = 29401419519959141&&: Exit Function
    If Index = 13 Then MessageOutputConflictWord = 31653245115986533&&: Exit Function
    If Index = 14 Then MessageOutputConflictWord = 3044469&&: Exit Function
End Function

' MessageEmitSucceeded: EMIT OK<CR><LF>
Private Function MessageEmitSucceededWord(ByVal Index As Long) As LongLong
    If Index = 0 Then MessageEmitSucceededWord = 21197623524937029&&: Exit Function
    If Index = 1 Then MessageEmitSucceededWord = 2573&&: Exit Function
End Function

' MessageBuildSucceeded: BUILD OK<CR><LF>
Private Function MessageBuildSucceededWord(ByVal Index As Long) As LongLong
    If Index = 0 Then MessageBuildSucceededWord = 22272000869881154&&: Exit Function
    If Index = 1 Then MessageBuildSucceededWord = 658763&&: Exit Function
End Function

' MessageImportToolLabel: llvm-dlltool: 
Private Function MessageImportToolLabelWord(ByVal Index As Long) As LongLong
    If Index = 0 Then MessageImportToolLabelWord = 30509443757534316&&: Exit Function
    If Index = 1 Then MessageImportToolLabelWord = 9071436655195244&&: Exit Function
End Function

' MessageClangLabel: Clang: 
Private Function MessageClangLabelWord(ByVal Index As Long) As LongLong
    If Index = 0 Then MessageClangLabelWord = 9071415162661955&&: Exit Function
End Function

' MessageTruncated: <CR><LF>[diagnostic truncated]
Private Function MessageTruncatedWord(ByVal Index As Long) As LongLong
    If Index = 0 Then MessageTruncatedWord = 29099027884345869&&: Exit Function
    If Index = 1 Then MessageTruncatedWord = 9116503831179118&&: Exit Function
    If Index = 2 Then MessageTruncatedWord = 32758176981283444&&: Exit Function
    If Index = 3 Then MessageTruncatedWord = 6120549&&: Exit Function
End Function

' MessageUnavailable: [diagnostic unavailable]
Private Function MessageUnavailableWord(ByVal Index As Long) As LongLong
    If Index = 0 Then MessageUnavailableWord = 31365112709866587&&: Exit Function
    If Index = 1 Then MessageUnavailableWord = 31091029405430899&&: Exit Function
    If Index = 2 Then MessageUnavailableWord = 27691665970001505&&: Exit Function
    If Index = 3 Then MessageUnavailableWord = 6120812&&: Exit Function
End Function

' AssetPathTemplates: llvm/templates.bin
Private Function AssetPathTemplatesWord(ByVal Index As Long) As LongLong
    If Index = 0 Then AssetPathTemplatesWord = 28556719696538732&&: Exit Function
    If Index = 1 Then AssetPathTemplatesWord = 32481172846833773&&: Exit Function
    If Index = 2 Then AssetPathTemplatesWord = 1852400174&&: Exit Function
End Function

' AssetPathRuntime: llvm/windows-runtime.ll
Private Function AssetPathRuntimeWord(ByVal Index As Long) As LongLong
    If Index = 0 Then AssetPathRuntimeWord = 29685918138264684&&: Exit Function
    If Index = 1 Then AssetPathRuntimeWord = 32138121293292654&&: Exit Function
    If Index = 2 Then AssetPathRuntimeWord = 13059369523768949&&: Exit Function
    If Index = 3 Then AssetPathRuntimeWord = 27756&&: Exit Function
End Function

' AssetPathImportDefinition: llvm/kernel32.def
Private Function AssetPathImportDefinitionWord(ByVal Index As Long) As LongLong
    If Index = 0 Then AssetPathImportDefinitionWord = 28546824091888748&&: Exit Function
    If Index = 1 Then AssetPathImportDefinitionWord = 13003045371997810&&: Exit Function
    If Index = 2 Then AssetPathImportDefinitionWord = 6710628&&: Exit Function
End Function

' AssetPathManagedSupport: support/Managed.UBE
Private Function AssetPathManagedSupportWord(ByVal Index As Long) As LongLong
    If Index = 0 Then AssetPathManagedSupportWord = 32776920251790707&&: Exit Function
    If Index = 1 Then AssetPathManagedSupportWord = 28542640809135407&&: Exit Function
    If Index = 2 Then AssetPathManagedSupportWord = 297465622116&&: Exit Function
End Function

' AssetPathLibrary: library/UBECore.UBE
Private Function AssetPathLibraryWord(ByVal Index As Long) As LongLong
    If Index = 0 Then AssetPathLibraryWord = 34184235038435692&&: Exit Function
    If Index = 1 Then AssetPathLibraryWord = 32210482060481839&&: Exit Function
    If Index = 2 Then AssetPathLibraryWord = 297465622117&&: Exit Function
End Function

' ToolPathDefaultClang: C:\Program Files\LLVM\bin\clang.exe
Private Function ToolPathDefaultClangWord(ByVal Index As Long) As LongLong
    If Index = 0 Then ToolPathDefaultClangWord = 29114459366373955&&: Exit Function
    If Index = 1 Then ToolPathDefaultClangWord = 30515047397417330&&: Exit Function
    If Index = 2 Then ToolPathDefaultClangWord = 21768458905351013&&: Exit Function
    If Index = 3 Then ToolPathDefaultClangWord = 30508546125292124&&: Exit Function
    If Index = 4 Then ToolPathDefaultClangWord = 28561348613336673&&: Exit Function
End Function

' ToolArgumentTarget: --target=x86_64-pc-windows-msvc
Private Function ToolArgumentTargetWord(ByVal Index As Long) As LongLong
    If Index = 0 Then ToolArgumentTargetWord = 28542713606712621&&: Exit Function
    If Index = 1 Then ToolArgumentTargetWord = 15304335222652276&&: Exit Function
    If Index = 2 Then ToolArgumentTargetWord = 29685909380148532&&: Exit Function
    If Index = 3 Then ToolArgumentTargetWord = 30730746409739374&&: Exit Function
    If Index = 4 Then ToolArgumentTargetWord = 6518387&&: Exit Function
End Function

' ToolArgumentLinker: -fuse-ld=lld
Private Function ToolArgumentLinkerWord(ByVal Index As Long) As LongLong
    If Index = 0 Then ToolArgumentLinkerWord = 30449211236771373&&: Exit Function
    If Index = 1 Then ToolArgumentLinkerWord = 431315762532&&: Exit Function
End Function

' ToolArgumentNoStandardLibrary: -nostdlib
Private Function ToolArgumentNoStandardLibraryWord(ByVal Index As Long) As LongLong
    If Index = 0 Then ToolArgumentNoStandardLibraryWord = 30509748800417325&&: Exit Function
    If Index = 1 Then ToolArgumentNoStandardLibraryWord = 25193&&: Exit Function
End Function

' ToolArgumentLanguageSwitch: -x
Private Function ToolArgumentLanguageSwitchWord(ByVal Index As Long) As LongLong
    If Index = 0 Then ToolArgumentLanguageSwitchWord = 30765&&: Exit Function
End Function

' ToolArgumentIRLanguage: ir
Private Function ToolArgumentIRLanguageWord(ByVal Index As Long) As LongLong
    If Index = 0 Then ToolArgumentIRLanguageWord = 29289&&: Exit Function
End Function

' ToolArgumentNativeLanguage: none
Private Function ToolArgumentNativeLanguageWord(ByVal Index As Long) As LongLong
    If Index = 0 Then ToolArgumentNativeLanguageWord = 1701736302&&: Exit Function
End Function

' ToolArgumentOutputSwitch: -o
Private Function ToolArgumentOutputSwitchWord(ByVal Index As Long) As LongLong
    If Index = 0 Then ToolArgumentOutputSwitchWord = 28461&&: Exit Function
End Function

' ToolArgumentExecutableOptions: -Wl,/entry:main,/subsystem:console,/stack:8388608
Private Function ToolArgumentExecutableOptionsWord(ByVal Index As Long) As LongLong
    If Index = 0 Then ToolArgumentExecutableOptionsWord = 31073500721338157&&: Exit Function
    If Index = 1 Then ToolArgumentExecutableOptionsWord = 29661994314986100&&: Exit Function
    If Index = 2 Then ToolArgumentExecutableOptionsWord = 32477878904892526&&: Exit Function
    If Index = 3 Then ToolArgumentExecutableOptionsWord = 27930264222331769&&: Exit Function
    If Index = 4 Then ToolArgumentExecutableOptionsWord = 12496415375978095&&: Exit Function
    If Index = 5 Then ToolArgumentExecutableOptionsWord = 16443623230173999&&: Exit Function
    If Index = 6 Then ToolArgumentExecutableOptionsWord = 15815608125371192&&: Exit Function
End Function

' ToolArgumentMachineSwitch: -m
Private Function ToolArgumentMachineSwitchWord(ByVal Index As Long) As LongLong
    If Index = 0 Then ToolArgumentMachineSwitchWord = 27949&&: Exit Function
End Function

' ToolArgumentMachine: i386:x86-64
Private Function ToolArgumentMachineWord(ByVal Index As Long) As LongLong
    If Index = 0 Then ToolArgumentMachineWord = 15894790108885865&&: Exit Function
    If Index = 1 Then ToolArgumentMachineWord = 875965750&&: Exit Function
End Function

' ToolArgumentDefinitionSwitch: -d
Private Function ToolArgumentDefinitionSwitchWord(ByVal Index As Long) As LongLong
    If Index = 0 Then ToolArgumentDefinitionSwitchWord = 25645&&: Exit Function
End Function

' ToolArgumentLibrarySwitch: -l
Private Function ToolArgumentLibrarySwitchWord(ByVal Index As Long) As LongLong
    If Index = 0 Then ToolArgumentLibrarySwitchWord = 27693&&: Exit Function
End Function

' StageLeafInputIR: input.ll
Private Function StageLeafInputIRWord(ByVal Index As Long) As LongLong
    If Index = 0 Then StageLeafInputIRWord = 30450375206137449&&: Exit Function
    If Index = 1 Then StageLeafInputIRWord = 108&&: Exit Function
End Function

' StageLeafExecutable: output.exe
Private Function StageLeafExecutableWord(ByVal Index As Long) As LongLong
    If Index = 0 Then StageLeafExecutableWord = 13075896675366255&&: Exit Function
    If Index = 1 Then StageLeafExecutableWord = 6649957&&: Exit Function
End Function

' StageLeafImportDefinition: kernel32-memory.def
Private Function StageLeafImportDefinitionWord(ByVal Index As Long) As LongLong
    If Index = 0 Then StageLeafImportDefinitionWord = 14474406712730987&&: Exit Function
    If Index = 1 Then StageLeafImportDefinitionWord = 32210662988786994&&: Exit Function
    If Index = 2 Then StageLeafImportDefinitionWord = 439787728505&&: Exit Function
End Function

' StageLeafImportLibrary: kernel32-memory.lib
Private Function StageLeafImportLibraryWord(ByVal Index As Long) As LongLong
    If Index = 0 Then StageLeafImportLibraryWord = 14474406712730987&&: Exit Function
    If Index = 1 Then StageLeafImportLibraryWord = 32210662988786994&&: Exit Function
    If Index = 2 Then StageLeafImportLibraryWord = 422675492473&&: Exit Function
End Function

' StageLeafImportLog: import.log
Private Function StageLeafImportLogWord(ByVal Index As Long) As LongLong
    If Index = 0 Then StageLeafImportLogWord = 13075883773422953&&: Exit Function
    If Index = 1 Then StageLeafImportLogWord = 6778732&&: Exit Function
End Function

' StageLeafCompilerLog: clang.log
Private Function StageLeafCompilerLogWord(ByVal Index As Long) As LongLong
    If Index = 0 Then StageLeafCompilerLogWord = 30450319253138531&&: Exit Function
    If Index = 1 Then StageLeafCompilerLogWord = 26479&&: Exit Function
End Function

' StageLeafEmissionPrefix: emission-
Private Function StageLeafEmissionPrefixWord(ByVal Index As Long) As LongLong
    If Index = 0 Then StageLeafEmissionPrefixWord = 31359666993327461&&: Exit Function
    If Index = 1 Then StageLeafEmissionPrefixWord = 11630&&: Exit Function
End Function

' StageLeafEmissionSuffix: .ll
Private Function StageLeafEmissionSuffixWord(ByVal Index As Long) As LongLong
    If Index = 0 Then StageLeafEmissionSuffixWord = 7105582&&: Exit Function
End Function

' StageLeafStagePrefix: .ube-
Private Function StageLeafStagePrefixWord(ByVal Index As Long) As LongLong
    If Index = 0 Then StageLeafStagePrefixWord = 194974479662&&: Exit Function
End Function

' SourceHeaderVersion: version
Private Function SourceHeaderVersionWord(ByVal Index As Long) As LongLong
    If Index = 0 Then SourceHeaderVersionWord = 31084746137298294&&: Exit Function
End Function

' SourceHeaderClass: class
Private Function SourceHeaderClassWord(ByVal Index As Long) As LongLong
    If Index = 0 Then SourceHeaderClassWord = 495857003619&&: Exit Function
End Function

' SourceHeaderBegin: begin
Private Function SourceHeaderBeginWord(ByVal Index As Long) As LongLong
    If Index = 0 Then SourceHeaderBeginWord = 474214786402&&: Exit Function
End Function

' SourceHeaderVbName: vb_name
Private Function SourceHeaderVbNameWord(ByVal Index As Long) As LongLong
    If Index = 0 Then SourceHeaderVbNameWord = 28549237878776438&&: Exit Function
End Function

' FileWordOutput: output
Private Function FileWordOutputWord(ByVal Index As Long) As LongLong
    If Index = 0 Then FileWordOutputWord = 128047746676079&&: Exit Function
End Function

' FileWordAppend: append
Private Function FileWordAppendWord(ByVal Index As Long) As LongLong
    If Index = 0 Then FileWordAppendWord = 110425311047777&&: Exit Function
End Function

' FileWordSpc: spc
Private Function FileWordSpcWord(ByVal Index As Long) As LongLong
    If Index = 0 Then FileWordSpcWord = 6516851&&: Exit Function
End Function

' FileWordTab: tab
Private Function FileWordTabWord(ByVal Index As Long) As LongLong
    If Index = 0 Then FileWordTabWord = 6447476&&: Exit Function
End Function

' FileWordBinary: binary
Private Function FileWordBinaryWord(ByVal Index As Long) As LongLong
    If Index = 0 Then FileWordBinaryWord = 133532167858530&&: Exit Function
End Function

' FileWordRandom: random
Private Function FileWordRandomWord(ByVal Index As Long) As LongLong
    If Index = 0 Then FileWordRandomWord = 120325193752946&&: Exit Function
End Function

' FileWordAccess: access
Private Function FileWordAccessWord(ByVal Index As Long) As LongLong
    If Index = 0 Then FileWordAccessWord = 126939459445601&&: Exit Function
End Function

' FileWordRead: read
Private Function FileWordReadWord(ByVal Index As Long) As LongLong
    If Index = 0 Then FileWordReadWord = 1684104562&&: Exit Function
End Function

' FileWordLen: len
Private Function FileWordLenWord(ByVal Index As Long) As LongLong
    If Index = 0 Then FileWordLenWord = 7234924&&: Exit Function
End Function

' SupportNameConcat: concat
Private Function SupportNameConcatWord(ByVal Index As Long) As LongLong
    If Index = 0 Then SupportNameConcatWord = 127961628831587&&: Exit Function
End Function

' SupportNameCompareBinary: comparebinary
Private Function SupportNameCompareBinaryWord(ByVal Index As Long) As LongLong
    If Index = 0 Then SupportNameCompareBinaryWord = 28554735471390563&&: Exit Function
    If Index = 1 Then SupportNameCompareBinaryWord = 133532167858530&&: Exit Function
End Function

' SupportNameFromInteger: frominteger
Private Function SupportNameFromIntegerWord(ByVal Index As Long) As LongLong
    If Index = 0 Then SupportNameFromIntegerWord = 32772496385077862&&: Exit Function
    If Index = 1 Then SupportNameFromIntegerWord = 1919248229&&: Exit Function
End Function

' SupportNameFromBoolean: fromboolean
Private Function SupportNameFromBooleanWord(ByVal Index As Long) As LongLong
    If Index = 0 Then SupportNameFromBooleanWord = 31366190948381286&&: Exit Function
    If Index = 1 Then SupportNameFromBooleanWord = 1851876716&&: Exit Function
End Function

' SupportNameToInteger: tointeger
Private Function SupportNameToIntegerWord(ByVal Index As Long) As LongLong
    If Index = 0 Then SupportNameToIntegerWord = 29103473344212852&&: Exit Function
    If Index = 1 Then SupportNameToIntegerWord = 29285&&: Exit Function
End Function

' SupportNameToBoolean: toboolean
Private Function SupportNameToBooleanWord(ByVal Index As Long) As LongLong
    If Index = 0 Then SupportNameToBooleanWord = 28548198513667956&&: Exit Function
    If Index = 1 Then SupportNameToBooleanWord = 28257&&: Exit Function
End Function

' SupportNameFromUtf8: fromutf8
Private Function SupportNameFromUtf8Word(ByVal Index As Long) As LongLong
    If Index = 0 Then SupportNameFromUtf8Word = 28838495320502886&&: Exit Function
    If Index = 1 Then SupportNameFromUtf8Word = 56&&: Exit Function
End Function

' SupportNameCollect: collect
Private Function SupportNameCollectWord(ByVal Index As Long) As LongLong
    If Index = 0 Then SupportNameCollectWord = 32760384560328547&&: Exit Function
End Function

' SupportNameShownFloating: shownfloating
Private Function SupportNameShownFloatingWord(ByVal Index As Long) As LongLong
    If Index = 0 Then SupportNameShownFloatingWord = 30511922120976499&&: Exit Function
    If Index = 1 Then SupportNameShownFloatingWord = 113723913298287&&: Exit Function
End Function

' SupportNameToFloating: tofloating
Private Function SupportNameToFloatingWord(ByVal Index As Long) As LongLong
    If Index = 0 Then SupportNameToFloatingWord = 32758228486352756&&: Exit Function
    If Index = 1 Then SupportNameToFloatingWord = 6778473&&: Exit Function
End Function

' SupportNameEvaluate: evaluate
Private Function SupportNameEvaluateWord(ByVal Index As Long) As LongLong
    If Index = 0 Then SupportNameEvaluateWord = 32758254255830629&&: Exit Function
    If Index = 1 Then SupportNameEvaluateWord = 101&&: Exit Function
End Function

' SupportNameEnter: enter
Private Function SupportNameEnterWord(ByVal Index As Long) As LongLong
    If Index = 0 Then SupportNameEnterWord = 491328400997&&: Exit Function
End Function

' SupportNameText: text
Private Function SupportNameTextWord(ByVal Index As Long) As LongLong
    If Index = 0 Then SupportNameTextWord = 1954047348&&: Exit Function
End Function

' SupportNameManagedMemory: managedmemory
Private Function SupportNameManagedMemoryWord(ByVal Index As Long) As LongLong
    If Index = 0 Then SupportNameManagedMemoryWord = 28258992361726317&&: Exit Function
    If Index = 1 Then SupportNameManagedMemoryWord = 133532402673005&&: Exit Function
End Function

' SupportNameBinaryFloatPower: binaryfloatpower
Private Function SupportNameBinaryFloatPowerWord(ByVal Index As Long) As LongLong
    If Index = 0 Then SupportNameBinaryFloatPowerWord = 28843979792345442&&: Exit Function
    If Index = 1 Then SupportNameBinaryFloatPowerWord = 33618051008130924&&: Exit Function
    If Index = 2 Then SupportNameBinaryFloatPowerWord = 29285&&: Exit Function
End Function

' SupportNameMonitorSupport: monitorsupport
Private Function SupportNameMonitorSupportWord(ByVal Index As Long) As LongLong
    If Index = 0 Then SupportNameMonitorSupportWord = 32210693120749421&&: Exit Function
    If Index = 1 Then SupportNameMonitorSupportWord = 32776920251790707&&: Exit Function
End Function

' SupportNameTextPublication: textpublication
Private Function SupportNameTextPublicationWord(ByVal Index As Long) As LongLong
    If Index = 0 Then SupportNameTextPublicationWord = 27713673568478580&&: Exit Function
    If Index = 1 Then SupportNameTextPublicationWord = 31359670985910636&&: Exit Function
    If Index = 2 Then SupportNameTextPublicationWord = 110&&: Exit Function
End Function

' SupportNamePublish: publish
Private Function SupportNamePublishWord(ByVal Index As Long) As LongLong
    If Index = 0 Then SupportNamePublishWord = 29400294205060464&&: Exit Function
End Function

' SupportNameNumberedFiles: numberedfiles
Private Function SupportNameNumberedFilesWord(ByVal Index As Long) As LongLong
    If Index = 0 Then SupportNameNumberedFilesWord = 28554752416380270&&: Exit Function
    If Index = 1 Then SupportNameNumberedFilesWord = 126879447737956&&: Exit Function
End Function

' SupportNameOpenInput: openinput
Private Function SupportNameOpenInputWord(ByVal Index As Long) As LongLong
    If Index = 0 Then SupportNameOpenInputWord = 31646596494356591&&: Exit Function
    If Index = 1 Then SupportNameOpenInputWord = 29813&&: Exit Function
End Function

' SupportNameCloseNumber: closenumber
Private Function SupportNameCloseNumberWord(ByVal Index As Long) As LongLong
    If Index = 0 Then SupportNameCloseNumberWord = 33053954282581091&&: Exit Function
    If Index = 1 Then SupportNameCloseNumberWord = 1919246957&&: Exit Function
End Function

' SupportNameCloseAll: closeall
Private Function SupportNameCloseAllWord(ByVal Index As Long) As LongLong
    If Index = 0 Then SupportNameCloseAllWord = 30506385841024099&&: Exit Function
    If Index = 1 Then SupportNameCloseAllWord = 108&&: Exit Function
End Function

' SupportNameReadLine: readline
Private Function SupportNameReadLineWord(ByVal Index As Long) As LongLong
    If Index = 0 Then SupportNameReadLineWord = 31078161699661170&&: Exit Function
    If Index = 1 Then SupportNameReadLineWord = 101&&: Exit Function
End Function

' SupportNameOpenOutput: openoutput
Private Function SupportNameOpenOutputWord(ByVal Index As Long) As LongLong
    If Index = 0 Then SupportNameOpenOutputWord = 32780218752397423&&: Exit Function
    If Index = 1 Then SupportNameOpenOutputWord = 7632240&&: Exit Function
End Function

' SupportNameOpenAppend: openappend
Private Function SupportNameOpenAppendWord(ByVal Index As Long) As LongLong
    If Index = 0 Then SupportNameOpenAppendWord = 31648761157873775&&: Exit Function
    If Index = 1 Then SupportNameOpenAppendWord = 6581861&&: Exit Function
End Function

' SupportNamePrintValue: printvalue
Private Function SupportNamePrintValueWord(ByVal Index As Long) As LongLong
    If Index = 0 Then SupportNamePrintValueWord = 27433315181621872&&: Exit Function
    If Index = 1 Then SupportNamePrintValueWord = 6649196&&: Exit Function
End Function

' SupportNamePrintZone: printzone
Private Function SupportNamePrintZoneWord(ByVal Index As Long) As LongLong
    If Index = 0 Then SupportNamePrintZoneWord = 31378362902082160&&: Exit Function
    If Index = 1 Then SupportNamePrintZoneWord = 25966&&: Exit Function
End Function

' SupportNamePrintSpaces: printspaces
Private Function SupportNamePrintSpacesWord(ByVal Index As Long) As LongLong
    If Index = 0 Then SupportNamePrintSpacesWord = 31652141297398384&&: Exit Function
    If Index = 1 Then SupportNamePrintSpacesWord = 1936024417&&: Exit Function
End Function

' SupportNamePrintColumn: printcolumn
Private Function SupportNamePrintColumnWord(ByVal Index As Long) As LongLong
    If Index = 0 Then SupportNamePrintColumnWord = 31353074134643312&&: Exit Function
    If Index = 1 Then SupportNamePrintColumnWord = 1852667244&&: Exit Function
End Function

' SupportNamePrintLineEnd: printlineend
Private Function SupportNamePrintLineEndWord(ByVal Index As Long) As LongLong
    If Index = 0 Then SupportNamePrintLineEndWord = 29674119879029360&&: Exit Function
    If Index = 1 Then SupportNamePrintLineEndWord = 431348868462&&: Exit Function
End Function

' SupportNamePrintNothing: printnothing
Private Function SupportNamePrintNothingWord(ByVal Index As Long) As LongLong
    If Index = 0 Then SupportNamePrintNothingWord = 31365168762548848&&: Exit Function
    If Index = 1 Then SupportNamePrintNothingWord = 444234033268&&: Exit Function
End Function

' SupportNameWriteValue: writevalue
Private Function SupportNameWriteValueWord(ByVal Index As Long) As LongLong
    If Index = 0 Then SupportNameWriteValueWord = 27433250857775735&&: Exit Function
    If Index = 1 Then SupportNameWriteValueWord = 6649196&&: Exit Function
End Function

' SupportNameWriteComma: writecomma
Private Function SupportNameWriteCommaWord(ByVal Index As Long) As LongLong
    If Index = 0 Then SupportNameWriteCommaWord = 31353009810797175&&: Exit Function
    If Index = 1 Then SupportNameWriteCommaWord = 6385005&&: Exit Function
End Function

' SupportNameInputValue: inputvalue
Private Function SupportNameInputValueWord(ByVal Index As Long) As LongLong
    If Index = 0 Then SupportNameInputValueWord = 27433315299520105&&: Exit Function
    If Index = 1 Then SupportNameInputValueWord = 6649196&&: Exit Function
End Function

' SupportNameOpenBinary: openbinary
Private Function SupportNameOpenBinaryWord(ByVal Index As Long) As LongLong
    If Index = 0 Then SupportNameOpenBinaryWord = 31078118918025327&&: Exit Function
    If Index = 1 Then SupportNameOpenBinaryWord = 7959137&&: Exit Function
End Function

' SupportNameOpenBinaryRead: openbinaryread
Private Function SupportNameOpenBinaryReadWord(ByVal Index As Long) As LongLong
    If Index = 0 Then SupportNameOpenBinaryReadWord = 31078118918025327&&: Exit Function
    If Index = 1 Then SupportNameOpenBinaryReadWord = 28254586011218529&&: Exit Function
End Function

' SupportNameOpenBinaryWrite: openbinarywrite
Private Function SupportNameOpenBinaryWriteWord(ByVal Index As Long) As LongLong
    If Index = 0 Then SupportNameOpenBinaryWriteWord = 31078118918025327&&: Exit Function
    If Index = 1 Then SupportNameOpenBinaryWriteWord = 32767037650072161&&: Exit Function
    If Index = 2 Then SupportNameOpenBinaryWriteWord = 101&&: Exit Function
End Function

' SupportNameOpenRandom: openrandom
Private Function SupportNameOpenRandomWord(ByVal Index As Long) As LongLong
    If Index = 0 Then SupportNameOpenRandomWord = 31069391544479855&&: Exit Function
    If Index = 1 Then SupportNameOpenRandomWord = 7171940&&: Exit Function
End Function

' SupportNameOpenRandomDefault: openrandomdefault
Private Function SupportNameOpenRandomDefaultWord(ByVal Index As Long) As LongLong
    If Index = 0 Then SupportNameOpenRandomDefaultWord = 31069391544479855&&: Exit Function
    If Index = 1 Then SupportNameOpenRandomDefaultWord = 27415658403557220&&: Exit Function
    If Index = 2 Then SupportNameOpenRandomDefaultWord = 7629941&&: Exit Function
End Function

' SupportNameGetNext: getnext
Private Function SupportNameGetNextWord(ByVal Index As Long) As LongLong
    If Index = 0 Then SupportNameGetNextWord = 32783474338588007&&: Exit Function
End Function

' SupportNameGetAt: getat
Private Function SupportNameGetAtWord(ByVal Index As Long) As LongLong
    If Index = 0 Then SupportNameGetAtWord = 499851224423&&: Exit Function
End Function

' SupportNamePutNext: putnext
Private Function SupportNamePutNextWord(ByVal Index As Long) As LongLong
    If Index = 0 Then SupportNamePutNextWord = 32783474338592112&&: Exit Function
End Function

' SupportNamePutAt: putat
Private Function SupportNamePutAtWord(ByVal Index As Long) As LongLong
    If Index = 0 Then SupportNamePutAtWord = 499851228528&&: Exit Function
End Function

' SupportNameSeekTo: seekto
Private Function SupportNameSeekToWord(ByVal Index As Long) As LongLong
    If Index = 0 Then SupportNameSeekToWord = 122545808696691&&: Exit Function
End Function

' SupportNameSeekPosition: seekposition
Private Function SupportNameSeekPositionWord(ByVal Index As Long) As LongLong
    If Index = 0 Then SupportNameSeekPositionWord = 32492150950552947&&: Exit Function
    If Index = 1 Then SupportNameSeekPositionWord = 474315584617&&: Exit Function
End Function

' SupportNameVariantOperators: variantoperators
Private Function SupportNameVariantOperatorsWord(ByVal Index As Long) As LongLong
    If Index = 0 Then SupportNameVariantOperatorsWord = 32772461958422902&&: Exit Function
    If Index = 1 Then SupportNameVariantOperatorsWord = 31371684294783087&&: Exit Function
    If Index = 2 Then SupportNameVariantOperatorsWord = 29554&&: Exit Function
End Function

' SupportNameBinary: binary
Private Function SupportNameBinaryWord(ByVal Index As Long) As LongLong
    If Index = 0 Then SupportNameBinaryWord = 133532167858530&&: Exit Function
End Function

' SupportNameUnary: unary
Private Function SupportNameUnaryWord(ByVal Index As Long) As LongLong
    If Index = 0 Then SupportNameUnaryWord = 521610030709&&: Exit Function
End Function

' PrimitiveRoleArrayLength: array.length
Private Function PrimitiveRoleArrayLengthWord(ByVal Index As Long) As LongLong
    If Index = 0 Then PrimitiveRoleArrayLengthWord = 30450396345561697&&: Exit Function
    If Index = 1 Then PrimitiveRoleArrayLengthWord = 448629534309&&: Exit Function
End Function

' PrimitiveRoleMemoryCopyBytes: memory.copybytes
Private Function PrimitiveRoleMemoryCopyBytesWord(ByVal Index As Long) As LongLong
    If Index = 0 Then PrimitiveRoleMemoryCopyBytesWord = 13081381331363181&&: Exit Function
    If Index = 1 Then PrimitiveRoleMemoryCopyBytesWord = 32784561149603683&&: Exit Function
    If Index = 2 Then PrimitiveRoleMemoryCopyBytesWord = 29541&&: Exit Function
End Function

' PrimitiveRoleArrayTryResize: array.tryresize
Private Function PrimitiveRoleArrayTryResizeWord(ByVal Index As Long) As LongLong
    If Index = 0 Then PrimitiveRoleArrayTryResizeWord = 32702196159246945&&: Exit Function
    If Index = 1 Then PrimitiveRoleArrayTryResizeWord = 34455891502856562&&: Exit Function
    If Index = 2 Then PrimitiveRoleArrayTryResizeWord = 101&&: Exit Function
End Function

' PrimitiveRoleArrayTryCopy: array.trycopy
Private Function PrimitiveRoleArrayTryCopyWord(ByVal Index As Long) As LongLong
    If Index = 0 Then PrimitiveRoleArrayTryCopyWord = 32702196159246945&&: Exit Function
    If Index = 1 Then PrimitiveRoleArrayTryCopyWord = 133523812088178&&: Exit Function
End Function

' PrimitiveRoleFileTryOpen: file.tryopen
Private Function PrimitiveRoleFileTryOpenWord(ByVal Index As Long) As LongLong
    If Index = 0 Then PrimitiveRoleFileTryOpenWord = 32215889963936102&&: Exit Function
    If Index = 1 Then PrimitiveRoleFileTryOpenWord = 474148269945&&: Exit Function
End Function

' PrimitiveRoleFileTryCreateNew: file.trycreatenew
Private Function PrimitiveRoleFileTryCreateNewWord(ByVal Index As Long) As LongLong
    If Index = 0 Then PrimitiveRoleFileTryCreateNewWord = 32215889963936102&&: Exit Function
    If Index = 1 Then PrimitiveRoleFileTryCreateNewWord = 28556934310421369&&: Exit Function
    If Index = 2 Then PrimitiveRoleFileTryCreateNewWord = 7824750&&: Exit Function
End Function

' PrimitiveRoleFileTryRead: file.tryread
Private Function PrimitiveRoleFileTryReadWord(ByVal Index As Long) As LongLong
    If Index = 0 Then PrimitiveRoleFileTryReadWord = 32215889963936102&&: Exit Function
    If Index = 1 Then PrimitiveRoleFileTryReadWord = 431130767993&&: Exit Function
End Function

' PrimitiveRoleFileTryWrite: file.trywrite
Private Function PrimitiveRoleFileTryWriteWord(ByVal Index As Long) As LongLong
    If Index = 0 Then PrimitiveRoleFileTryWriteWord = 32215889963936102&&: Exit Function
    If Index = 1 Then PrimitiveRoleFileTryWriteWord = 111550659721081&&: Exit Function
End Function

' PrimitiveRoleFileTryClose: file.tryclose
Private Function PrimitiveRoleFileTryCloseWord(ByVal Index As Long) As LongLong
    If Index = 0 Then PrimitiveRoleFileTryCloseWord = 32215889963936102&&: Exit Function
    If Index = 1 Then PrimitiveRoleFileTryCloseWord = 111546465018745&&: Exit Function
End Function

' PrimitiveRoleFileTryFlush: file.tryflush
Private Function PrimitiveRoleFileTryFlushWord(ByVal Index As Long) As LongLong
    If Index = 0 Then PrimitiveRoleFileTryFlushWord = 32215889963936102&&: Exit Function
    If Index = 1 Then PrimitiveRoleFileTryFlushWord = 114845100566137&&: Exit Function
End Function

' PrimitiveRoleErrorSet: error.set
Private Function PrimitiveRoleErrorSetWord(ByVal Index As Long) As LongLong
    If Index = 0 Then PrimitiveRoleErrorSetWord = 32420691352646245&&: Exit Function
    If Index = 1 Then PrimitiveRoleErrorSetWord = 29797&&: Exit Function
End Function

' PrimitiveRoleSystemReadCommandLine: system.tryreadcommandline
Private Function PrimitiveRoleSystemReadCommandLineWord(ByVal Index As Long) As LongLong
    If Index = 0 Then PrimitiveRoleSystemReadCommandLineWord = 13068131441539443&&: Exit Function
    If Index = 1 Then PrimitiveRoleSystemReadCommandLineWord = 28254586011218548&&: Exit Function
    If Index = 2 Then PrimitiveRoleSystemReadCommandLineWord = 28268862397837155&&: Exit Function
    If Index = 3 Then PrimitiveRoleSystemReadCommandLineWord = 1701734764&&: Exit Function
End Function

' PrimitiveRoleSystemWriteStandard: system.trywritestandard
Private Function PrimitiveRoleSystemWriteStandardWord(ByVal Index As Long) As LongLong
    If Index = 0 Then PrimitiveRoleSystemWriteStandardWord = 13068131441539443&&: Exit Function
    If Index = 1 Then PrimitiveRoleSystemWriteStandardWord = 32767037650072180&&: Exit Function
    If Index = 2 Then PrimitiveRoleSystemWriteStandardWord = 27413497985135461&&: Exit Function
    If Index = 3 Then PrimitiveRoleSystemWriteStandardWord = 25714&&: Exit Function
End Function

' PrimitiveRoleFileFinalPath: file.tryfinalpath
Private Function PrimitiveRoleFileFinalPathWord(ByVal Index As Long) As LongLong
    If Index = 0 Then PrimitiveRoleFileFinalPathWord = 32215889963936102&&: Exit Function
    If Index = 1 Then PrimitiveRoleFileFinalPathWord = 31644363111622265&&: Exit Function
    If Index = 2 Then PrimitiveRoleFileFinalPathWord = 6845537&&: Exit Function
End Function

' PrimitiveRolePathFullPath: path.tryfullpath
Private Function PrimitiveRolePathFullPathWord(ByVal Index As Long) As LongLong
    If Index = 0 Then PrimitiveRolePathFullPathWord = 32215890014790000&&: Exit Function
    If Index = 1 Then PrimitiveRolePathFullPathWord = 27426683719345785&&: Exit Function
    If Index = 2 Then PrimitiveRolePathFullPathWord = 26740&&: Exit Function
End Function

' PrimitiveRolePathCompareOrdinal: path.trycompareordinal
Private Function PrimitiveRolePathCompareOrdinalWord(ByVal Index As Long) As LongLong
    If Index = 0 Then PrimitiveRolePathCompareOrdinalWord = 32215890014790000&&: Exit Function
    If Index = 1 Then PrimitiveRolePathCompareOrdinalWord = 32195282845262713&&: Exit Function
    If Index = 2 Then PrimitiveRolePathCompareOrdinalWord = 27424471676776293&&: Exit Function
    If Index = 3 Then PrimitiveRolePathCompareOrdinalWord = 108&&: Exit Function
End Function

' PrimitiveRoleProcessStart: process.trystart
Private Function PrimitiveRoleProcessStartWord(ByVal Index As Long) As LongLong
    If Index = 0 Then PrimitiveRoleProcessStartWord = 32496501618864752&&: Exit Function
    If Index = 1 Then PrimitiveRoleProcessStartWord = 27431112048538670&&: Exit Function
    If Index = 2 Then PrimitiveRoleProcessStartWord = 29810&&: Exit Function
End Function

' PrimitiveRoleProcessWait: process.trywait
Private Function PrimitiveRoleProcessWaitWord(ByVal Index As Long) As LongLong
    If Index = 0 Then PrimitiveRoleProcessWaitWord = 32496501618864752&&: Exit Function
    If Index = 1 Then PrimitiveRoleProcessWaitWord = 29662038321165358&&: Exit Function
    If Index = 2 Then PrimitiveRoleProcessWaitWord = 116&&: Exit Function
End Function

' PrimitiveRoleProcessTerminate: process.tryterminate
Private Function PrimitiveRoleProcessTerminateWord(ByVal Index As Long) As LongLong
    If Index = 0 Then PrimitiveRoleProcessTerminateWord = 32496501618864752&&: Exit Function
    If Index = 1 Then PrimitiveRoleProcessTerminateWord = 32199698273170478&&: Exit Function
    If Index = 2 Then PrimitiveRoleProcessTerminateWord = 111550525237613&&: Exit Function
End Function

' PrimitiveRoleProcessClose: process.tryclose
Private Function PrimitiveRoleProcessCloseWord(ByVal Index As Long) As LongLong
    If Index = 0 Then PrimitiveRoleProcessCloseWord = 32496501618864752&&: Exit Function
    If Index = 1 Then PrimitiveRoleProcessCloseWord = 31362896909988910&&: Exit Function
    If Index = 2 Then PrimitiveRoleProcessCloseWord = 25971&&: Exit Function
End Function

' PrimitiveRoleFileOpenDirectory: file.tryopendirectory
Private Function PrimitiveRoleFileOpenDirectoryWord(ByVal Index As Long) As LongLong
    If Index = 0 Then PrimitiveRoleFileOpenDirectoryWord = 32215889963936102&&: Exit Function
    If Index = 1 Then PrimitiveRoleFileOpenDirectoryWord = 29665297865666425&&: Exit Function
    If Index = 2 Then PrimitiveRoleFileOpenDirectoryWord = 34184295201596786&&: Exit Function
End Function

' PrimitiveRoleFileIdentity: file.tryidentity
Private Function PrimitiveRoleFileIdentityWord(ByVal Index As Long) As LongLong
    If Index = 0 Then PrimitiveRoleFileIdentityWord = 32215889963936102&&: Exit Function
    If Index = 1 Then PrimitiveRoleFileIdentityWord = 29682890050922873&&: Exit Function
    If Index = 2 Then PrimitiveRoleFileIdentityWord = 31092&&: Exit Function
End Function

' PrimitiveRoleFileLength: file.trylength
Private Function PrimitiveRoleFileLengthWord(ByVal Index As Long) As LongLong
    If Index = 0 Then PrimitiveRoleFileLengthWord = 32215889963936102&&: Exit Function
    If Index = 1 Then PrimitiveRoleFileLengthWord = 29401385160502393&&: Exit Function
End Function

' PrimitiveRoleFileExchangeNumber: file.tryexchangenumber
Private Function PrimitiveRoleFileExchangeNumberWord(ByVal Index As Long) As LongLong
    If Index = 0 Then PrimitiveRoleFileExchangeNumberWord = 32215889963936102&&: Exit Function
    If Index = 1 Then PrimitiveRoleFileExchangeNumberWord = 31069348411499897&&: Exit Function
    If Index = 2 Then PrimitiveRoleFileExchangeNumberWord = 28537194908902759&&: Exit Function
    If Index = 3 Then PrimitiveRoleFileExchangeNumberWord = 114&&: Exit Function
End Function

' PrimitiveRoleFileMove: file.trymove
Private Function PrimitiveRoleFileMoveWord(ByVal Index As Long) As LongLong
    If Index = 0 Then PrimitiveRoleFileMoveWord = 32215889963936102&&: Exit Function
    If Index = 1 Then PrimitiveRoleFileMoveWord = 435778710905&&: Exit Function
End Function

' PrimitiveRoleFileExchangeNumberState: file.tryexchangenumberstate
Private Function PrimitiveRoleFileExchangeNumberStateWord(ByVal Index As Long) As LongLong
    If Index = 0 Then PrimitiveRoleFileExchangeNumberStateWord = 32215889963936102&&: Exit Function
    If Index = 1 Then PrimitiveRoleFileExchangeNumberStateWord = 31069348411499897&&: Exit Function
    If Index = 2 Then PrimitiveRoleFileExchangeNumberStateWord = 28537194908902759&&: Exit Function
    If Index = 3 Then PrimitiveRoleFileExchangeNumberStateWord = 111550525633394&&: Exit Function
End Function

' PrimitiveRoleFileOpenForWriting: file.tryopenforwriting
Private Function PrimitiveRoleFileOpenForWritingWord(ByVal Index As Long) As LongLong
    If Index = 0 Then PrimitiveRoleFileOpenForWritingWord = 32215889963936102&&: Exit Function
    If Index = 1 Then PrimitiveRoleFileOpenForWritingWord = 31356346749185913&&: Exit Function
    If Index = 2 Then PrimitiveRoleFileOpenForWritingWord = 31078196144404338&&: Exit Function
    If Index = 3 Then PrimitiveRoleFileOpenForWritingWord = 103&&: Exit Function
End Function

' PrimitiveRoleSystemLocaleSign: system.trylocalesign
Private Function PrimitiveRoleSystemLocaleSignWord(ByVal Index As Long) As LongLong
    If Index = 0 Then PrimitiveRoleSystemLocaleSignWord = 13068131441539443&&: Exit Function
    If Index = 1 Then PrimitiveRoleSystemLocaleSignWord = 27412402953351796&&: Exit Function
    If Index = 2 Then PrimitiveRoleSystemLocaleSignWord = 121390429857132&&: Exit Function
End Function

' PrimitiveRoleFloatToBits: float.trytobits
Private Function PrimitiveRoleFloatToBitsWord(ByVal Index As Long) As LongLong
    If Index = 0 Then PrimitiveRoleFloatToBitsWord = 32702174684212326&&: Exit Function
    If Index = 1 Then PrimitiveRoleFloatToBitsWord = 32766968796051826&&: Exit Function
    If Index = 2 Then PrimitiveRoleFloatToBitsWord = 115&&: Exit Function
End Function

' PrimitiveRoleFloatFromBits: float.tryfrombits
Private Function PrimitiveRoleFloatFromBitsWord(ByVal Index As Long) As LongLong
    If Index = 0 Then PrimitiveRoleFloatFromBitsWord = 32702174684212326&&: Exit Function
    If Index = 1 Then PrimitiveRoleFloatFromBitsWord = 27704873145760114&&: Exit Function
    If Index = 2 Then PrimitiveRoleFloatFromBitsWord = 7566441&&: Exit Function
End Function

' PrimitiveRoleSystemExecutablePath: system.tryexecutablepath
Private Function PrimitiveRoleSystemExecutablePathWord(ByVal Index As Long) As LongLong
    If Index = 0 Then PrimitiveRoleSystemExecutablePathWord = 13068131441539443&&: Exit Function
    If Index = 1 Then PrimitiveRoleSystemExecutablePathWord = 27977590467293812&&: Exit Function
    If Index = 2 Then PrimitiveRoleSystemExecutablePathWord = 31636713573020789&&: Exit Function
    If Index = 3 Then PrimitiveRoleSystemExecutablePathWord = 6845537&&: Exit Function
End Function

' PrimitiveRoleSystemMonotonicMilliseconds: system.trymonotonicmilliseconds
Private Function PrimitiveRoleSystemMonotonicMillisecondsWord(ByVal Index As Long) As LongLong
    If Index = 0 Then PrimitiveRoleSystemMonotonicMillisecondsWord = 13068131441539443&&: Exit Function
    If Index = 1 Then PrimitiveRoleSystemMonotonicMillisecondsWord = 31365147271983732&&: Exit Function
    If Index = 2 Then PrimitiveRoleSystemMonotonicMillisecondsWord = 29675146292653940&&: Exit Function
    If Index = 3 Then PrimitiveRoleSystemMonotonicMillisecondsWord = 31353009794018412&&: Exit Function
    If Index = 4 Then PrimitiveRoleSystemMonotonicMillisecondsWord = 7562350&&: Exit Function
End Function

' PrimitiveRoleDirectoryCreate: directory.trycreate
Private Function PrimitiveRoleDirectoryCreateWord(ByVal Index As Long) As LongLong
    If Index = 0 Then PrimitiveRoleDirectoryCreateWord = 31371692667464036&&: Exit Function
    If Index = 1 Then PrimitiveRoleDirectoryCreateWord = 27999555176790386&&: Exit Function
    If Index = 2 Then PrimitiveRoleDirectoryCreateWord = 435744236914&&: Exit Function
End Function

' PrimitiveRoleDirectoryRemove: directory.tryremove
Private Function PrimitiveRoleDirectoryRemoveWord(ByVal Index As Long) As LongLong
    If Index = 0 Then PrimitiveRoleDirectoryRemoveWord = 31371692667464036&&: Exit Function
    If Index = 1 Then PrimitiveRoleDirectoryRemoveWord = 32221679827450226&&: Exit Function
    If Index = 2 Then PrimitiveRoleDirectoryRemoveWord = 435778710885&&: Exit Function
End Function

' PrimitiveRoleFileDelete: file.trydelete
Private Function PrimitiveRoleFileDeleteWord(ByVal Index As Long) As LongLong
    If Index = 0 Then PrimitiveRoleFileDeleteWord = 32215889963936102&&: Exit Function
    If Index = 1 Then PrimitiveRoleFileDeleteWord = 28556951606879353&&: Exit Function
End Function

' PrimitiveRoleFileReplace: file.tryreplace
Private Function PrimitiveRoleFileReplaceWord(ByVal Index As Long) As LongLong
    If Index = 0 Then PrimitiveRoleFileReplaceWord = 32215889963936102&&: Exit Function
    If Index = 1 Then PrimitiveRoleFileReplaceWord = 27973141064413817&&: Exit Function
    If Index = 2 Then PrimitiveRoleFileReplaceWord = 101&&: Exit Function
End Function

' PrimitiveRolePathKind: path.trykind
Private Function PrimitiveRolePathKindWord(ByVal Index As Long) As LongLong
    If Index = 0 Then PrimitiveRolePathKindWord = 32215890014790000&&: Exit Function
    If Index = 1 Then PrimitiveRolePathKindWord = 431349132153&&: Exit Function
End Function

' PrimitiveRoleThreadCurrentId: thread.currentid
Private Function PrimitiveRoleThreadCurrentIdWord(ByVal Index As Long) As LongLong
    If Index = 0 Then PrimitiveRoleThreadCurrentIdWord = 13058218405292148&&: Exit Function
    If Index = 1 Then PrimitiveRoleThreadCurrentIdWord = 32772479289292131&&: Exit Function
    If Index = 2 Then PrimitiveRoleThreadCurrentIdWord = 25705&&: Exit Function
End Function

' PrimitiveRoleThreadIsAlive: thread.isalive
Private Function PrimitiveRoleThreadIsAliveWord(ByVal Index As Long) As LongLong
    If Index = 0 Then PrimitiveRoleThreadIsAliveWord = 13058218405292148&&: Exit Function
    If Index = 1 Then PrimitiveRoleThreadIsAliveWord = 28559167809745769&&: Exit Function
End Function

' PrimitiveRoleThreadWait: thread.wait
Private Function PrimitiveRoleThreadWaitWord(ByVal Index As Long) As LongLong
    If Index = 0 Then PrimitiveRoleThreadWaitWord = 13058218405292148&&: Exit Function
    If Index = 1 Then PrimitiveRoleThreadWaitWord = 1953063287&&: Exit Function
End Function

' PrimitiveRoleThreadRequestStop: thread.requeststop
Private Function PrimitiveRoleThreadRequestStopWord(ByVal Index As Long) As LongLong
    If Index = 0 Then PrimitiveRoleThreadRequestStopWord = 13058218405292148&&: Exit Function
    If Index = 1 Then PrimitiveRoleThreadRequestStopWord = 32777976897693042&&: Exit Function
    If Index = 2 Then PrimitiveRoleThreadRequestStopWord = 1886352499&&: Exit Function
End Function

' PrimitiveRoleThreadStopRequested: thread.stoprequested
Private Function PrimitiveRoleThreadStopRequestedWord(ByVal Index As Long) As LongLong
    If Index = 0 Then PrimitiveRoleThreadStopRequestedWord = 13058218405292148&&: Exit Function
    If Index = 1 Then PrimitiveRoleThreadStopRequestedWord = 31918214555333747&&: Exit Function
    If Index = 2 Then PrimitiveRoleThreadStopRequestedWord = 110386908194165&&: Exit Function
End Function

' PrimitiveRoleThreadYield: thread.yield
Private Function PrimitiveRoleThreadYieldWord(ByVal Index As Long) As LongLong
    If Index = 0 Then PrimitiveRoleThreadYieldWord = 13058218405292148&&: Exit Function
    If Index = 1 Then PrimitiveRoleThreadYieldWord = 431315315065&&: Exit Function
End Function

' PrimitiveRoleArrayMove: array.move
Private Function PrimitiveRoleArrayMoveWord(ByVal Index As Long) As LongLong
    If Index = 0 Then PrimitiveRoleArrayMoveWord = 30731871322272353&&: Exit Function
    If Index = 1 Then PrimitiveRoleArrayMoveWord = 6649455&&: Exit Function
End Function

' PrimitiveRoleManagedBeginCollection: managed.begincollection
Private Function PrimitiveRoleManagedBeginCollectionWord(ByVal Index As Long) As LongLong
    If Index = 0 Then PrimitiveRoleManagedBeginCollectionWord = 28258992361726317&&: Exit Function
    If Index = 1 Then PrimitiveRoleManagedBeginCollectionWord = 27987421679673902&&: Exit Function
    If Index = 2 Then PrimitiveRoleManagedBeginCollectionWord = 29682842806807663&&: Exit Function
    If Index = 3 Then PrimitiveRoleManagedBeginCollectionWord = 28271&&: Exit Function
End Function

' PrimitiveRoleManagedEndCollection: managed.endcollection
Private Function PrimitiveRoleManagedEndCollectionWord(ByVal Index As Long) As LongLong
    If Index = 0 Then PrimitiveRoleManagedEndCollectionWord = 28258992361726317&&: Exit Function
    If Index = 1 Then PrimitiveRoleManagedEndCollectionWord = 30521770162152750&&: Exit Function
    If Index = 2 Then PrimitiveRoleManagedEndCollectionWord = 31084746153092460&&: Exit Function
End Function

' PrimitiveRoleManagedSnapshotCounts: managed.snapshotcounts
Private Function PrimitiveRoleManagedSnapshotCountsWord(ByVal Index As Long) As LongLong
    If Index = 0 Then PrimitiveRoleManagedSnapshotCountsWord = 28258992361726317&&: Exit Function
    If Index = 1 Then PrimitiveRoleManagedSnapshotCountsWord = 29400324086068014&&: Exit Function
    If Index = 2 Then PrimitiveRoleManagedSnapshotCountsWord = 32772547957453935&&: Exit Function
    If Index = 3 Then PrimitiveRoleManagedSnapshotCountsWord = 115&&: Exit Function
End Function

' PrimitiveRoleManagedAllocationAt: managed.allocationat
Private Function PrimitiveRoleManagedAllocationAtWord(ByVal Index As Long) As LongLong
    If Index = 0 Then PrimitiveRoleManagedAllocationAtWord = 28258992361726317&&: Exit Function
    If Index = 1 Then PrimitiveRoleManagedAllocationAtWord = 27412402952495406&&: Exit Function
    If Index = 2 Then PrimitiveRoleManagedAllocationAtWord = 127961813444980&&: Exit Function
End Function

' PrimitiveRoleManagedRootAt: managed.rootat
Private Function PrimitiveRoleManagedRootAtWord(ByVal Index As Long) As LongLong
    If Index = 0 Then PrimitiveRoleManagedRootAtWord = 28258992361726317&&: Exit Function
    If Index = 1 Then PrimitiveRoleManagedRootAtWord = 32758250012111406&&: Exit Function
End Function

' PrimitiveRoleManagedMark: managed.mark
Private Function PrimitiveRoleManagedMarkWord(ByVal Index As Long) As LongLong
    If Index = 0 Then PrimitiveRoleManagedMarkWord = 28258992361726317&&: Exit Function
    If Index = 1 Then PrimitiveRoleManagedMarkWord = 461480488238&&: Exit Function
End Function

' PrimitiveRoleManagedMarked: managed.marked
Private Function PrimitiveRoleManagedMarkedWord(ByVal Index As Long) As LongLong
    If Index = 0 Then PrimitiveRoleManagedMarkedWord = 28258992361726317&&: Exit Function
    If Index = 1 Then PrimitiveRoleManagedMarkedWord = 28259009825959214&&: Exit Function
End Function

' PrimitiveRoleManagedEdgeCount: managed.edgecount
Private Function PrimitiveRoleManagedEdgeCountWord(ByVal Index As Long) As LongLong
    If Index = 0 Then PrimitiveRoleManagedEdgeCountWord = 28258992361726317&&: Exit Function
    If Index = 1 Then PrimitiveRoleManagedEdgeCountWord = 31353009592362286&&: Exit Function
    If Index = 2 Then PrimitiveRoleManagedEdgeCountWord = 7630453&&: Exit Function
End Function

' PrimitiveRoleManagedEdgeAt: managed.edgeat
Private Function PrimitiveRoleManagedEdgeAtWord(ByVal Index As Long) As LongLong
    If Index = 0 Then PrimitiveRoleManagedEdgeAtWord = 28258992361726317&&: Exit Function
    If Index = 1 Then PrimitiveRoleManagedEdgeAtWord = 32758185452660014&&: Exit Function
End Function

' PrimitiveRoleManagedSealCollection: managed.sealcollection
Private Function PrimitiveRoleManagedSealCollectionWord(ByVal Index As Long) As LongLong
    If Index = 0 Then PrimitiveRoleManagedSealCollectionWord = 28258992361726317&&: Exit Function
    If Index = 1 Then PrimitiveRoleManagedSealCollectionWord = 31353039556539182&&: Exit Function
    If Index = 2 Then PrimitiveRoleManagedSealCollectionWord = 31359671019596908&&: Exit Function
    If Index = 3 Then PrimitiveRoleManagedSealCollectionWord = 110&&: Exit Function
End Function

' PrimitiveRoleManagedReclaim: managed.reclaim
Private Function PrimitiveRoleManagedReclaimWord(ByVal Index As Long) As LongLong
    If Index = 0 Then PrimitiveRoleManagedReclaimWord = 28258992361726317&&: Exit Function
    If Index = 1 Then PrimitiveRoleManagedReclaimWord = 29661990706573870&&: Exit Function
    If Index = 2 Then PrimitiveRoleManagedReclaimWord = 109&&: Exit Function
End Function

' PrimitiveRoleTextByteLength: text.bytelength
Private Function PrimitiveRoleTextByteLengthWord(ByVal Index As Long) As LongLong
    If Index = 0 Then PrimitiveRoleTextByteLengthWord = 34166423844054388&&: Exit Function
    If Index = 1 Then PrimitiveRoleTextByteLengthWord = 32764821144102260&&: Exit Function
    If Index = 2 Then PrimitiveRoleTextByteLengthWord = 104&&: Exit Function
End Function

' PrimitiveRoleTextScalarLength: text.scalarlength
Private Function PrimitiveRoleTextScalarLengthWord(ByVal Index As Long) As LongLong
    If Index = 0 Then PrimitiveRoleTextScalarLengthWord = 27992666054092148&&: Exit Function
    If Index = 1 Then PrimitiveRoleTextScalarLengthWord = 31073763888032865&&: Exit Function
    If Index = 2 Then PrimitiveRoleTextScalarLengthWord = 6845543&&: Exit Function
End Function

' PrimitiveRoleTextReadByte: text.readbyte
Private Function PrimitiveRoleTextReadByteWord(ByVal Index As Long) As LongLong
    If Index = 0 Then PrimitiveRoleTextReadByteWord = 28554516495885684&&: Exit Function
    If Index = 1 Then PrimitiveRoleTextReadByteWord = 111550927103073&&: Exit Function
End Function

' PrimitiveRoleTextCreate: text.create
Private Function PrimitiveRoleTextCreateWord(ByVal Index As Long) As LongLong
    If Index = 0 Then PrimitiveRoleTextCreateWord = 32197198518707572&&: Exit Function
    If Index = 1 Then PrimitiveRoleTextCreateWord = 1702125925&&: Exit Function
End Function

' PrimitiveRoleTextWriteByte: text.writebyte
Private Function PrimitiveRoleTextWriteByteWord(ByVal Index As Long) As LongLong
    If Index = 0 Then PrimitiveRoleTextWriteByteWord = 32219188751263092&&: Exit Function
    If Index = 1 Then PrimitiveRoleTextWriteByteWord = 28557037338457193&&: Exit Function
End Function

' PrimitiveRoleTextPublish: text.publish
Private Function PrimitiveRoleTextPublishWord(ByVal Index As Long) As LongLong
    If Index = 0 Then PrimitiveRoleTextPublishWord = 33055917100000628&&: Exit Function
    If Index = 1 Then PrimitiveRoleTextPublishWord = 448612887650&&: Exit Function
End Function

' PrimitiveRoleTextAbandon: text.abandon
Private Function PrimitiveRoleTextAbandonWord(ByVal Index As Long) As LongLong
    If Index = 0 Then PrimitiveRoleTextAbandonWord = 27691399868081524&&: Exit Function
    If Index = 1 Then PrimitiveRoleTextAbandonWord = 474315255393&&: Exit Function
End Function

' PrimitiveRoleMemoryCollect: memory.collect
Private Function PrimitiveRoleMemoryCollectWord(ByVal Index As Long) As LongLong
    If Index = 0 Then PrimitiveRoleMemoryCollectWord = 13081381331363181&&: Exit Function
    If Index = 1 Then PrimitiveRoleMemoryCollectWord = 32760384560328547&&: Exit Function
End Function

' PrimitiveRoleManagedWorkspace: managed.workspace
Private Function PrimitiveRoleManagedWorkspaceWord(ByVal Index As Long) As LongLong
    If Index = 0 Then PrimitiveRoleManagedWorkspaceWord = 28258992361726317&&: Exit Function
    If Index = 1 Then PrimitiveRoleManagedWorkspaceWord = 31652102710196014&&: Exit Function
    If Index = 2 Then PrimitiveRoleManagedWorkspaceWord = 6644577&&: Exit Function
End Function

' PrimitiveRoleVariantTag: variant.tag
Private Function PrimitiveRoleVariantTagWord(ByVal Index As Long) As LongLong
    If Index = 0 Then PrimitiveRoleVariantTagWord = 32772461958422902&&: Exit Function
    If Index = 1 Then PrimitiveRoleVariantTagWord = 1734439982&&: Exit Function
End Function

' PrimitiveRoleObjectMonitorTryEnter: object.monitortryenter
Private Function PrimitiveRoleObjectMonitorTryEnterWord(ByVal Index As Long) As LongLong
    If Index = 0 Then PrimitiveRoleObjectMonitorTryEnterWord = 13075819180745327&&: Exit Function
    If Index = 1 Then PrimitiveRoleObjectMonitorTryEnterWord = 32210693120749421&&: Exit Function
    If Index = 2 Then PrimitiveRoleObjectMonitorTryEnterWord = 28556990145458804&&: Exit Function
    If Index = 3 Then PrimitiveRoleObjectMonitorTryEnterWord = 114&&: Exit Function
End Function

' PrimitiveRoleObjectMonitorLeave: object.monitorleave
Private Function PrimitiveRoleObjectMonitorLeaveWord(ByVal Index As Long) As LongLong
    If Index = 0 Then PrimitiveRoleObjectMonitorLeaveWord = 13075819180745327&&: Exit Function
    If Index = 1 Then PrimitiveRoleObjectMonitorLeaveWord = 32210693120749421&&: Exit Function
    If Index = 2 Then PrimitiveRoleObjectMonitorLeaveWord = 435777791340&&: Exit Function
End Function

' PrimitiveRoleObjectMonitorYield: object.monitoryield
Private Function PrimitiveRoleObjectMonitorYieldWord(ByVal Index As Long) As LongLong
    If Index = 0 Then PrimitiveRoleObjectMonitorYieldWord = 13075819180745327&&: Exit Function
    If Index = 1 Then PrimitiveRoleObjectMonitorYieldWord = 32210693120749421&&: Exit Function
    If Index = 2 Then PrimitiveRoleObjectMonitorYieldWord = 431315315065&&: Exit Function
End Function

' PrimitiveRoleLeaseAcquire: lease.tryacquire
Private Function PrimitiveRoleLeaseAcquireWord(ByVal Index As Long) As LongLong
    If Index = 0 Then PrimitiveRoleLeaseAcquireWord = 32702110560773484&&: Exit Function
    If Index = 1 Then PrimitiveRoleLeaseAcquireWord = 29684002413705586&&: Exit Function
    If Index = 2 Then PrimitiveRoleLeaseAcquireWord = 25970&&: Exit Function
End Function

' PrimitiveRoleLeaseClose: lease.tryclose
Private Function PrimitiveRoleLeaseCloseWord(ByVal Index As Long) As LongLong
    If Index = 0 Then PrimitiveRoleLeaseCloseWord = 32702110560773484&&: Exit Function
    If Index = 1 Then PrimitiveRoleLeaseCloseWord = 28555895044798834&&: Exit Function
End Function

' PrimitiveRoleTextCandidateInfo: text.candidateinfo
Private Function PrimitiveRoleTextCandidateInfoWord(ByVal Index As Long) As LongLong
    If Index = 0 Then PrimitiveRoleTextCandidateInfoWord = 27412123914626420&&: Exit Function
    If Index = 1 Then PrimitiveRoleTextCandidateInfoWord = 28556934293054574&&: Exit Function
    If Index = 2 Then PrimitiveRoleTextCandidateInfoWord = 1868983913&&: Exit Function
End Function

' PrimitiveRoleTextReadCandidateByte: text.readcandidatebyte
Private Function PrimitiveRoleTextReadCandidateByteWord(ByVal Index As Long) As LongLong
    If Index = 0 Then PrimitiveRoleTextReadCandidateByteWord = 28554516495885684&&: Exit Function
    If Index = 1 Then PrimitiveRoleTextReadCandidateByteWord = 29665297797702753&&: Exit Function
    If Index = 2 Then PrimitiveRoleTextReadCandidateByteWord = 32784560814317924&&: Exit Function
    If Index = 3 Then PrimitiveRoleTextReadCandidateByteWord = 101&&: Exit Function
End Function

' PrimitiveRoleTextCommit: text.commit
Private Function PrimitiveRoleTextCommitWord(ByVal Index As Long) As LongLong
    If Index = 0 Then PrimitiveRoleTextCommitWord = 31352773588575604&&: Exit Function
    If Index = 1 Then PrimitiveRoleTextCommitWord = 1953066349&&: Exit Function
End Function

' Returns the byte length of one text, or zero for an unknown identity.
Public Function Length(ByVal Id As Long) As Long
    If Id < 1 Or Id > TextCount Then Exit Function
    If Id <= SupportNamePrintNothing Then
        If Id <= StageLeafEmissionSuffix Then
            If Id <= AssetPathImportDefinition Then
                If Id <= MessageCancelledError Then
                    If Id <= MessageBackendError Then
                        If Id <= MessageAssetError Then
                            If Id = MessageUsageError Then Length = 115: Exit Function
                            If Id = MessageLoadError Then Length = 51: Exit Function
                            If Id = MessageAssetError Then Length = 64: Exit Function
                        Else
                            If Id = MessageOutputError Then Length = 55: Exit Function
                            If Id = MessageCompileError Then Length = 41: Exit Function
                            If Id = MessageBackendError Then Length = 55: Exit Function
                        End If
                    Else
                        If Id <= MessageInternalError Then
                            If Id = MessagePublicationError Then Length = 50: Exit Function
                            If Id = MessageCleanupError Then Length = 49: Exit Function
                            If Id = MessageInternalError Then Length = 40: Exit Function
                        Else
                            If Id = MessageCleanupWarning Then Length = 60: Exit Function
                            If Id = MessageDebugInformationWarning Then Length = 55: Exit Function
                            If Id = MessageCancelledError Then Length = 37: Exit Function
                        End If
                    End If
                Else
                    If Id <= MessageClangLabel Then
                        If Id <= MessageEmitSucceeded Then
                            If Id = MessageDetails Then Length = 24: Exit Function
                            If Id = MessageOutputConflict Then Length = 101: Exit Function
                            If Id = MessageEmitSucceeded Then Length = 9: Exit Function
                        Else
                            If Id = MessageBuildSucceeded Then Length = 10: Exit Function
                            If Id = MessageImportToolLabel Then Length = 14: Exit Function
                            If Id = MessageClangLabel Then Length = 7: Exit Function
                        End If
                    Else
                        If Id <= AssetPathTemplates Then
                            If Id = MessageTruncated Then Length = 24: Exit Function
                            If Id = MessageUnavailable Then Length = 24: Exit Function
                            If Id = AssetPathTemplates Then Length = 18: Exit Function
                        Else
                            If Id = AssetPathRuntime Then Length = 23: Exit Function
                            If Id = AssetPathImportDefinition Then Length = 17: Exit Function
                        End If
                    End If
                End If
            Else
                If Id <= ToolArgumentMachineSwitch Then
                    If Id <= ToolArgumentNoStandardLibrary Then
                        If Id <= ToolPathDefaultClang Then
                            If Id = AssetPathManagedSupport Then Length = 19: Exit Function
                            If Id = AssetPathLibrary Then Length = 19: Exit Function
                            If Id = ToolPathDefaultClang Then Length = 35: Exit Function
                        Else
                            If Id = ToolArgumentTarget Then Length = 31: Exit Function
                            If Id = ToolArgumentLinker Then Length = 12: Exit Function
                            If Id = ToolArgumentNoStandardLibrary Then Length = 9: Exit Function
                        End If
                    Else
                        If Id <= ToolArgumentNativeLanguage Then
                            If Id = ToolArgumentLanguageSwitch Then Length = 2: Exit Function
                            If Id = ToolArgumentIRLanguage Then Length = 2: Exit Function
                            If Id = ToolArgumentNativeLanguage Then Length = 4: Exit Function
                        Else
                            If Id = ToolArgumentOutputSwitch Then Length = 2: Exit Function
                            If Id = ToolArgumentExecutableOptions Then Length = 49: Exit Function
                            If Id = ToolArgumentMachineSwitch Then Length = 2: Exit Function
                        End If
                    End If
                Else
                    If Id <= StageLeafImportDefinition Then
                        If Id <= ToolArgumentLibrarySwitch Then
                            If Id = ToolArgumentMachine Then Length = 11: Exit Function
                            If Id = ToolArgumentDefinitionSwitch Then Length = 2: Exit Function
                            If Id = ToolArgumentLibrarySwitch Then Length = 2: Exit Function
                        Else
                            If Id = StageLeafInputIR Then Length = 8: Exit Function
                            If Id = StageLeafExecutable Then Length = 10: Exit Function
                            If Id = StageLeafImportDefinition Then Length = 19: Exit Function
                        End If
                    Else
                        If Id <= StageLeafCompilerLog Then
                            If Id = StageLeafImportLibrary Then Length = 19: Exit Function
                            If Id = StageLeafImportLog Then Length = 10: Exit Function
                            If Id = StageLeafCompilerLog Then Length = 9: Exit Function
                        Else
                            If Id = StageLeafEmissionPrefix Then Length = 9: Exit Function
                            If Id = StageLeafEmissionSuffix Then Length = 3: Exit Function
                        End If
                    End If
                End If
            End If
        Else
            If Id <= SupportNameShownFloating Then
                If Id <= FileWordAccess Then
                    If Id <= FileWordOutput Then
                        If Id <= SourceHeaderClass Then
                            If Id = StageLeafStagePrefix Then Length = 5: Exit Function
                            If Id = SourceHeaderVersion Then Length = 7: Exit Function
                            If Id = SourceHeaderClass Then Length = 5: Exit Function
                        Else
                            If Id = SourceHeaderBegin Then Length = 5: Exit Function
                            If Id = SourceHeaderVbName Then Length = 7: Exit Function
                            If Id = FileWordOutput Then Length = 6: Exit Function
                        End If
                    Else
                        If Id <= FileWordTab Then
                            If Id = FileWordAppend Then Length = 6: Exit Function
                            If Id = FileWordSpc Then Length = 3: Exit Function
                            If Id = FileWordTab Then Length = 3: Exit Function
                        Else
                            If Id = FileWordBinary Then Length = 6: Exit Function
                            If Id = FileWordRandom Then Length = 6: Exit Function
                            If Id = FileWordAccess Then Length = 6: Exit Function
                        End If
                    End If
                Else
                    If Id <= SupportNameFromBoolean Then
                        If Id <= SupportNameConcat Then
                            If Id = FileWordRead Then Length = 4: Exit Function
                            If Id = FileWordLen Then Length = 3: Exit Function
                            If Id = SupportNameConcat Then Length = 6: Exit Function
                        Else
                            If Id = SupportNameCompareBinary Then Length = 13: Exit Function
                            If Id = SupportNameFromInteger Then Length = 11: Exit Function
                            If Id = SupportNameFromBoolean Then Length = 11: Exit Function
                        End If
                    Else
                        If Id <= SupportNameFromUtf8 Then
                            If Id = SupportNameToInteger Then Length = 9: Exit Function
                            If Id = SupportNameToBoolean Then Length = 9: Exit Function
                            If Id = SupportNameFromUtf8 Then Length = 8: Exit Function
                        Else
                            If Id = SupportNameCollect Then Length = 7: Exit Function
                            If Id = SupportNameShownFloating Then Length = 13: Exit Function
                        End If
                    End If
                End If
            Else
                If Id <= SupportNameOpenInput Then
                    If Id <= SupportNameBinaryFloatPower Then
                        If Id <= SupportNameEnter Then
                            If Id = SupportNameToFloating Then Length = 10: Exit Function
                            If Id = SupportNameEvaluate Then Length = 8: Exit Function
                            If Id = SupportNameEnter Then Length = 5: Exit Function
                        Else
                            If Id = SupportNameText Then Length = 4: Exit Function
                            If Id = SupportNameManagedMemory Then Length = 13: Exit Function
                            If Id = SupportNameBinaryFloatPower Then Length = 16: Exit Function
                        End If
                    Else
                        If Id <= SupportNamePublish Then
                            If Id = SupportNameMonitorSupport Then Length = 14: Exit Function
                            If Id = SupportNameTextPublication Then Length = 15: Exit Function
                            If Id = SupportNamePublish Then Length = 7: Exit Function
                        Else
                            If Id = SupportNameNumberedFiles Then Length = 13: Exit Function
                            If Id = SupportNameOpenInput Then Length = 9: Exit Function
                        End If
                    End If
                Else
                    If Id <= SupportNamePrintValue Then
                        If Id <= SupportNameReadLine Then
                            If Id = SupportNameCloseNumber Then Length = 11: Exit Function
                            If Id = SupportNameCloseAll Then Length = 8: Exit Function
                            If Id = SupportNameReadLine Then Length = 8: Exit Function
                        Else
                            If Id = SupportNameOpenOutput Then Length = 10: Exit Function
                            If Id = SupportNameOpenAppend Then Length = 10: Exit Function
                            If Id = SupportNamePrintValue Then Length = 10: Exit Function
                        End If
                    Else
                        If Id <= SupportNamePrintColumn Then
                            If Id = SupportNamePrintZone Then Length = 9: Exit Function
                            If Id = SupportNamePrintSpaces Then Length = 11: Exit Function
                            If Id = SupportNamePrintColumn Then Length = 11: Exit Function
                        Else
                            If Id = SupportNamePrintLineEnd Then Length = 12: Exit Function
                            If Id = SupportNamePrintNothing Then Length = 12: Exit Function
                        End If
                    End If
                End If
            End If
        End If
    Else
        If Id <= PrimitiveRoleSystemLocaleSign Then
            If Id <= PrimitiveRoleFileTryCreateNew Then
                If Id <= SupportNamePutAt Then
                    If Id <= SupportNameOpenBinaryWrite Then
                        If Id <= SupportNameInputValue Then
                            If Id = SupportNameWriteValue Then Length = 10: Exit Function
                            If Id = SupportNameWriteComma Then Length = 10: Exit Function
                            If Id = SupportNameInputValue Then Length = 10: Exit Function
                        Else
                            If Id = SupportNameOpenBinary Then Length = 10: Exit Function
                            If Id = SupportNameOpenBinaryRead Then Length = 14: Exit Function
                            If Id = SupportNameOpenBinaryWrite Then Length = 15: Exit Function
                        End If
                    Else
                        If Id <= SupportNameGetNext Then
                            If Id = SupportNameOpenRandom Then Length = 10: Exit Function
                            If Id = SupportNameOpenRandomDefault Then Length = 17: Exit Function
                            If Id = SupportNameGetNext Then Length = 7: Exit Function
                        Else
                            If Id = SupportNameGetAt Then Length = 5: Exit Function
                            If Id = SupportNamePutNext Then Length = 7: Exit Function
                            If Id = SupportNamePutAt Then Length = 5: Exit Function
                        End If
                    End If
                Else
                    If Id <= PrimitiveRoleArrayLength Then
                        If Id <= SupportNameVariantOperators Then
                            If Id = SupportNameSeekTo Then Length = 6: Exit Function
                            If Id = SupportNameSeekPosition Then Length = 12: Exit Function
                            If Id = SupportNameVariantOperators Then Length = 16: Exit Function
                        Else
                            If Id = SupportNameBinary Then Length = 6: Exit Function
                            If Id = SupportNameUnary Then Length = 5: Exit Function
                            If Id = PrimitiveRoleArrayLength Then Length = 12: Exit Function
                        End If
                    Else
                        If Id <= PrimitiveRoleArrayTryCopy Then
                            If Id = PrimitiveRoleMemoryCopyBytes Then Length = 16: Exit Function
                            If Id = PrimitiveRoleArrayTryResize Then Length = 15: Exit Function
                            If Id = PrimitiveRoleArrayTryCopy Then Length = 13: Exit Function
                        Else
                            If Id = PrimitiveRoleFileTryOpen Then Length = 12: Exit Function
                            If Id = PrimitiveRoleFileTryCreateNew Then Length = 17: Exit Function
                        End If
                    End If
                End If
            Else
                If Id <= PrimitiveRoleProcessStart Then
                    If Id <= PrimitiveRoleSystemReadCommandLine Then
                        If Id <= PrimitiveRoleFileTryClose Then
                            If Id = PrimitiveRoleFileTryRead Then Length = 12: Exit Function
                            If Id = PrimitiveRoleFileTryWrite Then Length = 13: Exit Function
                            If Id = PrimitiveRoleFileTryClose Then Length = 13: Exit Function
                        Else
                            If Id = PrimitiveRoleFileTryFlush Then Length = 13: Exit Function
                            If Id = PrimitiveRoleErrorSet Then Length = 9: Exit Function
                            If Id = PrimitiveRoleSystemReadCommandLine Then Length = 25: Exit Function
                        End If
                    Else
                        If Id <= PrimitiveRolePathFullPath Then
                            If Id = PrimitiveRoleSystemWriteStandard Then Length = 23: Exit Function
                            If Id = PrimitiveRoleFileFinalPath Then Length = 17: Exit Function
                            If Id = PrimitiveRolePathFullPath Then Length = 16: Exit Function
                        Else
                            If Id = PrimitiveRolePathCompareOrdinal Then Length = 22: Exit Function
                            If Id = PrimitiveRoleProcessStart Then Length = 16: Exit Function
                        End If
                    End If
                Else
                    If Id <= PrimitiveRoleFileLength Then
                        If Id <= PrimitiveRoleProcessClose Then
                            If Id = PrimitiveRoleProcessWait Then Length = 15: Exit Function
                            If Id = PrimitiveRoleProcessTerminate Then Length = 20: Exit Function
                            If Id = PrimitiveRoleProcessClose Then Length = 16: Exit Function
                        Else
                            If Id = PrimitiveRoleFileOpenDirectory Then Length = 21: Exit Function
                            If Id = PrimitiveRoleFileIdentity Then Length = 16: Exit Function
                            If Id = PrimitiveRoleFileLength Then Length = 14: Exit Function
                        End If
                    Else
                        If Id <= PrimitiveRoleFileExchangeNumberState Then
                            If Id = PrimitiveRoleFileExchangeNumber Then Length = 22: Exit Function
                            If Id = PrimitiveRoleFileMove Then Length = 12: Exit Function
                            If Id = PrimitiveRoleFileExchangeNumberState Then Length = 27: Exit Function
                        Else
                            If Id = PrimitiveRoleFileOpenForWriting Then Length = 22: Exit Function
                            If Id = PrimitiveRoleSystemLocaleSign Then Length = 20: Exit Function
                        End If
                    End If
                End If
            End If
        Else
            If Id <= PrimitiveRoleManagedMarked Then
                If Id <= PrimitiveRoleThreadWait Then
                    If Id <= PrimitiveRoleDirectoryRemove Then
                        If Id <= PrimitiveRoleSystemExecutablePath Then
                            If Id = PrimitiveRoleFloatToBits Then Length = 15: Exit Function
                            If Id = PrimitiveRoleFloatFromBits Then Length = 17: Exit Function
                            If Id = PrimitiveRoleSystemExecutablePath Then Length = 24: Exit Function
                        Else
                            If Id = PrimitiveRoleSystemMonotonicMilliseconds Then Length = 31: Exit Function
                            If Id = PrimitiveRoleDirectoryCreate Then Length = 19: Exit Function
                            If Id = PrimitiveRoleDirectoryRemove Then Length = 19: Exit Function
                        End If
                    Else
                        If Id <= PrimitiveRolePathKind Then
                            If Id = PrimitiveRoleFileDelete Then Length = 14: Exit Function
                            If Id = PrimitiveRoleFileReplace Then Length = 15: Exit Function
                            If Id = PrimitiveRolePathKind Then Length = 12: Exit Function
                        Else
                            If Id = PrimitiveRoleThreadCurrentId Then Length = 16: Exit Function
                            If Id = PrimitiveRoleThreadIsAlive Then Length = 14: Exit Function
                            If Id = PrimitiveRoleThreadWait Then Length = 11: Exit Function
                        End If
                    End If
                Else
                    If Id <= PrimitiveRoleManagedEndCollection Then
                        If Id <= PrimitiveRoleThreadYield Then
                            If Id = PrimitiveRoleThreadRequestStop Then Length = 18: Exit Function
                            If Id = PrimitiveRoleThreadStopRequested Then Length = 20: Exit Function
                            If Id = PrimitiveRoleThreadYield Then Length = 12: Exit Function
                        Else
                            If Id = PrimitiveRoleArrayMove Then Length = 10: Exit Function
                            If Id = PrimitiveRoleManagedBeginCollection Then Length = 23: Exit Function
                            If Id = PrimitiveRoleManagedEndCollection Then Length = 21: Exit Function
                        End If
                    Else
                        If Id <= PrimitiveRoleManagedRootAt Then
                            If Id = PrimitiveRoleManagedSnapshotCounts Then Length = 22: Exit Function
                            If Id = PrimitiveRoleManagedAllocationAt Then Length = 20: Exit Function
                            If Id = PrimitiveRoleManagedRootAt Then Length = 14: Exit Function
                        Else
                            If Id = PrimitiveRoleManagedMark Then Length = 12: Exit Function
                            If Id = PrimitiveRoleManagedMarked Then Length = 14: Exit Function
                        End If
                    End If
                End If
            Else
                If Id <= PrimitiveRoleTextAbandon Then
                    If Id <= PrimitiveRoleTextScalarLength Then
                        If Id <= PrimitiveRoleManagedSealCollection Then
                            If Id = PrimitiveRoleManagedEdgeCount Then Length = 17: Exit Function
                            If Id = PrimitiveRoleManagedEdgeAt Then Length = 14: Exit Function
                            If Id = PrimitiveRoleManagedSealCollection Then Length = 22: Exit Function
                        Else
                            If Id = PrimitiveRoleManagedReclaim Then Length = 15: Exit Function
                            If Id = PrimitiveRoleTextByteLength Then Length = 15: Exit Function
                            If Id = PrimitiveRoleTextScalarLength Then Length = 17: Exit Function
                        End If
                    Else
                        If Id <= PrimitiveRoleTextWriteByte Then
                            If Id = PrimitiveRoleTextReadByte Then Length = 13: Exit Function
                            If Id = PrimitiveRoleTextCreate Then Length = 11: Exit Function
                            If Id = PrimitiveRoleTextWriteByte Then Length = 14: Exit Function
                        Else
                            If Id = PrimitiveRoleTextPublish Then Length = 12: Exit Function
                            If Id = PrimitiveRoleTextAbandon Then Length = 12: Exit Function
                        End If
                    End If
                Else
                    If Id <= PrimitiveRoleObjectMonitorYield Then
                        If Id <= PrimitiveRoleVariantTag Then
                            If Id = PrimitiveRoleMemoryCollect Then Length = 14: Exit Function
                            If Id = PrimitiveRoleManagedWorkspace Then Length = 17: Exit Function
                            If Id = PrimitiveRoleVariantTag Then Length = 11: Exit Function
                        Else
                            If Id = PrimitiveRoleObjectMonitorTryEnter Then Length = 22: Exit Function
                            If Id = PrimitiveRoleObjectMonitorLeave Then Length = 19: Exit Function
                            If Id = PrimitiveRoleObjectMonitorYield Then Length = 19: Exit Function
                        End If
                    Else
                        If Id <= PrimitiveRoleTextCandidateInfo Then
                            If Id = PrimitiveRoleLeaseAcquire Then Length = 16: Exit Function
                            If Id = PrimitiveRoleLeaseClose Then Length = 14: Exit Function
                            If Id = PrimitiveRoleTextCandidateInfo Then Length = 18: Exit Function
                        Else
                            If Id = PrimitiveRoleTextReadCandidateByte Then Length = 22: Exit Function
                            If Id = PrimitiveRoleTextCommit Then Length = 11: Exit Function
                        End If
                    End If
                End If
            End If
        End If
    End If
End Function

' Returns one word of a text among the identities MessageUsageError to SupportNameFromBoolean.
Private Function PackedWordPart1(ByVal Id As Long, ByVal Index As Long) As LongLong
    If Id <= ToolArgumentNativeLanguage Then
        If Id <= MessageBuildSucceeded Then
            If Id <= MessageCleanupError Then
                If Id <= MessageOutputError Then
                    If Id = MessageUsageError Then PackedWordPart1 = MessageUsageErrorWord(Index): Exit Function
                    If Id = MessageLoadError Then PackedWordPart1 = MessageLoadErrorWord(Index): Exit Function
                    If Id = MessageAssetError Then PackedWordPart1 = MessageAssetErrorWord(Index): Exit Function
                    If Id = MessageOutputError Then PackedWordPart1 = MessageOutputErrorWord(Index): Exit Function
                Else
                    If Id = MessageCompileError Then PackedWordPart1 = MessageCompileErrorWord(Index): Exit Function
                    If Id = MessageBackendError Then PackedWordPart1 = MessageBackendErrorWord(Index): Exit Function
                    If Id = MessagePublicationError Then PackedWordPart1 = MessagePublicationErrorWord(Index): Exit Function
                    If Id = MessageCleanupError Then PackedWordPart1 = MessageCleanupErrorWord(Index): Exit Function
                End If
            Else
                If Id <= MessageCancelledError Then
                    If Id = MessageInternalError Then PackedWordPart1 = MessageInternalErrorWord(Index): Exit Function
                    If Id = MessageCleanupWarning Then PackedWordPart1 = MessageCleanupWarningWord(Index): Exit Function
                    If Id = MessageDebugInformationWarning Then PackedWordPart1 = MessageDebugInformationWarningWord(Index): Exit Function
                    If Id = MessageCancelledError Then PackedWordPart1 = MessageCancelledErrorWord(Index): Exit Function
                Else
                    If Id = MessageDetails Then PackedWordPart1 = MessageDetailsWord(Index): Exit Function
                    If Id = MessageOutputConflict Then PackedWordPart1 = MessageOutputConflictWord(Index): Exit Function
                    If Id = MessageEmitSucceeded Then PackedWordPart1 = MessageEmitSucceededWord(Index): Exit Function
                    If Id = MessageBuildSucceeded Then PackedWordPart1 = MessageBuildSucceededWord(Index): Exit Function
                End If
            End If
        Else
            If Id <= AssetPathManagedSupport Then
                If Id <= MessageUnavailable Then
                    If Id = MessageImportToolLabel Then PackedWordPart1 = MessageImportToolLabelWord(Index): Exit Function
                    If Id = MessageClangLabel Then PackedWordPart1 = MessageClangLabelWord(Index): Exit Function
                    If Id = MessageTruncated Then PackedWordPart1 = MessageTruncatedWord(Index): Exit Function
                    If Id = MessageUnavailable Then PackedWordPart1 = MessageUnavailableWord(Index): Exit Function
                Else
                    If Id = AssetPathTemplates Then PackedWordPart1 = AssetPathTemplatesWord(Index): Exit Function
                    If Id = AssetPathRuntime Then PackedWordPart1 = AssetPathRuntimeWord(Index): Exit Function
                    If Id = AssetPathImportDefinition Then PackedWordPart1 = AssetPathImportDefinitionWord(Index): Exit Function
                    If Id = AssetPathManagedSupport Then PackedWordPart1 = AssetPathManagedSupportWord(Index): Exit Function
                End If
            Else
                If Id <= ToolArgumentLinker Then
                    If Id = AssetPathLibrary Then PackedWordPart1 = AssetPathLibraryWord(Index): Exit Function
                    If Id = ToolPathDefaultClang Then PackedWordPart1 = ToolPathDefaultClangWord(Index): Exit Function
                    If Id = ToolArgumentTarget Then PackedWordPart1 = ToolArgumentTargetWord(Index): Exit Function
                    If Id = ToolArgumentLinker Then PackedWordPart1 = ToolArgumentLinkerWord(Index): Exit Function
                Else
                    If Id = ToolArgumentNoStandardLibrary Then PackedWordPart1 = ToolArgumentNoStandardLibraryWord(Index): Exit Function
                    If Id = ToolArgumentLanguageSwitch Then PackedWordPart1 = ToolArgumentLanguageSwitchWord(Index): Exit Function
                    If Id = ToolArgumentIRLanguage Then PackedWordPart1 = ToolArgumentIRLanguageWord(Index): Exit Function
                    If Id = ToolArgumentNativeLanguage Then PackedWordPart1 = ToolArgumentNativeLanguageWord(Index): Exit Function
                End If
            End If
        End If
    Else
        If Id <= SourceHeaderVersion Then
            If Id <= StageLeafExecutable Then
                If Id <= ToolArgumentMachine Then
                    If Id = ToolArgumentOutputSwitch Then PackedWordPart1 = ToolArgumentOutputSwitchWord(Index): Exit Function
                    If Id = ToolArgumentExecutableOptions Then PackedWordPart1 = ToolArgumentExecutableOptionsWord(Index): Exit Function
                    If Id = ToolArgumentMachineSwitch Then PackedWordPart1 = ToolArgumentMachineSwitchWord(Index): Exit Function
                    If Id = ToolArgumentMachine Then PackedWordPart1 = ToolArgumentMachineWord(Index): Exit Function
                Else
                    If Id = ToolArgumentDefinitionSwitch Then PackedWordPart1 = ToolArgumentDefinitionSwitchWord(Index): Exit Function
                    If Id = ToolArgumentLibrarySwitch Then PackedWordPart1 = ToolArgumentLibrarySwitchWord(Index): Exit Function
                    If Id = StageLeafInputIR Then PackedWordPart1 = StageLeafInputIRWord(Index): Exit Function
                    If Id = StageLeafExecutable Then PackedWordPart1 = StageLeafExecutableWord(Index): Exit Function
                End If
            Else
                If Id <= StageLeafCompilerLog Then
                    If Id = StageLeafImportDefinition Then PackedWordPart1 = StageLeafImportDefinitionWord(Index): Exit Function
                    If Id = StageLeafImportLibrary Then PackedWordPart1 = StageLeafImportLibraryWord(Index): Exit Function
                    If Id = StageLeafImportLog Then PackedWordPart1 = StageLeafImportLogWord(Index): Exit Function
                    If Id = StageLeafCompilerLog Then PackedWordPart1 = StageLeafCompilerLogWord(Index): Exit Function
                Else
                    If Id = StageLeafEmissionPrefix Then PackedWordPart1 = StageLeafEmissionPrefixWord(Index): Exit Function
                    If Id = StageLeafEmissionSuffix Then PackedWordPart1 = StageLeafEmissionSuffixWord(Index): Exit Function
                    If Id = StageLeafStagePrefix Then PackedWordPart1 = StageLeafStagePrefixWord(Index): Exit Function
                    If Id = SourceHeaderVersion Then PackedWordPart1 = SourceHeaderVersionWord(Index): Exit Function
                End If
            End If
        Else
            If Id <= FileWordBinary Then
                If Id <= FileWordOutput Then
                    If Id = SourceHeaderClass Then PackedWordPart1 = SourceHeaderClassWord(Index): Exit Function
                    If Id = SourceHeaderBegin Then PackedWordPart1 = SourceHeaderBeginWord(Index): Exit Function
                    If Id = SourceHeaderVbName Then PackedWordPart1 = SourceHeaderVbNameWord(Index): Exit Function
                    If Id = FileWordOutput Then PackedWordPart1 = FileWordOutputWord(Index): Exit Function
                Else
                    If Id = FileWordAppend Then PackedWordPart1 = FileWordAppendWord(Index): Exit Function
                    If Id = FileWordSpc Then PackedWordPart1 = FileWordSpcWord(Index): Exit Function
                    If Id = FileWordTab Then PackedWordPart1 = FileWordTabWord(Index): Exit Function
                    If Id = FileWordBinary Then PackedWordPart1 = FileWordBinaryWord(Index): Exit Function
                End If
            Else
                If Id <= FileWordLen Then
                    If Id = FileWordRandom Then PackedWordPart1 = FileWordRandomWord(Index): Exit Function
                    If Id = FileWordAccess Then PackedWordPart1 = FileWordAccessWord(Index): Exit Function
                    If Id = FileWordRead Then PackedWordPart1 = FileWordReadWord(Index): Exit Function
                    If Id = FileWordLen Then PackedWordPart1 = FileWordLenWord(Index): Exit Function
                Else
                    If Id = SupportNameConcat Then PackedWordPart1 = SupportNameConcatWord(Index): Exit Function
                    If Id = SupportNameCompareBinary Then PackedWordPart1 = SupportNameCompareBinaryWord(Index): Exit Function
                    If Id = SupportNameFromInteger Then PackedWordPart1 = SupportNameFromIntegerWord(Index): Exit Function
                    If Id = SupportNameFromBoolean Then PackedWordPart1 = SupportNameFromBooleanWord(Index): Exit Function
                End If
            End If
        End If
    End If
End Function

' Returns one word of a text among the identities SupportNameToInteger to PrimitiveRoleProcessClose.
Private Function PackedWordPart2(ByVal Id As Long, ByVal Index As Long) As LongLong
    If Id <= SupportNameOpenBinaryRead Then
        If Id <= SupportNameOpenInput Then
            If Id <= SupportNameEnter Then
                If Id <= SupportNameCollect Then
                    If Id = SupportNameToInteger Then PackedWordPart2 = SupportNameToIntegerWord(Index): Exit Function
                    If Id = SupportNameToBoolean Then PackedWordPart2 = SupportNameToBooleanWord(Index): Exit Function
                    If Id = SupportNameFromUtf8 Then PackedWordPart2 = SupportNameFromUtf8Word(Index): Exit Function
                    If Id = SupportNameCollect Then PackedWordPart2 = SupportNameCollectWord(Index): Exit Function
                Else
                    If Id = SupportNameShownFloating Then PackedWordPart2 = SupportNameShownFloatingWord(Index): Exit Function
                    If Id = SupportNameToFloating Then PackedWordPart2 = SupportNameToFloatingWord(Index): Exit Function
                    If Id = SupportNameEvaluate Then PackedWordPart2 = SupportNameEvaluateWord(Index): Exit Function
                    If Id = SupportNameEnter Then PackedWordPart2 = SupportNameEnterWord(Index): Exit Function
                End If
            Else
                If Id <= SupportNameMonitorSupport Then
                    If Id = SupportNameText Then PackedWordPart2 = SupportNameTextWord(Index): Exit Function
                    If Id = SupportNameManagedMemory Then PackedWordPart2 = SupportNameManagedMemoryWord(Index): Exit Function
                    If Id = SupportNameBinaryFloatPower Then PackedWordPart2 = SupportNameBinaryFloatPowerWord(Index): Exit Function
                    If Id = SupportNameMonitorSupport Then PackedWordPart2 = SupportNameMonitorSupportWord(Index): Exit Function
                Else
                    If Id = SupportNameTextPublication Then PackedWordPart2 = SupportNameTextPublicationWord(Index): Exit Function
                    If Id = SupportNamePublish Then PackedWordPart2 = SupportNamePublishWord(Index): Exit Function
                    If Id = SupportNameNumberedFiles Then PackedWordPart2 = SupportNameNumberedFilesWord(Index): Exit Function
                    If Id = SupportNameOpenInput Then PackedWordPart2 = SupportNameOpenInputWord(Index): Exit Function
                End If
            End If
        Else
            If Id <= SupportNamePrintSpaces Then
                If Id <= SupportNameOpenOutput Then
                    If Id = SupportNameCloseNumber Then PackedWordPart2 = SupportNameCloseNumberWord(Index): Exit Function
                    If Id = SupportNameCloseAll Then PackedWordPart2 = SupportNameCloseAllWord(Index): Exit Function
                    If Id = SupportNameReadLine Then PackedWordPart2 = SupportNameReadLineWord(Index): Exit Function
                    If Id = SupportNameOpenOutput Then PackedWordPart2 = SupportNameOpenOutputWord(Index): Exit Function
                Else
                    If Id = SupportNameOpenAppend Then PackedWordPart2 = SupportNameOpenAppendWord(Index): Exit Function
                    If Id = SupportNamePrintValue Then PackedWordPart2 = SupportNamePrintValueWord(Index): Exit Function
                    If Id = SupportNamePrintZone Then PackedWordPart2 = SupportNamePrintZoneWord(Index): Exit Function
                    If Id = SupportNamePrintSpaces Then PackedWordPart2 = SupportNamePrintSpacesWord(Index): Exit Function
                End If
            Else
                If Id <= SupportNameWriteValue Then
                    If Id = SupportNamePrintColumn Then PackedWordPart2 = SupportNamePrintColumnWord(Index): Exit Function
                    If Id = SupportNamePrintLineEnd Then PackedWordPart2 = SupportNamePrintLineEndWord(Index): Exit Function
                    If Id = SupportNamePrintNothing Then PackedWordPart2 = SupportNamePrintNothingWord(Index): Exit Function
                    If Id = SupportNameWriteValue Then PackedWordPart2 = SupportNameWriteValueWord(Index): Exit Function
                Else
                    If Id = SupportNameWriteComma Then PackedWordPart2 = SupportNameWriteCommaWord(Index): Exit Function
                    If Id = SupportNameInputValue Then PackedWordPart2 = SupportNameInputValueWord(Index): Exit Function
                    If Id = SupportNameOpenBinary Then PackedWordPart2 = SupportNameOpenBinaryWord(Index): Exit Function
                    If Id = SupportNameOpenBinaryRead Then PackedWordPart2 = SupportNameOpenBinaryReadWord(Index): Exit Function
                End If
            End If
        End If
    Else
        If Id <= PrimitiveRoleArrayTryCopy Then
            If Id <= SupportNameSeekTo Then
                If Id <= SupportNameGetNext Then
                    If Id = SupportNameOpenBinaryWrite Then PackedWordPart2 = SupportNameOpenBinaryWriteWord(Index): Exit Function
                    If Id = SupportNameOpenRandom Then PackedWordPart2 = SupportNameOpenRandomWord(Index): Exit Function
                    If Id = SupportNameOpenRandomDefault Then PackedWordPart2 = SupportNameOpenRandomDefaultWord(Index): Exit Function
                    If Id = SupportNameGetNext Then PackedWordPart2 = SupportNameGetNextWord(Index): Exit Function
                Else
                    If Id = SupportNameGetAt Then PackedWordPart2 = SupportNameGetAtWord(Index): Exit Function
                    If Id = SupportNamePutNext Then PackedWordPart2 = SupportNamePutNextWord(Index): Exit Function
                    If Id = SupportNamePutAt Then PackedWordPart2 = SupportNamePutAtWord(Index): Exit Function
                    If Id = SupportNameSeekTo Then PackedWordPart2 = SupportNameSeekToWord(Index): Exit Function
                End If
            Else
                If Id <= SupportNameUnary Then
                    If Id = SupportNameSeekPosition Then PackedWordPart2 = SupportNameSeekPositionWord(Index): Exit Function
                    If Id = SupportNameVariantOperators Then PackedWordPart2 = SupportNameVariantOperatorsWord(Index): Exit Function
                    If Id = SupportNameBinary Then PackedWordPart2 = SupportNameBinaryWord(Index): Exit Function
                    If Id = SupportNameUnary Then PackedWordPart2 = SupportNameUnaryWord(Index): Exit Function
                Else
                    If Id = PrimitiveRoleArrayLength Then PackedWordPart2 = PrimitiveRoleArrayLengthWord(Index): Exit Function
                    If Id = PrimitiveRoleMemoryCopyBytes Then PackedWordPart2 = PrimitiveRoleMemoryCopyBytesWord(Index): Exit Function
                    If Id = PrimitiveRoleArrayTryResize Then PackedWordPart2 = PrimitiveRoleArrayTryResizeWord(Index): Exit Function
                    If Id = PrimitiveRoleArrayTryCopy Then PackedWordPart2 = PrimitiveRoleArrayTryCopyWord(Index): Exit Function
                End If
            End If
        Else
            If Id <= PrimitiveRoleSystemReadCommandLine Then
                If Id <= PrimitiveRoleFileTryWrite Then
                    If Id = PrimitiveRoleFileTryOpen Then PackedWordPart2 = PrimitiveRoleFileTryOpenWord(Index): Exit Function
                    If Id = PrimitiveRoleFileTryCreateNew Then PackedWordPart2 = PrimitiveRoleFileTryCreateNewWord(Index): Exit Function
                    If Id = PrimitiveRoleFileTryRead Then PackedWordPart2 = PrimitiveRoleFileTryReadWord(Index): Exit Function
                    If Id = PrimitiveRoleFileTryWrite Then PackedWordPart2 = PrimitiveRoleFileTryWriteWord(Index): Exit Function
                Else
                    If Id = PrimitiveRoleFileTryClose Then PackedWordPart2 = PrimitiveRoleFileTryCloseWord(Index): Exit Function
                    If Id = PrimitiveRoleFileTryFlush Then PackedWordPart2 = PrimitiveRoleFileTryFlushWord(Index): Exit Function
                    If Id = PrimitiveRoleErrorSet Then PackedWordPart2 = PrimitiveRoleErrorSetWord(Index): Exit Function
                    If Id = PrimitiveRoleSystemReadCommandLine Then PackedWordPart2 = PrimitiveRoleSystemReadCommandLineWord(Index): Exit Function
                End If
            Else
                If Id <= PrimitiveRolePathCompareOrdinal Then
                    If Id = PrimitiveRoleSystemWriteStandard Then PackedWordPart2 = PrimitiveRoleSystemWriteStandardWord(Index): Exit Function
                    If Id = PrimitiveRoleFileFinalPath Then PackedWordPart2 = PrimitiveRoleFileFinalPathWord(Index): Exit Function
                    If Id = PrimitiveRolePathFullPath Then PackedWordPart2 = PrimitiveRolePathFullPathWord(Index): Exit Function
                    If Id = PrimitiveRolePathCompareOrdinal Then PackedWordPart2 = PrimitiveRolePathCompareOrdinalWord(Index): Exit Function
                Else
                    If Id = PrimitiveRoleProcessStart Then PackedWordPart2 = PrimitiveRoleProcessStartWord(Index): Exit Function
                    If Id = PrimitiveRoleProcessWait Then PackedWordPart2 = PrimitiveRoleProcessWaitWord(Index): Exit Function
                    If Id = PrimitiveRoleProcessTerminate Then PackedWordPart2 = PrimitiveRoleProcessTerminateWord(Index): Exit Function
                    If Id = PrimitiveRoleProcessClose Then PackedWordPart2 = PrimitiveRoleProcessCloseWord(Index): Exit Function
                End If
            End If
        End If
    End If
End Function

' Returns one word of a text among the identities PrimitiveRoleFileOpenDirectory to PrimitiveRoleTextCommit.
Private Function PackedWordPart3(ByVal Id As Long, ByVal Index As Long) As LongLong
    If Id <= PrimitiveRoleManagedSnapshotCounts Then
        If Id <= PrimitiveRoleDirectoryRemove Then
            If Id <= PrimitiveRoleFileOpenForWriting Then
                If Id <= PrimitiveRoleFileExchangeNumber Then
                    If Id = PrimitiveRoleFileOpenDirectory Then PackedWordPart3 = PrimitiveRoleFileOpenDirectoryWord(Index): Exit Function
                    If Id = PrimitiveRoleFileIdentity Then PackedWordPart3 = PrimitiveRoleFileIdentityWord(Index): Exit Function
                    If Id = PrimitiveRoleFileLength Then PackedWordPart3 = PrimitiveRoleFileLengthWord(Index): Exit Function
                    If Id = PrimitiveRoleFileExchangeNumber Then PackedWordPart3 = PrimitiveRoleFileExchangeNumberWord(Index): Exit Function
                Else
                    If Id = PrimitiveRoleFileMove Then PackedWordPart3 = PrimitiveRoleFileMoveWord(Index): Exit Function
                    If Id = PrimitiveRoleFileExchangeNumberState Then PackedWordPart3 = PrimitiveRoleFileExchangeNumberStateWord(Index): Exit Function
                    If Id = PrimitiveRoleFileOpenForWriting Then PackedWordPart3 = PrimitiveRoleFileOpenForWritingWord(Index): Exit Function
                End If
            Else
                If Id <= PrimitiveRoleSystemExecutablePath Then
                    If Id = PrimitiveRoleSystemLocaleSign Then PackedWordPart3 = PrimitiveRoleSystemLocaleSignWord(Index): Exit Function
                    If Id = PrimitiveRoleFloatToBits Then PackedWordPart3 = PrimitiveRoleFloatToBitsWord(Index): Exit Function
                    If Id = PrimitiveRoleFloatFromBits Then PackedWordPart3 = PrimitiveRoleFloatFromBitsWord(Index): Exit Function
                    If Id = PrimitiveRoleSystemExecutablePath Then PackedWordPart3 = PrimitiveRoleSystemExecutablePathWord(Index): Exit Function
                Else
                    If Id = PrimitiveRoleSystemMonotonicMilliseconds Then PackedWordPart3 = PrimitiveRoleSystemMonotonicMillisecondsWord(Index): Exit Function
                    If Id = PrimitiveRoleDirectoryCreate Then PackedWordPart3 = PrimitiveRoleDirectoryCreateWord(Index): Exit Function
                    If Id = PrimitiveRoleDirectoryRemove Then PackedWordPart3 = PrimitiveRoleDirectoryRemoveWord(Index): Exit Function
                End If
            End If
        Else
            If Id <= PrimitiveRoleThreadRequestStop Then
                If Id <= PrimitiveRoleThreadCurrentId Then
                    If Id = PrimitiveRoleFileDelete Then PackedWordPart3 = PrimitiveRoleFileDeleteWord(Index): Exit Function
                    If Id = PrimitiveRoleFileReplace Then PackedWordPart3 = PrimitiveRoleFileReplaceWord(Index): Exit Function
                    If Id = PrimitiveRolePathKind Then PackedWordPart3 = PrimitiveRolePathKindWord(Index): Exit Function
                    If Id = PrimitiveRoleThreadCurrentId Then PackedWordPart3 = PrimitiveRoleThreadCurrentIdWord(Index): Exit Function
                Else
                    If Id = PrimitiveRoleThreadIsAlive Then PackedWordPart3 = PrimitiveRoleThreadIsAliveWord(Index): Exit Function
                    If Id = PrimitiveRoleThreadWait Then PackedWordPart3 = PrimitiveRoleThreadWaitWord(Index): Exit Function
                    If Id = PrimitiveRoleThreadRequestStop Then PackedWordPart3 = PrimitiveRoleThreadRequestStopWord(Index): Exit Function
                End If
            Else
                If Id <= PrimitiveRoleArrayMove Then
                    If Id = PrimitiveRoleThreadStopRequested Then PackedWordPart3 = PrimitiveRoleThreadStopRequestedWord(Index): Exit Function
                    If Id = PrimitiveRoleThreadYield Then PackedWordPart3 = PrimitiveRoleThreadYieldWord(Index): Exit Function
                    If Id = PrimitiveRoleArrayMove Then PackedWordPart3 = PrimitiveRoleArrayMoveWord(Index): Exit Function
                Else
                    If Id = PrimitiveRoleManagedBeginCollection Then PackedWordPart3 = PrimitiveRoleManagedBeginCollectionWord(Index): Exit Function
                    If Id = PrimitiveRoleManagedEndCollection Then PackedWordPart3 = PrimitiveRoleManagedEndCollectionWord(Index): Exit Function
                    If Id = PrimitiveRoleManagedSnapshotCounts Then PackedWordPart3 = PrimitiveRoleManagedSnapshotCountsWord(Index): Exit Function
                End If
            End If
        End If
    Else
        If Id <= PrimitiveRoleTextWriteByte Then
            If Id <= PrimitiveRoleManagedSealCollection Then
                If Id <= PrimitiveRoleManagedMarked Then
                    If Id = PrimitiveRoleManagedAllocationAt Then PackedWordPart3 = PrimitiveRoleManagedAllocationAtWord(Index): Exit Function
                    If Id = PrimitiveRoleManagedRootAt Then PackedWordPart3 = PrimitiveRoleManagedRootAtWord(Index): Exit Function
                    If Id = PrimitiveRoleManagedMark Then PackedWordPart3 = PrimitiveRoleManagedMarkWord(Index): Exit Function
                    If Id = PrimitiveRoleManagedMarked Then PackedWordPart3 = PrimitiveRoleManagedMarkedWord(Index): Exit Function
                Else
                    If Id = PrimitiveRoleManagedEdgeCount Then PackedWordPart3 = PrimitiveRoleManagedEdgeCountWord(Index): Exit Function
                    If Id = PrimitiveRoleManagedEdgeAt Then PackedWordPart3 = PrimitiveRoleManagedEdgeAtWord(Index): Exit Function
                    If Id = PrimitiveRoleManagedSealCollection Then PackedWordPart3 = PrimitiveRoleManagedSealCollectionWord(Index): Exit Function
                End If
            Else
                If Id <= PrimitiveRoleTextScalarLength Then
                    If Id = PrimitiveRoleManagedReclaim Then PackedWordPart3 = PrimitiveRoleManagedReclaimWord(Index): Exit Function
                    If Id = PrimitiveRoleTextByteLength Then PackedWordPart3 = PrimitiveRoleTextByteLengthWord(Index): Exit Function
                    If Id = PrimitiveRoleTextScalarLength Then PackedWordPart3 = PrimitiveRoleTextScalarLengthWord(Index): Exit Function
                Else
                    If Id = PrimitiveRoleTextReadByte Then PackedWordPart3 = PrimitiveRoleTextReadByteWord(Index): Exit Function
                    If Id = PrimitiveRoleTextCreate Then PackedWordPart3 = PrimitiveRoleTextCreateWord(Index): Exit Function
                    If Id = PrimitiveRoleTextWriteByte Then PackedWordPart3 = PrimitiveRoleTextWriteByteWord(Index): Exit Function
                End If
            End If
        Else
            If Id <= PrimitiveRoleObjectMonitorLeave Then
                If Id <= PrimitiveRoleManagedWorkspace Then
                    If Id = PrimitiveRoleTextPublish Then PackedWordPart3 = PrimitiveRoleTextPublishWord(Index): Exit Function
                    If Id = PrimitiveRoleTextAbandon Then PackedWordPart3 = PrimitiveRoleTextAbandonWord(Index): Exit Function
                    If Id = PrimitiveRoleMemoryCollect Then PackedWordPart3 = PrimitiveRoleMemoryCollectWord(Index): Exit Function
                    If Id = PrimitiveRoleManagedWorkspace Then PackedWordPart3 = PrimitiveRoleManagedWorkspaceWord(Index): Exit Function
                Else
                    If Id = PrimitiveRoleVariantTag Then PackedWordPart3 = PrimitiveRoleVariantTagWord(Index): Exit Function
                    If Id = PrimitiveRoleObjectMonitorTryEnter Then PackedWordPart3 = PrimitiveRoleObjectMonitorTryEnterWord(Index): Exit Function
                    If Id = PrimitiveRoleObjectMonitorLeave Then PackedWordPart3 = PrimitiveRoleObjectMonitorLeaveWord(Index): Exit Function
                End If
            Else
                If Id <= PrimitiveRoleLeaseClose Then
                    If Id = PrimitiveRoleObjectMonitorYield Then PackedWordPart3 = PrimitiveRoleObjectMonitorYieldWord(Index): Exit Function
                    If Id = PrimitiveRoleLeaseAcquire Then PackedWordPart3 = PrimitiveRoleLeaseAcquireWord(Index): Exit Function
                    If Id = PrimitiveRoleLeaseClose Then PackedWordPart3 = PrimitiveRoleLeaseCloseWord(Index): Exit Function
                Else
                    If Id = PrimitiveRoleTextCandidateInfo Then PackedWordPart3 = PrimitiveRoleTextCandidateInfoWord(Index): Exit Function
                    If Id = PrimitiveRoleTextReadCandidateByte Then PackedWordPart3 = PrimitiveRoleTextReadCandidateByteWord(Index): Exit Function
                    If Id = PrimitiveRoleTextCommit Then PackedWordPart3 = PrimitiveRoleTextCommitWord(Index): Exit Function
                End If
            End If
        End If
    End If
End Function

' Returns one seven-character word of a text; Id must be a known identity.
Private Function PackedWord(ByVal Id As Long, ByVal Index As Long) As LongLong
    If Id <= SupportNameFromBoolean Then PackedWord = PackedWordPart1(Id, Index): Exit Function
    If Id <= PrimitiveRoleProcessClose Then PackedWord = PackedWordPart2(Id, Index): Exit Function
    If Id <= PrimitiveRoleTextCommit Then PackedWord = PackedWordPart3(Id, Index): Exit Function
End Function

' Extracts the byte at Index (0 to 6) of a word.
Private Function PackedByte(ByVal Word As LongLong, ByVal Index As Long) As Long
    Dim Divisor As LongLong
    Divisor = 1
    If Index = 1 Then Divisor = 256
    If Index = 2 Then Divisor = 65536
    If Index = 3 Then Divisor = 16777216
    If Index = 4 Then Divisor = 4294967296&&
    If Index = 5 Then Divisor = 1099511627776&&
    If Index = 6 Then Divisor = 281474976710656&&
    PackedByte = (Word \ Divisor) Mod 256
End Function

' Returns the byte at a zero-based position of one text, or -1 outside the text or for an unknown identity.
Public Function Character(ByVal Id As Long, ByVal Position As Long) As Long
    Character = -1
    If Position < 0 Or Position >= Length(Id) Then Exit Function
    Character = PackedByte(PackedWord(Id, Position \ BytesPerWord), Position Mod BytesPerWord)
End Function

' Writes one text at Buffer(Used) and advances Used. Changes nothing when the text is unknown or does not fit.
Public Function TryAppend(ByVal Id As Long, ByRef Buffer() As Byte, ByRef Used As Long) As Boolean
    Dim Count As Long
    Dim Capacity As Long
    Dim Position As Long
    Dim Word As LongLong
    Count = Length(Id)
    If Count = 0 Then Exit Function
    Capacity = BufferPrimitives.ByteStorageLength(Buffer)
    If Used < 0 Or Used > Capacity Then Exit Function
    If Count > Capacity - Used Then Exit Function
    Do While Position < Count
        If Position Mod BytesPerWord = 0 Then Word = PackedWord(Id, Position \ BytesPerWord)
        Buffer(Used + Position) = PackedByte(Word, Position Mod BytesPerWord)
        Position = Position + 1
    Loop
    Used = Used + Count
    TryAppend = True
End Function

' Replaces Value with an exact-sized copy of one text.
Public Function TryCopy(ByVal Id As Long, ByRef Value() As Byte) As Boolean
    Dim Count As Long
    Dim Used As Long
    Count = Length(Id)
    If Count = 0 Then Exit Function
    If Not BufferPrimitives.TryResizeBytes(Value, Count, False) Then Exit Function
    TryCopy = TryAppend(Id, Value, Used)
End Function
