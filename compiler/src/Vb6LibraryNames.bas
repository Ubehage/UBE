Attribute VB_Name = "Vb6LibraryNames"
' The names of VB6's own library (Target-Design 2.3): its functions,
' statements, objects and constants, such as Mid$, Len, Err, App and vbCrLf.
' In UBE they are library code, found by the lookup at the library's level
' (6.6). A name the program uses that the lookup does not find, but that is
' one of these, is a part of the library not built yet, not a fault of the
' program: the binder reports it as not built (6.11), and the build stops
' without calling the program wrong. As the library gains each name, the
' lookup finds it first and its entry here is no longer reached.
'
' The list is made once, before the bind job; afterwards it is only read, so
' any thread may look names up.
'
' Shared source: this module keeps to the profile of Target-Design 5.7.
Option Explicit

' "|name|name|...|", each name in ASCII lower case without a type suffix.
Private Listed As String

' Makes the list. Called once before the first lookup.
Public Sub PrepareLibraryNames()
    Dim Text As String
    If Len(Listed) > 0 Then Exit Sub
    ' Text and characters.
    Text = "|asc|ascb|ascw|chr|chrb|chrw|filter|format|formatcurrency|formatdatetime|formatnumber|formatpercent" & _
        "|instr|instrb|instrrev|join|lcase|left|leftb|len|lenb|ltrim|mid|midb|monthname|replace|right|rightb|rtrim" & _
        "|space|split|str|strcomp|strconv|string|strreverse|trim|ucase|weekdayname|hex|oct|val|like"
    ' Conversions and tests.
    Text = Text & "|cbool|cbyte|ccur|cdate|cdbl|cdec|cint|clng|clnglng|clngptr|csng|cstr|cvar|cverr|fix|int" & _
        "|isarray|isdate|isempty|iserror|ismissing|isnull|isnumeric|isobject|typename|vartype"
    ' Numbers.
    Text = Text & "|abs|atn|cos|exp|log|randomize|rnd|round|sgn|sin|sqr|tan" & _
        "|ddb|fv|ipmt|irr|mirr|nper|npv|pmt|ppmt|pv|rate|sln|syd"
    ' Dates and times.
    Text = Text & "|date|dateadd|datediff|datepart|dateserial|datevalue|day|hour|minute|month|now|second|time" & _
        "|timer|timeserial|timevalue|weekday|year"
    ' Arrays, choices, objects, addresses.
    Text = Text & "|array|lbound|ubound|choose|iif|switch|partition|callbyname|createobject|getobject" & _
        "|objptr|strptr|varptr|loadpicture|savepicture|loadresdata|loadrespicture|loadresstring|rgb|qbcolor"
    ' Files, folders and the environment.
    Text = Text & "|chdir|chdrive|curdir|dir|eof|fileattr|filecopy|filedatetime|filelen|freefile|getattr|input" & _
        "|inputb|kill|loc|lof|mkdir|reset|rmdir|setattr|command|environ|shell|appactivate|beep|doevents|sendkeys" & _
        "|deletesetting|getallsettings|getsetting|savesetting|msgbox|inputbox|load|unload"
    ' Objects and errors.
    Text = Text & "|err|error|erl|app|debug|screen|clipboard|printer|printers|forms|globalmultiuse|collection"
    ' Constants.
    Text = Text & "|vbcrlf|vbcr|vblf|vbnewline|vbnullstring|vbnullchar|vbtab|vbback|vbformfeed|vbverticaltab" & _
        "|vbbinarycompare|vbtextcompare|vbdatabasecompare|vbempty|vbnull|vbinteger|vblong|vbsingle|vbdouble" & _
        "|vbcurrency|vbdate|vbstring|vbobject|vberror|vbboolean|vbvariant|vbdataobject|vbdecimal|vbbyte" & _
        "|vblonglong|vbuserdefinedtype|vbarray|vbtrue|vbfalse|vbusedefault|vbobjecterror|vbuppercase|vblowercase" & _
        "|vbpropercase|vbunicode|vbfromunicode|vbokonly|vbokcancel|vbyesno|vbyesnocancel|vbinformation" & _
        "|vbexclamation|vbcritical|vbquestion|vbok|vbcancel|vbyes|vbno|vbnormal|vbhidden|vbsystem|vbdirectory" & _
        "|vbarchive|vbreadonly|vbsunday|vbmonday|vbusesystem|vbgeneraldate|vblongdate|vbshortdate|vblongtime" & _
        "|vbshorttime|vbblack|vbwhite|vbred|vbgreen|vbblue|vbyellow|vbmagenta|vbcyan|"
    Listed = Text
End Sub

' Tells whether a name, as written, is one of VB6's library names. A type
' suffix and the case do not matter.
Public Function IsVb6LibraryName(Spelling As String) As Boolean
    Dim Word As String
    Word = Spelling
    If Len(Word) > 1 Then
        Select Case Right$(Word, 1)
        Case "$", "%", "&", "!", "#", "@", "^"
            Word = Left$(Word, Len(Word) - 1)
        End Select
    End If
    If Len(Word) = 0 Or InStr(1, Word, "|", vbBinaryCompare) > 0 Then Exit Function
    IsVb6LibraryName = (InStr(1, Listed, "|" & LCase$(Word) & "|", vbBinaryCompare) > 0)
End Function
