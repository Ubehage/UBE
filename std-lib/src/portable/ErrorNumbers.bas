Attribute VB_Name = "ErrorNumbers"
' Names the runtime error numbers recorded in Err. The numbers are the classic Visual Basic ones.

' An argument or request is not valid.
Public Const InvalidProcedureCall As Long = 5

' A value does not fit its destination.
Public Const Overflow As Long = 6

' Storage could not be allocated.
Public Const OutOfMemory As Long = 7

' An index or span lies outside its storage.
Public Const SubscriptOutOfRange As Long = 9

' A division has a zero divisor.
Public Const DivisionByZero As Long = 11

' A value or text cannot be converted to the required type.
Public Const TypeMismatch As Long = 13

' A file or device operation failed.
Public Const DeviceIOError As Long = 57

' The file to create already exists.
Public Const FileAlreadyExists As Long = 58

' A file number is not open, or is not a file number.
Public Const BadFileNameOrNumber As Long = 52

' The file does not exist.
Public Const FileNotFound As Long = 53

' A file is used in a way that what it was opened for does not allow.
Public Const BadFileMode As Long = 54

' The file number is already open.
Public Const FileAlreadyOpen As Long = 55

' A read was asked for at the end of the file.
Public Const InputPastEndOfFile As Long = 62

' A value does not fit in a record of a Random file.
Public Const BadRecordLength As Long = 59

' A position or a record number below 1.
Public Const BadRecordNumber As Long = 63

' No file number is free.
Public Const TooManyFiles As Long = 67

' The path names a folder, or the file cannot be opened.
Public Const PathFileAccessError As Long = 75

' The folder of the path does not exist.
Public Const PathNotFound As Long = 76
