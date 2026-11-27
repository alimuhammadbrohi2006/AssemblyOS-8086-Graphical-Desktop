AssemblyOS v1.1 - Polished Edition - COAL semester project
16-bit 8086 assembly | NASM | DOSBox | VGA mode 13h

COAL semester project
Member 1: Ali Muhammad - 24F-AI-203
Member 2: Muhammd Gulab - 24F-AI-204
Instructor: Muhammad Imran

NEW IN v1.1
Custom 17-color VGA theme, high-contrast cards, mouse-hover highlights,
consistent buttons and windows, team About page, improved calculator DEL,
Notepad Delete key, smoother Paint strokes, clearer clock date and
app-only redraws to reduce unnecessary screen refreshes.

INSTALL / RUN
1. Back up your old C:\AssemblyOS folder and any NOTE.TXT file.
2. Extract all files into C:\AssemblyOS (not a nested folder).
3. Close the old program in DOSBox. In VS Code, open C:\AssemblyOS.
4. PowerShell: .\build.bat
   Or: nasm -f bin assemblyos.asm -o ASMOS.COM
   If NASM is not on PATH, build.bat tries %LOCALAPPDATA%\bin\NASM\nasm.exe.
5. In DOSBox: mount c c:\AssemblyOS ; c: ; ASMOS.COM
   If already mounted, press Ctrl+F4 and run ASMOS.COM.
   Optional: Ctrl+F12 raises DOSBox cycles if redraws are slow.
6. Click desktop tiles or use 1-9. ESC goes back; ESC at desktop exits.
   S opens Start on desktop. Mouse X closes a window. Ctrl+F10 releases mouse.

APPLICATIONS
1 System Information: custom INT 80h signature and addition PASS tests.
2 About: team names, roll numbers, instructor and technology summary.
3 Calculator: digits, + - * /, Enter or =, C clear, DEL/Backspace/Delete.
   0..65535 unsigned integer only, integer quotient; left-to-right operations.
   Input overflow rejects the extra digit and retains the valid number.
   DEL clears the warning and removes the last visible digit.
   DEL can also edit a completed result; operators can use the last valid input.
   Other arithmetic errors clear with C, DEL or a new number.
4 Notepad: ASCII typing, Enter, Backspace/DEL, automatic visual wrapping.
   SAVE (Ctrl+S), OPEN (Ctrl+O), CLEAR (Ctrl+L). Maximum 240 bytes.
   Saves NOTE.TXT in current DOS folder; SAVE overwrites the previous note.
   OPEN replaces the buffer if successful; CLEAR clears memory, not the file.
   Save your work before clearing, opening or exiting. No arbitrary filenames.
5 Paint: drag left mouse button inside canvas, 1-7 select color/eraser,
   C or CLEAR wipes canvas. Drawing remains while the program runs; no disk save.
   Successive mouse samples are connected with an integer Bresenham line.
   Leaving the canvas or releasing the button ends the stroke.
6 CPU Lab: AX+1 (A), BX+1 (B), DEMO (D), RESET (R). Actual 8086 ADD
   wraps at 16 bits; flags CF/ZF/SF/OF captured with PUSHF. DS-relative memory
   offsets of operand variables are shown. DEMO uses 65535 + 1 -> 0.
7 Clock: live DOS date and time (DD/MM/YYYY, 24-hour format).
8 Tic-Tac-Toe: local two-player, click cells or keys 1-9, R resets.
9 File Manager: checks NOTE.TXT, displays byte size, opens it in Notepad.
   This is a limited single-file browser, not a general filesystem explorer.

ARCHITECTURE
assemblyos.asm - core, custom INT 80h, graphics, mouse, calculator
apps.inc - additional apps and their state/hit tables
build.bat - Windows compilation script
ASMOS.COM - optional prebuilt executable (equivalent GNU 8086 assembly build)
TESTING.txt - manual acceptance test plan
INT 80h AH=0 signature; 1 ADD, 2 SUB, 3 MUL, 4 DIV.
Inputs BX/CX; AX result; DX status: 0 OK, 1 range, 2 divide by zero.
INT 10h VGA/font, INT 16h keyboard, INT 33h mouse, INT 21h DOS services,
INT 20h termination. Original INT 80h vector is restored before exit.
Desktop shell runs on DOS; it is not a standalone operating system.

VALIDATION
The source was independently macro-expanded/translated and assembled with
GNU as .arch i8086, then linked at COM offset 100h. A prebuilt COM from that
check is included (33,011 bytes). 96 literal rectangle calls were checked
for screen bounds. 10,000 source-equivalent Paint line algorithm cases passed.
The exact team names were verified in the binary. These are static/model
checks, not a DOSBox integration test. Native NASM and DOSBox were not
available in the authoring environment; rebuild with NASM and complete
TESTING.txt before submission.
