Attribute VB_Name = "SyntaxTree"
' The syntax tree of every file, as numbered nodes. A node's children are
' in A to E; statements, members, parameters, declarators and arguments are
' chained through NextNode. Node 0 is "none".
Option Explicit

' Kinds of nodes.
Public Const NodeNone As Long = 0&
Public Const NodeModule As Long = 1&       ' A: first member
Public Const NodeAttribute As Long = 2&    ' Token: the attribute's name; C: its value token
Public Const NodeOption As Long = 3&       ' Token: the word after Option
Public Const NodeVariables As Long = 4&    ' Value: visibility; A: first declarator
Public Const NodeDeclarator As Long = 5&   ' Token: name; C: type token (0: none)
Public Const NodeProcedure As Long = 6&    ' Value: ProcedureSub/Function; Flags: visibility; Token: name; A: parameters; B: statements; C: type token
Public Const NodeParameter As Long = 7&    ' Token: name; Value: PassDefault/ByVal/ByRef; C: type token
Public Const NodeDeclare As Long = 8&      ' Value, Flags, Token, A, C as a procedure; D: Lib text token; E: Alias text token
Public Const NodeAssign As Long = 20&      ' A: target; B: value
Public Const NodeCall As Long = 21&        ' A: what is called; B: first argument; Flags: 1 with Call
Public Const NodeIf As Long = 22&          ' A: condition; B: Then statements; C: Else statements
Public Const NodeFor As Long = 23&         ' A: counter; B: start; C: end; D: step (0: none); E: statements
Public Const NodeDo As Long = 24&          ' Value: DoTest...; A: condition; B: statements
Public Const NodeWhile As Long = 25&       ' A: condition; B: statements
Public Const NodeExit As Long = 26&        ' Value: the keyword after Exit (KeywordLoop for Exit Loop)
Public Const NodeDim As Long = 27&         ' A: first declarator
Public Const NodeNumber As Long = 40&      ' Token
Public Const NodeBoolean As Long = 41&     ' Value: -1 or 0
Public Const NodeName As Long = 42&        ' Token
Public Const NodeDot As Long = 43&         ' A: left; Token: the member's name
Public Const NodeApply As Long = 44&       ' A: what is applied; B: first argument
Public Const NodeParenthesis As Long = 45& ' A
Public Const NodeUnary As Long = 46&       ' Value: Unary...; A
Public Const NodeBinary As Long = 47&      ' Value: Binary...; A, B
Public Const NodeText As Long = 48&        ' Token

Public Const ProcedureSub As Long = 1&
Public Const ProcedureFunction As Long = 2&

Public Const VisibilityDefault As Long = 0&
Public Const VisibilityPrivate As Long = 1&
Public Const VisibilityPublic As Long = 2&

Public Const PassDefault As Long = 0&
Public Const PassByVal As Long = 1&
Public Const PassByRef As Long = 2&

Public Const DoTestNone As Long = 0&
Public Const DoTestWhileFirst As Long = 1&
Public Const DoTestUntilFirst As Long = 2&
Public Const DoTestWhileLast As Long = 3&
Public Const DoTestUntilLast As Long = 4&

Public Const UnaryNegate As Long = 1&
Public Const UnaryNot As Long = 2&
Public Const UnaryPlus As Long = 3&

Public Const BinaryAdd As Long = 1&
Public Const BinarySubtract As Long = 2&
Public Const BinaryMultiply As Long = 3&
Public Const BinaryDivide As Long = 4&
Public Const BinaryIntegerDivide As Long = 5&
Public Const BinaryModulo As Long = 6&
Public Const BinaryPower As Long = 7&
Public Const BinaryConcatenate As Long = 8&
Public Const BinaryEqual As Long = 9&
Public Const BinaryNotEqual As Long = 10&
Public Const BinaryLess As Long = 11&
Public Const BinaryLessEqual As Long = 12&
Public Const BinaryGreater As Long = 13&
Public Const BinaryGreaterEqual As Long = 14&
Public Const BinaryLike As Long = 15&
Public Const BinaryIs As Long = 16&
Public Const BinaryAnd As Long = 17&
Public Const BinaryOr As Long = 18&
Public Const BinaryXor As Long = 19&
Public Const BinaryEqv As Long = 20&
Public Const BinaryImp As Long = 21&

Public Type NodeRecord
    Kind As Long
    Token As Long
    Value As Long
    Flags As Long
    A As Long
    B As Long
    C As Long
    D As Long
    E As Long
    NextNode As Long
End Type

Private Nodes() As NodeRecord
Private Total As Long

Public Sub ClearNodes()
    ReDim Nodes(0& To 1023&)
    Total = 1&
End Sub

Public Function NewNode(ByVal Kind As Long, ByVal Token As Long) As Long
    If Total > UBound(Nodes) Then ReDim Preserve Nodes(0& To Total * 2&)
    Nodes(Total).Kind = Kind
    Nodes(Total).Token = Token
    NewNode = Total
    Total = Total + 1&
End Function

Public Function NodeCount() As Long
    NodeCount = Total
End Function

Public Function KindOf(ByVal Node As Long) As Long
    KindOf = Nodes(Node).Kind
End Function

Public Function TokenOf(ByVal Node As Long) As Long
    TokenOf = Nodes(Node).Token
End Function

Public Function ValueOf(ByVal Node As Long) As Long
    ValueOf = Nodes(Node).Value
End Function

Public Function FlagsOf(ByVal Node As Long) As Long
    FlagsOf = Nodes(Node).Flags
End Function

Public Function ChildA(ByVal Node As Long) As Long
    ChildA = Nodes(Node).A
End Function

Public Function ChildB(ByVal Node As Long) As Long
    ChildB = Nodes(Node).B
End Function

Public Function ChildC(ByVal Node As Long) As Long
    ChildC = Nodes(Node).C
End Function

Public Function ChildD(ByVal Node As Long) As Long
    ChildD = Nodes(Node).D
End Function

Public Function ChildE(ByVal Node As Long) As Long
    ChildE = Nodes(Node).E
End Function

Public Function NextOf(ByVal Node As Long) As Long
    NextOf = Nodes(Node).NextNode
End Function

Public Sub SetKind(ByVal Node As Long, ByVal Kind As Long)
    Nodes(Node).Kind = Kind
End Sub

Public Sub SetValue(ByVal Node As Long, ByVal Value As Long)
    Nodes(Node).Value = Value
End Sub

Public Sub SetFlags(ByVal Node As Long, ByVal Flags As Long)
    Nodes(Node).Flags = Flags
End Sub

Public Sub SetChildA(ByVal Node As Long, ByVal Child As Long)
    Nodes(Node).A = Child
End Sub

Public Sub SetChildB(ByVal Node As Long, ByVal Child As Long)
    Nodes(Node).B = Child
End Sub

Public Sub SetChildC(ByVal Node As Long, ByVal Child As Long)
    Nodes(Node).C = Child
End Sub

Public Sub SetChildD(ByVal Node As Long, ByVal Child As Long)
    Nodes(Node).D = Child
End Sub

Public Sub SetChildE(ByVal Node As Long, ByVal Child As Long)
    Nodes(Node).E = Child
End Sub

Public Sub SetNext(ByVal Node As Long, ByVal NextNode As Long)
    Nodes(Node).NextNode = NextNode
End Sub

' The number of nodes in a chain.
Public Function ChainLength(ByVal First As Long) As Long
    Dim Node As Long
    Dim Count As Long
    Node = First
    Do While Node <> 0&
        Count = Count + 1&
        Node = Nodes(Node).NextNode
    Loop
    ChainLength = Count
End Function
