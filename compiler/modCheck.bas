Attribute VB_Name = "modCheck"
'Checks that a parsed unit makes a program: a Main, procedures with names of their own, every name declared
'before it is used, and values that fit where they are stored. Links every name to its Dim or procedure.
Option Explicit

Private Const LONGLONG_LARGEST As String = "9223372036854775807"
Private Const LONGLONG_SMALLEST_MAGNITUDE As String = "9223372036854775808"

'The variables a procedure has declared so far, found by name: an open-addressing hash table.
Private Type NameTable
  Keys() As String     'folded names; "" = free
  Nodes() As Long      'their Dim nodes
  Size As Long         'a power of 2
  Count As Long
End Type

'The names a statement can see, in VB6's order (measured 2026-12-08): the variables of its procedure, those
'of its module, the procedures of its module (Private ones too), then the Public procedures and variables of
'the other modules. A name that two other modules make Public is ambiguous there.
Private Type NameScope
  Locals As NameTable      'the variables the procedure has declared so far
  Module As NameTable      'the module's variables
  Procedures As NameTable
  Foreign As NameTable     'the Public names of the other modules (their copies under the NODE_FOREIGNs)
  Ambiguous As NameTable   'names that more than one other module makes Public (the second copy)
  Hidden As NameTable      'the Private names of the other modules, only to say why they cannot be used
  Modules As NameTable     'the modules' names: the unit's root for its own, the NODE_FOREIGN of each other
  Members As NameTable     '"module.name" of the other modules' Public names, for Module2.S
  HiddenMembers As NameTable '"module.name" of their Private names, only to say why they cannot be used
  Procedure As Long        'the procedure being checked
End Type

'Checks what other modules may see of a unit: its procedures have names of their own and known types, and
'so do its module variables. Returns False after recording an error in the unit.
Public Function CheckDeclarations(Unit As SourceUnit) As Boolean
  Dim Procedures As NameTable
  Dim Module As NameTable
  Dim Node As Long
  Dim Found As Long
  Dim Folded As String

  NewNameTable Procedures
  NewNameTable Module
  Node = Unit.Nodes(Unit.Root).FirstChild
  Do While (Node <> 0)
    If IsProcedure(Unit, Node) Then
      Folded = TokenFolded(Unit, Unit.Nodes(Node).Extra)
      Found = LookUp(Procedures, Folded)
      If (Found <> 0) Then
        SetErrorAt Unit, Unit.Nodes(Node).Token, TokenText(Unit, Unit.Nodes(Node).Extra) & " is already declared on line " & _
          CStr(Unit.Tokens(Unit.Nodes(Found).Token).Line) & "."
        Exit Function
      End If
      AddName Procedures, Folded, Node
      If Not CheckSignature(Unit, Node) Then Exit Function
    End If
    Node = Unit.Nodes(Node).NextSibling
  Loop
  Node = Unit.Nodes(Unit.Root).FirstChild
  Do While (Node <> 0)
    If (Unit.Nodes(Node).Kind = NODE_DIM) Then
      If Not CheckDim(Unit, Module, 0, Node) Then Exit Function
      Found = LookUp(Procedures, TokenFolded(Unit, Unit.Nodes(Node).Token))
      If (Found <> 0) Then
        SetErrorAt Unit, Unit.Nodes(Node).Token, TokenText(Unit, Unit.Nodes(Node).Token) & " is already the name of the " & _
          ProcedureKind(Unit, Found) & " on line " & CStr(Unit.Tokens(Unit.Nodes(Found).Token).Line) & "."
        Exit Function
      End If
    End If
    Node = Unit.Nodes(Node).NextSibling
  Loop
  CheckDeclarations = True
End Function

'Returns a unit's procedure called Main, or 0.
Public Function FindMain(Unit As SourceUnit) As Long
  Dim Node As Long

  Node = Unit.Nodes(Unit.Root).FirstChild
  Do While (Node <> 0)
    If IsProcedure(Unit, Node) Then
      If TokenIs(Unit, Unit.Nodes(Node).Extra, "main") Then
        FindMain = Node
        Exit Function
      End If
    End If
    Node = Unit.Nodes(Node).NextSibling
  Loop
End Function

'Copies the procedures and module variables of the module Source into Target, so Target's checks and IR can
'use them: names, types and parameters, each with its node number in Source (Origin). The Public ones go
'under one NODE_FOREIGN; the Private ones under a second (Link = FOREIGN_PRIVATE), only to tell why Target
'cannot use them. Source's declarations are checked (CheckDeclarations); Source itself is only read.
Public Sub CopyDeclarations(Target As SourceUnit, Source As SourceUnit)
  Dim PublicGroup As Long
  Dim PrivateGroup As Long
  Dim Node As Long
  Dim IsPublic As Boolean

  PublicGroup = AddForeignGroup(Target, Source)
  PrivateGroup = AddForeignGroup(Target, Source)
  Target.Nodes(PrivateGroup).Link = FOREIGN_PRIVATE
  Node = Source.Nodes(Source.Root).FirstChild
  Do While (Node <> 0)
    IsPublic = False
    If IsProcedure(Source, Node) Then
      IsPublic = Not TokenIs(Source, Source.Nodes(Node).Token, "private")
    ElseIf (Source.Nodes(Node).Kind = NODE_DIM) Then
      IsPublic = (Source.Nodes(Node).Link = VARIABLE_PUBLIC)
    End If
    If (IsProcedure(Source, Node) Or (Source.Nodes(Node).Kind = NODE_DIM)) Then
      If IsPublic Then
        Call CopyDeclaration(Target, Source, Node, PublicGroup)
      Else
        Call CopyDeclaration(Target, Source, Node, PrivateGroup)
      End If
    End If
    Node = Source.Nodes(Node).NextSibling
  Loop
End Sub

'Adds a NODE_FOREIGN for the module Source to Target and returns it: Flags = Source's unit number, Extra =
'a token with Source's name.
Private Function AddForeignGroup(Target As SourceUnit, Source As SourceUnit) As Long
  Dim Group As Long

  Group = AddNode(Target, NODE_FOREIGN, 1, Target.Root)
  Target.Nodes(Group).Flags = Source.Index
  Target.Nodes(Group).Extra = AddNameToken(Target, Source.ModuleName, 0, 0)
  AddForeignGroup = Group
End Function

'Copies one declaration of Source (a procedure with its parameters and value, or a module variable) under
'Parent in Target; names and type names get tokens of their own in Target. Returns the copy. Recurses once,
'for the parameters of a procedure.
Private Function CopyDeclaration(Target As SourceUnit, Source As SourceUnit, ByVal Node As Long, ByVal Parent As Long) As Long
  Dim NameToken As Long
  Dim Copy As Long
  Dim Child As Long
  Dim ChildCopy As Long

  If (Source.Nodes(Node).Kind = NODE_DIM) Then NameToken = Source.Nodes(Node).Token Else NameToken = Source.Nodes(Node).Extra
  Copy = AddNode(Target, Source.Nodes(Node).Kind, CopyToken(Target, Source, NameToken), Parent)
  Target.Nodes(Copy).Flags = Source.Nodes(Node).Flags
  Target.Nodes(Copy).Origin = Node
  If (Source.Nodes(Node).Kind = NODE_DIM) Then
    Target.Nodes(Copy).Link = Source.Nodes(Node).Link
    Target.Nodes(Copy).Extra = CopyToken(Target, Source, Source.Nodes(Node).Extra)
  Else
    Target.Nodes(Copy).Extra = Target.Nodes(Copy).Token
    Child = Source.Nodes(Node).FirstChild
    Do While (Child <> 0)
      If (IsParameter(Source, Child) Or (Child = Source.Nodes(Node).Link)) Then
        ChildCopy = CopyDeclaration(Target, Source, Child, Copy)
        If (Child = Source.Nodes(Node).Link) Then Target.Nodes(Copy).Link = ChildCopy
      End If
      Child = Source.Nodes(Child).NextSibling
    Loop
  End If
  CopyDeclaration = Copy
End Function

'Returns a new name token in Target with the text and place of a token of Source.
Private Function CopyToken(Target As SourceUnit, Source As SourceUnit, ByVal Token As Long) As Long
  CopyToken = AddNameToken(Target, TokenText(Source, Token), Source.Tokens(Token).Line, Source.Tokens(Token).Column)
End Function

'Checks a unit's procedures, after CopyDeclarations has given it the other modules' names. Returns False
'after recording an error in the unit. The procedures and variables are known by name before any procedure
'is checked, so procedures may be written in any order.
Public Function CheckModule(Unit As SourceUnit) As Boolean
  Dim Scope As NameScope
  Dim Node As Long
  Dim Copy As Long
  Dim Folded As String
  Dim ModuleFolded As String

  NewNameTable Scope.Procedures
  NewNameTable Scope.Module
  NewNameTable Scope.Foreign
  NewNameTable Scope.Ambiguous
  NewNameTable Scope.Hidden
  NewNameTable Scope.Modules
  NewNameTable Scope.Members
  NewNameTable Scope.HiddenMembers
  If (Len(Unit.ModuleName) > 0) Then AddName Scope.Modules, FoldName(Unit.ModuleName), Unit.Root
  Node = Unit.Nodes(Unit.Root).FirstChild
  Do While (Node <> 0)
    Select Case Unit.Nodes(Node).Kind
      Case NODE_SUB, NODE_FUNCTION
        AddName Scope.Procedures, TokenFolded(Unit, Unit.Nodes(Node).Extra), Node
      Case NODE_DIM
        AddName Scope.Module, TokenFolded(Unit, Unit.Nodes(Node).Token), Node
      Case NODE_FOREIGN
        ModuleFolded = TokenFolded(Unit, Unit.Nodes(Node).Extra)
        If (Unit.Nodes(Node).Link <> FOREIGN_PRIVATE) Then AddName Scope.Modules, ModuleFolded, Node
        Copy = Unit.Nodes(Node).FirstChild
        Do While (Copy <> 0)
          If (Unit.Nodes(Copy).Kind = NODE_DIM) Then Folded = TokenFolded(Unit, Unit.Nodes(Copy).Token) Else Folded = TokenFolded(Unit, Unit.Nodes(Copy).Extra)
          If (Unit.Nodes(Node).Link = FOREIGN_PRIVATE) Then
            If (LookUp(Scope.Hidden, Folded) = 0) Then AddName Scope.Hidden, Folded, Copy
            AddName Scope.HiddenMembers, ModuleFolded & "." & Folded, Copy
          Else
            AddName Scope.Members, ModuleFolded & "." & Folded, Copy
            If (LookUp(Scope.Foreign, Folded) = 0) Then
              AddName Scope.Foreign, Folded, Copy
            ElseIf (LookUp(Scope.Ambiguous, Folded) = 0) Then
              AddName Scope.Ambiguous, Folded, Copy
            End If
          End If
          Copy = Unit.Nodes(Copy).NextSibling
        Loop
    End Select
    Node = Unit.Nodes(Node).NextSibling
  Loop

  Node = Unit.Nodes(Unit.Root).FirstChild
  Do While (Node <> 0)
    If IsProcedure(Unit, Node) Then
      If Not CheckProcedure(Unit, Scope, Node) Then Exit Function
    End If
    Node = Unit.Nodes(Node).NextSibling
  Loop
  CheckModule = True
End Function

'Returns the copy of another module's Public name (a procedure or a variable) that a token names, or 0. A
'name that the module itself declares is never looked up here (its own names win). A name that two other
'modules make Public is ambiguous: that is recorded as an error and 0 returned.
Private Function FindForeign(Unit As SourceUnit, Scope As NameScope, ByVal Token As Long) As Long
  Dim Folded As String
  Dim Second As Long

  Folded = TokenFolded(Unit, Token)
  Second = LookUp(Scope.Ambiguous, Folded)
  If (Second <> 0) Then
    SetErrorAt Unit, Token, "Ambiguous name: " & TokenText(Unit, Token) & " is Public in " & ModuleOf(Unit, LookUp(Scope.Foreign, Folded)) & _
      " and in " & ModuleOf(Unit, Second) & ", so this module cannot tell which one is meant (VB6: Ambiguous name detected)."
    Exit Function
  End If
  FindForeign = LookUp(Scope.Foreign, Folded)
End Function

'Returns the name of the module a copied declaration comes from.
Private Function ModuleOf(Unit As SourceUnit, ByVal Copy As Long) As String
  Dim Group As Long

  Group = Unit.Nodes(Copy).Parent
  ModuleOf = TokenText(Unit, Unit.Nodes(Group).Extra)
End Function

'Returns the procedure a token names: one of the module's own, else a Public one of another module; 0 when
'there is none (nothing recorded) or the name is ambiguous (recorded).
Private Function LookUpProcedure(Unit As SourceUnit, Scope As NameScope, ByVal Token As Long) As Long
  Dim Found As Long

  Found = LookUp(Scope.Procedures, TokenFolded(Unit, Token))
  If (Found = 0) Then
    Found = FindForeign(Unit, Scope, Token)
    If (Found <> 0) Then
      If Not IsProcedure(Unit, Found) Then Found = 0
    End If
  End If
  LookUpProcedure = Found
End Function

'Records why a name cannot be used when another module has it as Private, or when it is a module's name;
'returns True when it did.
Private Function ReportHidden(Unit As SourceUnit, Scope As NameScope, ByVal Token As Long) As Boolean
  Dim Found As Long

  Found = LookUp(Scope.Hidden, TokenFolded(Unit, Token))
  If (Found <> 0) Then
    ReportPrivateCopy Unit, Token, Found
    ReportHidden = True
  ElseIf (LookUp(Scope.Modules, TokenFolded(Unit, Token)) <> 0) Then
    SetErrorAt Unit, Token, TokenText(Unit, Token) & " is a module; write " & TokenText(Unit, Token) & _
      ".<name> to use a name in it (VB6: Expected variable or procedure, not module)."
    ReportHidden = True
  End If
End Function

'Records that a token names a Private declaration of another module (Copy is its copy).
Private Sub ReportPrivateCopy(Unit As SourceUnit, ByVal Token As Long, ByVal Copy As Long)
  If (Unit.Nodes(Copy).Kind = NODE_DIM) Then
    SetErrorAt Unit, Token, TokenText(Unit, Token) & " is a Private variable of " & ModuleOf(Unit, Copy) & _
      " (declared with Dim or Private): only that module can use it. Declare it Public there to use it here."
  Else
    SetErrorAt Unit, Token, TokenText(Unit, Token) & " is a Private " & ProcedureKind(Unit, Copy) & " of " & ModuleOf(Unit, Copy) & _
      ": only that module can call it. Make it Public there to call it from here."
  End If
End Sub

'Returns what <Qualifier>.<Token> names: a module variable or procedure of the module the qualifier names
'(its own module: Private ones too, never a procedure's local; another module: its Public ones). As in VB6
'(measured 2026-12-08), a variable or procedure with the module's name hides the module. Returns 0 after
'recording why there is nothing.
Private Function FindQualified(Unit As SourceUnit, Scope As NameScope, ByVal Qualifier As Long, ByVal Token As Long) As Long
  Dim Found As Long
  Dim Group As Long
  Dim Key As String

  Found = FindVariable(Unit, Scope, Qualifier)
  If HasError(Unit) Then Exit Function
  If (Found <> 0) Then
    SetErrorAt Unit, Qualifier, TokenText(Unit, Qualifier) & " is a variable here, not a module, so no name can follow it after a dot (VB6: Invalid qualifier)."
    Exit Function
  End If
  Found = LookUpProcedure(Unit, Scope, Qualifier)
  If HasError(Unit) Then Exit Function
  If (Found <> 0) Then
    SetErrorAt Unit, Qualifier, TokenText(Unit, Qualifier) & " is a " & ProcedureKind(Unit, Found) & " here, not a module, so no name can follow it after a dot."
    Exit Function
  End If
  Group = LookUp(Scope.Modules, TokenFolded(Unit, Qualifier))
  If (Group = 0) Then
    SetErrorAt Unit, Qualifier, "There is no module called """ & TokenText(Unit, Qualifier) & """."
    Exit Function
  End If
  If (Group = Unit.Root) Then
    Found = LookUp(Scope.Module, TokenFolded(Unit, Token))
    If (Found = 0) Then Found = LookUp(Scope.Procedures, TokenFolded(Unit, Token))
  Else
    Key = TokenFolded(Unit, Qualifier) & "." & TokenFolded(Unit, Token)
    Found = LookUp(Scope.Members, Key)
    If (Found = 0) Then
      If (LookUp(Scope.HiddenMembers, Key) <> 0) Then
        ReportPrivateCopy Unit, Token, LookUp(Scope.HiddenMembers, Key)
        Exit Function
      End If
    End If
  End If
  If (Found = 0) Then
    SetErrorAt Unit, Token, TokenText(Unit, Qualifier) & " has no Sub, Function or module variable called """ & TokenText(Unit, Token) & _
      """ (VB6: Method or data member not found)."
    Exit Function
  End If
  FindQualified = Found
End Function

'Returns the Dim of <Qualifier>.<Token> where only a variable can stand (a value given, a For's counter), or 0
'after recording why not. A Function's name with its module in front is a call, never its value (VB6,
'measured 2026-12-08).
Private Function FindQualifiedVariable(Unit As SourceUnit, Scope As NameScope, ByVal Qualifier As Long, ByVal Token As Long) As Long
  Dim Found As Long

  Found = FindQualified(Unit, Scope, Qualifier, Token)
  If (Found = 0) Then Exit Function
  If (Unit.Nodes(Found).Kind = NODE_SUB) Then
    SetErrorAt Unit, Token, TokenText(Unit, Qualifier) & "." & TokenText(Unit, Token) & " is a Sub, not a variable; it has no value."
    Exit Function
  ElseIf (Unit.Nodes(Found).Kind = NODE_FUNCTION) Then
    SetErrorAt Unit, Token, TokenText(Unit, Qualifier) & "." & TokenText(Unit, Token) & _
      " is a Function, not a variable; with its module in front it can only be called. Inside the Function, write " & _
      TokenText(Unit, Token) & " alone to set its value."
    Exit Function
  End If
  FindQualifiedVariable = Found
End Function

'Finds the types of a procedure's parameters and value, so calls can be checked before the procedure
'itself is. Returns False after recording an error.
Private Function CheckSignature(Unit As SourceUnit, ByVal Procedure As Long) As Boolean
  Dim Node As Long

  Node = Unit.Nodes(Procedure).FirstChild
  Do While (Node <> 0)
    If (Unit.Nodes(Node).Kind = NODE_DIM) Then
      If (IsParameter(Unit, Node) Or (Node = Unit.Nodes(Procedure).Link)) Then
        If Not ResolveType(Unit, Node) Then Exit Function
      End If
    End If
    Node = Unit.Nodes(Node).NextSibling
  Loop
  CheckSignature = True
End Function

'Sets a Dim's Flags to the type its type token names. Returns False after recording an error.
Private Function ResolveType(Unit As SourceUnit, ByVal Node As Long) As Boolean
  Dim TypeCode As Long

  TypeCode = TypeFromName(TokenFolded(Unit, Unit.Nodes(Node).Extra))
  If (TypeCode = TYPE_NONE) Then
    If IsTypeNotSupportedYet(TokenFolded(Unit, Unit.Nodes(Node).Extra)) Then
      SetErrorAt Unit, Unit.Nodes(Node).Extra, "The type " & TokenText(Unit, Unit.Nodes(Node).Extra) & " is not supported yet."
    Else
      SetErrorAt Unit, Unit.Nodes(Node).Extra, "There is no type called """ & TokenText(Unit, Unit.Nodes(Node).Extra) & """."
    End If
    Exit Function
  End If
  Unit.Nodes(Node).Flags = TypeCode
  ResolveType = True
End Function

'Returns "Sub" or "Function", for messages.
Private Function ProcedureKind(Unit As SourceUnit, ByVal Procedure As Long) As String
  If (Unit.Nodes(Procedure).Kind = NODE_FUNCTION) Then ProcedureKind = "Function" Else ProcedureKind = "Sub"
End Function

'Returns the Dim of a variable the procedure can see (its own first, then the module's, then a Public one of
'another module unless the module has a procedure of that name), or 0. An ambiguous name is recorded.
Private Function FindVariable(Unit As SourceUnit, Scope As NameScope, ByVal Token As Long) As Long
  Dim Found As Long

  Found = LookUp(Scope.Locals, TokenFolded(Unit, Token))
  If (Found = 0) Then Found = LookUp(Scope.Module, TokenFolded(Unit, Token))
  If (Found = 0) Then
    If (LookUp(Scope.Procedures, TokenFolded(Unit, Token)) = 0) Then
      Found = FindForeign(Unit, Scope, Token)
      If (Found <> 0) Then
        If (Unit.Nodes(Found).Kind <> NODE_DIM) Then Found = 0
      End If
    End If
  End If
  FindVariable = Found
End Function

'Tells whether a node is a Sub or a Function.
Private Function IsProcedure(Unit As SourceUnit, ByVal Node As Long) As Boolean
  IsProcedure = ((Unit.Nodes(Node).Kind = NODE_SUB) Or (Unit.Nodes(Node).Kind = NODE_FUNCTION))
End Function

'Checks a procedure's statements in the order of the source, those inside blocks included (a Dim inside an
'If counts from there on, as in VB6). Returns False after recording an error.
Private Function CheckProcedure(Unit As SourceUnit, Scope As NameScope, ByVal Procedure As Long) As Boolean
  Dim Statement As Long
  Dim Target As Long

  NewNameTable Scope.Locals
  Scope.Procedure = Procedure
  Statement = Unit.Nodes(Procedure).FirstChild
  Do While (Statement <> 0)
    Select Case Unit.Nodes(Statement).Kind
      Case NODE_DIM
        If Not CheckDim(Unit, Scope.Locals, Procedure, Statement) Then Exit Function
      Case NODE_ASSIGNMENT
        If (Unit.Nodes(Statement).Qualifier <> 0) Then
          Target = FindQualifiedVariable(Unit, Scope, Unit.Nodes(Statement).Qualifier, Unit.Nodes(Statement).Token)
          If (Target = 0) Then Exit Function
        Else
          Target = FindVariable(Unit, Scope, Unit.Nodes(Statement).Token)
          If (Target = 0) Then
            ReportNotVariable Unit, Scope, Unit.Nodes(Statement).Token
            Exit Function
          End If
        End If
        Unit.Nodes(Statement).Link = Target
        If Not CheckExpression(Unit, Scope, Unit.Nodes(Statement).Flags, Unit.Nodes(Statement).Extra) Then Exit Function
        If Not CheckLoneNumber(Unit, Unit.Nodes(Statement).Extra, Unit.Nodes(Target).Flags) Then Exit Function
      Case NODE_CALL_STATEMENT
        If Not CheckExpression(Unit, Scope, Unit.Nodes(Statement).Flags, Unit.Nodes(Statement).Extra) Then Exit Function
      Case NODE_LOOP
        If (Unit.Nodes(Statement).Flags = LOOP_FOR) Then
          If Not CheckCounter(Unit, Scope, Statement) Then Exit Function
        End If
      Case NODE_BRANCH, NODE_WHILE_TEST, NODE_UNTIL_TEST, NODE_FOR_VALUE, NODE_SELECT, NODE_CASE_VALUE, NODE_CASE_LOW, NODE_CASE_HIGH
        If (Unit.Nodes(Statement).Flags <> 0) Then
          If Not CheckExpression(Unit, Scope, Unit.Nodes(Statement).Flags, Unit.Nodes(Statement).Extra) Then Exit Function
        End If
    End Select
    Statement = NextInSource(Unit, Statement, Procedure)
  Loop
  CheckProcedure = True
End Function

'Records why a name that is not a variable the procedure can see cannot be given a value.
Private Sub ReportNotVariable(Unit As SourceUnit, Scope As NameScope, ByVal Token As Long)
  Dim Found As Long

  Found = LookUpProcedure(Unit, Scope, Token)
  If (Found = 0) Then
    Call FindName(Unit, Scope, Token)
  ElseIf (Unit.Nodes(Found).Kind = NODE_FUNCTION) Then
    SetErrorAt Unit, Token, TokenText(Unit, Token) & " is a Function; its value can only be set inside it."
  ElseIf TokenIs(Unit, Token, "main") Then
    SetErrorAt Unit, Token, "Sub Main has no value; write Function Main() As Long to give the program an exit code."
  Else
    SetErrorAt Unit, Token, TokenText(Unit, Token) & " is a Sub; it has no value."
  End If
End Sub

'Checks a call (NODE_CALL): the name is a procedure, not a variable (only the value of the Function the call
'is in may share its name: with () or as a statement it calls the Function again); a Sub only as a
'statement; as many arguments as parameters. Links the call to the procedure and each argument to its
'parameter. Returns False after recording an error.
Private Function CheckCall(Unit As SourceUnit, Scope As NameScope, ByVal CallNode As Long) As Boolean
  Dim Token As Long
  Dim Found As Long
  Dim Argument As Long
  Dim Parameter As Long

  Token = Unit.Nodes(CallNode).Token
  If (Unit.Nodes(CallNode).Qualifier <> 0) Then
    Found = FindQualified(Unit, Scope, Unit.Nodes(CallNode).Qualifier, Token)
    If (Found = 0) Then Exit Function
  Else
    Found = FindVariable(Unit, Scope, Token)
  End If
  If (Found <> 0) Then
    'A qualified name may already have found its procedure; a variable it found is never a Function's value.
    If (Unit.Nodes(Found).Kind = NODE_DIM) Then
      If Not IsFunctionValue(Unit, Found) Then
        If (Unit.Nodes(CallNode).Flags = 1) Then
          SetErrorAt Unit, Token, TokenText(Unit, Token) & " is a variable; it cannot be called."
        Else
          SetErrorAt Unit, Token, TokenText(Unit, Token) & " is a variable, not a Function."
        End If
        Exit Function
      End If
    End If
  End If
  If HasError(Unit) Then Exit Function
  If (Unit.Nodes(CallNode).Qualifier = 0) Then Found = FindProcedure(Unit, Scope, Token)
  If (Found = 0) Then Exit Function
  If ((Unit.Nodes(Found).Kind = NODE_SUB) And (Unit.Nodes(CallNode).Flags <> 1)) Then
    SetErrorAt Unit, Token, TokenText(Unit, Token) & " is a Sub; it has no value. Only a Function gives a value."
    Exit Function
  End If
  Unit.Nodes(CallNode).Link = Found
  Argument = Unit.Nodes(CallNode).FirstChild
  Parameter = NextParameter(Unit, Unit.Nodes(Found).FirstChild)
  Do While ((Argument <> 0) And (Parameter <> 0))
    Unit.Nodes(Argument).Link = Parameter
    Argument = Unit.Nodes(Argument).NextSibling
    Parameter = NextParameter(Unit, Unit.Nodes(Parameter).NextSibling)
  Loop
  If ((Argument <> 0) Or (Parameter <> 0)) Then
    ReportArgumentCount Unit, Token, Found, CountArguments(Unit, CallNode)
    Exit Function
  End If
  Argument = Unit.Nodes(CallNode).FirstChild
  Do While (Argument <> 0)
    If Not CheckByReference(Unit, Argument, Found) Then Exit Function
    Argument = Unit.Nodes(Argument).NextSibling
  Loop
  CheckCall = True
End Function

'Returns the first parameter from Node on among a procedure's children, or 0.
Private Function NextParameter(Unit As SourceUnit, ByVal Node As Long) As Long
  Do While (Node <> 0)
    If IsParameter(Unit, Node) Then
      NextParameter = Node
      Exit Function
    End If
    Node = Unit.Nodes(Node).NextSibling
  Loop
End Function

'Checks an argument passed to a ByRef parameter. When the argument is only the name of a variable, the
'variable itself is passed (VB6, measured): its type must be the parameter's ("ByRef argument type
'mismatch" in VB6), and the argument is marked ARGUMENT_BY_REFERENCE. Anything else, also a variable in
'parentheses, is passed as a copy. The argument's expression is already checked. Returns False after
'recording an error.
Private Function CheckByReference(Unit As SourceUnit, ByVal Argument As Long, ByVal Procedure As Long) As Boolean
  Dim Top As Long
  Dim Parameter As Long
  Dim Variable As Long
  Dim Start As Long

  CheckByReference = True
  Parameter = Unit.Nodes(Argument).Link
  If (Unit.Nodes(Parameter).Link <> PARAMETER_BYREF) Then Exit Function
  Top = Unit.Nodes(Argument).FirstChild
  If (Unit.Nodes(Top).Kind <> NODE_NAME) Then Exit Function
  Start = Unit.Nodes(Top).Token
  If (Unit.Nodes(Top).Qualifier <> 0) Then Start = Unit.Nodes(Top).Qualifier
  If (Start <> Unit.Nodes(Argument).Token) Then Exit Function
  Variable = Unit.Nodes(Top).Link
  If (Unit.Nodes(Variable).Kind <> NODE_DIM) Then Exit Function
  If (Unit.Nodes(Variable).Flags <> Unit.Nodes(Parameter).Flags) Then
    SetErrorAt Unit, Unit.Nodes(Top).Token, "ByRef argument type mismatch: " & TokenText(Unit, Unit.Nodes(Top).Token) & " is " & _
      TokenText(Unit, Unit.Nodes(Variable).Extra) & ", but " & TokenText(Unit, Unit.Nodes(Parameter).Token) & " of " & _
      TokenText(Unit, Unit.Nodes(Procedure).Extra) & " is a ByRef " & TokenText(Unit, Unit.Nodes(Parameter).Extra) & _
      ". Pass a variable of that type, or write (" & TokenText(Unit, Unit.Nodes(Top).Token) & ") to pass a copy."
    CheckByReference = False
    Exit Function
  End If
  Unit.Nodes(Argument).Flags = ARGUMENT_BY_REFERENCE
End Function

'Returns how many arguments a call has.
Private Function CountArguments(Unit As SourceUnit, ByVal CallNode As Long) As Long
  Dim Argument As Long

  Argument = Unit.Nodes(CallNode).FirstChild
  Do While (Argument <> 0)
    CountArguments = (CountArguments + 1)
    Argument = Unit.Nodes(Argument).NextSibling
  Loop
End Function

'Records that a call gives another number of arguments than the procedure has parameters (VB6: Argument not
'optional, or Wrong number of arguments).
Private Sub ReportArgumentCount(Unit As SourceUnit, ByVal Token As Long, ByVal Procedure As Long, ByVal Given As Long)
  Dim Needed As String

  Select Case Unit.Nodes(Procedure).Flags
    Case 0
      Needed = "no arguments"
    Case 1
      Needed = "1 argument"
    Case Else
      Needed = CStr(Unit.Nodes(Procedure).Flags) & " arguments"
  End Select
  If (Given = 1) Then
    SetErrorAt Unit, Token, TokenText(Unit, Token) & " takes " & Needed & "; 1 is given here."
  Else
    SetErrorAt Unit, Token, TokenText(Unit, Token) & " takes " & Needed & "; " & CStr(Given) & " are given here."
  End If
End Sub

'Returns the procedure of a name, or 0 after recording that there is none (or that it is Private in another
'module, or ambiguous).
Private Function FindProcedure(Unit As SourceUnit, Scope As NameScope, ByVal Token As Long) As Long
  FindProcedure = LookUpProcedure(Unit, Scope, Token)
  If (FindProcedure = 0) Then
    If Not ReportHidden(Unit, Scope, Token) Then SetErrorAt Unit, Token, "There is no Sub or Function called """ & TokenText(Unit, Token) & """."
  End If
End Function

'Checks the counter of a For loop: a declared whole-number variable; links the loop to its Dim.
Private Function CheckCounter(Unit As SourceUnit, Scope As NameScope, ByVal LoopNode As Long) As Boolean
  Dim Counter As Long

  Counter = Unit.Nodes(LoopNode).Extra
  If (Unit.Nodes(LoopNode).Qualifier <> 0) Then
    Unit.Nodes(LoopNode).Link = FindQualifiedVariable(Unit, Scope, Unit.Nodes(LoopNode).Qualifier, Counter)
  Else
    Unit.Nodes(LoopNode).Link = FindName(Unit, Scope, Counter)
  End If
  If (Unit.Nodes(LoopNode).Link = 0) Then Exit Function
  If (Unit.Nodes(LoopNode).Link = Unit.Nodes(Scope.Procedure).Link) Then
    SetErrorAt Unit, Counter, TokenText(Unit, Counter) & " is the value of this Function; it cannot be the counter of a For. Count in a variable instead."
    Exit Function
  End If
  If (Unit.Nodes(Unit.Nodes(LoopNode).Link).Flags = TYPE_BOOLEAN) Then
    SetErrorAt Unit, Counter, "A Boolean as the counter of a For is not supported yet."
    Exit Function
  End If
  CheckCounter = True
End Function

'Checks one variable of a Dim, or the value of a Function: its name is new in Names and its type is known;
'then adds it to Names. Procedure is the procedure it is in (0 for a variable of the module).
Private Function CheckDim(Unit As SourceUnit, Names As NameTable, ByVal Procedure As Long, ByVal Node As Long) As Boolean
  Dim Folded As String
  Dim TypeCode As Long
  Dim Found As Long

  Folded = TokenFolded(Unit, Unit.Nodes(Node).Token)
  If (Procedure <> 0) Then
    If ((Folded = TokenFolded(Unit, Unit.Nodes(Procedure).Extra)) And (Node <> Unit.Nodes(Procedure).Link)) Then
      SetErrorAt Unit, Unit.Nodes(Node).Token, TokenText(Unit, Unit.Nodes(Node).Token) & " is already declared: it is the name of this procedure."
      Exit Function
    End If
  End If
  Found = LookUp(Names, Folded)
  If (Found <> 0) Then
    SetErrorAt Unit, Unit.Nodes(Node).Token, """" & TokenText(Unit, Unit.Nodes(Node).Token) & """ is already declared on line " & _
      CStr(Unit.Tokens(Unit.Nodes(Found).Token).Line) & "."
    Exit Function
  End If
  If Not ResolveType(Unit, Node) Then Exit Function
  AddName Names, Folded, Node
  CheckDim = True
End Function

'Checks the expression nodes First to Top: every name is a variable (linked to its Dim) or a Function (linked
'to it; a variable of the procedure wins, as in VB6), and every number fits in a LongLong (the largest
'negative one only right after a minus sign). Returns False after an error.
Private Function CheckExpression(Unit As SourceUnit, Scope As NameScope, ByVal First As Long, ByVal Top As Long) As Boolean
  Dim Node As Long
  Dim Negated As Boolean
  Dim Token As Long
  Dim Found As Long
  Dim Value As String

  For Node = First To Top
    Select Case Unit.Nodes(Node).Kind
      Case NODE_CALL
        If Not CheckCall(Unit, Scope, Node) Then Exit Function
      Case NODE_NAME
        'A variable, or else a Function called without () and without arguments.
        Token = Unit.Nodes(Node).Token
        If (Unit.Nodes(Node).Qualifier <> 0) Then
          Found = FindQualified(Unit, Scope, Unit.Nodes(Node).Qualifier, Token)
          If (Found = 0) Then Exit Function
        Else
          Found = FindVariable(Unit, Scope, Token)
          If (Found = 0) Then
            If HasError(Unit) Then Exit Function
            Found = LookUpProcedure(Unit, Scope, Token)
            If (Found = 0) Then
              Call FindName(Unit, Scope, Token)
              Exit Function
            End If
          End If
        End If
        If IsProcedure(Unit, Found) Then
          If (Unit.Nodes(Found).Kind = NODE_SUB) Then
            SetErrorAt Unit, Token, TokenText(Unit, Token) & " is a Sub; it has no value. Only a Function gives a value."
            Exit Function
          End If
          If (Unit.Nodes(Found).Flags <> 0) Then
            ReportArgumentCount Unit, Token, Found, 0
            Exit Function
          End If
        End If
        Unit.Nodes(Node).Link = Found
      Case NODE_NUMBER
        Negated = False
        If (Node < Top) Then Negated = ((Unit.Nodes(Node + 1).Kind = NODE_NEGATE) And (Unit.Nodes(Node + 1).FirstChild = Node))
        'Hex, octal and numbers with a type character were checked when read; a negative one is hex or octal.
        Value = NumberValue(Unit, Node)
        If (Left$(Value, 1) <> "-") Then
          If Not DigitsFit(Value, Negated, LONGLONG_LARGEST, LONGLONG_SMALLEST_MAGNITUDE) Then
            SetErrorAt Unit, Unit.Nodes(Node).Token, "The number " & Shortened(Value) & _
              " is too large: whole numbers go from -9223372036854775808 to 9223372036854775807."
            Exit Function
          End If
        End If
    End Select
  Next Node
  CheckExpression = True
End Function

'Tells whether a Dim is the value of a Function (the variable with the Function's name).
Private Function IsFunctionValue(Unit As SourceUnit, ByVal Declaration As Long) As Boolean
  Dim Parent As Long

  Parent = Unit.Nodes(Declaration).Parent
  If (Unit.Nodes(Parent).Kind = NODE_FUNCTION) Then IsFunctionValue = (Unit.Nodes(Parent).Link = Declaration)
End Function

'Returns the Dim node of a variable the procedure can see, or 0 after recording that it is not declared.
Private Function FindName(Unit As SourceUnit, Scope As NameScope, ByVal Token As Long) As Long
  FindName = FindVariable(Unit, Scope, Token)
  If (FindName = 0) Then
    If Not ReportHidden(Unit, Scope, Token) Then SetErrorAt Unit, Token, """" & TokenText(Unit, Token) & """ is not declared. Declare it with Dim before it is used."
  End If
End Function

'Makes an empty table of names.
Private Sub NewNameTable(Names As NameTable)
  Names.Size = 64
  Names.Count = 0
  ReDim Names.Keys(0 To (Names.Size - 1)) As String
  ReDim Names.Nodes(0 To (Names.Size - 1)) As Long
End Sub

'Returns the node stored for a folded name, or 0.
Private Function LookUp(Names As NameTable, ByVal Folded As String) As Long
  Dim Slot As Long

  Slot = (HashOf(Folded) And (Names.Size - 1))
  Do While (Len(Names.Keys(Slot)) > 0)
    If (StrComp(Names.Keys(Slot), Folded, vbBinaryCompare) = 0) Then
      LookUp = Names.Nodes(Slot)
      Exit Function
    End If
    Slot = ((Slot + 1) And (Names.Size - 1))
  Loop
End Function

'Stores a folded name that is not in the table yet; the table doubles when half full.
Private Sub AddName(Names As NameTable, ByVal Folded As String, ByVal Node As Long)
  Dim OldKeys() As String
  Dim OldNodes() As Long
  Dim Index As Long
  Dim Slot As Long

  If (((Names.Count + 1) * 2&) > Names.Size) Then
    OldKeys = Names.Keys
    OldNodes = Names.Nodes
    Names.Size = (Names.Size * 2&)
    ReDim Names.Keys(0 To (Names.Size - 1)) As String
    ReDim Names.Nodes(0 To (Names.Size - 1)) As Long
    Names.Count = 0
    For Index = 0 To UBound(OldKeys)
      If (Len(OldKeys(Index)) > 0) Then AddName Names, OldKeys(Index), OldNodes(Index)
    Next Index
  End If
  Slot = (HashOf(Folded) And (Names.Size - 1))
  Do While (Len(Names.Keys(Slot)) > 0)
    Slot = ((Slot + 1) And (Names.Size - 1))
  Loop
  Names.Keys(Slot) = Folded
  Names.Nodes(Slot) = Node
  Names.Count = (Names.Count + 1)
End Sub

'Returns a hash of a text (kept below 2^24, so no overflow).
Private Function HashOf(ByVal Text As String) As Long
  Dim Index As Long
  Dim Hash As Long

  Hash = 5381
  For Index = 1 To Len(Text)
    Hash = ((((Hash * 33&) Xor (AscW(Mid$(Text, Index, 1)) And &HFFFF&))) And &HFFFFFF)
  Next Index
  HashOf = Hash
End Function

'Checks a number standing alone (with or without a minus sign) that is stored in a TargetType: when it
'cannot fit, that is known now and refused. Returns False after recording an error.
Private Function CheckLoneNumber(Unit As SourceUnit, ByVal Top As Long, ByVal TargetType As Long) As Boolean
  Dim Number As Long
  Dim Negated As Boolean
  Dim Sign As String
  Dim Value As String
  Dim Written As String

  If (TargetType = TYPE_BOOLEAN) Then
    'Every number fits in a Boolean: any value but 0 becomes True.
    CheckLoneNumber = True
    Exit Function
  End If
  Number = Top
  If (Unit.Nodes(Top).Kind = NODE_NEGATE) Then
    Number = Unit.Nodes(Top).FirstChild
    Negated = True
  End If
  If (Unit.Nodes(Number).Kind = NODE_NUMBER) Then
    'The value without its sign, and whether it is negative in all.
    Value = NumberValue(Unit, Number)
    If (Left$(Value, 1) = "-") Then
      Value = Mid$(Value, 2)
      Negated = Not Negated
    End If
    If (Value = "0") Then Negated = False
    If Not DigitsFit(Value, Negated, TypeLargest(TargetType), TypeSmallestMagnitude(TargetType)) Then
      If (Unit.Nodes(Top).Kind = NODE_NEGATE) Then Sign = "-"
      Written = TokenText(Unit, Unit.Nodes(Number).Extra)
      If (Written = Value) Then
        Written = "The number " & Sign & Shortened(Value)
      Else
        If Negated Then Value = "-" & Value
        Written = "The number " & Sign & Shortened(Written) & " (" & Value & ")"
      End If
      SetErrorAt Unit, Unit.Nodes(Top).Token, Written & " does not fit in " & _
        TypeTitle(TargetType, True) & " (" & TypeSmallest(TargetType) & " to " & TypeLargest(TargetType) & ")."
      Exit Function
    End If
  End If
  CheckLoneNumber = True
End Function

'Tells whether digits (no leading zeros) fit below a limit, by comparing them as text (no arithmetic).
Private Function DigitsFit(ByVal Digits As String, ByVal Negated As Boolean, ByVal Largest As String, ByVal SmallestMagnitude As String) As Boolean
  Dim Limit As String

  If Negated Then Limit = SmallestMagnitude Else Limit = Largest
  If (Len(Digits) <> Len(Limit)) Then
    DigitsFit = (Len(Digits) < Len(Limit))
  Else
    DigitsFit = (StrComp(Digits, Limit, vbBinaryCompare) <= 0)
  End If
End Function

'Returns text cut to 30 characters with ... after it, for long numbers in messages.
Private Function Shortened(ByVal Text As String) As String
  If (Len(Text) > 30) Then
    Shortened = Left$(Text, 30) & "..."
  Else
    Shortened = Text
  End If
End Function
