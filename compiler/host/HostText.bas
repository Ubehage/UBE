Attribute VB_Name = "HostText"
' Text conversions that depend on the operating system (UBE host, Target-Design
' 5.6), with the same public names as the VB6 host's bootstrap\host\HostText.bas.
'
' Only the type is here so far: the declarations of the compiler's own source
' need it (the owner, 2026-12-08: "for all future locks like this you may add
' otherwise later features when you need them"). The procedures come with the
' minimal UBE host (compiler\Progress.md).
Option Explicit

' The user's regional settings, as VB6's conversions use them.
Public Type RegionalText
    DecimalSeparator As String
    GroupSeparator As String
    ListSeparator As String
    CurrencySymbol As String
    DateSeparator As String
    TimeSeparator As String
    ShortDateFormat As String
    LongDateFormat As String
    TimeFormat As String
End Type
