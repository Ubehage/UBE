Attribute VB_Name = "NumberLiterals"
' The value and kind of a number written in a program (definition 3.6, item
' 5; compiler Progress.md, decision 10). A decimal number is an Integer up to
' 32767, a Long up to 2147483647, otherwise a LongLong. A hex or octal number
' is a bit pattern whose kind is set by its size: up to 16 bits an Integer,
' up to 32 bits a Long, otherwise a LongLong. A type character sets the kind.
Option Explicit

Private Const CodeOverflow As Long = 3003&
Private Const CodeNotSupported As Long = 9001&

Private Const PieceMask As Long = 65535&
Private Const SignBit As Long = 32768&

' Gives the value of a number token in Value and its kind in DataType.
' False after an error was reported.
Public Function NumberValue(ByVal Token As Long, Value As Whole, DataType As Long) As Boolean
    Dim Radix As Long
    Dim Suffix As Long
    Dim Pattern As Whole
    NumberValue = False
    Radix = Tokens.TokenValue(Token)
    Suffix = Tokens.TokenSuffix(Token)
    If Radix = 0& Then
        Diagnostics.ReportToken Token, CodeNotSupported, "A floating-point number is not supported yet"
        Exit Function
    End If
    If Suffix = Tokens.SuffixSingle Or Suffix = Tokens.SuffixDouble Or Suffix = Tokens.SuffixCurrency Or Suffix = Tokens.SuffixString Then
        Diagnostics.ReportToken Token, CodeNotSupported, "This type character is not supported yet"
        Exit Function
    End If
    If Not WholeNumber.WholeFromDigits(Tokens.TokenDigits(Token), Radix, Pattern) Then
        Diagnostics.ReportToken Token, CodeOverflow, "Overflow"
        Exit Function
    End If
    If Radix = 10& Then
        If Suffix = Tokens.SuffixInteger Then
            DataType = Symbols.TypeInteger
        ElseIf Suffix = Tokens.SuffixLong Then
            DataType = Symbols.TypeLong
        ElseIf Suffix = Tokens.SuffixLongLong Then
            DataType = Symbols.TypeLongLong
        ElseIf WholeNumber.WholeInLongRange(Pattern, 0&, 32767&) Then
            DataType = Symbols.TypeInteger
        ElseIf WholeNumber.WholeInLongRange(Pattern, 0&, 2147483647&) Then
            DataType = Symbols.TypeLong
        Else
            DataType = Symbols.TypeLongLong
        End If
        If DataType = Symbols.TypeInteger And Not WholeNumber.WholeInLongRange(Pattern, 0&, 32767&) Then
            Diagnostics.ReportToken Token, CodeOverflow, "Overflow"
            Exit Function
        End If
        If DataType = Symbols.TypeLong And Not WholeNumber.WholeInLongRange(Pattern, 0&, 2147483647&) Then
            Diagnostics.ReportToken Token, CodeOverflow, "Overflow"
            Exit Function
        End If
        Value = Pattern
        NumberValue = True
        Exit Function
    End If
    ' Hex and octal: the kind from the type character or the pattern's size.
    If Suffix = Tokens.SuffixInteger Then
        DataType = Symbols.TypeInteger
    ElseIf Suffix = Tokens.SuffixLong Then
        DataType = Symbols.TypeLong
    ElseIf Suffix = Tokens.SuffixLongLong Then
        DataType = Symbols.TypeLongLong
    ElseIf Pattern.P1 = 0& And Pattern.P2 = 0& And Pattern.P3 = 0& Then
        DataType = Symbols.TypeInteger
    ElseIf Pattern.P2 = 0& And Pattern.P3 = 0& Then
        DataType = Symbols.TypeLong
    Else
        DataType = Symbols.TypeLongLong
    End If
    If DataType = Symbols.TypeInteger Then
        If Pattern.P1 <> 0& Or Pattern.P2 <> 0& Or Pattern.P3 <> 0& Then
            Diagnostics.ReportToken Token, CodeOverflow, "Overflow"
            Exit Function
        End If
        If (Pattern.P0 And SignBit) <> 0& Then
            Pattern.P1 = PieceMask
            Pattern.P2 = PieceMask
            Pattern.P3 = PieceMask
        End If
    ElseIf DataType = Symbols.TypeLong Then
        If Pattern.P2 <> 0& Or Pattern.P3 <> 0& Then
            Diagnostics.ReportToken Token, CodeOverflow, "Overflow"
            Exit Function
        End If
        If (Pattern.P1 And SignBit) <> 0& Then
            Pattern.P2 = PieceMask
            Pattern.P3 = PieceMask
        End If
    End If
    Value = Pattern
    NumberValue = True
End Function
