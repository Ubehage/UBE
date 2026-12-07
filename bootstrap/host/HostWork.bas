Attribute VB_Name = "HostWork"
' How the compiler's work is run (VB6 host, Target-Design 5.6 and 5.8). VB6
' code cannot survive a run-time error on a second thread (M15), so the seed
' does all work on the calling thread. Shared code reports each phase and
' work item through Heartbeat; the host remembers it for the message of an
' internal compiler error.
'
' A test build (built with the conditional constant TestBuild = 1) accepts
' /testfault:<phase>, /testfault:<phase>:outofmemory and
' /testfault:<phase>:outofstack, which raise error 5, or provoke a real VB6
' error 7 (out of memory) or 28 (out of stack), at the start of that phase, so
' that a gate can check the report (5.8, Tests). <phase> is the phase's name
' from CompilerCommand.PhaseName without spaces, in any case.
'
' RunWork runs a job's work items (CompilerWork.DoWork) one after another on
' the calling thread, in the order of their indexes.
Option Explicit

Private PhaseNow As Long
Private ItemNow As Long

#If TestBuild Then
Private FaultPhase As Long
Private FaultOutOfMemory As Boolean
Private FaultOutOfStack As Boolean
' Written after each return of RecurseWithoutEnd, so its call is not in tail
' position.
Private DeepestReturn As Long
#End If

' Runs work items 0 to Count - 1 of a job. Returns False when the build was
' cancelled; the seed's builds are never cancelled.
Public Function RunWork(ByVal Job As Long, ByVal Count As Long) As Boolean
    Dim Index As Long
    For Index = 0 To Count - 1
        CompilerWork.DoWork Job, Index
    Next
    RunWork = True
End Function

' Tells whether the build has been cancelled. Nothing cancels the seed.
Public Function CancelRequested() As Boolean
    CancelRequested = False
End Function

' Called by shared code at the end of every sequential phase. In the seed a
' run-time error never passes silently (it goes to HostEntry's handler), so
' a phase that returns has succeeded.
Public Function PhaseSucceeded(ByVal Phase As Long) As Boolean
    PhaseSucceeded = True
End Function

' Called by shared code at the start of every phase and work item.
Public Sub Heartbeat(ByVal Phase As Long, ByVal Item As Long)
    PhaseNow = Phase
    ItemNow = Item
#If TestBuild Then
    If Phase = FaultPhase Then RaiseTestFault
#End If
End Sub

' The phase of the latest heartbeat, 0 before the first.
Public Function CurrentPhase() As Long
    CurrentPhase = PhaseNow
End Function

' The work item of the latest heartbeat.
Public Function CurrentItem() As Long
    CurrentItem = ItemNow
End Function

#If TestBuild Then
' Takes every /testfault option out of the arguments and remembers the
' phase it names. An unknown phase is reported and ignored.
Public Sub TakeTestFault(Arguments() As String)
    Dim Index As Long
    Dim Kept As Long
    Dim Key As String
    Dim Phase As Long
    Kept = 0
    For Index = 0 To UBound(Arguments)
        If Index > 0 And LCase$(Left$(Arguments(Index), 11)) = "/testfault:" Then
            Key = LCase$(Mid$(Arguments(Index), 12))
            FaultOutOfMemory = False
            FaultOutOfStack = False
            If Right$(Key, 12) = ":outofmemory" Then
                FaultOutOfMemory = True
                Key = Left$(Key, Len(Key) - 12)
            ElseIf Right$(Key, 11) = ":outofstack" Then
                FaultOutOfStack = True
                Key = Left$(Key, Len(Key) - 11)
            End If
            FaultPhase = 0
            For Phase = 1 To 1000
                If Len(CompilerCommand.PhaseName(Phase)) = 0 Then Exit For
                If Replace(LCase$(CompilerCommand.PhaseName(Phase)), " ", "") = Key Then
                    FaultPhase = Phase
                    Exit For
                End If
            Next
            If FaultPhase = 0 Then HostConsole.WriteError "test build: /testfault names no phase: " & Arguments(Index) & vbCrLf
        Else
            Arguments(Kept) = Arguments(Index)
            Kept = Kept + 1
        End If
    Next
    ReDim Preserve Arguments(0 To Kept - 1)
End Sub

' Raises the test fault: error 5; a real error 7 from asking VB6 for an
' array of 40 GB, which a 32-bit process can never hold; or a real error 28
' from recursion without end.
Private Sub RaiseTestFault()
    Dim Huge() As Long
    If FaultOutOfMemory Then
        ReDim Huge(1 To 100000, 1 To 100000)
    ElseIf FaultOutOfStack Then
        RecurseWithoutEnd 0
    Else
        Err.Raise 5
    End If
End Sub

' Calls itself until VB6 runs out of stack (error 28, "Out of stack space").
' The call is not the procedure's last act: VB6's native code turns a call in
' tail position into a loop (measured 2026-12-06: the counter overflowed with
' error 6 instead), so the depth is stored after the call returns.
Private Sub RecurseWithoutEnd(ByVal Depth As Long)
    If Depth >= 0 Then RecurseWithoutEnd Depth + 1
    DeepestReturn = Depth
End Sub
#End If
