# Checks With: members read, written and called through a leading dot, evaluation of the object once,
# nesting, loops, exits and jumps, what happens when the object cannot be evaluated, and the forms
# that are refused.
param(
 [Parameter(Mandatory=$true)][string]$CompilerExe,
 [string]$Clang='C:\Program Files\LLVM\bin\clang.exe'
)
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
$utf8=New-Object Text.UTF8Encoding($false,$true)
$evidence=Join-Path ([IO.Path]::GetTempPath()) ('ube with '+[guid]::NewGuid())
$null=New-Item -ItemType Directory -Path $evidence
$script:assertions=0
$script:serial=0
function Require([bool]$Value,[string]$Message){$script:assertions++;if(-not $Value){throw "$Message Evidence: $evidence"}}
function Quote([string]$Value){'"'+[regex]::Replace([regex]::Replace($Value,'(\\*)"','$1$1\"'),'(\\+)$','$1$1')+'"'}
function Run([string]$File,[string[]]$Arguments,[int]$Deadline=60000){
 $script:serial++;$prefix=Join-Path $evidence ('process-'+$script:serial)
 $start=@{FilePath=$File;WorkingDirectory=$evidence;WindowStyle='Hidden';PassThru=$true;RedirectStandardOutput=($prefix+'.stdout');RedirectStandardError=($prefix+'.stderr')}
 if($Arguments.Count -gt 0){$start.ArgumentList=(($Arguments|ForEach-Object{Quote $_}) -join ' ')}
 $p=Start-Process @start
 try{$null=$p.Handle;if(-not $p.WaitForExit($Deadline)){$p.Kill();$null=$p.WaitForExit(5000);throw "Deadline: $prefix"};$p.Refresh();return [pscustomobject]@{Exit=$p.ExitCode;Out=[IO.File]::ReadAllText($prefix+'.stdout',$utf8);Error=[IO.File]::ReadAllText($prefix+'.stderr',$utf8)}}finally{$p.Dispose()}
}

# The class every program uses.
$class=@(
 'VERSION 1.0 CLASS',
 'BEGIN',
 "  MultiUse = -1  'True",
 'END',
 'Attribute VB_Name = "Thing"',
 'Option Explicit',
 'Public Value As Long',
 'Public Text As String',
 'Public Link As Thing',
 'Public Sub Add(ByVal Amount As Long)',
 '    Value = Value + Amount',
 'End Sub',
 'Public Function Twice() As Long',
 '    Twice = Value * 2',
 'End Function',
 'Public Function Plus(ByVal Amount As Long) As Long',
 '    Plus = Value + Amount',
 'End Function',
 "' Uses With inside a class, next to the members of the class itself.",
 'Public Sub CopyFrom(ByVal Other As Thing)',
 '    With Other',
 '        Value = .Value',
 '        Text = .Text',
 '    End With',
 'End Sub')

# Writes a project of the class and one module into its own folder and returns the manifest path.
function New-Project([string]$Name,[string[]]$Lines,[string]$Optimization){
 $directory=Join-Path $evidence $Name;$null=New-Item -ItemType Directory -Path $directory
 [IO.File]::WriteAllText((Join-Path $directory 'Thing.cls'),($class -join "`r`n")+"`r`n",$utf8)
 [IO.File]::WriteAllText((Join-Path $directory 'Program.bas'),((@('Attribute VB_Name = "Program"')+$Lines) -join "`r`n")+"`r`n",$utf8)
 $manifest=Join-Path $directory 'Probe.UBE'
 [IO.File]::WriteAllText($manifest,(@('UBE-Project 1','Name = "Probe"','Kind = "Exe"','Startup = "Main"','DebugInformation = "None"',('Optimization = "'+$Optimization+'"'),'Source = "Thing.cls"','Source = "Program.bas"') -join "`r`n")+"`r`n",$utf8)
 return $manifest
}

# Each accepted program must build, unoptimized and optimized, and return 42.
# A program returns the number of its first failing check instead.
$accepted=[ordered]@{
 'members'=@(
  'Private Function Echo(ByVal Value As Long) As Long',
  '    Echo = Value',
  'End Function',
  'Private Sub Bump(ByRef Value As Long)',
  '    Value = Value + 1',
  'End Sub',
  'Public Function Main() As Long',
  '    Dim Item As Thing',
  '    Dim Total As Long',
  '    Set Item = New Thing',
  '    With Item',
  '        .Value = 4',
  '        .Value = .Value + 1',
  '        .Text = "five"',
  '        Total = .Value + .Value',
  '        .Add 3',
  '        Call .Add(2)',
  '        Total = Total + .Twice()',
  '        Total = Total + Echo(.Value) + .Plus(.Value)',
  '        If .Value = 10 Then Total = Total + 1000',
  '        Bump .Value',
  '    End With',
  '    Main = 1: If Item.Value <> 11 Then Exit Function',
  '    Main = 2: If Total <> 1060 Then Exit Function',
  '    Main = 3: If Item.Text <> "five" Then Exit Function',
  '    Main = 42',
  'End Function')
 'object-once'=@(
  'Private Calls As Long',
  'Private Function Make() As Thing',
  '    Calls = Calls + 1',
  '    Set Make = New Thing',
  'End Function',
  'Public Function Main() As Long',
  '    Dim First As Thing',
  '    Dim Current As Thing',
  '    Dim Seen As Long',
  '    With Make()',
  '        .Value = 3',
  '        .Add 4',
  '        Seen = .Value',
  '    End With',
  '    Main = 1: If Calls <> 1 Then Exit Function',
  '    Main = 2: If Seen <> 7 Then Exit Function',
  "    ' Pointing the variable at another object inside the block does not change the object of the With.",
  '    Set First = New Thing',
  '    Set Current = First',
  '    With Current',
  '        Set Current = New Thing',
  '        .Value = 9',
  '    End With',
  '    Main = 3: If First.Value <> 9 Then Exit Function',
  '    Main = 4: If Current.Value <> 0 Then Exit Function',
  '    Main = 42',
  'End Function')
 'nested-and-chained'=@(
  'Public Function Main() As Long',
  '    Dim Outer As Thing',
  '    Set Outer = New Thing',
  '    Set Outer.Link = New Thing',
  '    Set Outer.Link.Link = New Thing',
  '    With Outer',
  '        .Value = 1',
  "        ' The object of an inner With may itself begin with a dot: it belongs to the With around it.",
  '        With .Link',
  '            .Value = 2',
  '            With .Link',
  '                .Value = 3',
  '            End With',
  '            .Add 20',
  '        End With',
  '        .Add 100',
  '        .Link.Add 200',
  '        .Link.Link.Value = .Link.Link.Value + .Value',
  '        Set .Link.Link.Link = New Thing',
  '        .Link.Link.Link.Text = "deep"',
  '    End With',
  '    Main = 1: If Outer.Value <> 101 Then Exit Function',
  '    Main = 2: If Outer.Link.Value <> 222 Then Exit Function',
  '    Main = 3: If Outer.Link.Link.Value <> 104 Then Exit Function',
  '    Main = 4: If Outer.Link.Link.Link.Text <> "deep" Then Exit Function',
  '    With Outer.Link',
  '        Main = 5: If .Value <> 222 Then Exit Function',
  '    End With',
  '    Main = 42',
  'End Function')
 'loops-exits-and-jumps'=@(
  'Private Function Sum(ByVal Limit As Long) As Long',
  '    Dim Items(1 To 3) As Thing',
  '    Dim Index As Long',
  '    For Index = 1 To 3',
  '        Set Items(Index) = New Thing',
  '        With Items(Index)',
  '            .Value = Index * 10',
  '        End With',
  '    Next',
  '    For Index = 1 To 3',
  '        With Items(Index)',
  '            If .Value > Limit Then Exit For',
  '            Sum = Sum + .Value',
  '        End With',
  '    Next',
  'End Function',
  'Private Function Leave(ByVal Item As Thing) As Long',
  '    With Item',
  '        If .Value = 1 Then GoTo Done',
  '        If .Value = 2 Then Leave = 2: Exit Function',
  '        Leave = 3',
  '    End With',
  '    Exit Function',
  'Done:',
  '    Leave = 1',
  'End Function',
  'Public Function Main() As Long',
  '    Dim Item As Thing',
  '    Dim Kind As Long',
  '    Set Item = New Thing',
  '    Main = 1: If Sum(20) <> 30 Then Exit Function',
  '    Main = 2: If Sum(100) <> 60 Then Exit Function',
  '    Item.Value = 1',
  '    Main = 3: If Leave(Item) <> 1 Then Exit Function',
  '    Item.Value = 2',
  '    Main = 4: If Leave(Item) <> 2 Then Exit Function',
  '    Item.Value = 5',
  '    Main = 5: If Leave(Item) <> 3 Then Exit Function',
  '    If Item.Value = 5 Then',
  '        With Item',
  '            Select Case .Value',
  '            Case 5',
  '                Kind = .Twice()',
  '            Case Else',
  '                Kind = -1',
  '            End Select',
  '            Do While .Value < 8',
  '                .Add 1',
  '            Loop',
  '        End With',
  '    End If',
  '    Main = 6: If Kind <> 10 Then Exit Function',
  '    Main = 7: If Item.Value <> 8 Then Exit Function',
  '    Main = 42',
  'End Function')
 'layout'=@(
  'Private Sub Take(ByVal First As Long, ByVal Second As Long, ByRef Total As Long)',
  '    Total = Total + First * 10 + Second',
  'End Sub',
  'Public Function Main() As Long',
  '    Dim Item As Thing',
  '    Dim Total As Long',
  '    Set Item = New Thing',
  '    With Item',
  '',
  "        ' A With may be empty, hold comments, declarations and labels.",
  '        Dim Local As Long',
  '        .Value = 2: .Add 1: Local = .Value',
  'Inside:',
  "        ' An argument that begins with a dot is a member of the With object, not of the name before it.",
  '        Take .Value, .Twice(), Total',
  '        Take Local, .Value, Total',
  '    End With: Total = Total + 1000',
  '    With Item',
  '    End With',
  '    Main = 1: If Local <> 3 Then Exit Function',
  '    Main = 2: If Total <> 1069 Then Exit Function',
  '    Main = 42',
  'End Function')
 'object-fails'=@(
  'Private Function Broken() As Thing',
  '    Err.Raise 5',
  'End Function',
  "' As in VB6, the block still runs when the object could not be evaluated, and each member then fails.",
  'Private Function Resumed() As Long',
  '    Dim Steps As Long',
  '    On Error Resume Next',
  '    With Broken()',
  '        Steps = Steps + 1',
  '        .Value = 3',
  '        If Err.Number = 91 Then Steps = Steps + 10',
  '        Steps = Steps + 100',
  '    End With',
  '    Resumed = Steps',
  'End Function',
  'Public Function Main() As Long',
  '    Dim Missing As Thing',
  '    Dim Seen As Long',
  '    Main = 1: If Resumed() <> 111 Then Exit Function',
  '    On Error GoTo Handler',
  '    With Missing',
  '        Seen = 1',
  '        Seen = .Value',
  '        Seen = 2',
  '    End With',
  '    Main = 2',
  '    Exit Function',
  'Handler:',
  '    If Err.Number = 91 And Seen = 1 Then Main = 42',
  'End Function')
 'inside-a-class'=@(
  "' CopyFrom uses With inside the class: a name with a dot is the other object, one without is the class's own.",
  'Public Function Main() As Long',
  '    Dim Source As Thing',
  '    Dim Target As Thing',
  '    Set Source = New Thing',
  '    Set Target = New Thing',
  '    Source.Value = 7',
  '    Source.Text = "seven"',
  '    Target.Value = 1',
  '    Target.CopyFrom Source',
  '    Main = 1: If Target.Value <> 7 Then Exit Function',
  '    Main = 2: If Target.Text <> "seven" Then Exit Function',
  '    Source.Value = 8',
  '    Main = 3: If Target.Value <> 7 Then Exit Function',
  '    Main = 42',
  'End Function')
}
foreach($name in $accepted.Keys){
 foreach($level in @('0','2')){
  $manifest=New-Project ($name+'-o'+$level) $accepted[$name] $level
  $output=Join-Path (Split-Path $manifest) 'Probe.exe'
  $result=Run $CompilerExe @('--build',$manifest,$output,'--clang',$Clang) 180000
  Require ($result.Exit -eq 0) ($name+' O'+$level+' did not build: '+$result.Error)
  $result=Run $output @()
  Require ($result.Exit -eq 42) ($name+' O'+$level+' returned '+$result.Exit+', expected 42.')
 }
}

# Each rejected program must stop the build with a located message and leave no output.
$rejected=@(
 @{Name='missing-end-with';Location='Program.bas:7:';Lines=@('Public Function Main() As Long','    Dim Item As Thing','    With Item','        .Value = 1','    Main = 42','End Function')},
 @{Name='end-with-outside-with';Location='Program.bas:3:';Lines=@('Public Function Main() As Long','    End With','End Function')},
 @{Name='wrong-end';Location='Program.bas:5:';Lines=@('Public Function Main() As Long','    Dim Item As Thing','    With Item','    End Select','End Function')},
 @{Name='with-without-object';Location='Program.bas:3:';Lines=@('Public Function Main() As Long','    With','    End With','End Function')},
 @{Name='dot-outside-with';Location='Program.bas:3:';Lines=@('Public Function Main() As Long','    .Value = 1','End Function')},
 @{Name='dot-value-outside-with';Location='Program.bas:3:';Lines=@('Public Function Main() As Long','    Main = .Value','End Function')},
 @{Name='dot-after-end-with';Location='Program.bas:6:';Lines=@('Public Function Main() As Long','    Dim Item As Thing','    With Item','    End With','    .Value = 1','End Function')},
 @{Name='with-in-one-line-if';Location='Program.bas:4:';Lines=@('Public Function Main() As Long','    Dim Item As Thing','    If True Then With Item','    End With','End Function')},
 @{Name='unknown-member';Location='Program.bas:5:';Lines=@('Public Function Main() As Long','    Dim Item As Thing','    With Item','        .Missing = 1','    End With','End Function')},
 @{Name='record-object';Reason='0/8/88';Location='Program.bas:7:';Lines=@('Private Type Pair','    First As Long','End Type','Public Function Main() As Long','    Dim Item As Pair','    With Item','    End With','End Function')},
 @{Name='untyped-object';Reason='0/8/88';Location='Program.bas:4:';Lines=@('Public Function Main() As Long','    Dim Item As Object','    With Item','    End With','End Function')},
 @{Name='number-object';Reason='0/3/89';Location='Program.bas:4:';Lines=@('Public Function Main() As Long','    Dim Item As Long','    With Item','    End With','End Function')},
 @{Name='array-object';Reason='0/3/89';Location='Program.bas:4:';Lines=@('Public Function Main() As Long','    Dim Items(0 To 1) As Thing','    With Items','    End With','End Function')}
)
foreach($case in $rejected){
 $manifest=New-Project $case.Name $case.Lines '0'
 $output=Join-Path (Split-Path $manifest) 'Probe.exe'
 $result=Run $CompilerExe @('--build',$manifest,$output,'--clang',$Clang) 180000
 Require ($result.Exit -eq 1) ($case.Name+': expected exit 1, got '+$result.Exit+'. '+$result.Error)
 if($case.ContainsKey('Reason')){Require ($result.Error.Contains('operation/code/reason '+$case.Reason+')')) ($case.Name+': expected reason '+$case.Reason+': '+$result.Error)}
 Require ($result.Error.Contains($case.Location)) ($case.Name+': expected location '+$case.Location+': '+$result.Error)
 Require (-not (Test-Path -LiteralPath $output)) ($case.Name+': an output file was written.')
}
Write-Output "PASS $script:assertions assertions: With on an object; members read, written and called through a leading dot; one evaluation of the object; nesting, loops, exits and jumps; a With whose object cannot be evaluated; With inside a class; refused forms are located; evidence: $evidence"
