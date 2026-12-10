Attribute VB_Name = "Strings"
'VB6's strings (VBA.Strings), as UBE library code. A String is the address of its characters (UTF-16, with a
'0 after the last), or 0 for the empty string; the LongLong just before the characters is their number. The
'compiler calls the Private procedures here for every String: a value stored is a new copy (StringCopy), a
'value replaced or a procedure's local String at its end is freed (StringFree). Memory is asked for, given
'back, copied and compared through the module Platform (std-lib\win-lib on Windows), so nothing here is tied
'to one system.
Option Explicit

'Returns a new copy of a String (an empty one stays 0). Without memory for it: error 7 (Out of memory).
Private Function StringCopy(ByVal Text As LongPtr) As LongPtr
  Dim Length As LongLong
  Dim Block As LongPtr

  If (Text = 0) Then Exit Function
  Call PlatformCopy(VarPtr(Length), (Text - 8), 8)
  Block = PlatformAllocate(((Length * 2) + 10))
  If (Block = 0) Then Err.Raise 7
  Call PlatformCopy(Block, VarPtr(Length), 8)
  Call PlatformCopy((Block + 8), Text, ((Length * 2) + 2))
  StringCopy = (Block + 8)
End Function

'Gives back the memory of a String made by StringCopy (0 is nothing to free).
Private Sub StringFree(ByVal Text As LongPtr)
  If (Text <> 0) Then Call PlatformFree(Text - 8)
End Sub

'Returns the number of characters of a String (VB6: Len).
Private Function StringLength(ByVal Text As LongPtr) As LongLong
  Dim Length As LongLong

  If (Text = 0) Then Exit Function
  Call PlatformCopy(VarPtr(Length), (Text - 8), 8)
  StringLength = Length
End Function

'Returns a new String of Length characters (not 0), still to be filled in (its 0 at the end is written), or
'0 without memory for it: the routine the compiler called raises error 7 then (an error raised here would
'only end the caller's statement, not the caller). A length whose bytes would not fit a LongLong is no memory
'there is.
Private Function StringMake(ByVal Length As LongLong) As LongPtr
  Dim Block As LongPtr
  Dim Zero As Integer

  If (Length > 4611686018427387000) Then Exit Function
  Block = PlatformAllocate(((Length * 2) + 10))
  If (Block = 0) Then Exit Function
  Call PlatformCopy(Block, VarPtr(Length), 8)
  Call PlatformCopy((Block + 8 + (Length * 2)), VarPtr(Zero), 2)
  StringMake = (Block + 8)
End Function

'Returns a new String of two joined (VB6: First & Second).
Private Function StringJoin(ByVal First As LongPtr, ByVal Second As LongPtr) As LongPtr
  Dim FirstLength As LongLong
  Dim SecondLength As LongLong
  Dim Text As LongPtr

  FirstLength = StringLength(First)
  SecondLength = StringLength(Second)
  If ((FirstLength + SecondLength) = 0) Then Exit Function
  Text = StringMake(FirstLength + SecondLength)
  If (Text = 0) Then Err.Raise 7
  If (FirstLength > 0) Then Call PlatformCopy(Text, First, (FirstLength * 2))
  If (SecondLength > 0) Then Call PlatformCopy((Text + (FirstLength * 2)), Second, (SecondLength * 2))
  StringJoin = Text
End Function

'Returns a whole number as a new String in decimal, with a minus sign when it is negative (VB6: & and CStr).
Private Function StringFromWhole(ByVal Number As LongLong) As LongPtr
  Dim Digits(0 To 19) As Integer
  Dim Units(0 To 20) As Integer
  Dim Count As Long
  Dim Rest As LongLong
  Dim Length As LongLong
  Dim Text As LongPtr
  Dim Index As Long

  'The remainder keeps the sign of Number, so the smallest LongLong needs no negation.
  Rest = Number
  Do
    Digits(Count) = (48 + Abs(Rest Mod 10))
    Rest = (Rest \ 10)
    Count = (Count + 1)
  Loop While (Rest <> 0)
  Length = Count
  If (Number < 0) Then Length = (Length + 1)
  'The characters in their order (the digits came last first), then copied at once.
  If (Number < 0) Then Units(0) = 45
  For Index = 0 To (Count - 1)
    Units(Length - 1 - Index) = Digits(Index)
  Next Index
  Text = StringMake(Length)
  If (Text = 0) Then Err.Raise 7
  Call PlatformCopy(Text, VarPtr(Units(0)), (Length * 2))
  StringFromWhole = Text
End Function

'Returns a new String of Count characters (not 0) of Text from its character Start (0 is the first), which
'are there; 0 without memory for it (the caller raises error 7, as for StringMake).
Private Function StringPart(ByVal Text As LongPtr, ByVal Start As LongLong, ByVal Count As LongLong) As LongPtr
  Dim Part As LongPtr

  Part = StringMake(Count)
  If (Part = 0) Then Exit Function
  Call PlatformCopy(Part, (Text + (Start * 2)), (Count * 2))
  StringPart = Part
End Function

'Returns the characters of Text from Start (1 is the first) on, at most Length of them (VB6: Mid$; the
'compiler passes the largest LongLong when the length is left out). A start below 1 or a length below 0 is
'error 5 (VB6); a start past the end gives "". Without memory: error 7.
Private Function StringMid(ByVal Text As LongPtr, ByVal Start As LongLong, ByVal Length As LongLong) As LongPtr
  Dim Total As LongLong
  Dim Rest As LongLong

  If ((Start < 1) Or (Length < 0)) Then Err.Raise 5
  Total = StringLength(Text)
  If (Start > Total) Then Exit Function
  Rest = ((Total - Start) + 1)
  If (Length > Rest) Then Length = Rest
  If (Length = 0) Then Exit Function
  StringMid = StringPart(Text, (Start - 1), Length)
  If (StringMid = 0) Then Err.Raise 7
End Function

'Returns the first Count characters of Text, or all of it when it has fewer (VB6: Left$). A count below 0 is
'error 5 (VB6). Without memory: error 7.
Private Function StringLeft(ByVal Text As LongPtr, ByVal Count As LongLong) As LongPtr
  Dim Total As LongLong

  If (Count < 0) Then Err.Raise 5
  Total = StringLength(Text)
  If (Count > Total) Then Count = Total
  If (Count = 0) Then Exit Function
  StringLeft = StringPart(Text, 0, Count)
  If (StringLeft = 0) Then Err.Raise 7
End Function

'Returns the last Count characters of Text, or all of it when it has fewer (VB6: Right$). A count below 0 is
'error 5 (VB6). Without memory: error 7.
Private Function StringRight(ByVal Text As LongPtr, ByVal Count As LongLong) As LongPtr
  Dim Total As LongLong

  If (Count < 0) Then Err.Raise 5
  Total = StringLength(Text)
  If (Count > Total) Then Count = Total
  If (Count = 0) Then Exit Function
  StringRight = StringPart(Text, (Total - Count), Count)
  If (StringRight = 0) Then Err.Raise 7
End Function

'Returns the code of the first character of Text, 0 to 65535 (VB6: AscW, which gives -32768 to 32767; owner,
'2026-12-09). An empty String is error 5 (VB6).
Private Function StringAscW(ByVal Text As LongPtr) As Long
  Dim Unit As Integer

  If (Text = 0) Then Err.Raise 5
  Call PlatformCopy(VarPtr(Unit), Text, 2)
  StringAscW = (Unit And 65535)
End Function

'Returns a String of the one character whose code is Code (VB6: ChrW$): -32768 to 65535, where -1 is the
'same as 65535; anything else is error 5 (VB6). Without memory: error 7.
Private Function StringChrW(ByVal Code As LongLong) As LongPtr
  Dim Unit As Integer
  Dim Text As LongPtr

  If ((Code < -32768) Or (Code > 65535)) Then Err.Raise 5
  If (Code > 32767) Then Code = (Code - 65536)
  Unit = Code
  Text = StringMake(1)
  If (Text = 0) Then Err.Raise 7
  Call PlatformCopy(Text, VarPtr(Unit), 2)
  StringChrW = Text
End Function

'Returns a String of Count times the first character of Text (VB6: String$ with a String). A count below 0
'or an empty Text is error 5 (VB6). Without memory: error 7.
Private Function StringRepeat(ByVal Count As LongLong, ByVal Text As LongPtr) As LongPtr
  Dim Unit As Integer

  If ((Count < 0) Or (Text = 0)) Then Err.Raise 5
  If (Count = 0) Then Exit Function
  Call PlatformCopy(VarPtr(Unit), Text, 2)
  StringRepeat = StringFill(Count, Unit)
  If (StringRepeat = 0) Then Err.Raise 7
End Function

'Returns a String of Count times the character whose code is Code, 0 to 65535 (String$ with a number: a
'Unicode character, owner 2026-12-09; VB6 reads it through the code page). A count below 0 or a code outside
'0 to 65535 is error 5. Without memory: error 7.
Private Function StringRepeatCode(ByVal Count As LongLong, ByVal Code As LongLong) As LongPtr
  Dim Unit As Integer

  If ((Count < 0) Or (Code < 0) Or (Code > 65535)) Then Err.Raise 5
  If (Count = 0) Then Exit Function
  If (Code > 32767) Then Code = (Code - 65536)
  Unit = Code
  StringRepeatCode = StringFill(Count, Unit)
  If (StringRepeatCode = 0) Then Err.Raise 7
End Function

'Returns a new String of Count (not 0) times one UTF-16 unit, or 0 without memory for it (the caller raises
'error 7, as for StringMake).
Private Function StringFill(ByVal Count As LongLong, ByVal Unit As Integer) As LongPtr
  Dim Result As LongPtr
  Dim Done As LongLong
  Dim Chunk As LongLong

  Result = StringMake(Count)
  If (Result = 0) Then Exit Function
  Call PlatformCopy(Result, VarPtr(Unit), 2)
  'The characters made so far are copied after themselves, so it takes few copies.
  Done = 1
  Do While (Done < Count)
    Chunk = Done
    If (Chunk > (Count - Done)) Then Chunk = (Count - Done)
    Call PlatformCopy((Result + (Done * 2)), Result, (Chunk * 2))
    Done = (Done + Chunk)
  Loop
  StringFill = Result
End Function

'Puts the characters of Value into Text from its character Start (1 is the first) on, at most Length of them
'and no more than Text has from there, so Text keeps its length (VB6: the Mid$ statement). Text's characters
'are its variable's own, so they change where they are; Value may be part of Text (the copy handles that). A
'start below 1 or past the end (also of an empty Text), or a length below 0, is error 5 (VB6). Returns 0: the
'compiler calls it as a Function.
Private Function StringPut(ByVal Text As LongPtr, ByVal Start As LongLong, ByVal Length As LongLong, ByVal Value As LongPtr) As Long
  Dim Total As LongLong
  Dim Count As LongLong

  Total = StringLength(Text)
  If ((Start < 1) Or (Start > Total) Or (Length < 0)) Then Err.Raise 5
  Count = StringLength(Value)
  If (Count > Length) Then Count = Length
  If (Count > ((Total - Start) + 1)) Then Count = ((Total - Start) + 1)
  If (Count > 0) Then Call PlatformCopy((Text + ((Start - 1) * 2)), Value, (Count * 2))
End Function

'Compares two Strings unit by unit (VB6's binary comparison): -1 when First comes before Second, 0 when they
'are equal, 1 when it comes after. A String that is the start of a longer one comes before it.
Private Function StringCompare(ByVal First As LongPtr, ByVal Second As LongPtr) As Long
  Dim FirstLength As LongLong
  Dim SecondLength As LongLong
  Dim Shorter As LongLong
  Dim Index As LongLong
  Dim UnitA As Integer
  Dim UnitB As Integer

  FirstLength = StringLength(First)
  SecondLength = StringLength(Second)
  If (FirstLength < SecondLength) Then Shorter = FirstLength Else Shorter = SecondLength
  If (Shorter > 0) Then
    'The first unit that differs: the system counts the bytes that are the same.
    Index = (PlatformCompare(First, Second, (Shorter * 2)) \ 2)
    If (Index < Shorter) Then
      Call PlatformCopy(VarPtr(UnitA), (First + (Index * 2)), 2)
      Call PlatformCopy(VarPtr(UnitB), (Second + (Index * 2)), 2)
      If ((UnitA And 65535) < (UnitB And 65535)) Then StringCompare = -1 Else StringCompare = 1
      Exit Function
    End If
  End If
  If (FirstLength < SecondLength) Then
    StringCompare = -1
  ElseIf (FirstLength > SecondLength) Then
    StringCompare = 1
  End If
End Function

'Returns where Part is first found in Text from character Start on (1 is the first), or 0 (VB6: InStr, a
'binary comparison; measured 2026-12-10). A start below 1 is error 5. An empty Part is found at Start when
'Text has characters, even past its end, and nowhere in an empty Text (VB6). VB6's error 5 from a start of
'2147483647 on is a 32-bit limit; here such a start is past the end.
Private Function StringFind(ByVal Start As LongLong, ByVal Text As LongPtr, ByVal Part As LongPtr) As LongLong
  Dim TextLength As LongLong
  Dim PartLength As LongLong
  Dim Index As LongLong
  Dim Last As LongLong
  Dim First As Long

  If (Start < 1) Then Err.Raise 5
  TextLength = StringLength(Text)
  If (TextLength = 0) Then Exit Function
  PartLength = StringLength(Part)
  If (PartLength = 0) Then
    StringFind = Start
    Exit Function
  End If
  If (PartLength > TextLength) Then Exit Function
  Last = (TextLength - PartLength)
  If ((Start - 1) > Last) Then Exit Function
  'Where the first character matches, the system compares the rest.
  First = StringUnitAt(Part, 0)
  For Index = (Start - 1) To Last
    If (StringUnitAt(Text, Index) = First) Then
      If (PlatformCompare((Text + (Index * 2)), Part, (PartLength * 2)) = (PartLength * 2)) Then
        StringFind = (Index + 1)
        Exit Function
      End If
    End If
  Next Index
End Function

'Returns the elements of a String array joined, Separator between every two (VB6: Join). Place holds the
'address of the array's block (0: a dynamic array without elements, which gives "" as in VB6). An array of
'more than one dimension is error 5 (VB6, measured 2026-12-10). Without memory: error 7.
Private Function StringJoinArray(ByVal Place As LongPtr, ByVal Separator As LongPtr) As LongPtr
  Dim Fault As Long

  StringJoinArray = StringJoinElements(Place, Separator, Fault)
  If (Fault <> 0) Then Err.Raise Fault
End Function

'Returns the elements of a String array joined with a space between every two (VB6: Join without its
'separator). The space is a String of this routine's own: its length, then the character and the 0 after it.
Private Function StringJoinSpaced(ByVal Place As LongPtr) As LongPtr
  Dim Space(0 To 1) As LongLong
  Dim Fault As Long

  Space(0) = 1
  Space(1) = 32
  StringJoinSpaced = StringJoinElements(Place, VarPtr(Space(1)), Fault)
  If (Fault <> 0) Then Err.Raise Fault
End Function

'Does the work of StringJoinArray: the result is made once. An error number goes into Fault (5 or 7), the
'result is then 0.
Private Function StringJoinElements(ByVal Place As LongPtr, ByVal Separator As LongPtr, ByRef Fault As Long) As LongPtr
  Dim Block As LongPtr
  Dim Dimensions As LongLong
  Dim Count As LongLong
  Dim Elements As LongPtr
  Dim Item As LongPtr
  Dim Index As LongLong
  Dim Length As LongLong
  Dim SeparatorLength As LongLong
  Dim ItemLength As LongLong
  Dim Text As LongPtr
  Dim Position As LongLong

  Call PlatformCopy(VarPtr(Block), Place, 8)
  If (Block = 0) Then Exit Function
  Call PlatformCopy(VarPtr(Dimensions), Block, 8)
  If (Dimensions <> 1) Then
    Fault = 5
    Exit Function
  End If
  Call PlatformCopy(VarPtr(Count), (Block + 8), 8)
  If (Count = 0) Then Exit Function
  Call PlatformCopy(VarPtr(Elements), (Block + 32), 8)
  SeparatorLength = StringLength(Separator)
  Length = (SeparatorLength * (Count - 1))
  For Index = 0 To (Count - 1)
    Call PlatformCopy(VarPtr(Item), (Elements + (Index * 8)), 8)
    Length = (Length + StringLength(Item))
  Next Index
  If (Length = 0) Then Exit Function
  Text = StringMake(Length)
  If (Text = 0) Then
    Fault = 7
    Exit Function
  End If
  For Index = 0 To (Count - 1)
    If ((Index > 0) And (SeparatorLength > 0)) Then
      Call PlatformCopy((Text + (Position * 2)), Separator, (SeparatorLength * 2))
      Position = (Position + SeparatorLength)
    End If
    Call PlatformCopy(VarPtr(Item), (Elements + (Index * 8)), 8)
    ItemLength = StringLength(Item)
    If (ItemLength > 0) Then
      Call PlatformCopy((Text + (Position * 2)), Item, (ItemLength * 2))
      Position = (Position + ItemLength)
    End If
  Next Index
  StringJoinElements = Text
End Function

'Returns the hex digits of a whole number (VB6: Hex$), upper case, without leading zeros ("0" for 0). A negative
'number shows Bits bits (8, 16, 32 or 64) in two's complement: its declared type's, or 64 for a number written
'or calculated (owner, 2026-12-10). Without memory: error 7.
Private Function StringHex(ByVal Number As LongLong, ByVal Bits As LongLong) As LongPtr
  Dim Digits(0 To 15) As Integer
  Dim Units(0 To 15) As Integer
  Dim Count As Long
  Dim Rest As LongLong
  Dim Power As LongLong
  Dim Digit As Long
  Dim Text As LongPtr
  Dim Index As Long

  Rest = Number
  If ((Rest < 0) And (Bits < 64)) Then
    Power = 1
    For Index = 1 To Bits
      Power = (Power * 2)
    Next Index
    Rest = (Rest + Power)
  End If
  'Four bits at a time from the right; a negative rest is moved on as if it had no sign (2^60 is 2^64 / 16).
  Do
    Digit = (Rest And 15)
    If (Digit < 10) Then Digits(Count) = (48 + Digit) Else Digits(Count) = (55 + Digit)
    Count = (Count + 1)
    Rest = ((Rest - Digit) \ 16)
    If (Rest < 0) Then Rest = (Rest + 1152921504606846976)
    If (Rest = 0) Then Exit Do
  Loop
  For Index = 0 To (Count - 1)
    Units(Count - 1 - Index) = Digits(Index)
  Next Index
  Text = StringMake(Count)
  If (Text = 0) Then Err.Raise 7
  Call PlatformCopy(Text, VarPtr(Units(0)), (Count * 2))
  StringHex = Text
End Function

'Returns the standard text of an error number (VB6's texts, measured 2026-12-10 for 1 to 65535): "" for 0,
'"Automation error" below 0, "Application-defined or object-defined error" for a number without a text of its
'own (Err.Description; owner, 2026-12-10: the text matches the number).
Private Function StringErrorText(ByVal Number As LongLong) As String
  If (Number = 0) Then Exit Function
  If (Number < 0) Then
    StringErrorText = "Automation error"
    Exit Function
  End If
  Select Case Number
    Case 3
      StringErrorText = "Return without GoSub"
    Case 5
      StringErrorText = "Invalid procedure call or argument"
    Case 6
      StringErrorText = "Overflow"
    Case 7
      StringErrorText = "Out of memory"
    Case 9
      StringErrorText = "Subscript out of range"
    Case 10
      StringErrorText = "This array is fixed or temporarily locked"
    Case 11
      StringErrorText = "Division by zero"
    Case 13
      StringErrorText = "Type mismatch"
    Case 14
      StringErrorText = "Out of string space"
    Case 16
      StringErrorText = "Expression too complex"
    Case 17
      StringErrorText = "Can't perform requested operation"
    Case 18
      StringErrorText = "User interrupt occurred"
    Case 20
      StringErrorText = "Resume without error"
    Case 28
      StringErrorText = "Out of stack space"
    Case 35
      StringErrorText = "Sub or Function not defined"
    Case 47
      StringErrorText = "Too many DLL application clients"
    Case 48
      StringErrorText = "Error in loading DLL"
    Case 49
      StringErrorText = "Bad DLL calling convention"
    Case 51
      StringErrorText = "Internal error"
    Case 52
      StringErrorText = "Bad file name or number"
    Case 53
      StringErrorText = "File not found"
    Case 54
      StringErrorText = "Bad file mode"
    Case 55
      StringErrorText = "File already open"
    Case 57
      StringErrorText = "Device I/O error"
    Case 58
      StringErrorText = "File already exists"
    Case 59
      StringErrorText = "Bad record length"
    Case 61
      StringErrorText = "Disk full"
    Case 62
      StringErrorText = "Input past end of file"
    Case 63
      StringErrorText = "Bad record number"
    Case 67
      StringErrorText = "Too many files"
    Case 68
      StringErrorText = "Device unavailable"
    Case 70
      StringErrorText = "Permission denied"
    Case 71
      StringErrorText = "Disk not ready"
    Case 74
      StringErrorText = "Can't rename with different drive"
    Case 75
      StringErrorText = "Path/File access error"
    Case 76
      StringErrorText = "Path not found"
    Case 91
      StringErrorText = "Object variable or With block variable not set"
    Case 92
      StringErrorText = "For loop not initialized"
    Case 93
      StringErrorText = "Invalid pattern string"
    Case 94
      StringErrorText = "Invalid use of Null"
    Case 96
      StringErrorText = "Unable to sink events of object because the object is already firing events to the maximum number of event receivers that it supports"
    Case 97
      StringErrorText = "Can not call friend function on object which is not an instance of defining class"
    Case 98
      StringErrorText = "A property or method call cannot include a reference to a private object, either as an argument or as a return value"
    Case 321
      StringErrorText = "Invalid file format"
    Case 322
      StringErrorText = "Can't create necessary temporary file"
    Case 325
      StringErrorText = "Invalid format in resource file"
    Case 380
      StringErrorText = "Invalid property value"
    Case 381
      StringErrorText = "Invalid property array index"
    Case 382
      StringErrorText = "Set not supported at runtime"
    Case 383
      StringErrorText = "Set not supported (read-only property)"
    Case 385
      StringErrorText = "Need property array index"
    Case 387
      StringErrorText = "Set not permitted"
    Case 393
      StringErrorText = "Get not supported at runtime"
    Case 394
      StringErrorText = "Get not supported (write-only property)"
    Case 422
      StringErrorText = "Property not found"
    Case 423
      StringErrorText = "Property or method not found"
    Case 424
      StringErrorText = "Object required"
    Case 429
      StringErrorText = "ActiveX component can't create object"
    Case 430
      StringErrorText = "Class does not support Automation or does not support expected interface"
    Case 432
      StringErrorText = "File name or class name not found during Automation operation"
    Case 438
      StringErrorText = "Object doesn't support this property or method"
    Case 440
      StringErrorText = "Automation error"
    Case 442
      StringErrorText = "Connection to type library or object library for remote process has been lost. Press OK for dialog to remove reference."
    Case 443
      StringErrorText = "Automation object does not have a default value"
    Case 445
      StringErrorText = "Object doesn't support this action"
    Case 446
      StringErrorText = "Object doesn't support named arguments"
    Case 447
      StringErrorText = "Object doesn't support current locale setting"
    Case 448
      StringErrorText = "Named argument not found"
    Case 449
      StringErrorText = "Argument not optional"
    Case 450
      StringErrorText = "Wrong number of arguments or invalid property assignment"
    Case 451
      StringErrorText = "Property let procedure not defined and property get procedure did not return an object"
    Case 452
      StringErrorText = "Invalid ordinal"
    Case 453
      StringErrorText = "Specified DLL function not found"
    Case 454
      StringErrorText = "Code resource not found"
    Case 455
      StringErrorText = "Code resource lock error"
    Case 457
      StringErrorText = "This key is already associated with an element of this collection"
    Case 458
      StringErrorText = "Variable uses an Automation type not supported in Visual Basic"
    Case 459
      StringErrorText = "Object or class does not support the set of events"
    Case 460
      StringErrorText = "Invalid clipboard format"
    Case 461
      StringErrorText = "Method or data member not found"
    Case 462
      StringErrorText = "The remote server machine does not exist or is unavailable"
    Case 463
      StringErrorText = "Class not registered on local machine"
    Case 481
      StringErrorText = "Invalid picture"
    Case 482
      StringErrorText = "Printer error"
    Case 735
      StringErrorText = "Can't save file to TEMP"
    Case 744
      StringErrorText = "Search text not found"
    Case 746
      StringErrorText = "Replacements too long"
    Case Else
      StringErrorText = "Application-defined or object-defined error"
  End Select
End Function

'Returns the Long a String reads as (VB6: CLng of a String), by the rules of StringToWhole, the same on every
'PC (VB6 uses the regional settings). Beyond a Long: error 6 (Overflow).
Private Function StringToLong(ByVal Text As LongPtr) As LongLong
  Dim Number As LongLong
  Dim Fault As Long

  Number = StringReadWhole(Text, Fault)
  If (Fault <> 0) Then Err.Raise Fault
  If ((Number < (-2147483647 - 1)) Or (Number > 2147483647)) Then Err.Raise 6
  StringToLong = Number
End Function

'Returns the whole number a String reads as (a String stored in a whole-number variable). The rules are the
'same on every PC (owner, 2026-12-09; VB6 uses the regional settings): spaces or tabs around, a sign (spaces
'may follow it), then decimal digits with "." as the decimal point and an exponent (E), rounded to even as
'VB6 does ("2.5" is 2), or &H and hex digits or &O and octal digits read as in a program (by their size,
'"&HFFFF" is -1; a type character %, & or && sets the size). Anything else is error 13 (VB6: Type mismatch),
'a number beyond a LongLong error 6 (Overflow); the compiler checks the variable's own range.
Private Function StringToWhole(ByVal Text As LongPtr) As LongLong
  Dim Fault As Long

  StringToWhole = StringReadWhole(Text, Fault)
  If (Fault <> 0) Then Err.Raise Fault
End Function

'Returns the Boolean a String reads as, -1 (True) or 0 (False): "True" or "False" in any case, spaces or
'tabs around, or a number (StringToWhole's rules), True when it is not 0 (VB6). Anything else is error 13.
Private Function StringToBoolean(ByVal Text As LongPtr) As Long
  Dim Fault As Long
  Dim First As LongLong
  Dim Last As LongLong
  Dim Word As Long

  First = 0
  Last = (StringLength(Text) - 1)
  Call StringTrimRange(Text, First, Last)
  Word = StringBooleanWord(Text, First, Last)
  If (Word = 1) Then
    StringToBoolean = -1
    Exit Function
  End If
  If (Word = 2) Then Exit Function
  If (StringReadWhole(Text, Fault) <> 0) Then StringToBoolean = -1
  If (Fault <> 0) Then Err.Raise Fault
End Function

'Returns 1 when the characters First to Last of Text are "True", 2 when "False", in any case, else 0.
Private Function StringBooleanWord(ByVal Text As LongPtr, ByVal First As LongLong, ByVal Last As LongLong) As Long
  Dim Count As LongLong

  Count = ((Last - First) + 1)
  If (Count = 4) Then
    If ((StringUnitAt(Text, First) Or 32) <> 116) Then Exit Function
    If ((StringUnitAt(Text, (First + 1)) Or 32) <> 114) Then Exit Function
    If ((StringUnitAt(Text, (First + 2)) Or 32) <> 117) Then Exit Function
    If ((StringUnitAt(Text, (First + 3)) Or 32) <> 101) Then Exit Function
    StringBooleanWord = 1
  ElseIf (Count = 5) Then
    If ((StringUnitAt(Text, First) Or 32) <> 102) Then Exit Function
    If ((StringUnitAt(Text, (First + 1)) Or 32) <> 97) Then Exit Function
    If ((StringUnitAt(Text, (First + 2)) Or 32) <> 108) Then Exit Function
    If ((StringUnitAt(Text, (First + 3)) Or 32) <> 115) Then Exit Function
    If ((StringUnitAt(Text, (First + 4)) Or 32) <> 101) Then Exit Function
    StringBooleanWord = 2
  End If
End Function

'Returns the UTF-16 unit at Index (0 is the first) of Text, 0 to 65535.
Private Function StringUnitAt(ByVal Text As LongPtr, ByVal Index As LongLong) As Long
  Dim Unit As Integer

  Call PlatformCopy(VarPtr(Unit), (Text + (Index * 2)), 2)
  StringUnitAt = (Unit And 65535)
End Function

'Moves First and Last (the range of characters to read) past the spaces and tabs at both ends.
Private Sub StringTrimRange(ByVal Text As LongPtr, ByRef First As LongLong, ByRef Last As LongLong)
  Do While (First <= Last)
    If Not StringIsSpace(StringUnitAt(Text, First)) Then Exit Do
    First = (First + 1)
  Loop
  Do While (Last >= First)
    If Not StringIsSpace(StringUnitAt(Text, Last)) Then Exit Do
    Last = (Last - 1)
  Loop
End Sub

'Tells whether a unit is a space or a tab.
Private Function StringIsSpace(ByVal Unit As Long) As Boolean
  StringIsSpace = ((Unit = 32) Or (Unit = 9))
End Function

'Returns the value of a decimal digit unit (48 to 57), or -1.
Private Function StringDigit(ByVal Unit As Long) As Long
  If ((Unit >= 48) And (Unit <= 57)) Then StringDigit = (Unit - 48) Else StringDigit = -1
End Function

'Reads a String as a whole number (StringToWhole's rules). Returns the value, or sets Fault to 13 or 6.
Private Function StringReadWhole(ByVal Text As LongPtr, ByRef Fault As Long) As LongLong
  Dim First As LongLong
  Dim Last As LongLong
  Dim Negative As Boolean
  Dim Unit As Long

  Fault = 13
  First = 0
  Last = (StringLength(Text) - 1)
  Call StringTrimRange(Text, First, Last)
  If (First > Last) Then Exit Function
  Unit = StringUnitAt(Text, First)
  If ((Unit = 43) Or (Unit = 45)) Then
    Negative = (Unit = 45)
    First = (First + 1)
    Do While (First <= Last)
      If Not StringIsSpace(StringUnitAt(Text, First)) Then Exit Do
      First = (First + 1)
    Loop
    If (First > Last) Then Exit Function
  End If
  If (StringUnitAt(Text, First) = 38) Then
    StringReadWhole = StringReadBased(Text, First, Last, Negative, Fault)
  Else
    StringReadWhole = StringReadDecimal(Text, First, Last, Negative, Fault)
  End If
End Function

'Reads &H or &O digits with a type character (First at the &) as a program does, by their size, and the sign
'before them. Returns the value and sets Fault to 0, or leaves it 13 (no such number) or sets 6 (too large).
'The value is gathered in two halves of 32 bits, so nothing overflows on the way.
Private Function StringReadBased(ByVal Text As LongPtr, ByVal First As LongLong, ByVal Last As LongLong, ByVal Negative As Boolean, ByRef Fault As Long) As LongLong
  Dim Base As Long
  Dim Digit As Long
  Dim Unit As Long
  Dim High As LongLong
  Dim Low As LongLong
  Dim Count As Long
  Dim Bits As Long
  Dim Value As LongLong

  If ((Last - First) < 2) Then Exit Function
  Unit = (StringUnitAt(Text, (First + 1)) Or 32)
  If (Unit = 104) Then
    Base = 16
  ElseIf (Unit = 111) Then
    Base = 8
  Else
    Exit Function
  End If
  'The type character: && (64 bits), & (32), % (16).
  If (StringUnitAt(Text, Last) = 38) Then
    If (StringUnitAt(Text, (Last - 1)) = 38) Then
      Bits = 64
      Last = (Last - 2)
    Else
      Bits = 32
      Last = (Last - 1)
    End If
  ElseIf (StringUnitAt(Text, Last) = 37) Then
    Bits = 16
    Last = (Last - 1)
  End If
  First = (First + 2)
  Do While (First <= Last)
    Unit = StringUnitAt(Text, First)
    Digit = StringDigit(Unit)
    If ((Digit < 0) And (Base = 16)) Then
      If (((Unit Or 32) >= 97) And ((Unit Or 32) <= 102)) Then Digit = ((Unit Or 32) - 87)
    End If
    If ((Digit < 0) Or (Digit >= Base)) Then Exit Function
    Low = ((Low * Base) + Digit)
    High = ((High * Base) + (Low \ 4294967296))
    Low = (Low Mod 4294967296)
    If (High >= 4294967296) Then
      Fault = 6
      Exit Function
    End If
    Count = (Count + 1)
    First = (First + 1)
  Loop
  If (Count = 0) Then Exit Function
  'The size: the type character's, else the smallest of 16, 32 and 64 bits that holds it.
  If (Bits = 0) Then
    If ((High = 0) And (Low <= 65535)) Then
      Bits = 16
    ElseIf (High = 0) Then
      Bits = 32
    Else
      Bits = 64
    End If
  ElseIf (Bits = 16) Then
    If ((High <> 0) Or (Low > 65535)) Then
      Fault = 6
      Exit Function
    End If
  ElseIf (Bits = 32) Then
    If (High <> 0) Then
      Fault = 6
      Exit Function
    End If
  End If
  If (Bits = 16) Then
    If (Low > 32767) Then Value = (Low - 65536) Else Value = Low
  ElseIf (Bits = 32) Then
    If (Low > 2147483647) Then Value = (Low - 4294967296) Else Value = Low
  ElseIf (High > 2147483647) Then
    Value = (((High - 4294967296) * 4294967296) + Low)
  Else
    Value = ((High * 4294967296) + Low)
  End If
  If Negative Then
    If (Value = (-9223372036854775807 - 1)) Then
      Fault = 6
      Exit Function
    End If
    Value = -Value
  End If
  Fault = 0
  StringReadBased = Value
End Function

'Reads decimal digits with "." and an exponent (First at the first digit or the point), rounded to even, with
'the sign. Returns the value and sets Fault to 0, or leaves it 13 (no such number) or sets 6 (too large).
Private Function StringReadDecimal(ByVal Text As LongPtr, ByVal First As LongLong, ByVal Last As LongLong, ByVal Negative As Boolean, ByRef Fault As Long) As LongLong
  Dim IntStart As LongLong
  Dim IntCount As LongLong
  Dim FracStart As LongLong
  Dim FracCount As LongLong
  Dim Exponent As LongLong
  Dim ExponentNegative As Boolean
  Dim ExponentDigits As Long
  Dim Unit As Long
  Dim Digit As Long
  Dim Place As LongLong
  Dim Total As LongLong
  Dim Index As LongLong
  Dim Value As LongLong
  Dim RoundDigit As Long
  Dim RestNonZero As Boolean
  Dim Up As Boolean

  IntStart = First
  Do While (First <= Last)
    If (StringDigit(StringUnitAt(Text, First)) < 0) Then Exit Do
    First = (First + 1)
  Loop
  IntCount = (First - IntStart)
  FracStart = First
  If (First <= Last) Then
    If (StringUnitAt(Text, First) = 46) Then
      First = (First + 1)
      FracStart = First
      Do While (First <= Last)
        If (StringDigit(StringUnitAt(Text, First)) < 0) Then Exit Do
        First = (First + 1)
      Loop
      FracCount = (First - FracStart)
    End If
  End If
  If ((IntCount + FracCount) = 0) Then Exit Function
  If (First <= Last) Then
    'The exponent: E, a sign, digits (beyond 9 digits it only says "very large" or "very small").
    If ((StringUnitAt(Text, First) Or 32) <> 101) Then Exit Function
    First = (First + 1)
    If (First > Last) Then Exit Function
    Unit = StringUnitAt(Text, First)
    If ((Unit = 43) Or (Unit = 45)) Then
      ExponentNegative = (Unit = 45)
      First = (First + 1)
    End If
    If (First > Last) Then Exit Function
    Do While (First <= Last)
      Digit = StringDigit(StringUnitAt(Text, First))
      If (Digit < 0) Then Exit Function
      If (Exponent < 1000000000) Then Exponent = ((Exponent * 10) + Digit)
      ExponentDigits = (ExponentDigits + 1)
      First = (First + 1)
    Loop
    If ExponentNegative Then Exponent = -Exponent
  End If
  'Place: how many of the digits (those before the point, then those after) come before the point now.
  Total = (IntCount + FracCount)
  Place = (IntCount + Exponent)
  Fault = 0
  Index = 0
  Do While (Index < Place)
    If (Index < Total) Then Digit = StringDigitAt(Text, IntStart, IntCount, FracStart, Index) Else Digit = 0
    If ((Index >= Total) And (Value = 0)) Then Exit Do
    If Negative Then
      If (Value < ((-9223372036854775807 - 1 + Digit) \ 10)) Then
        Fault = 6
        Exit Function
      End If
      Value = ((Value * 10) - Digit)
    Else
      If (Value > ((9223372036854775807 - Digit) \ 10)) Then
        Fault = 6
        Exit Function
      End If
      Value = ((Value * 10) + Digit)
    End If
    Index = (Index + 1)
  Loop
  'Rounding: by the first digit after the point, to even when it is a 5 with nothing after it.
  If ((Place >= 0) And (Place < Total)) Then
    RoundDigit = StringDigitAt(Text, IntStart, IntCount, FracStart, Place)
    For Index = (Place + 1) To (Total - 1)
      If (StringDigitAt(Text, IntStart, IntCount, FracStart, Index) <> 0) Then
        RestNonZero = True
        Exit For
      End If
    Next Index
    If (RoundDigit > 5) Then
      Up = True
    ElseIf (RoundDigit = 5) Then
      Up = (RestNonZero Or ((Value Mod 2) <> 0))
    End If
    If Up Then
      If Negative Then
        If (Value = (-9223372036854775807 - 1)) Then
          Fault = 6
          Exit Function
        End If
        Value = (Value - 1)
      Else
        If (Value = 9223372036854775807) Then
          Fault = 6
          Exit Function
        End If
        Value = (Value + 1)
      End If
    End If
  End If
  StringReadDecimal = Value
End Function

'Returns the digit at Index of a decimal number's digits: those before its point (IntCount from IntStart),
'then those after it (from FracStart).
Private Function StringDigitAt(ByVal Text As LongPtr, ByVal IntStart As LongLong, ByVal IntCount As LongLong, ByVal FracStart As LongLong, ByVal Index As LongLong) As Long
  If (Index < IntCount) Then
    StringDigitAt = StringDigit(StringUnitAt(Text, (IntStart + Index)))
  Else
    StringDigitAt = StringDigit(StringUnitAt(Text, (FracStart + (Index - IntCount))))
  End If
End Function
