VERSION 1.0 CLASS
BEGIN
  MultiUse = -1  'True
  Persistable = 0  'NotPersistable
  DataBindingBehavior = 0  'vbNone
  DataSourceBehavior  = 0  'vbNone
  MTSTransactionMode  = 0  'NotAnMTSObject
END
Attribute VB_Name = "Class1"
Attribute VB_GlobalNameSpace = False
Attribute VB_Creatable = True
Attribute VB_PredeclaredId = False
Attribute VB_Exposed = False
Option Explicit

Private mName As String
Private mCount As Long
Private mOther As Class1
Private mItem1 As Long
Private mItem2 As Long
Private mItem3 As Long

Private Sub Class_Initialize()
  Made = Made + 1
  mName = "o" & Made
  Console.WriteLine "init " & mName
End Sub

Private Sub Class_Terminate()
  Console.WriteLine "term " & mName
End Sub

Public Property Get Name() As String
  Console.WriteLine "  get Name"
  Name = mName
End Property

Public Property Let Name(ByVal Value As String)
  Console.WriteLine "  let Name " & Value
  mName = Value
End Property

Public Property Get Count() As Long
  Console.WriteLine "  get Count"
  Count = mCount
End Property

Public Property Let Count(ByVal Value As Long)
  Console.WriteLine "  let Count " & Value
  If (Value < 0) Then Err.Raise 5
  mCount = Value
End Property

Public Property Get Other() As Class1
  Console.WriteLine "  get Other"
  Set Other = mOther
End Property

Public Property Set Other(ByVal Value As Class1)
  Console.WriteLine "  set Other"
  Set mOther = Value
End Property

Public Property Get Item(ByVal Index As Long) As Long
  Select Case Index
    Case 1: Item = mItem1
    Case 2: Item = mItem2
    Case 3: Item = mItem3
    Case Else: Err.Raise 9
  End Select
End Property

Public Property Let Item(ByVal Index As Long, ByVal Value As Long)
  Select Case Index
    Case 1: mItem1 = Value
    Case 2: mItem2 = Value
    Case 3: mItem3 = Value
    Case Else: Err.Raise 9
  End Select
End Property

Public Property Get Early() As Long
  Early = 1
  Exit Property
  Early = 2
End Property

Public Property Get Thing() As Variant
  If IsObject(ThingStore) Then Set Thing = ThingStore Else Thing = ThingStore
End Property

Public Property Let Thing(ByVal Value As Variant)
  Console.WriteLine "  let Thing"
  ThingStore = Value
End Property

Public Property Set Thing(ByVal Value As Variant)
  Console.WriteLine "  set Thing"
  Set ThingStore = Value
End Property

Public Sub Show()
  Console.WriteLine "  me " & Me.Name & " " & Name
  Name = "inside"
End Sub
