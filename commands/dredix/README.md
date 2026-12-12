# DREDIX on IBM PC CP/M-86 and Concurrent CP/M-86

Build with `make`. The editor builds with Aztec C in the CP/M-86 small model.
The same `dredix.cmd` selects its console at startup using BDOS function 12.

On single-user CP/M-86, the keyboard uses IBM ROM BIOS interrupt 16h.
On Concurrent CP/M-86, the keyboard uses BDOS 6 and the console's non-expanded function-key codes.
F1/F2 select editor windows, F7 opens help, F8 marks blocks, Alt-W saves,
and Alt-X quits. Backspace, Delete, arrows, Home/End and Page Up/Down work
through the same translation layer. CP/M reserves Ctrl-keypad combinations
for console switching. Some modified function keys share input codes with
Alt letters; the editor gives Alt-letter shortcuts priority.

The display keeps an 80 by 24 character/attribute buffer in process memory.
On single-user CP/M-86 the editor writes display bytes through BDOS.
On Concurrent CP/M-86, BDOS 9 writes runs through the existing console escape protocol, including
colors, cursor position, visibility, and wrap control. Scrolling and block
highlighting update that local buffer; there are no private XIOS calls,
console structure pointers, or direct video-memory accesses in the program.
Exit restores wrapping, normal attributes and cursor visibility. On Concurrent
CP/M-86 it also restores the BDOS output mode, delimiter and function keys.



## Editor data

`help.edx` supplies the editor's help screens; `lsn.edx` supplies its
interactive lessons. These data files are kept beside the DREDIX
sources and packaged on the same image as DREDIX.CMD. They are independent
of the system HELP.HLP database. Select that disk as the current drive when
using the editor data; the existing editor searches the current drive, then A:.

If a file only partly loads, Alt-W refuses to overwrite an existing file. Use Alt-F to choose an unused filename and Alt-W to save the text that fit. Reopen the saved copy to edit and save it normally.
