UBE SOURCE 1 MODULE
Attribute UBE_Name = "ErrorNumbers"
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
