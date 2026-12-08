Attribute VB_Name = "TypeLayout"
' The layout of the build's types (Target-Design 6.7, 7.6, 3.16), made by P6
' after every declaration has its type: the size and alignment of every type,
' and the offset of every field of a record or a native type.
'
' The layout is the x64 C layout (7.6; the owner, 2026-12-06): each field at a
' multiple of its alignment, in the order written, the size rounded up to the
' largest alignment. Boolean and Integer take 2 bytes, Long, Single and an Enum
' 4, LongLong, LongPtr and Double 8; String * n takes 2n bytes aligned to 2; a
' fixed array its elements one after another. A native type has its fields'
' layout, or with Option Size n exactly n bytes aligned to the largest power of
' two that divides n (at most 16), or with Option Bits n the bytes of n bits
' rounded up to a power of two, then to 16 bytes at a time; Option Align raises
' its alignment. A keyword's type (String, Variant, arrays, objects, Currency,
' Date) has the layout of the library's block; while the library has no block
' for it (S2), its size and that of every record holding it are unknown.
'
' A record that holds itself in place (directly, through a record or a fixed
' array) has no finite size. Language-spec 3.1 makes such a field a Link; until
' Link exists (S9) it is refused (Target-Design 6.7). A field that reaches its
' record through a dynamic array is finite and allowed.
'
' The walk over records nested in records keeps a stack of its own.
'
' Shared source: this module keeps to the profile of Target-Design 5.7.
Option Explicit

Private Const StateNone As Long = 0
Private Const StateVisiting As Long = 1
Private Const StateDone As Long = 2

Private States() As Long                ' per type
Private Cursors() As Long               ' per type: the next field to visit
Private Offsets() As Whole              ' per symbol: a field's offset
Private HasOffsets() As Boolean
Private Stack() As Long
Private StackCount As Long

' Lays out every type of the table.
Public Sub LayOutTypes()
    Dim TypeId As Long
    Dim Total As Long
    Dim Composite As Long
    Dim Size As Whole
    Dim Align As Long
    Total = TypeTable.TypeCount()
    ReDim States(0 To Total)
    ReDim Cursors(0 To Total)
    Total = Symbols.SymbolTotal()
    If Total < 1 Then Total = 1
    ReDim Offsets(0 To Total - 1)
    ReDim HasOffsets(0 To Total - 1)
    ReDim Stack(0 To 63)
    StackCount = 0
    For TypeId = 1 To TypeTable.TypeCount() - 1
        Composite = CompositeOf(TypeId)
        If Composite <> NoType Then
            If States(Composite) = StateNone Then Visit Composite
        End If
        If Not TypeTable.TypeIsLaidOut(TypeId) Then
            If LayoutOf(TypeId, Size, Align) Then
                TypeTable.SetLayout TypeId, Size, Align
            Else
                SetUnknown TypeId
            End If
        End If
    Next
End Sub

' A field's offset in its record or native type; False when the layout is
' unknown.
Public Function FieldOffset(ByVal Symbol As Long, Offset As Whole) As Boolean
    If Symbol < 0 Or Symbol > UBound(HasOffsets) Then Exit Function
    If Not HasOffsets(Symbol) Then Exit Function
    Offset = Offsets(Symbol)
    FieldOffset = True
End Function

' A type's size and alignment; False when unknown.
Public Function TypeSize(ByVal TypeId As Long, Size As Whole, Align As Long) As Boolean
    Dim Item As TypeRecord
    TypeTable.GetType TypeId, Item
    If Not Item.LaidOut Or Item.Align = SizeUnknown Then Exit Function
    Size = Item.Size
    Align = Item.Align
    TypeSize = True
End Function

' The record or native type with fields that a type holds in place (itself, or
' a fixed array's element), or NoType.
Private Function CompositeOf(ByVal TypeId As Long) As Long
    Dim Current As Long
    Current = TypeId
    If TypeTable.TypeKindOf(Current) = TypeInlineArray Then Current = TypeTable.TypeElementOf(Current)
    Select Case TypeTable.TypeKindOf(Current)
    Case TypeRecord
        CompositeOf = Current
    Case TypeNative
        If BlockOfType(Current) <> NoSymbol Then CompositeOf = Current
    End Select
End Function

' The block that defines a native type, or NoSymbol.
Private Function BlockOfType(ByVal TypeId As Long) As Long
    If TypeTable.TypeLibraryOf(TypeId) = LibraryNone Then
        BlockOfType = TypeTable.TypeSymbolOf(TypeId)
    Else
        BlockOfType = TypeTable.LibraryBlockOf(TypeTable.TypeLibraryOf(TypeId))
    End If
End Function

' Visits a record or native type and every one it holds in place, depth
' first, laying each out after those it holds.
Private Sub Visit(ByVal Start As Long)
    Dim Current As Long
    Dim Field As Long
    Dim Inner As Long
    Push Start
    Do While StackCount > 0
        Current = Stack(StackCount - 1)
        Field = Cursors(Current)
        If Field = NoSymbol Then
            LayOutComposite Current
            States(Current) = StateDone
            StackCount = StackCount - 1
        Else
            Cursors(Current) = NextField(Field)
            Inner = CompositeOf(Symbols.SymbolTypeOf(Field))
            If Inner <> NoType Then
                If States(Inner) = StateNone Then
                    Push Inner
                ElseIf States(Inner) = StateVisiting Then
                    ReportSelf Field, Inner
                End If
            End If
        End If
    Loop
End Sub

Private Sub Push(ByVal TypeId As Long)
    If StackCount > UBound(Stack) Then ReDim Preserve Stack(0 To 2 * StackCount)
    Stack(StackCount) = TypeId
    StackCount = StackCount + 1
    States(TypeId) = StateVisiting
    Cursors(TypeId) = FirstField(BlockOfType(TypeId))
End Sub

' Records that a type's layout is unknown.
Private Sub SetUnknown(ByVal TypeId As Long)
    Dim Zero As Whole
    Zero = WholeFromLong(0)
    TypeTable.SetLayout TypeId, Zero, SizeUnknown
End Sub

' Reports a field that holds its record again in place; the record gets no
' layout.
Private Sub ReportSelf(ByVal Field As Long, ByVal Inner As Long)
    Dim Symbol As SymbolRecord
    Dim Token As SourceToken
    Dim Record As Long
    Symbols.GetSymbol Field, Symbol
    Record = TypeTable.TypeSymbolOf(Inner)
    If TypeTable.TypeKindOf(Inner) = TypeNative Then Record = BlockOfType(Inner)
    If Symbol.NameToken >= 0 Then
        SourceScan.GetToken Symbol.File, Symbol.NameToken, Token
        Diagnostics.AddError CodeSelfReferencingType, Symbol.File, Token.Start, Token.Length, _
            ProjectNames.BuildNameSpelling(Symbols.SymbolNameOf(Record))
    End If
    SetUnknown Inner
End Sub

' The first field of a record or a native type's block, or NoSymbol.
Private Function FirstField(ByVal Owner As Long) As Long
    Dim Index As Long
    FirstField = NoSymbol
    If Owner = NoSymbol Then Exit Function
    Index = Owner + 1
    If Index >= Symbols.SymbolTotal() Then Exit Function
    If Symbols.SymbolOwnerOf(Index) <> Owner Then Exit Function
    Do While Index <> NoSymbol
        If Symbols.SymbolKindOf(Index) = SymbolField Then
            FirstField = Index
            Exit Function
        End If
        Index = NextMember(Index)
    Loop
End Function

' The next field of the same owner, or NoSymbol.
Private Function NextField(ByVal Field As Long) As Long
    Dim Index As Long
    Index = NextMember(Field)
    Do While Index <> NoSymbol
        If Symbols.SymbolKindOf(Index) = SymbolField Then Exit Do
        Index = NextMember(Index)
    Loop
    NextField = Index
End Function

Private Function NextMember(ByVal Index As Long) As Long
    Dim Symbol As SymbolRecord
    Symbols.GetSymbol Index, Symbol
    NextMember = Symbol.NextInScope
End Function

' Lays out a record or a native type whose fields' types are laid out.
Private Sub LayOutComposite(ByVal TypeId As Long)
    Dim Block As Long
    Dim Field As Long
    Dim Offset As Whole
    Dim Size As Whole
    Dim Align As Long
    Dim Largest As Long
    Dim Known As Boolean
    Dim OptionSize As Long
    Dim OptionBits As Long
    Dim OptionAlign As Long
    If TypeTable.TypeIsLaidOut(TypeId) Then Exit Sub
    If TypeTable.TypeKindOf(TypeId) = TypeRecord Then
        Block = TypeTable.TypeSymbolOf(TypeId)
    Else
        Block = BlockOfType(TypeId)
        ReadNativeOptions Block, OptionSize, OptionBits, OptionAlign
        If OptionSize > 0 Then
            Align = 16
            Do While Align > 1 And (OptionSize Mod Align) <> 0
                Align = Align \ 2
            Loop
            Size = WholeFromLong(OptionSize)
            TypeTable.SetLayout TypeId, Size, Align
            Exit Sub
        End If
        If OptionBits > 0 Then
            TypeTable.SetNativeBits TypeId, OptionBits
            BitsStorage OptionBits, Size, Align
            TypeTable.SetLayout TypeId, Size, Align
            Exit Sub
        End If
    End If
    Known = True
    Offset = WholeFromLong(0)
    Largest = 1
    Field = FirstField(Block)
    Do While Field <> NoSymbol
        If Known Then
            If LayoutOf(Symbols.SymbolTypeOf(Field), Size, Align) Then
                If Not RoundUp(Offset, Align) Then Known = False
                If Known Then
                    Offsets(Field) = Offset
                    HasOffsets(Field) = True
                    If Not WholeAdd(Offset, Size, Offset) Then Known = False
                    If Align > Largest Then Largest = Align
                End If
            Else
                Known = False
            End If
        End If
        Field = NextField(Field)
    Loop
    If OptionAlign > Largest Then Largest = OptionAlign
    If Known Then Known = RoundUp(Offset, Largest)
    If Known Then
        TypeTable.SetLayout TypeId, Offset, Largest
    Else
        SetUnknown TypeId
    End If
End Sub

' The storage of Option Bits n (3.16): whole bytes rounded up to a power of two
' up to 16 bytes, beyond that to 16 bytes at a time.
Private Sub BitsStorage(ByVal Bits As Long, Size As Whole, Align As Long)
    Dim Bytes As Long
    Dim Power As Long
    Bytes = (Bits + 7) \ 8
    If Bytes <= 16 Then
        Power = 1
        Do While Power < Bytes
            Power = Power * 2
        Loop
        Size = WholeFromLong(Power)
        Align = Power
    Else
        Size = WholeFromLong(16 * ((Bytes + 15) \ 16))
        Align = 16
    End If
End Sub

' The Option Size, Bits and Align numbers of a native type's block (0 when not
' written).
Private Sub ReadNativeOptions(ByVal Block As Long, OptionSize As Long, OptionBits As Long, OptionAlign As Long)
    Dim Symbol As SymbolRecord
    Dim Node As SyntaxNode
    Dim Item As SyntaxNode
    Dim Value As SyntaxNode
    Dim Token As SourceToken
    Dim Index As Long
    Dim Child As Long
    Dim Number As Long
    If Block = NoSymbol Then Exit Sub
    Symbols.GetSymbol Block, Symbol
    SyntaxTree.GetNode Symbol.File, Symbol.Node, Node
    For Index = 1 To Node.ChildCount - 1
        Child = SyntaxTree.ChildOf(Symbol.File, Node, Index)
        If Child <> NoNode Then
            SyntaxTree.GetNode Symbol.File, Child, Item
            If Item.Kind = NodeNativeOption And Item.ChildCount > 0 Then
                If SyntaxTree.ChildOf(Symbol.File, Item, 0) <> NoNode Then
                    SyntaxTree.GetNode Symbol.File, SyntaxTree.ChildOf(Symbol.File, Item, 0), Value
                    If Value.Kind = NodeLiteral Then
                        SourceScan.GetToken Symbol.File, Value.FirstToken, Token
                        Number = SmallNumber(Mid$(SourceLoad.FileText(Symbol.File), Token.Start + 1, Token.Length))
                        Select Case Item.Flags
                        Case KeywordSize: OptionSize = Number
                        Case KeywordBits: OptionBits = Number
                        Case KeywordAlign: OptionAlign = Number
                        End Select
                    End If
                End If
            End If
        End If
    Next
End Sub

' A number of an option written in decimal digits, or 0 when it is none or does
' not fit a Long.
Private Function SmallNumber(Text As String) As Long
    Dim Value As Whole
    If Not WholeFromText(Text, Value) Then Exit Function
    If Not WholeToLong(Value, SmallNumber) Then SmallNumber = 0
    If SmallNumber < 0 Then SmallNumber = 0
End Function

' The size and alignment of a type; False when unknown.
Private Function LayoutOf(ByVal TypeId As Long, Size As Whole, Align As Long) As Boolean
    Dim Element As Whole
    Dim Count As Whole
    Dim Extent As Whole
    Dim Index As Long
    Dim Rank As Long
    Dim Item As TypeRecord
    Select Case TypeTable.TypeKindOf(TypeId)
    Case TypeByte
        Size = WholeFromLong(1): Align = 1
    Case TypeBoolean, TypeInteger
        Size = WholeFromLong(2): Align = 2
    Case TypeLong, TypeSingle, TypeEnum
        Size = WholeFromLong(4): Align = 4
    Case TypeLongLong, TypeLongPtr, TypeDouble
        Size = WholeFromLong(8): Align = 8
    Case TypeFixedText
        TypeTable.GetType TypeId, Item
        If Not WholeMultiply(WholeFromLong(Item.Length), WholeFromLong(2), Size) Then Exit Function
        Align = 2
    Case TypeInlineArray
        If Not LayoutOf(TypeTable.TypeElementOf(TypeId), Element, Align) Then Exit Function
        TypeTable.GetType TypeId, Item
        Rank = Item.Rank
        Count = WholeFromLong(1)
        For Index = 0 To Rank - 1
            If Not WholeSubtract(TypeTable.TypeBound(TypeId, 2 * Index + 1), TypeTable.TypeBound(TypeId, 2 * Index), Extent) Then Exit Function
            If Not WholeAdd(Extent, WholeFromLong(1), Extent) Then Exit Function
            If Not WholeMultiply(Count, Extent, Count) Then Exit Function
        Next
        If Not WholeMultiply(Count, Element, Size) Then Exit Function
    Case TypeRecord, TypeNative
        LayoutOf = TypeSize(TypeId, Size, Align)
        Exit Function
    Case Else
        Exit Function
    End Select
    LayoutOf = True
End Function

' Rounds an offset up to a multiple of Align; False when it no longer fits.
Private Function RoundUp(Offset As Whole, ByVal Align As Long) As Boolean
    Dim Remainder As Whole
    If Align <= 1 Then
        RoundUp = True
        Exit Function
    End If
    If Not WholeModulo(Offset, WholeFromLong(Align), Remainder) Then Exit Function
    If WholeCompare(Remainder, WholeFromLong(0)) = 0 Then
        RoundUp = True
        Exit Function
    End If
    RoundUp = WholeAdd(Offset, WholeFromLong(Align), Offset)
    If RoundUp Then RoundUp = WholeSubtract(Offset, Remainder, Offset)
End Function
