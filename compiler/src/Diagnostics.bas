Attribute VB_Name = "Diagnostics"
' The diagnostics of a build (Target-Design 6.20). A diagnostic is a record:
' severity, code, file, start and length (UTF-16 offset from 0), and up to
' three text arguments. The texts are in DiagnosticText. A build collects
' every diagnostic and writes them at the end, in file order and then by
' position, each as "path(line,column): error UBEnnnn: text", at most
' /maxerrors errors.
'
' Diagnostics are added only from sequential phases; a work item records a
' failure in its own result slot, and the phase reports it after the job.
'
' Shared source: this module keeps to the profile of Target-Design 5.7.
Option Explicit

Public Enum DiagnosticSeverity
    SeverityError = 1
    SeverityWarning = 2
End Enum

' The codes (UBE1xxx text and syntax, UBE2xxx declarations, UBE3xxx binding
' and types, UBE4xxx constant values, UBE5xxx back end and tools, UBE9xxx
' internal errors). A code never changes its meaning.
Public Enum DiagnosticCode
    CodeProjectHeader = 1001
    CodeProjectLine = 1002
    CodeProjectKeyTwice = 1003
    CodeProjectName = 1004
    CodeProjectValue = 1005
    CodeProjectLibraryStartup = 1006
    CodeProjectKeyNotSupported = 1007
    CodeProjectKeyUnknown = 1008
    CodeProjectKeyMissing = 1009
    CodeProjectText = 1010
    CodeProjectSourcePath = 1011
    CodeProjectSourceKind = 1012
    CodeProjectSourceTwice = 1013
    CodeProjectSourceUnreadable = 1014
    CodeProjectNotLibrary = 1015
    CodeProjectLibraryBuilt = 1016
    CodeInvalidCharacter = 1101
    CodeStringNotClosed = 1102
    CodeNameTooLong = 1103
    CodeContinuationNotLast = 1104
    CodeSyntaxError = 1201
    CodeExpected = 1202
    CodeClosingWithoutOpening = 1204
    CodeOpeningWithoutClosing = 1205
    CodeInvalidOutsideProcedure = 1206
    CodeInvalidInsideProcedure = 1207
    CodeNestingTooDeep = 1208
    CodeOnlyAttributes = 1209
    ' #If and #Const (P2), in VB6's words (probe directives).
    CodeDirectiveIfNotClosed = 1301
    CodeDirectiveElseWithoutIf = 1302
    CodeDirectiveWithoutIf = 1303
    CodeDirectiveElseIfAfterElse = 1304
    CodeDuplicateDefinition = 2001
    ' A name declared twice in one scope (P5), in VB6's words (probe declarations).
    CodeAmbiguousName = 2002
    CodeDuplicateDeclaration = 2003
    ' Declarations (P6), in VB6's words (probe constants), and UBE's own.
    CodeDefTypeAfterDeclaration = 2004
    CodeForwardRecordReference = 2005
    CodeCircularModules = 2006
    CodePrivateTypeInPublic = 2007
    CodeRecordByVal = 2008
    CodeInvalidOptionalType = 2009
    CodeSelfReferencingType = 2010
    ' Names and types (P6), in VB6's words (probe constants).
    CodeTypeNotDefined = 3001
    CodeModuleNotType = 3002
    CodeVariableNotDefined = 3003
    CodeMemberNotFound = 3004
    CodeInvalidNew = 3005
    CodeInvalidConstantType = 3006
    CodeInvalidFixedLength = 3007
    CodeRangeNoValues = 3008
    ' Procedure bodies (P7), in VB6's words (probe binding).
    CodeProcedureNotDefined = 3009
    CodeArgumentNotOptional = 3010
    CodeWrongArgumentCount = 3011
    CodeNamedArgumentNotFound = 3012
    CodeNamedArgumentTwice = 3013
    CodeNamedParamArray = 3014
    CodeByRefMismatch = 3015
    CodeVariableRequired = 3016
    CodeExpectedFunctionOrVariable = 3017
    CodeExpectedProcedure = 3018
    CodeAssignToConstant = 3019
    CodeAssignToFunction = 3020
    CodeTypeMismatch = 3021
    CodeInvalidQualifier = 3022
    CodeUnqualifiedReference = 3023
    CodeInvalidMe = 3024
    CodeInvalidProperty = 3025
    CodeReadOnlyProperty = 3026
    CodeLabelNotDefined = 3027
    CodeForVariableInUse = 3028
    CodeInvalidNextVariable = 3029
    CodeExitNotAllowed = 3030
    CodeObjectRequired = 3031
    CodeExpectedArray = 3032
    CodeWrongDimensions = 3033
    CodeAssignToArray = 3034
    CodeInvalidWith = 3035
    ' A constant value the folder cannot work out yet, or that is known only when
    ' the program runs.
    CodeConstantNotBuilt = 4001
    CodeConstantRequired = 4002
    ' A constant value that fails: 4000 plus VB6's error number (4006 Overflow).
    CodeConstantError = 4000
End Enum

Public Type Diagnostic
    Severity As Long
    Code As Long
    File As Long                    ' index in SourceLoad's table of files
    Start As Long                   ' UTF-16 offset from 0 in the file's text
    Length As Long
    First As String
    Second As String
    Third As String
End Type

Private Items() As Diagnostic
Private ItemCount As Long
Private Errors As Long

' Forgets every diagnostic, at the start of a build.
Public Sub ClearDiagnostics()
    Erase Items
    ItemCount = 0
    Errors = 0
End Sub

' Adds an error.
Public Sub AddError(ByVal Code As Long, ByVal File As Long, ByVal Start As Long, ByVal Length As Long, Optional First As String = "", Optional Second As String = "", Optional Third As String = "")
    AddDiagnostic SeverityError, Code, File, Start, Length, First, Second, Third
End Sub

' Adds a diagnostic of any severity.
Public Sub AddDiagnostic(ByVal Severity As Long, ByVal Code As Long, ByVal File As Long, ByVal Start As Long, ByVal Length As Long, First As String, Second As String, Third As String)
    If ItemCount = 0 Then
        ReDim Items(0 To 15)
    ElseIf ItemCount > UBound(Items) Then
        ReDim Preserve Items(0 To 2 * ItemCount - 1)
    End If
    Items(ItemCount).Severity = Severity
    Items(ItemCount).Code = Code
    Items(ItemCount).File = File
    Items(ItemCount).Start = Start
    Items(ItemCount).Length = Length
    Items(ItemCount).First = First
    Items(ItemCount).Second = Second
    Items(ItemCount).Third = Third
    ItemCount = ItemCount + 1
    If Severity = SeverityError Then Errors = Errors + 1
End Sub

' The count of errors so far.
Public Function ErrorCount() As Long
    ErrorCount = Errors
End Function

' Writes every diagnostic to the error stream in file order and then by
' position, stopping after MaxErrors errors with a line that says how many
' more there are.
Public Sub WriteDiagnostics(ByVal MaxErrors As Long)
    Dim Order() As Long
    Dim Index As Long
    Dim Written As Long
    Dim Text As String
    If ItemCount = 0 Then Exit Sub
    SortedOrder Order
    For Index = 0 To ItemCount - 1
        If Items(Order(Index)).Severity = SeverityError Then
            If Written >= MaxErrors Then
                HostConsole.WriteError "error: " & (Errors - Written) & " more errors are not shown (/maxerrors " & MaxErrors & ")" & vbCrLf
                Exit Sub
            End If
            Written = Written + 1
        End If
        Text = FormatDiagnostic(Items(Order(Index)))
        HostConsole.WriteError Text & vbCrLf
    Next
End Sub

' One diagnostic as "path(line,column): error UBEnnnn: text".
Private Function FormatDiagnostic(Item As Diagnostic) As String
    Dim Line As Long
    Dim Column As Long
    Dim Severity As String
    SourceLoad.FilePosition Item.File, Item.Start, Line, Column
    If Item.Severity = SeverityWarning Then Severity = "warning" Else Severity = "error"
    FormatDiagnostic = SourceLoad.FileShownPath(Item.File) & "(" & Line & "," & Column & "): " & Severity & " UBE" & Item.Code & ": " & _
        DiagnosticText.DiagnosticMessage(Item.Code, Item.First, Item.Second, Item.Third)
End Function

' The indexes of the diagnostics sorted by file and then by start, keeping
' the order of adding among equals (a merge sort, so it is stable).
Private Sub SortedOrder(Order() As Long)
    Dim Spare() As Long
    Dim Index As Long
    Dim Width As Long
    Dim Low As Long
    Dim Middle As Long
    Dim High As Long
    Dim LeftIndex As Long
    Dim RightIndex As Long
    Dim Target As Long
    ReDim Order(0 To ItemCount - 1)
    ReDim Spare(0 To ItemCount - 1)
    For Index = 0 To ItemCount - 1
        Order(Index) = Index
    Next
    Width = 1
    Do While Width < ItemCount
        Low = 0
        Do While Low < ItemCount
            Middle = Low + Width
            If Middle > ItemCount Then Middle = ItemCount
            High = Middle + Width
            If High > ItemCount Then High = ItemCount
            LeftIndex = Low
            RightIndex = Middle
            For Target = Low To High - 1
                If LeftIndex < Middle And RightIndex < High Then
                    If ComesAfter(Order(LeftIndex), Order(RightIndex)) Then
                        Spare(Target) = Order(RightIndex)
                        RightIndex = RightIndex + 1
                    Else
                        Spare(Target) = Order(LeftIndex)
                        LeftIndex = LeftIndex + 1
                    End If
                ElseIf LeftIndex < Middle Then
                    Spare(Target) = Order(LeftIndex)
                    LeftIndex = LeftIndex + 1
                Else
                    Spare(Target) = Order(RightIndex)
                    RightIndex = RightIndex + 1
                End If
            Next
            Low = High
        Loop
        For Index = 0 To ItemCount - 1
            Order(Index) = Spare(Index)
        Next
        Width = Width * 2
    Loop
End Sub

' Tells whether diagnostic First comes after diagnostic Second in the output.
Private Function ComesAfter(ByVal First As Long, ByVal Second As Long) As Boolean
    If Items(First).File <> Items(Second).File Then
        ComesAfter = Items(First).File > Items(Second).File
    Else
        ComesAfter = Items(First).Start > Items(Second).Start
    End If
End Function
