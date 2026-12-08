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
    ' P1: one module's bytes to text and its line table (SourceLoad.DecodeModule).
    JobDecodeFiles = 2
    ' P3: one module's tokens (SourceLoad.ScanModule).
    JobScanFiles = 3
    ' P4: one module's syntax tree (SourceLoad.ParseModule).
    JobParseFiles = 4
    ' P5: one module's names and symbols (SourceLoad.CollectModule).
    JobCollectFiles = 5
    ' P7: one procedure's bound tree (SourceLoad.BindProcedure).
    JobBindProcedures = 6
End Enum

' Runs work item Index (from 0) of a job.
Public Sub DoWork(ByVal Job As Long, ByVal Index As Long)
    Select Case Job
    Case JobLoadFiles
        SourceLoad.LoadModuleBytes Index
    Case JobDecodeFiles
        SourceLoad.DecodeModule Index
    Case JobScanFiles
        SourceLoad.ScanModule Index
    Case JobParseFiles
        SourceLoad.ParseModule Index
    Case JobCollectFiles
        SourceLoad.CollectModule Index
    Case JobBindProcedures
        SourceLoad.BindProcedure Index
    End Select
End Sub
