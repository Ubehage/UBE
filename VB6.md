# Local VB6 installation and compiler

The VB6 installation and compiler are located at `C:\Program Files (x86)\Microsoft Visual Studio\VB98`.
Agents are authorized to run the compiler to compile and test as needed.

## VB6 compiler
VB6 projects are compiled by the IDE, `VB6.exe`.

## VB6 command-line arguments
VB6[.EXE] [{/run | /r}] | [/runexit] | [{/make | /m}] projectname] [/out filename] [/outdir path] [/d const=value[{:constN=valueN}]] [/mdi | /sdi] [{/cmd argument | /c argument}]

| Argument | Behavior |
|---|---|
| /run or /r projectname | Tells Visual Basic to compile projectname and run it, using the arguments stored in the Command Line Arguments field of the Make tab of the Project Properties dialog box. |
| /runexit projectname | Tells Visual Basic to compile projectname and run it. Visual Basic will exit when the project returns to design mode. |
| /make or /m projectname | Tells Visual Basic to compile projectname and make an executable file from it, using the existing settings stored in the project file. |
| /out filename | Specifies a file to receive errors when you build using /m or /runexit. If you do not use /out, command line build errors are displayed in a message box. |
| /outdir path | Specifies a directory path to place all output files in when using /make. |
| /cmd or /c argument | Puts argument in the Command Line Arguments field in the Make tab of the Project Properties dialog box. When used, this must be the last switch on the command line. |
| /mdi or /sdi | Changes the Visual Basic environment to either Single Document Interface (SDI) or Multiple Document Interface (MDI) mode. Visual Basic remains in this mode until you change it. |

You may use a group name in place of projectname in any of the above switches.
## Known start-up problem

VB6 sometimes shows a message box with the text `Method '~' of object '~' failed`
when it starts. The title names whichever part of VB6 was loading: seen so far are
"VB 6 Resource Editor", "Visual Component Manager" and "Data View". The message
means nothing for the build, but VB6 does not continue until someone closes it.

It appears at random and has done so since Windows 7. Clearing "Load on Startup"
for every entry in the Add-In Manager makes it rarer but does not stop it, because
"Data View" is not an add-in.

The cause appears to be the Windows Clipboard being held by another program. On
2026-11-30 all three boxes appeared in a row at every start, followed by a box
from the vbAdvance add-in that says so outright: `An error occured while accessing
the Windows Clipboard. It is possible that another application has it locked.`

On the VB6 virtual machine `UBE Build W11`, "Data View" shows a box titled
"Data View" with `Automation error` / `Application-defined or object-defined error`
at every start. It does not affect VB6 (the owner, 2026-12-06).

A script that starts `VB6.EXE` would otherwise wait for the box and report a
timeout. `compiler/tests/support/dismiss-vb6-message.ps1` closes these boxes. It
watches only the one VB6 process given by `-TargetId`, a VB6 the caller started,
and closes only a dialog box of that process that shows exactly one of the texts
above. It never touches another VB6, such as one a person is working in. It ends
by itself when that VB6 or the process given by `-ParentId` ends.

On the build machine, `compiler/tests/support/guest-make.ps1` makes a project
with `/make` and starts the dismisser itself; `compiler/tests/support/vb6-machine.ps1`
drives the build machine from the owner's PC. To use the dismisser from your own
script, start VB6 first and pass its process id:

```powershell
$vb6 = Start-Process -FilePath 'C:\Program Files (x86)\Microsoft Visual Studio\VB98\VB6.EXE' -ArgumentList '/make', $project, '/out', $log -PassThru
Start-Process powershell -WindowStyle Hidden -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File compiler/tests/support/dismiss-vb6-message.ps1 -ParentId $PID -TargetId $($vb6.Id)"
```

VB6 runs only on the build machine, never on the owner's PC (`Agent-permissions.md`).
Every VB6 an agent starts is closed again on every path.
