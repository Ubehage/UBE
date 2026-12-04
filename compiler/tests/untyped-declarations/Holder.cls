VERSION 1.0 CLASS
BEGIN
  MultiUse = -1  'True
  Persistable = 0  'NotPersistable
  DataBindingBehavior = 0  'vbNone
  DataSourceBehavior  = 0  'vbNone
  MTSTransactionMode  = 0  'NotAnMTSObject
END
Attribute VB_Name = "Holder"
Attribute VB_GlobalNameSpace = False
Attribute VB_Creatable = False
Attribute VB_PredeclaredId = False
Attribute VB_Exposed = False
' A class whose members are written without a type.
Option Explicit

Public Label
Private Kept

Public Property Get Content()
    Content = Kept
End Property

Public Property Let Content(ByVal Value)
    Kept = Value
End Property

Public Function Twice(ByVal Value)
    Twice = Value & Value
End Function
