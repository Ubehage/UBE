Attribute VB_Name = "CompilerWork"
' The compiler's parallel jobs (Target-Design 5.6, 6.19): HostWork.RunWork
' calls DoWork once for each work item of a job, on whatever thread the host
' chooses. A work item writes only its own result slot.
'
' Shared source: this module keeps to the profile of Target-Design 5.7.
Option Explicit

' The jobs.
Public Enum CompilerJob
    ' P0: read the bytes of one module file (SourceLoad.LoadModuleBytes).
    JobLoadFiles = 1
End Enum

' Runs work item Index (from 0) of a job.
Public Sub DoWork(ByVal Job As Long, ByVal Index As Long)
    Select Case Job
    Case JobLoadFiles
        SourceLoad.LoadModuleBytes Index
    End Select
End Sub
