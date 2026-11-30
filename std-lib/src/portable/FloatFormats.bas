UBE SOURCE 1 MODULE
Attribute UBE_Name = "FloatFormats"
' Names the fixed numbers of the two IEEE 754 binary formats: Single (32 bits) and Double (64 bits).
' The floating-point modules pass an encoding as a LongLong that holds its bits.

' Width of an encoding in bits. Routines take it as their BitWidth argument.
Public Const SingleBitWidth As Long = 32
Public Const DoubleBitWidth As Long = 64

' Number of fraction bits in an encoding.
Public Const SingleFractionBits As Long = 23
Public Const DoubleFractionBits As Long = 52

' The leading bit of a normal significand: 2 raised to the number of fraction bits.
' A normal significand lies from this value up to twice this value minus one.
Public Const SingleLeadingBit As LongLong = 8388608&&
Public Const DoubleLeadingBit As LongLong = 4503599627370496&&

' The amount added to an exponent before it is stored in an encoding.
Public Const SingleExponentBias As Long = 127
Public Const DoubleExponentBias As Long = 1023

' The stored exponent that marks an infinity or a NaN.
Public Const SingleSpecialExponent As Long = 255
Public Const DoubleSpecialExponent As Long = 2047

' Smallest and largest exponent of a finite value written as
' significand * 2 ^ exponent, where the significand is a whole number.
Public Const SingleMinimumExponent As Long = -149
Public Const SingleMaximumExponent As Long = 104
Public Const DoubleMinimumExponent As Long = -1074
Public Const DoubleMaximumExponent As Long = 971

' The sign bit, and the mask that keeps every bit except the sign.
Public Const SingleSignBit As LongLong = 2147483648&&
Public Const DoubleSignBit As LongLong = -9223372036854775808&&
Public Const SingleMagnitudeMask As LongLong = 2147483647&&
Public Const DoubleMagnitudeMask As LongLong = 9223372036854775807&&

' The largest value a Single encoding can have when held in a LongLong.
Public Const SingleEncodingLimit As LongLong = 4294967295&&

' Encodings of the largest finite value and of positive infinity.
Public Const SingleLargestFinite As LongLong = 2139095039&&
Public Const SingleInfinity As LongLong = 2139095040&&
Public Const DoubleLargestFinite As LongLong = 9218868437227405311&&
Public Const DoubleInfinity As LongLong = 9218868437227405312&&

' Encoding of the Double value 1.
Public Const DoubleOne As LongLong = 4607182418800017408&&

' What BinaryFloatValues.TryDecode reports in its Kind argument.
Public Const FiniteKind As Long = 0
Public Const InfinityKind As Long = 1
Public Const NotANumberKind As Long = 2

' Bytes of scratch storage that hold the exact decimal digits of any Double,
' or of the midpoint between two neighbouring Doubles. BinaryFloat.TryDecimalDigits needs this much.
Public Const DecimalExpansionBytes As Long = 1100
