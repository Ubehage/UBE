Attribute VB_Name = "HostText"
' Text conversions that depend on Windows (VB6 host, Target-Design 5.6):
' bytes in a code page to text, text to UTF-8, the system's ANSI code page
' and the user's regional settings. Shared source never converts text with
' CStr, Format or StrConv, whose results depend on the machine; it asks here.
Option Explicit

Private Declare Function MultiByteToWideChar Lib "kernel32" (ByVal CodePage As Long, ByVal Flags As Long, ByRef Bytes As Byte, ByVal ByteCount As Long, ByVal Text As Long, ByVal TextLength As Long) As Long
Private Declare Function WideCharToMultiByte Lib "kernel32" (ByVal CodePage As Long, ByVal Flags As Long, ByVal Text As Long, ByVal TextLength As Long, ByRef Bytes As Byte, ByVal ByteCount As Long, ByVal DefaultChar As Long, ByVal UsedDefault As Long) As Long
Private Declare Function GetACP Lib "kernel32" () As Long
Private Declare Function IsValidCodePage Lib "kernel32" (ByVal CodePage As Long) As Long
Private Declare Function GetLocaleInfoW Lib "kernel32" (ByVal Locale As Long, ByVal Item As Long, ByVal Data As Long, ByVal DataLength As Long) As Long

Private Const CodePageUtf8 As Long = 65001
Private Const LocaleUserDefault As Long = &H400
Private Const LocaleList As Long = &HC
Private Const LocaleDecimal As Long = &HE
Private Const LocaleThousand As Long = &HF
Private Const LocaleCurrency As Long = &H14
Private Const LocaleDate As Long = &H1D
Private Const LocaleTime As Long = &H1E
Private Const LocaleShortDate As Long = &H1F
Private Const LocaleLongDate As Long = &H20
Private Const LocaleTimeFormat As Long = &H1003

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

' Text from Count bytes starting at Bytes(First), read in the given code page.
' Bytes that are not valid in the code page become U+FFFD. Returns "" when
' Count is 0 or less, or when the range lies outside the array.
Public Function DecodeBytes(Bytes() As Byte, ByVal First As Long, ByVal Count As Long, ByVal CodePage As Long) As String
    Dim Length As Long
    Dim Text As String
    If Count <= 0 Then Exit Function
    If First < LBound(Bytes) Then Exit Function
    If First > UBound(Bytes) - Count + 1 Then Exit Function
    Length = MultiByteToWideChar(CodePage, 0, Bytes(First), Count, 0, 0)
    If Length <= 0 Then Exit Function
    Text = String$(Length, vbNullChar)
    Length = MultiByteToWideChar(CodePage, 0, Bytes(First), Count, StrPtr(Text), Length)
    If Length <= 0 Then Exit Function
    DecodeBytes = Left$(Text, Length)
End Function

' Text as UTF-8 bytes in Bytes(0 To Count - 1). For empty text Count is 0 and
' Bytes holds one unused byte, because VB6 has no empty array.
Public Sub EncodeUtf8(Text As String, Bytes() As Byte, Count As Long)
    Dim Needed As Long
    Count = 0
    If Len(Text) > 0 Then
        ReDim Bytes(0 To 0)
        ' The first call, with no room, returns the number of bytes needed.
        Needed = WideCharToMultiByte(CodePageUtf8, 0, StrPtr(Text), Len(Text), Bytes(0), 0, 0, 0)
        If Needed > 0 Then
            ReDim Bytes(0 To Needed - 1)
            Count = WideCharToMultiByte(CodePageUtf8, 0, StrPtr(Text), Len(Text), Bytes(0), Needed, 0, 0)
            If Count < 0 Then Count = 0
        End If
    End If
    If Count = 0 Then ReDim Bytes(0 To 0)
End Sub

' Tells whether DecodeBytes can read the given code page on this machine.
Public Function CodePageAvailable(ByVal CodePage As Long) As Boolean
    If CodePage < 1 Or CodePage > 65535 Then Exit Function
    CodePageAvailable = (IsValidCodePage(CodePage) <> 0)
End Function

' The system's ANSI code page (1252 on a western Windows).
Public Function SystemCodePage() As Long
    SystemCodePage = GetACP()
End Function

' Reads the user's regional settings. A build reads them once.
Public Sub RegionalSettings(Settings As RegionalText)
    Settings.DecimalSeparator = LocaleText(LocaleDecimal)
    Settings.GroupSeparator = LocaleText(LocaleThousand)
    Settings.ListSeparator = LocaleText(LocaleList)
    Settings.CurrencySymbol = LocaleText(LocaleCurrency)
    Settings.DateSeparator = LocaleText(LocaleDate)
    Settings.TimeSeparator = LocaleText(LocaleTime)
    Settings.ShortDateFormat = LocaleText(LocaleShortDate)
    Settings.LongDateFormat = LocaleText(LocaleLongDate)
    Settings.TimeFormat = LocaleText(LocaleTimeFormat)
End Sub

' One item of the user's locale, or "" when Windows does not give it.
Private Function LocaleText(ByVal Item As Long) As String
    Dim Length As Long
    Dim Text As String
    Length = GetLocaleInfoW(LocaleUserDefault, Item, 0, 0)
    If Length <= 1 Then Exit Function
    Text = String$(Length, vbNullChar)
    Length = GetLocaleInfoW(LocaleUserDefault, Item, StrPtr(Text), Length)
    If Length <= 1 Then Exit Function
    LocaleText = Left$(Text, Length - 1)
End Function
