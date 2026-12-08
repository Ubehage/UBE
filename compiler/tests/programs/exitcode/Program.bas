Attribute VB_Name = "Program"
' Function Main() As Long gives the program's exit code (definition 3.9).
' VB6 has no such start, so expected.txt and exitcode.txt are written by hand.
Option Explicit

Function Main() As Long
    Show 1
    Main = 7
End Function
