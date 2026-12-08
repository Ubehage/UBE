# Records what VB6 does with the statements and expressions P7 binds (Target-Design 6.11):
# where VB6 refuses a name, a call, an assignment or a statement when it builds, and with
# which message (b- cases), and the VarType of an expression over typed variables (k-
# cases). Each case of cases.txt is a small program built with VB6.EXE /make (native code)
# in a temporary folder; a program that builds is run, and writes what Show is given, as
# "vt=<VarType> bytes=<hex>" (or "text=" for a string). The result is written to
# vb6-build.txt beside this script as "name=built: <lines written, joined by ;>" or
# "name=refused: <file> Line <n> : <VB6's message>". Needs VB6 (run it on the VB6 machine).
# The gate compiler\tests\binding builds the same cases with UBE.
. (Join-Path $PSScriptRoot '..\..\..\tests\support\gate-support.ps1')
. (Join-Path $PSScriptRoot '..\module-cases.ps1')
Invoke-ModuleCaseRecord $PSScriptRoot 'binding'
Complete-Gate
