Attribute VB_Name = "TypeTable"
' The build's types (Target-Design 6.7). A type is a TypeId, an index in one
' table, and types are interned: two declarations of the same type get the same
' id, so two values have the same type exactly when their ids are equal. Every
' type a program can name is made in P6; expressions make none, so the table is
' frozen before P7.
'
' The types VB6 names by keyword and that the library defines (String, Variant,
' Object, arrays, Currency, Date; Target-Design 2.4) are Native types bound to
' the library's block by the keyword itself, never by a lookup of the name. As
' long as the library has no such block (S2), the type is known by its keyword
' alone and its size is unknown; whatever needs the size later reports it.
'
' P6 runs on one thread; afterwards the table is only read.
'
' Shared source: this module keeps to the profile of Target-Design 5.7.
Option Explicit

' No type: a module, a label.
Public Const NoType As Long = 0

Public Enum TypeKind
    TypeBoolean = 1
    TypeByte = 2
    TypeInteger = 3
    TypeLong = 4
    TypeLongLong = 5
    TypeLongPtr = 6
    TypeSingle = 7
    TypeDouble = 8
    TypeEnum = 9                    ' Symbol: the Enum
    TypeRecord = 10                 ' Symbol: the Type
    TypeFixedText = 11              ' String * Length
    TypeInlineArray = 12            ' Element, Rank, and the bounds
    TypeNative = 13                 ' Symbol: the block; for a keyword's type NoSymbol, Library: the keyword's type (its block: LibraryBlockOf)
    TypeClass = 14                  ' Symbol: the class module (the element of an Object)
    TypeAny = 15                    ' As Any, of a Declare's parameter
    TypeError = 16                  ' unknown, after a reported error
End Enum

' The library types a keyword names (Target-Design 2.4).
Public Enum LibraryType
    LibraryNone = 0
    LibraryString = 1
    LibraryVariant = 2
    LibraryObject = 3               ' Element: the class, or NoType for As Object
    LibraryArray = 4                ' Element: the element type; Rank 0 when not fixed
    LibraryCurrency = 5
    LibraryDate = 6
    LibraryLink = 7
End Enum

' A size not known yet: a type of the library while the library has no block for
' it, or a record that holds one.
Public Const SizeUnknown As Long = -1

Public Type TypeRecord
    Kind As Integer
    Library As Integer
    Element As Long
    Rank As Long
    Symbol As Long
    Length As Long                  ' a FixedText's characters; a native type's Option Bits
    FirstBound As Long              ' an InlineArray's bounds: lower, upper per dimension
    Size As Whole                   ' in bytes, when Align is not SizeUnknown
    Align As Long                   ' in bytes, or SizeUnknown
    LaidOut As Boolean
End Type

Private Types() As TypeRecord
Private TypeTotal As Long
Private Keys() As String
Private Slots() As Long                 ' TypeId + 1, or 0 when free
Private SlotMask As Long
Private Bounds() As Whole
Private BoundTotal As Long
Private LibraryBlocks(1 To 7) As Long

' Starts an empty table with the core kinds in it: their ids are their kinds.
Public Sub PrepareTypes()
    Dim Kind As Long
    For Kind = 1 To 7
        LibraryBlocks(Kind) = NoSymbol
    Next
    ReDim Types(0 To 63)
    ReDim Keys(0 To 63)
    SlotMask = 1023
    ReDim Slots(0 To SlotMask)
    ReDim Bounds(0 To 15)
    BoundTotal = 0
    TypeTotal = 1
    For Kind = TypeBoolean To TypeDouble
        Call InternType(Kind, LibraryNone, NoType, 0, NoSymbol, 0, -1)
    Next
End Sub

' The type of a core kind (TypeBoolean to TypeDouble).
Public Function CoreType(ByVal Kind As Long) As Long
    CoreType = Kind
End Function

' The type a library keyword names, with an element where it takes one.
Public Function LibraryTypeOf(ByVal Library As Long, ByVal Element As Long) As Long
    LibraryTypeOf = InternType(TypeNative, Library, Element, 0, NoSymbol, 0, -1)
End Function

' A dynamic array of an element type.
Public Function ArrayTypeOf(ByVal Element As Long) As Long
    ArrayTypeOf = InternType(TypeNative, LibraryArray, Element, 0, NoSymbol, 0, -1)
End Function

' The type of an Enum, a Type, a native type or a class, by its symbol.
Public Function SymbolTypeFor(ByVal Kind As Long, ByVal Symbol As Long) As Long
    SymbolTypeFor = InternType(Kind, LibraryNone, NoType, 0, Symbol, 0, -1)
End Function

' String * Length.
Public Function FixedTextType(ByVal Length As Long) As Long
    FixedTextType = InternType(TypeFixedText, LibraryNone, NoType, 0, NoSymbol, Length, -1)
End Function

' A fixed array of an element type with Rank dimensions, whose bounds are
' Lower(0), Upper(0), Lower(1), ...
Public Function InlineArrayType(ByVal Element As Long, ByVal Rank As Long, Lower() As Whole, Upper() As Whole) As Long
    Dim Index As Long
    Dim Key As String
    Dim Found As Long
    Key = TypeKey(TypeInlineArray, LibraryNone, Element, Rank, NoSymbol, 0)
    For Index = 0 To Rank - 1
        Key = Key & "|" & WholeToText(Lower(Index)) & ":" & WholeToText(Upper(Index))
    Next
    Found = FindKey(Key)
    If Found <> NoType Then
        InlineArrayType = Found
        Exit Function
    End If
    If BoundTotal + 2 * Rank > UBound(Bounds) + 1 Then ReDim Preserve Bounds(0 To 2 * (BoundTotal + 2 * Rank))
    For Index = 0 To Rank - 1
        Bounds(BoundTotal + 2 * Index) = Lower(Index)
        Bounds(BoundTotal + 2 * Index + 1) = Upper(Index)
    Next
    InlineArrayType = AddType(Key, TypeInlineArray, LibraryNone, Element, Rank, NoSymbol, 0, BoundTotal)
    BoundTotal = BoundTotal + 2 * Rank
End Function

' The type of a declaration whose error was reported.
Public Function ErrorType() As Long
    ErrorType = InternType(TypeError, LibraryNone, NoType, 0, NoSymbol, 0, -1)
End Function

' The type of As Any.
Public Function AnyType() As Long
    AnyType = InternType(TypeAny, LibraryNone, NoType, 0, NoSymbol, 0, -1)
End Function

' Binds a library keyword to the library's block that defines its type (P6,
' once the library's native types are known).
Public Sub SetLibraryBlock(ByVal Library As Long, ByVal Block As Long)
    LibraryBlocks(Library) = Block
End Sub

' The library's block of a type a keyword names, or NoSymbol while the library
' has none.
Public Function LibraryBlockOf(ByVal Library As Long) As Long
    LibraryBlockOf = NoSymbol
    If Library > LibraryNone And Library <= LibraryLink Then LibraryBlockOf = LibraryBlocks(Library)
End Function

' A native type with an element type (List Of Customer, spec 3.5).
Public Function NativeTypeWith(ByVal Block As Long, ByVal Element As Long) As Long
    NativeTypeWith = InternType(TypeNative, LibraryNone, Element, 0, Block, 0, -1)
End Function

' The count of types; ids run from 1.
Public Function TypeCount() As Long
    TypeCount = TypeTotal
End Function

Public Sub GetType(ByVal TypeId As Long, Item As TypeRecord)
    Item = Types(TypeId)
End Sub

Public Function TypeKindOf(ByVal TypeId As Long) As Long
    If TypeId > 0 And TypeId < TypeTotal Then TypeKindOf = Types(TypeId).Kind
End Function

Public Function TypeLibraryOf(ByVal TypeId As Long) As Long
    If TypeId > 0 And TypeId < TypeTotal Then TypeLibraryOf = Types(TypeId).Library
End Function

Public Function TypeElementOf(ByVal TypeId As Long) As Long
    If TypeId > 0 And TypeId < TypeTotal Then TypeElementOf = Types(TypeId).Element
End Function

Public Function TypeSymbolOf(ByVal TypeId As Long) As Long
    TypeSymbolOf = NoSymbol
    If TypeId > 0 And TypeId < TypeTotal Then TypeSymbolOf = Types(TypeId).Symbol
End Function

' Bound Index (0 lower, 1 upper of the first dimension, ...) of an inline array.
Public Function TypeBound(ByVal TypeId As Long, ByVal Index As Long) As Whole
    TypeBound = Bounds(Types(TypeId).FirstBound + Index)
End Function

' Records a type's layout (TypeLayout).
Public Sub SetLayout(ByVal TypeId As Long, Size As Whole, ByVal Align As Long)
    Types(TypeId).Size = Size
    Types(TypeId).Align = Align
    Types(TypeId).LaidOut = True
End Sub

Public Function TypeIsLaidOut(ByVal TypeId As Long) As Boolean
    If TypeId > 0 And TypeId < TypeTotal Then TypeIsLaidOut = Types(TypeId).LaidOut
End Function

' Sets a native type's Option Bits.
Public Sub SetNativeBits(ByVal TypeId As Long, ByVal Bits As Long)
    Types(TypeId).Length = Bits
End Sub

' The value kind a type holds, for the constant folder: KindNone for a type
' that holds no constant (a record, an array, an object).
Public Function ValueKindOf(ByVal TypeId As Long) As Long
    Select Case TypeKindOf(TypeId)
    Case TypeBoolean: ValueKindOf = KindBoolean
    Case TypeByte: ValueKindOf = KindByte
    Case TypeInteger: ValueKindOf = KindInteger
    Case TypeLong, TypeEnum: ValueKindOf = KindLong
    Case TypeLongLong: ValueKindOf = KindLongLong
    Case TypeLongPtr: ValueKindOf = KindLongPtr
    Case TypeSingle: ValueKindOf = KindSingle
    Case TypeDouble: ValueKindOf = KindDouble
    Case TypeFixedText: ValueKindOf = KindString
    Case TypeError: ValueKindOf = KindError
    Case TypeNative
        Select Case Types(TypeId).Library
        Case LibraryString: ValueKindOf = KindString
        Case LibraryVariant: ValueKindOf = KindVariant
        Case LibraryCurrency: ValueKindOf = KindCurrency
        Case LibraryDate: ValueKindOf = KindDate
        Case LibraryObject: ValueKindOf = KindObject
        End Select
    End Select
End Function

' The type of an untyped constant's value: its kind's type; Empty, Null and a
' Decimal are held as in a Variant.
Public Function TypeOfValueKind(ByVal Kind As Long) As Long
    Select Case Kind
    Case KindBoolean: TypeOfValueKind = TypeBoolean
    Case KindByte: TypeOfValueKind = TypeByte
    Case KindInteger: TypeOfValueKind = TypeInteger
    Case KindLong: TypeOfValueKind = TypeLong
    Case KindLongLong: TypeOfValueKind = TypeLongLong
    Case KindLongPtr: TypeOfValueKind = TypeLongPtr
    Case KindSingle: TypeOfValueKind = TypeSingle
    Case KindDouble: TypeOfValueKind = TypeDouble
    Case KindString: TypeOfValueKind = LibraryTypeOf(LibraryString, NoType)
    Case KindCurrency: TypeOfValueKind = LibraryTypeOf(LibraryCurrency, NoType)
    Case KindDate: TypeOfValueKind = LibraryTypeOf(LibraryDate, NoType)
    Case KindError: TypeOfValueKind = ErrorType()
    Case Else: TypeOfValueKind = LibraryTypeOf(LibraryVariant, NoType)
    End Select
End Function

' A type as a program writes it, for dumps and messages: Long, String * 3,
' Long(0 To 3), Long(), Object, the name of a record, an enum or a class.
Public Function TypeText(ByVal TypeId As Long) As String
    Dim Item As TypeRecord
    Dim Index As Long
    Dim Text As String
    If TypeId <= 0 Or TypeId >= TypeTotal Then Exit Function
    Item = Types(TypeId)
    Select Case Item.Kind
    Case TypeBoolean: TypeText = "Boolean"
    Case TypeByte: TypeText = "Byte"
    Case TypeInteger: TypeText = "Integer"
    Case TypeLong: TypeText = "Long"
    Case TypeLongLong: TypeText = "LongLong"
    Case TypeLongPtr: TypeText = "LongPtr"
    Case TypeSingle: TypeText = "Single"
    Case TypeDouble: TypeText = "Double"
    Case TypeEnum, TypeRecord, TypeClass
        TypeText = SymbolSpelling(Item.Symbol)
    Case TypeNative
        Select Case Item.Library
        Case LibraryNone: TypeText = SymbolSpelling(Item.Symbol)
        Case LibraryString: TypeText = "String"
        Case LibraryVariant: TypeText = "Variant"
        Case LibraryCurrency: TypeText = "Currency"
        Case LibraryDate: TypeText = "Date"
        Case LibraryObject
            If Item.Element = NoType Then TypeText = "Object" Else TypeText = TypeText(Item.Element)
        Case LibraryArray
            TypeText = TypeText(Item.Element) & "()"
        Case LibraryLink
            TypeText = "Link Of " & TypeText(Item.Element)
        End Select
    Case TypeFixedText
        TypeText = "String * " & Item.Length
    Case TypeInlineArray
        For Index = 0 To Item.Rank - 1
            If Index > 0 Then Text = Text & ", "
            Text = Text & WholeToText(Bounds(Item.FirstBound + 2 * Index)) & " To " & WholeToText(Bounds(Item.FirstBound + 2 * Index + 1))
        Next
        TypeText = TypeText(Item.Element) & "(" & Text & ")"
    Case TypeAny
        TypeText = "Any"
    Case TypeError
        TypeText = "?"
    End Select
End Function

' A symbol's name as first written, or "?".
Private Function SymbolSpelling(ByVal Symbol As Long) As String
    If Symbol = NoSymbol Then
        SymbolSpelling = "?"
    Else
        SymbolSpelling = ProjectNames.BuildNameSpelling(Symbols.SymbolNameOf(Symbol))
    End If
End Function

' The type of the given parts, made when the table does not have it.
Private Function InternType(ByVal Kind As Long, ByVal Library As Long, ByVal Element As Long, ByVal Rank As Long, _
        ByVal Symbol As Long, ByVal Length As Long, ByVal FirstBound As Long) As Long
    Dim Key As String
    Dim Found As Long
    Key = TypeKey(Kind, Library, Element, Rank, Symbol, Length)
    Found = FindKey(Key)
    If Found <> NoType Then
        InternType = Found
    Else
        InternType = AddType(Key, Kind, Library, Element, Rank, Symbol, Length, FirstBound)
    End If
End Function

Private Function TypeKey(ByVal Kind As Long, ByVal Library As Long, ByVal Element As Long, ByVal Rank As Long, _
        ByVal Symbol As Long, ByVal Length As Long) As String
    TypeKey = Kind & ":" & Library & ":" & Element & ":" & Rank & ":" & Symbol & ":" & Length
End Function

' The type of a key, or NoType.
Private Function FindKey(Key As String) As Long
    Dim Slot As Long
    Dim Entry As Long
    Slot = KeyHash(Key) And SlotMask
    Do
        Entry = Slots(Slot)
        If Entry = 0 Then Exit Function
        If StrComp(Keys(Entry - 1), Key, vbBinaryCompare) = 0 Then
            FindKey = Entry - 1
            Exit Function
        End If
        Slot = (Slot + 1) And SlotMask
    Loop
End Function

Private Function AddType(Key As String, ByVal Kind As Long, ByVal Library As Long, ByVal Element As Long, ByVal Rank As Long, _
        ByVal Symbol As Long, ByVal Length As Long, ByVal FirstBound As Long) As Long
    Dim Slot As Long
    Dim Index As Long
    If TypeTotal > UBound(Types) Then
        ReDim Preserve Types(0 To 2 * TypeTotal - 1)
        ReDim Preserve Keys(0 To 2 * TypeTotal - 1)
    End If
    If 2 * TypeTotal + 2 > SlotMask Then
        ' Twice the room, every type placed again.
        SlotMask = 2 * SlotMask + 1
        ReDim Slots(0 To SlotMask)
        For Index = 1 To TypeTotal - 1
            Slot = KeyHash(Keys(Index)) And SlotMask
            Do While Slots(Slot) <> 0
                Slot = (Slot + 1) And SlotMask
            Loop
            Slots(Slot) = Index + 1
        Next
    End If
    Index = TypeTotal
    Types(Index).Kind = Kind
    Types(Index).Library = Library
    Types(Index).Element = Element
    Types(Index).Rank = Rank
    Types(Index).Symbol = Symbol
    Types(Index).Length = Length
    Types(Index).FirstBound = FirstBound
    Types(Index).Align = SizeUnknown
    Types(Index).LaidOut = False
    Keys(Index) = Key
    Slot = KeyHash(Key) And SlotMask
    Do While Slots(Slot) <> 0
        Slot = (Slot + 1) And SlotMask
    Loop
    Slots(Slot) = Index + 1
    TypeTotal = TypeTotal + 1
    AddType = Index
End Function

' A hash of a key, from 0 to 2^20 - 1.
Private Function KeyHash(Key As String) As Long
    Dim Position As Long
    Dim Hash As Long
    Hash = 5381
    For Position = 1 To Len(Key)
        Hash = ((Hash * 33) Xor AscW(Mid$(Key, Position, 1))) And 1048575
    Next
    KeyHash = Hash
End Function
