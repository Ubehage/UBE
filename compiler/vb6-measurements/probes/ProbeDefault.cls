VERSION 1.0 CLASS
BEGIN
  MultiUse = -1  'True
  Persistable = 0  'NotPersistable
  DataBindingBehavior = 0  'vbNone
  DataSourceBehavior  = 0  'vbNone
  MTSTransactionMode  = 0  'NotAnMTSObject
END
Attribute VB_Name = "ProbeDefault"
Attribute VB_GlobalNameSpace = False
Attribute VB_Creatable = True
Attribute VB_PredeclaredId = False
Attribute VB_Exposed = False
' A class whose default member is the Long 4, for probes of default members beside
' operators and in conversions.
Option Explicit

' The default member: always 4.
Public Property Get Value() As Long
Attribute Value.VB_UserMemId = 0
    Value = 4
End Property
