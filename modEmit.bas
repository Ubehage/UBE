Attribute VB_Name = "modEmit"
'Writes a checked unit as LLVM IR text. Portable: the start-up code that ties the program to an
'operating system comes from the host (modHostBuild).
Option Explicit

'The IR name of the program's Main procedure.
Public Const IR_MAIN_NAME As String = "@""Main"""

'Returns the LLVM IR of the program's Main procedure. Function Main returns an i32; Sub Main returns nothing.
Public Function EmitProgram(Unit As SourceUnit, ByVal MainNode As Long) As String
  Dim Lines() As String
  Dim Count As Long
  Dim Statement As Long

  ReDim Lines(0 To 15) As String
  If (Unit.Nodes(MainNode).Kind = NODE_FUNCTION) Then
    AddLine Lines, Count, "define i32 " & IR_MAIN_NAME & "() {"
    AddLine Lines, Count, "entry:"
    AddLine Lines, Count, "  %Main = alloca i32"
    AddLine Lines, Count, "  store i32 0, ptr %Main"
    Statement = Unit.Nodes(MainNode).FirstChild
    Do While (Statement <> 0)
      If (Unit.Nodes(Statement).Kind = NODE_ASSIGNMENT) Then
        AddLine Lines, Count, "  store i32 " & NumberText(Unit, Unit.Nodes(Statement).Extra) & ", ptr %Main"
      End If
      Statement = Unit.Nodes(Statement).NextSibling
    Loop
    AddLine Lines, Count, "  %result = load i32, ptr %Main"
    AddLine Lines, Count, "  ret i32 %result"
  Else
    AddLine Lines, Count, "define void " & IR_MAIN_NAME & "() {"
    AddLine Lines, Count, "entry:"
    AddLine Lines, Count, "  ret void"
  End If
  AddLine Lines, Count, "}"
  ReDim Preserve Lines(0 To (Count - 1)) As String
  EmitProgram = Join(Lines, vbLf) & vbLf
End Function

'Adds a line to a list of lines, making room as needed.
Private Sub AddLine(Lines() As String, ByRef Count As Long, ByVal Text As String)
  If (Count > UBound(Lines)) Then ReDim Preserve Lines(0 To (Count * 2&)) As String
  Lines(Count) = Text
  Count = (Count + 1)
End Sub
