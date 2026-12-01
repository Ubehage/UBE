Attribute VB_Name = "Main"

' This module contains the entry point for the introductory console sample.

' Prints a greeting and a small arithmetic result, then exits successfully.
Sub Main()
    ' An apostrophe begins a comment, so this explanation is not executed.
    Dim ProductName As String
    Dim FirstNumber As Long
    Dim SecondNumber As Long
    Dim Result As Long

    ProductName = "UBE"
    FirstNumber = 2
    SecondNumber = 3
    Result = FirstNumber + SecondNumber

    Print "Hello, " & ProductName & "!"
    Print "Welcome to native Basic programming."
    Print "2 + 3 equals:";
    Print Result
End Sub
