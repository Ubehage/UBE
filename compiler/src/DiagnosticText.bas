Attribute VB_Name = "DiagnosticText"
' The text of every diagnostic (Target-Design 6.20), in VB6's words where VB6
' has a message. First, Second and Third are the diagnostic's arguments.
' Tests check codes and positions, not these words.
'
' Shared source: this module keeps to the profile of Target-Design 5.7.
Option Explicit

' The message of a diagnostic code with its arguments.
Public Function DiagnosticMessage(ByVal Code As Long, First As String, Second As String, Third As String) As String
    Select Case Code
    Case CodeProjectHeader
        DiagnosticMessage = "Expected the first line of a project file: UBE-Project 1"
    Case CodeProjectLine
        DiagnosticMessage = "Expected: Key = ""value"""
    Case CodeProjectKeyTwice
        DiagnosticMessage = "The key " & First & " may be given only once"
    Case CodeProjectName
        DiagnosticMessage = "Not a valid project name: " & First & " (letters A to Z, digits and _, not starting with a digit, at most 128 characters)"
    Case CodeProjectValue
        DiagnosticMessage = "Not a valid value for " & First & ": " & Second & " (expected " & Third & ")"
    Case CodeProjectLibraryStartup
        DiagnosticMessage = "A Library project has no Startup"
    Case CodeProjectKeyNotSupported
        DiagnosticMessage = "The key " & First & " is not supported yet"
    Case CodeProjectKeyUnknown
        DiagnosticMessage = "Unknown key: " & First
    Case CodeProjectKeyMissing
        DiagnosticMessage = "The project file has no " & First & " line"
    Case CodeProjectText
        DiagnosticMessage = First
    Case CodeProjectSourcePath
        DiagnosticMessage = "Not a valid source path: " & First
    Case CodeProjectSourceKind
        DiagnosticMessage = First
    Case CodeProjectSourceTwice
        DiagnosticMessage = "The source file is listed more than once: " & First
    Case CodeProjectSourceUnreadable
        DiagnosticMessage = "The source file " & First & " could not be read: " & Second
    Case CodeProjectNotLibrary
        DiagnosticMessage = "The standard library's project must be a Library named UBECore: " & First
    Case CodeProjectLibraryBuilt
        DiagnosticMessage = "A Library project cannot be built into a program; its source can be checked with a /dump option"
    Case CodeInvalidCharacter
        DiagnosticMessage = "Invalid character"
    Case CodeStringNotClosed
        DiagnosticMessage = "Expected: "" at the end of the string"
    Case CodeNameTooLong
        DiagnosticMessage = "Identifier too long"
    Case CodeContinuationNotLast
        DiagnosticMessage = "Nothing but spaces may follow a line continuation _"
    Case CodeSyntaxError
        DiagnosticMessage = "Syntax error"
    Case CodeExpected
        DiagnosticMessage = "Expected: " & First
    Case CodeClosingWithoutOpening, CodeOpeningWithoutClosing
        ' The words are VB6's own, such as "Next without For" and "Block If
        ' without End If", given by the parser.
        DiagnosticMessage = First
    Case CodeInvalidOutsideProcedure
        DiagnosticMessage = "Invalid outside procedure"
    Case CodeInvalidInsideProcedure
        DiagnosticMessage = "Invalid inside procedure"
    Case CodeNestingTooDeep
        DiagnosticMessage = "Nesting too deep for the bootstrap compiler"
    Case CodeOnlyAttributes
        DiagnosticMessage = "Only Attribute lines may stand in an Intrinsic procedure"
    Case CodeDirectiveIfNotClosed
        DiagnosticMessage = "You must terminate the # If block with an # EndIf"
    Case CodeDirectiveElseWithoutIf
        DiagnosticMessage = "An # Else clause must be preceded by an # If"
    Case CodeDirectiveWithoutIf
        DiagnosticMessage = "An # ElseIf, # Else, or # EndIf must be preceded by an # If clause"
    Case CodeDirectiveElseIfAfterElse
        DiagnosticMessage = "An # ElseIf must be preceded by an # If or # ElseIf and followed by an # Else or # EndIf"
    Case CodeDuplicateDefinition
        DiagnosticMessage = "Duplicate definition"
    Case CodeAmbiguousName
        DiagnosticMessage = "Ambiguous name detected: " & First
    Case CodeDuplicateDeclaration
        DiagnosticMessage = "Duplicate declaration in current scope"
    Case CodeDefTypeAfterDeclaration
        DiagnosticMessage = "Deftype statements must precede declarations"
    Case CodeForwardRecordReference
        DiagnosticMessage = "Forward reference to user-defined type"
    Case CodeCircularModules
        DiagnosticMessage = "Circular dependencies between modules"
    Case CodePrivateTypeInPublic
        DiagnosticMessage = "Private Enum and user defined types cannot be used as parameters or return types for public procedures, public data members, or fields of public user defined types"
    Case CodeRecordByVal
        DiagnosticMessage = "User-defined type may not be passed ByVal"
    Case CodeInvalidOptionalType
        DiagnosticMessage = "Invalid optional parameter type"
    Case CodeSelfReferencingType
        DiagnosticMessage = "Self-referencing types are not supported yet: " & First & " holds itself"
    Case CodeTypeNotDefined
        DiagnosticMessage = "User-defined type not defined"
    Case CodeModuleNotType
        DiagnosticMessage = "A module is not a valid type"
    Case CodeVariableNotDefined
        DiagnosticMessage = "Variable not defined"
    Case CodeMemberNotFound
        DiagnosticMessage = "Method or data member not found"
    Case CodeInvalidNew
        DiagnosticMessage = "Invalid use of New keyword"
    Case CodeInvalidConstantType
        DiagnosticMessage = "Invalid data type for constant"
    Case CodeInvalidFixedLength
        DiagnosticMessage = "Invalid length for fixed-length string"
    Case CodeRangeNoValues
        DiagnosticMessage = "Range has no values"
    Case CodeProcedureNotDefined
        DiagnosticMessage = "Sub or Function not defined"
    Case CodeArgumentNotOptional
        DiagnosticMessage = "Argument not optional"
    Case CodeWrongArgumentCount
        DiagnosticMessage = "Wrong number of arguments or invalid property assignment"
    Case CodeNamedArgumentNotFound
        DiagnosticMessage = "Named argument not found"
    Case CodeNamedArgumentTwice
        DiagnosticMessage = "Named argument already specified"
    Case CodeNamedParamArray
        DiagnosticMessage = "Argument in ParamArray may not be named"
    Case CodeByRefMismatch
        DiagnosticMessage = "ByRef argument type mismatch"
    Case CodeVariableRequired
        DiagnosticMessage = "Variable required - can't assign to this expression"
    Case CodeExpectedFunctionOrVariable
        DiagnosticMessage = "Expected Function or variable"
    Case CodeExpectedProcedure
        DiagnosticMessage = "Expected Sub, Function, or Property"
    Case CodeAssignToConstant
        DiagnosticMessage = "Assignment to constant not permitted"
    Case CodeAssignToFunction
        DiagnosticMessage = "Function call on left-hand side of assignment must return Variant or Object"
    Case CodeTypeMismatch
        DiagnosticMessage = "Type mismatch"
    Case CodeInvalidQualifier
        DiagnosticMessage = "Invalid qualifier"
    Case CodeUnqualifiedReference
        DiagnosticMessage = "Invalid or unqualified reference"
    Case CodeInvalidMe
        DiagnosticMessage = "Invalid use of Me keyword"
    Case CodeInvalidProperty
        DiagnosticMessage = "Invalid use of property"
    Case CodeReadOnlyProperty
        DiagnosticMessage = "Can't assign to read-only property"
    Case CodeLabelNotDefined
        DiagnosticMessage = "Label not defined"
    Case CodeForVariableInUse
        DiagnosticMessage = "For control variable already in use"
    Case CodeInvalidNextVariable
        DiagnosticMessage = "Invalid Next control variable reference"
    Case CodeExitNotAllowed
        ' VB6's words for each Exit, given by the binder.
        DiagnosticMessage = First
    Case CodeObjectRequired
        DiagnosticMessage = "Object required"
    Case CodeExpectedArray
        DiagnosticMessage = "Expected array"
    Case CodeWrongDimensions
        DiagnosticMessage = "Wrong number of dimensions"
    Case CodeAssignToArray
        DiagnosticMessage = "Can't assign to array"
    Case CodeInvalidWith
        DiagnosticMessage = "With object must be user-defined type, Object, or Variant"
    Case CodeConstantNotBuilt
        DiagnosticMessage = "Not built yet in a constant: " & First
    Case CodeConstantRequired
        DiagnosticMessage = "Constant expression required"
    Case Else
        If Code > CodeConstantError And Code < CodeConstantError + 1000 Then
            DiagnosticMessage = RunErrorText(Code - CodeConstantError)
        Else
            DiagnosticMessage = "Diagnostic " & Code
        End If
    End Select
End Function

' The message of a VB6 run-time error that a constant value fails with.
Private Function RunErrorText(ByVal Number As Long) As String
    Select Case Number
    Case 5
        RunErrorText = "Invalid procedure call or argument"
    Case 6
        RunErrorText = "Overflow"
    Case 11
        RunErrorText = "Division by zero"
    Case 13
        RunErrorText = "Type mismatch"
    Case 93
        RunErrorText = "Invalid pattern string"
    Case 94
        RunErrorText = "Invalid use of Null"
    Case 425
        RunErrorText = "Invalid use of object"
    Case Else
        RunErrorText = "Error " & Number
    End Select
End Function
