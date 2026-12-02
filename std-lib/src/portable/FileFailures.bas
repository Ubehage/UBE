Attribute VB_Name = "FileFailures"
' Names the values that file operations report through their Failure argument.
' FILE-BYTES-CONTRACT.md in the std-lib folder defines them.

' The operation succeeded.
Public Const Success As Long = 0

' An argument is not valid, or an output overlaps another argument.
Public Const InvalidRequest As Long = 1

' The path is not valid.
Public Const InvalidPath As Long = 2

' The file could not be opened, or its size could not be read.
Public Const OpenFailed As Long = 3

' The file is larger than the caller allows.
Public Const TooLarge As Long = 4

' A read failed.
Public Const ReadFailed As Long = 5

' The file ended before the expected number of bytes.
Public Const PrematureEnd As Long = 6

' The file could not be closed. The caller still owns it.
Public Const CloseFailed As Long = 7

' Storage could not be allocated.
Public Const AllocationFailed As Long = 8

' The file token is not valid, or belongs to another owner.
Public Const InvalidToken As Long = 9

' The operation was cancelled.
Public Const Cancelled As Long = 10

' The file grew while it was being read.
Public Const InputGrew As Long = 11

' A required argument is missing.
Public Const MissingArgument As Long = 12

' The owner is in use.
Public Const OwnerBusy As Long = 13

' A write failed.
Public Const WriteFailed As Long = 15

' Written bytes could not be flushed to the file.
Public Const FlushFailed As Long = 16

' The file is open somewhere else in a way that does not allow this use.
Public Const FileInUse As Long = 20
