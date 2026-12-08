Attribute VB_Name = "Keywords"
' The reserved words of VB6 that the scanner marks as keywords. Words that
' are keywords only in one place (Lib, Alias, Explicit, Compare, LongLong,
' LongPtr) stay names and are recognised by the parser where they stand.
Option Explicit

Public Const KeywordNone As Long = 0&
Public Const KeywordAnd As Long = 1&
Public Const KeywordAs As Long = 2&
Public Const KeywordBoolean As Long = 3&
Public Const KeywordByRef As Long = 4&
Public Const KeywordByte As Long = 5&
Public Const KeywordByVal As Long = 6&
Public Const KeywordCall As Long = 7&
Public Const KeywordCase As Long = 8&
Public Const KeywordConst As Long = 9&
Public Const KeywordCurrency As Long = 10&
Public Const KeywordDate As Long = 11&
Public Const KeywordDeclare As Long = 12&
Public Const KeywordDim As Long = 13&
Public Const KeywordDo As Long = 14&
Public Const KeywordDouble As Long = 15&
Public Const KeywordEach As Long = 16&
Public Const KeywordElse As Long = 17&
Public Const KeywordElseIf As Long = 18&
Public Const KeywordEnd As Long = 19&
Public Const KeywordEnum As Long = 20&
Public Const KeywordEqv As Long = 21&
Public Const KeywordExit As Long = 22&
Public Const KeywordFalse As Long = 23&
Public Const KeywordFor As Long = 24&
Public Const KeywordFriend As Long = 25&
Public Const KeywordFunction As Long = 26&
Public Const KeywordGlobal As Long = 27&
Public Const KeywordGoSub As Long = 28&
Public Const KeywordGoTo As Long = 29&
Public Const KeywordIf As Long = 30&
Public Const KeywordImp As Long = 31&
Public Const KeywordIn As Long = 32&
Public Const KeywordInteger As Long = 33&
Public Const KeywordIs As Long = 34&
Public Const KeywordLet As Long = 35&
Public Const KeywordLike As Long = 36&
Public Const KeywordLong As Long = 37&
Public Const KeywordLoop As Long = 38&
Public Const KeywordMod As Long = 39&
Public Const KeywordNew As Long = 40&
Public Const KeywordNext As Long = 41&
Public Const KeywordNot As Long = 42&
Public Const KeywordNothing As Long = 43&
Public Const KeywordObject As Long = 44&
Public Const KeywordOn As Long = 45&
Public Const KeywordOption As Long = 46&
Public Const KeywordOptional As Long = 47&
Public Const KeywordOr As Long = 48&
Public Const KeywordParamArray As Long = 49&
Public Const KeywordPreserve As Long = 50&
Public Const KeywordPrivate As Long = 51&
Public Const KeywordProperty As Long = 52&
Public Const KeywordPublic As Long = 53&
Public Const KeywordReDim As Long = 54&
Public Const KeywordResume As Long = 55&
Public Const KeywordReturn As Long = 56&
Public Const KeywordSelect As Long = 57&
Public Const KeywordSet As Long = 58&
Public Const KeywordSingle As Long = 59&
Public Const KeywordStatic As Long = 60&
Public Const KeywordStep As Long = 61&
Public Const KeywordStop As Long = 62&
Public Const KeywordString As Long = 63&
Public Const KeywordSub As Long = 64&
Public Const KeywordThen As Long = 65&
Public Const KeywordTo As Long = 66&
Public Const KeywordTrue As Long = 67&
Public Const KeywordType As Long = 68&
Public Const KeywordTypeOf As Long = 69&
Public Const KeywordUntil As Long = 70&
Public Const KeywordVariant As Long = 71&
Public Const KeywordWend As Long = 72&
Public Const KeywordWhile As Long = 73&
Public Const KeywordWith As Long = 74&
Public Const KeywordXor As Long = 75&
Public Const KeywordErase As Long = 76&
Public Const KeywordEmpty As Long = 77&
Public Const KeywordNull As Long = 78&
Public Const KeywordError As Long = 79&
Public Const KeywordWithEvents As Long = 80&
Public Const KeywordEvent As Long = 81&
Public Const KeywordRaiseEvent As Long = 82&
Public Const KeywordImplements As Long = 83&
Public Const KeywordLSet As Long = 84&
Public Const KeywordRSet As Long = 85&

' The keyword a lower-case word is, or KeywordNone.
Public Function KeywordOf(Lower As String) As Long
    KeywordOf = KeywordNone
    If Len(Lower) < 2& Then Exit Function
    Select Case AscW(Lower)
    Case 97&    ' a
        Select Case Lower
        Case "and": KeywordOf = KeywordAnd
        Case "as": KeywordOf = KeywordAs
        End Select
    Case 98&    ' b
        Select Case Lower
        Case "boolean": KeywordOf = KeywordBoolean
        Case "byref": KeywordOf = KeywordByRef
        Case "byte": KeywordOf = KeywordByte
        Case "byval": KeywordOf = KeywordByVal
        End Select
    Case 99&    ' c
        Select Case Lower
        Case "call": KeywordOf = KeywordCall
        Case "case": KeywordOf = KeywordCase
        Case "const": KeywordOf = KeywordConst
        Case "currency": KeywordOf = KeywordCurrency
        End Select
    Case 100&   ' d
        Select Case Lower
        Case "date": KeywordOf = KeywordDate
        Case "declare": KeywordOf = KeywordDeclare
        Case "dim": KeywordOf = KeywordDim
        Case "do": KeywordOf = KeywordDo
        Case "double": KeywordOf = KeywordDouble
        End Select
    Case 101&   ' e
        Select Case Lower
        Case "each": KeywordOf = KeywordEach
        Case "else": KeywordOf = KeywordElse
        Case "elseif": KeywordOf = KeywordElseIf
        Case "end": KeywordOf = KeywordEnd
        Case "enum": KeywordOf = KeywordEnum
        Case "eqv": KeywordOf = KeywordEqv
        Case "exit": KeywordOf = KeywordExit
        Case "erase": KeywordOf = KeywordErase
        Case "empty": KeywordOf = KeywordEmpty
        Case "error": KeywordOf = KeywordError
        Case "event": KeywordOf = KeywordEvent
        End Select
    Case 102&   ' f
        Select Case Lower
        Case "false": KeywordOf = KeywordFalse
        Case "for": KeywordOf = KeywordFor
        Case "friend": KeywordOf = KeywordFriend
        Case "function": KeywordOf = KeywordFunction
        End Select
    Case 103&   ' g
        Select Case Lower
        Case "global": KeywordOf = KeywordGlobal
        Case "gosub": KeywordOf = KeywordGoSub
        Case "goto": KeywordOf = KeywordGoTo
        End Select
    Case 105&   ' i
        Select Case Lower
        Case "if": KeywordOf = KeywordIf
        Case "imp": KeywordOf = KeywordImp
        Case "in": KeywordOf = KeywordIn
        Case "integer": KeywordOf = KeywordInteger
        Case "is": KeywordOf = KeywordIs
        Case "implements": KeywordOf = KeywordImplements
        End Select
    Case 108&   ' l
        Select Case Lower
        Case "let": KeywordOf = KeywordLet
        Case "like": KeywordOf = KeywordLike
        Case "long": KeywordOf = KeywordLong
        Case "loop": KeywordOf = KeywordLoop
        Case "lset": KeywordOf = KeywordLSet
        End Select
    Case 109&   ' m
        If Lower = "mod" Then KeywordOf = KeywordMod
    Case 110&   ' n
        Select Case Lower
        Case "new": KeywordOf = KeywordNew
        Case "next": KeywordOf = KeywordNext
        Case "not": KeywordOf = KeywordNot
        Case "nothing": KeywordOf = KeywordNothing
        Case "null": KeywordOf = KeywordNull
        End Select
    Case 111&   ' o
        Select Case Lower
        Case "object": KeywordOf = KeywordObject
        Case "on": KeywordOf = KeywordOn
        Case "option": KeywordOf = KeywordOption
        Case "optional": KeywordOf = KeywordOptional
        Case "or": KeywordOf = KeywordOr
        End Select
    Case 112&   ' p
        Select Case Lower
        Case "paramarray": KeywordOf = KeywordParamArray
        Case "preserve": KeywordOf = KeywordPreserve
        Case "private": KeywordOf = KeywordPrivate
        Case "property": KeywordOf = KeywordProperty
        Case "public": KeywordOf = KeywordPublic
        End Select
    Case 114&   ' r
        Select Case Lower
        Case "redim": KeywordOf = KeywordReDim
        Case "resume": KeywordOf = KeywordResume
        Case "return": KeywordOf = KeywordReturn
        Case "raiseevent": KeywordOf = KeywordRaiseEvent
        Case "rset": KeywordOf = KeywordRSet
        End Select
    Case 115&   ' s
        Select Case Lower
        Case "select": KeywordOf = KeywordSelect
        Case "set": KeywordOf = KeywordSet
        Case "single": KeywordOf = KeywordSingle
        Case "static": KeywordOf = KeywordStatic
        Case "step": KeywordOf = KeywordStep
        Case "stop": KeywordOf = KeywordStop
        Case "string": KeywordOf = KeywordString
        Case "sub": KeywordOf = KeywordSub
        End Select
    Case 116&   ' t
        Select Case Lower
        Case "then": KeywordOf = KeywordThen
        Case "to": KeywordOf = KeywordTo
        Case "true": KeywordOf = KeywordTrue
        Case "type": KeywordOf = KeywordType
        Case "typeof": KeywordOf = KeywordTypeOf
        End Select
    Case 117&   ' u
        If Lower = "until" Then KeywordOf = KeywordUntil
    Case 118&   ' v
        If Lower = "variant" Then KeywordOf = KeywordVariant
    Case 119&   ' w
        Select Case Lower
        Case "wend": KeywordOf = KeywordWend
        Case "while": KeywordOf = KeywordWhile
        Case "with": KeywordOf = KeywordWith
        Case "withevents": KeywordOf = KeywordWithEvents
        End Select
    Case 120&   ' x
        If Lower = "xor" Then KeywordOf = KeywordXor
    End Select
End Function
