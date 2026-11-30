# Checks that the compiler reads source files that start the way VB6 writes them,
# and rejects files whose head is missing or malformed.
param(
 [Parameter(Mandatory=$true)][string]$CompilerExe,
 [string]$Clang='C:\Program Files\LLVM\bin\clang.exe'
)
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
$utf8=New-Object Text.UTF8Encoding($false,$true)
$evidence=Join-Path ([IO.Path]::GetTempPath()) ('ube source headers '+[guid]::NewGuid())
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

# Writes one project into its own folder and returns the manifest path.
function New-Project([string]$Name,[System.Collections.IDictionary]$Sources){
 $directory=Join-Path $evidence $Name;$null=New-Item -ItemType Directory -Path $directory
 $lines=@('UBE-Project 1','Name = "Probe"','Kind = "Exe"','Startup = "Main"','DebugInformation = "None"')
 foreach($file in $Sources.Keys){
  [IO.File]::WriteAllText((Join-Path $directory $file),($Sources[$file] -join "`r`n")+"`r`n",$utf8)
  $lines+='Source = "'+$file+'"'
 }
 $manifest=Join-Path $directory 'Probe.UBE'
 [IO.File]::WriteAllText($manifest,($lines -join "`r`n")+"`r`n",$utf8)
 return $manifest
}

# A class file exactly as the VB6 editor saves it.
$class=@(
 'VERSION 1.0 CLASS',
 'BEGIN',
 "  MultiUse = -1  'True",
 "  Persistable = 0  'NotPersistable",
 "  DataBindingBehavior = 0  'vbNone",
 "  DataSourceBehavior  = 0  'vbNone",
 "  MTSTransactionMode  = 0  'NotAnMTSObject",
 'END',
 'Attribute VB_Name = "Counter"',
 'Attribute VB_GlobalNameSpace = False',
 'Attribute VB_Creatable = True',
 'Attribute VB_PredeclaredId = False',
 'Attribute VB_Exposed = False',
 'Option Explicit',
 '',
 'Private Sum As Long',
 '',
 'Public Sub Add(ByVal Value As Long)',
 '    Sum = Sum + Value',
 'End Sub',
 '',
 'Public Function Total() As Long',
 '    Total = Sum',
 'End Function'
)
# A standard module exactly as the VB6 editor saves it.
$module=@(
 'Attribute VB_Name = "Program"',
 'Option Explicit',
 '',
 'Public Function Main() As Long',
 '    Dim Item As Counter',
 '    Set Item = New Counter',
 '    Item.Add 40',
 '    Item.Add 2',
 '    Main = Item.Total()',
 'End Function'
)
$body=@('Public Function Main() As Long','    Main = 42','End Function')

$manifest=New-Project 'vb6-files' ([ordered]@{'Program.bas'=$module;'Counter.cls'=$class})
$output=Join-Path (Split-Path $manifest) 'Probe.exe'
$result=Run $CompilerExe @('--build',$manifest,$output,'--clang',$Clang) 180000
Require ($result.Exit -eq 0) ('VB6-written module and class did not build: '+$result.Error)
$result=Run $output @()
Require ($result.Exit -eq 42) ('VB6-written program returned '+$result.Exit+', expected 42.')

# Words that the earlier header line reserved are ordinary names.
$manifest=New-Project 'ordinary-names' ([ordered]@{'Program.bas'=@('Attribute VB_Name = "Program"','Public Function Main() As Long','    Dim Source As Long','    Dim Ube As Long','    Dim Module As Long','    Source = 40','    Ube = 1','    Module = 1','    Main = Source + Ube + Module','End Function')})
$output=Join-Path (Split-Path $manifest) 'Probe.exe'
$result=Run $CompilerExe @('--build',$manifest,$output,'--clang',$Clang) 180000
Require ($result.Exit -eq 0) ('Source, Ube and Module were not accepted as variable names: '+$result.Error)
$result=Run $output @()
Require ($result.Exit -eq 42) ('Program with ordinary names returned '+$result.Exit+', expected 42.')

# Each rejected head must stop the build with a located message and leave no output.
$rejected=@(
 @{Name='no-name';Reason='8/2/33';Location='Program.bas:1:1';Sources=[ordered]@{'Program.bas'=@('Option Explicit')+$body}},
 @{Name='earlier-header';Reason='8/2/33';Location='Program.bas:1:1';Sources=[ordered]@{'Program.bas'=@('UBE SOURCE 1 MODULE','Attribute VB_Name = "Program"')+$body}},
 @{Name='earlier-name';Reason='8/2/33';Location='Program.bas:';Sources=[ordered]@{'Program.bas'=@('Attribute UBE_Name = "Program"')+$body}},
 @{Name='two-names';Reason='8/2/33';Location='Program.bas:2:';Sources=[ordered]@{'Program.bas'=@('Attribute VB_Name = "Program"','Attribute VB_Name = "Other"')+$body}},
 @{Name='class-as-module';Reason='8/2/43';Location='Program.bas:1:1';Sources=[ordered]@{'Program.bas'=@('VERSION 1.0 CLASS','Attribute VB_Name = "Program"')+$body}},
 @{Name='module-as-class';Reason='8/2/43';Location='Counter.cls:1:1';Sources=[ordered]@{'Program.bas'=@('Attribute VB_Name = "Program"')+$body;'Counter.cls'=@('Attribute VB_Name = "Counter"','Option Explicit')}},
 @{Name='open-settings-block';Reason='8/2/32';Location='Counter.cls:';Sources=[ordered]@{'Program.bas'=@('Attribute VB_Name = "Program"')+$body;'Counter.cls'=@('VERSION 1.0 CLASS','BEGIN',"  MultiUse = -1  'True")}}
)
foreach($case in $rejected){
 $manifest=New-Project $case.Name $case.Sources
 $output=Join-Path (Split-Path $manifest) 'Probe.exe'
 $result=Run $CompilerExe @('--build',$manifest,$output,'--clang',$Clang) 180000
 Require ($result.Exit -eq 1) ($case.Name+': expected exit 1, got '+$result.Exit+'.')
 Require ($result.Error.Contains('operation/code/reason '+$case.Reason+')')) ($case.Name+': expected reason '+$case.Reason+': '+$result.Error)
 Require ($result.Error.Contains($case.Location)) ($case.Name+': expected location '+$case.Location+': '+$result.Error)
 Require (-not (Test-Path -LiteralPath $output)) ($case.Name+': an output file was written.')
}
Write-Output "PASS $script:assertions assertions: VB6-written module and class build and run; missing, earlier, repeated and mismatched file heads are rejected with a location; evidence: $evidence"
