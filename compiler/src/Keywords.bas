Attribute VB_Name = "Keywords"
' The words the parser knows (Target-Design 6.3). The scanner reserves none of
' them: every word is a Word token with its keyword number, or 0, and the
' parser decides from the position whether it is a keyword or a name (S4,
' spec 3.14). The numbers are stable; a new word gets the next free number.
' Library procedures (Mid$, Kill, MkDir) are names, not keywords (spec 2).
'
' The table is built once, by PrepareKeywords, before the first job that
' reads it; afterwards it is only read, so any thread may look words up.
'
' Shared source: this module keeps to the profile of Target-Design 5.7.
Option Explicit

Public Enum KeywordId
    KeywordNone = 0
    KeywordAccess = 1
    KeywordAddressOf = 2
    KeywordAlias = 3
    KeywordAnd = 4
    KeywordAny = 5
    KeywordAppend = 6
    KeywordAs = 7
    KeywordAsm = 8
    KeywordAttribute = 9
    KeywordBase = 10
    KeywordBinary = 11
    KeywordBoolean = 12
    KeywordByRef = 13
    KeywordByte = 14
    KeywordByVal = 15
    KeywordCall = 16
    KeywordCallNew = 17
    KeywordCase = 18
    KeywordClose = 19
    KeywordCompare = 20
    KeywordConst = 21
    KeywordConvert = 22
    KeywordCurrency = 23
    KeywordDate = 24
    KeywordDecimal = 25
    KeywordDeclare = 26
    KeywordDefBool = 27
    KeywordDefByte = 28
    KeywordDefCur = 29
    KeywordDefDate = 30
    KeywordDefDbl = 31
    KeywordDefDec = 32
    KeywordDefInt = 33
    KeywordDefLng = 34
    KeywordDefObj = 35
    KeywordDefSng = 36
    KeywordDefStr = 37
    KeywordDefVar = 38
    KeywordDim = 39
    KeywordDo = 40
    KeywordDouble = 41
    KeywordEach = 42
    KeywordElement = 43
    KeywordElse = 44
    KeywordElseIf = 45
    KeywordEmpty = 46
    KeywordEnd = 47
    KeywordEndIf = 48
    KeywordEnum = 49
    KeywordEqv = 50
    KeywordErase = 51
    KeywordError = 52
    KeywordEvent = 53
    KeywordExit = 54
    KeywordExplicit = 55
    KeywordFalse = 56
    KeywordFor = 57
    KeywordFriend = 58
    KeywordFunction = 59
    KeywordGet = 60
    KeywordGlobal = 61
    KeywordGoSub = 62
    KeywordGoTo = 63
    KeywordIf = 64
    KeywordImp = 65
    KeywordImplements = 66
    KeywordIn = 67
    KeywordInput = 68
    KeywordInteger = 69
    KeywordIntrinsic = 70
    KeywordIs = 71
    KeywordLBound = 72
    KeywordLen = 73
    KeywordLet = 74
    KeywordLib = 75
    KeywordLike = 76
    KeywordLine = 77
    KeywordLiteral = 78
    KeywordLock = 79
    KeywordLong = 80
    KeywordLongLong = 81
    KeywordLongPtr = 82
    KeywordLoop = 83
    KeywordLSet = 84
    KeywordMe = 85
    KeywordMod = 86
    KeywordModule = 87
    KeywordName = 88
    KeywordNative = 89
    KeywordNew = 90
    KeywordNext = 91
    KeywordNot = 92
    KeywordNothing = 93
    KeywordNull = 94
    KeywordObject = 95
    KeywordOn = 96
    KeywordOpen = 97
    KeywordOperator = 98
    KeywordOption = 99
    KeywordOptional = 100
    KeywordOr = 101
    KeywordOutput = 102
    KeywordParamArray = 103
    KeywordPreserve = 104
    KeywordPrint = 105
    KeywordPrivate = 106
    KeywordProperty = 107
    KeywordPublic = 108
    KeywordPut = 109
    KeywordRaiseEvent = 110
    KeywordRandom = 111
    KeywordRead = 112
    KeywordReDim = 113
    KeywordRem = 114
    KeywordResume = 115
    KeywordReturn = 116
    KeywordRSet = 117
    KeywordSeek = 118
    KeywordSelect = 119
    KeywordSet = 120
    KeywordShared = 121
    KeywordSingle = 122
    KeywordSize = 123
    KeywordSpc = 124
    KeywordStatic = 125
    KeywordStep = 126
    KeywordStop = 127
    KeywordString = 128
    KeywordSub = 129
    KeywordSyncLock = 130
    KeywordTab = 131
    KeywordText = 132
    KeywordThen = 133
    KeywordTo = 134
    KeywordTrue = 135
    KeywordType = 136
    KeywordTypeOf = 137
    KeywordUBound = 138
    KeywordUnlock = 139
    KeywordUntil = 140
    KeywordVariant = 141
    KeywordWasError = 142
    KeywordWend = 143
    KeywordWhile = 144
    KeywordWidth = 145
    KeywordWith = 146
    KeywordWithEvents = 147
    KeywordWrite = 148
    KeywordXor = 149
    KeywordBits = 150
    KeywordBegin = 151
    KeywordVersion = 152
    KeywordClass = 153
    KeywordLocal = 154
    KeywordOf = 155
    KeywordAlign = 156
End Enum

' The spellings in ASCII lower case, sorted for a binary search, with their
' numbers, and each number's spelling as written in VB6.
Private Spellings() As String
Private Numbers() As Long
Private Written() As String
Private SpellingCount As Long

' Builds the table. Called once before the first lookup.
Public Sub PrepareKeywords()
    If SpellingCount > 0 Then Exit Sub
    ReDim Spellings(0 To 159)
    ReDim Numbers(0 To 159)
    ReDim Written(0 To 159)
    Add "Access", KeywordAccess
    Add "AddressOf", KeywordAddressOf
    Add "Alias", KeywordAlias
    Add "And", KeywordAnd
    Add "Any", KeywordAny
    Add "Append", KeywordAppend
    Add "As", KeywordAs
    Add "Asm", KeywordAsm
    Add "Attribute", KeywordAttribute
    Add "Base", KeywordBase
    Add "Binary", KeywordBinary
    Add "Bits", KeywordBits
    Add "Boolean", KeywordBoolean
    Add "ByRef", KeywordByRef
    Add "Byte", KeywordByte
    Add "ByVal", KeywordByVal
    Add "Call", KeywordCall
    Add "CallNew", KeywordCallNew
    Add "Case", KeywordCase
    Add "Close", KeywordClose
    Add "Compare", KeywordCompare
    Add "Const", KeywordConst
    Add "Convert", KeywordConvert
    Add "Currency", KeywordCurrency
    Add "Date", KeywordDate
    Add "Decimal", KeywordDecimal
    Add "Declare", KeywordDeclare
    Add "DefBool", KeywordDefBool
    Add "DefByte", KeywordDefByte
    Add "DefCur", KeywordDefCur
    Add "DefDate", KeywordDefDate
    Add "DefDbl", KeywordDefDbl
    Add "DefDec", KeywordDefDec
    Add "DefInt", KeywordDefInt
    Add "DefLng", KeywordDefLng
    Add "DefObj", KeywordDefObj
    Add "DefSng", KeywordDefSng
    Add "DefStr", KeywordDefStr
    Add "DefVar", KeywordDefVar
    Add "Dim", KeywordDim
    Add "Do", KeywordDo
    Add "Double", KeywordDouble
    Add "Each", KeywordEach
    Add "Element", KeywordElement
    Add "Else", KeywordElse
    Add "ElseIf", KeywordElseIf
    Add "Empty", KeywordEmpty
    Add "End", KeywordEnd
    Add "EndIf", KeywordEndIf
    Add "Enum", KeywordEnum
    Add "Eqv", KeywordEqv
    Add "Erase", KeywordErase
    Add "Error", KeywordError
    Add "Event", KeywordEvent
    Add "Exit", KeywordExit
    Add "Explicit", KeywordExplicit
    Add "False", KeywordFalse
    Add "For", KeywordFor
    Add "Friend", KeywordFriend
    Add "Function", KeywordFunction
    Add "Get", KeywordGet
    Add "Global", KeywordGlobal
    Add "GoSub", KeywordGoSub
    Add "GoTo", KeywordGoTo
    Add "If", KeywordIf
    Add "Imp", KeywordImp
    Add "Implements", KeywordImplements
    Add "In", KeywordIn
    Add "Input", KeywordInput
    Add "Integer", KeywordInteger
    Add "Intrinsic", KeywordIntrinsic
    Add "Is", KeywordIs
    Add "LBound", KeywordLBound
    Add "Len", KeywordLen
    Add "Let", KeywordLet
    Add "Lib", KeywordLib
    Add "Like", KeywordLike
    Add "Line", KeywordLine
    Add "Literal", KeywordLiteral
    Add "Lock", KeywordLock
    Add "Long", KeywordLong
    Add "LongLong", KeywordLongLong
    Add "LongPtr", KeywordLongPtr
    Add "Loop", KeywordLoop
    Add "LSet", KeywordLSet
    Add "Me", KeywordMe
    Add "Mod", KeywordMod
    Add "Module", KeywordModule
    Add "Name", KeywordName
    Add "Native", KeywordNative
    Add "New", KeywordNew
    Add "Next", KeywordNext
    Add "Not", KeywordNot
    Add "Nothing", KeywordNothing
    Add "Null", KeywordNull
    Add "Object", KeywordObject
    Add "On", KeywordOn
    Add "Open", KeywordOpen
    Add "Operator", KeywordOperator
    Add "Option", KeywordOption
    Add "Optional", KeywordOptional
    Add "Or", KeywordOr
    Add "Output", KeywordOutput
    Add "ParamArray", KeywordParamArray
    Add "Preserve", KeywordPreserve
    Add "Print", KeywordPrint
    Add "Private", KeywordPrivate
    Add "Property", KeywordProperty
    Add "Public", KeywordPublic
    Add "Put", KeywordPut
    Add "RaiseEvent", KeywordRaiseEvent
    Add "Random", KeywordRandom
    Add "Read", KeywordRead
    Add "ReDim", KeywordReDim
    Add "Rem", KeywordRem
    Add "Resume", KeywordResume
    Add "Return", KeywordReturn
    Add "RSet", KeywordRSet
    Add "Seek", KeywordSeek
    Add "Select", KeywordSelect
    Add "Set", KeywordSet
    Add "Shared", KeywordShared
    Add "Single", KeywordSingle
    Add "Size", KeywordSize
    Add "Spc", KeywordSpc
    Add "Static", KeywordStatic
    Add "Step", KeywordStep
    Add "Stop", KeywordStop
    Add "String", KeywordString
    Add "Sub", KeywordSub
    Add "SyncLock", KeywordSyncLock
    Add "Tab", KeywordTab
    Add "Text", KeywordText
    Add "Then", KeywordThen
    Add "To", KeywordTo
    Add "True", KeywordTrue
    Add "Type", KeywordType
    Add "TypeOf", KeywordTypeOf
    Add "UBound", KeywordUBound
    Add "Unlock", KeywordUnlock
    Add "Until", KeywordUntil
    Add "Variant", KeywordVariant
    Add "WasError", KeywordWasError
    Add "Wend", KeywordWend
    Add "While", KeywordWhile
    Add "Width", KeywordWidth
    Add "With", KeywordWith
    Add "WithEvents", KeywordWithEvents
    Add "Write", KeywordWrite
    Add "Xor", KeywordXor
    Add "Begin", KeywordBegin
    Add "Version", KeywordVersion
    Add "Class", KeywordClass
    Add "Local", KeywordLocal
    Add "Of", KeywordOf
    Add "Align", KeywordAlign
    SortSpellings
End Sub

' The keyword number of a word given in ASCII lower case, or KeywordNone.
Public Function KeywordNumberOf(LowerWord As String) As Long
    Dim Low As Long
    Dim High As Long
    Dim Middle As Long
    Dim Order As Long
    Low = 0
    High = SpellingCount - 1
    Do While Low <= High
        Middle = (Low + High) \ 2
        Order = StrComp(Spellings(Middle), LowerWord, vbBinaryCompare)
        If Order = 0 Then
            KeywordNumberOf = Numbers(Middle)
            Exit Function
        ElseIf Order < 0 Then
            Low = Middle + 1
        Else
            High = Middle - 1
        End If
    Loop
End Function

' A keyword's spelling as VB6 writes it, or "" for a number that is no keyword.
Public Function KeywordSpelling(ByVal Number As Long) As String
    If Number >= 0 And Number <= UBound(Written) Then KeywordSpelling = Written(Number)
End Function

' Adds a keyword.
Private Sub Add(Spelling As String, ByVal Number As Long)
    Spellings(SpellingCount) = AsciiLower(Spelling)
    Numbers(SpellingCount) = Number
    SpellingCount = SpellingCount + 1
    If Number > UBound(Written) Then ReDim Preserve Written(0 To Number)
    Written(Number) = Spelling
End Sub

' Sorts the spellings (binary order) for KeywordNumberOf, keeping each number with
' its spelling. An insertion sort: the table is small and built once.
Private Sub SortSpellings()
    Dim Index As Long
    Dim Back As Long
    Dim Spelling As String
    Dim Number As Long
    For Index = 1 To SpellingCount - 1
        Spelling = Spellings(Index)
        Number = Numbers(Index)
        Back = Index - 1
        Do While Back >= 0
            If StrComp(Spellings(Back), Spelling, vbBinaryCompare) <= 0 Then Exit Do
            Spellings(Back + 1) = Spellings(Back)
            Numbers(Back + 1) = Numbers(Back)
            Back = Back - 1
        Loop
        Spellings(Back + 1) = Spelling
        Numbers(Back + 1) = Number
    Next
End Sub
