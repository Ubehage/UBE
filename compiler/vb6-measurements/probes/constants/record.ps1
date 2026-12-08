# Records what VB6 does with the declarations P6 works out (Target-Design 6.5-6.7, 6.10):
# the value and kind of a Const, an Enum member and an Optional default, where VB6 refuses
# one at build time and with which message (EXPRESSIONS.md, summary table and E10), and the
# types of declared names (As, suffixes, DefType, records, enums, fixed-length strings,
# fixed arrays) with VB6's message where it refuses one. Each case of cases.txt is a small
# program built with VB6.EXE /make (native code) in a temporary folder. A program that builds
# is run; it writes what Show is given, as "vt=<VarType> bytes=<hex>" (or "text=" for a
# string). The result is written to vb6-build.txt beside this script as
# "name=built: <lines written, joined by ;>" or "name=refused: <file> Line <n> : <VB6's
# message>". Needs VB6 (run it on the VB6 machine). The gate compiler\tests\constants builds
# the same cases with UBE.
#
# A line of cases.txt: name | module lines before Main | lines in Main | lines of module Two.
. (Join-Path $PSScriptRoot '..\..\..\tests\support\gate-support.ps1')
. (Join-Path $PSScriptRoot '..\module-cases.ps1')
Invoke-ModuleCaseRecord $PSScriptRoot 'constants'
Complete-Gate
