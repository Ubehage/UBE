Attribute VB_Name = "HostLimits"
' How deep the compiler's recursive walks may go in the seed (VB6 host,
' Target-Design 5.6 and 5.8 rule 5). The seed runs on VB6's 1 MiB stack, so
' each walk (parser, binder, constant folder, lowering, emission) checks its
' depth against MaxNesting and reports "nesting too deep for the bootstrap
' compiler" instead of running out of stack. The UBE build has no such limit.
'
' The values are the design's stated ones. Section 12 of the design sets them
' from the seed's measured stack use per level of each walk; that measurement
' needs the walks and is made when they exist.
Option Explicit

' The kinds of nesting a walk can count.
Public Enum NestingKind
    NestingBlocks = 1
    NestingExpressions = 2
End Enum

' The deepest nesting of the given kind the seed accepts.
Public Function MaxNesting(ByVal Kind As NestingKind) As Long
    Select Case Kind
    Case NestingBlocks
        MaxNesting = 256
    Case NestingExpressions
        MaxNesting = 512
    End Select
End Function
