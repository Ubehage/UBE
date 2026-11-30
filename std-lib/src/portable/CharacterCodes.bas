UBE SOURCE 1 MODULE
Attribute UBE_Name = "CharacterCodes"
' Names the ASCII character codes, so code that inspects bytes of text can say which character it means.

' Control characters that occur in text.
Public Const HorizontalTab As Long = 9
Public Const LineFeed As Long = 10
Public Const VerticalTab As Long = 11
Public Const FormFeed As Long = 12
Public Const CarriageReturn As Long = 13

' Space and punctuation.
Public Const Space As Long = 32
Public Const ExclamationMark As Long = 33
Public Const Quote As Long = 34
Public Const NumberSign As Long = 35
Public Const DollarSign As Long = 36
Public Const PercentSign As Long = 37
Public Const Ampersand As Long = 38
Public Const Apostrophe As Long = 39
Public Const OpenParenthesis As Long = 40
Public Const CloseParenthesis As Long = 41
Public Const Asterisk As Long = 42
Public Const PlusSign As Long = 43
Public Const Comma As Long = 44
Public Const MinusSign As Long = 45
Public Const Period As Long = 46
Public Const Slash As Long = 47
Public Const Colon As Long = 58
Public Const Semicolon As Long = 59
Public Const LessThanSign As Long = 60
Public Const EqualsSign As Long = 61
Public Const GreaterThanSign As Long = 62
Public Const QuestionMark As Long = 63
Public Const AtSign As Long = 64
Public Const OpenBracket As Long = 91
Public Const Backslash As Long = 92
Public Const CloseBracket As Long = 93
Public Const Caret As Long = 94
Public Const Underscore As Long = 95
Public Const Backtick As Long = 96
Public Const OpenBrace As Long = 123
Public Const VerticalBar As Long = 124
Public Const CloseBrace As Long = 125
Public Const Tilde As Long = 126

' Decimal digits.
Public Const Digit0 As Long = 48
Public Const Digit1 As Long = 49
Public Const Digit2 As Long = 50
Public Const Digit3 As Long = 51
Public Const Digit4 As Long = 52
Public Const Digit5 As Long = 53
Public Const Digit6 As Long = 54
Public Const Digit7 As Long = 55
Public Const Digit8 As Long = 56
Public Const Digit9 As Long = 57

' Upper-case letters.
Public Const UpperA As Long = 65
Public Const UpperB As Long = 66
Public Const UpperC As Long = 67
Public Const UpperD As Long = 68
Public Const UpperE As Long = 69
Public Const UpperF As Long = 70
Public Const UpperG As Long = 71
Public Const UpperH As Long = 72
Public Const UpperI As Long = 73
Public Const UpperJ As Long = 74
Public Const UpperK As Long = 75
Public Const UpperL As Long = 76
Public Const UpperM As Long = 77
Public Const UpperN As Long = 78
Public Const UpperO As Long = 79
Public Const UpperP As Long = 80
Public Const UpperQ As Long = 81
Public Const UpperR As Long = 82
Public Const UpperS As Long = 83
Public Const UpperT As Long = 84
Public Const UpperU As Long = 85
Public Const UpperV As Long = 86
Public Const UpperW As Long = 87
Public Const UpperX As Long = 88
Public Const UpperY As Long = 89
Public Const UpperZ As Long = 90

' Lower-case letters.
Public Const LowerA As Long = 97
Public Const LowerB As Long = 98
Public Const LowerC As Long = 99
Public Const LowerD As Long = 100
Public Const LowerE As Long = 101
Public Const LowerF As Long = 102
Public Const LowerG As Long = 103
Public Const LowerH As Long = 104
Public Const LowerI As Long = 105
Public Const LowerJ As Long = 106
Public Const LowerK As Long = 107
Public Const LowerL As Long = 108
Public Const LowerM As Long = 109
Public Const LowerN As Long = 110
Public Const LowerO As Long = 111
Public Const LowerP As Long = 112
Public Const LowerQ As Long = 113
Public Const LowerR As Long = 114
Public Const LowerS As Long = 115
Public Const LowerT As Long = 116
Public Const LowerU As Long = 117
Public Const LowerV As Long = 118
Public Const LowerW As Long = 119
Public Const LowerX As Long = 120
Public Const LowerY As Long = 121
Public Const LowerZ As Long = 122

' The distance from an upper-case letter to the same letter in lower case.
Public Const LowerCaseOffset As Long = 32
