Attribute VB_Name = "ProbeVariant"
' Writes a probe result that is held in a Variant: its error, or its TypeName, VarType and
' value. The value is written without regional settings (Str$), so the line is the same on
' every machine. Probes of Variant behaviour use it beside ProbeOutput; probes that run on
' the UBE compiler before Variant exists (Target-Design 9.2) do not.
Option Explicit

' Writes one result: "E<number>" when Err holds an error (the caller ran the operation
' under On Error Resume Next), else "TypeName/VarType/value". Clears Err.
Public Sub Rv(Name As String, V As Variant)
    Dim E As Long
    E = Err.Number
    On Error Resume Next
    If E <> 0 Then
        RText Name, "E" & E
    Else
        RText Name, TypeName(V) & "/" & VarType(V) & "/" & ValueText(V)
    End If
    Err.Clear
End Sub

' A value as text, without regional settings: Str$ for numbers, a date as its number.
Public Function ValueText(V As Variant) As String
    On Error Resume Next
    Select Case VarType(V)
    Case vbEmpty
        ValueText = "Empty"
    Case vbNull
        ValueText = "Null"
    Case vbBoolean
        If V Then ValueText = "True" Else ValueText = "False"
    Case vbString
        ValueText = """" & V & """"
    Case vbObject
        If V Is Nothing Then ValueText = "Nothing" Else ValueText = "Object"
    Case vbError
        ValueText = "Error"
    Case vbDate
        ValueText = "date" & Str$(CDbl(V))
    Case Else
        ValueText = Trim$(Str$(V))
    End Select
End Function
