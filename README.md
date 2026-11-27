# AssemblyOS — 8086 Graphical Desktop

A 16-bit graphical desktop environment developed in 8086-compatible Assembly Language using NASM and DOSBox. AssemblyOS demonstrates low-level graphics, interrupts, memory addressing, arithmetic and file handling through nine interactive desktop applications. It runs on DOS; it is not a standalone operating system.

## Project information

- **Course:** Computer Organization & Assembly Language (COAL)
- **University:** Dawood University of Engineering and Technology, Karachi
- **Department:** Artificial Intelligence
- **Version:** v1.1 — Polished Edition
- **Instructor:** Muhammad Imran

| Group member | Roll number |
| --- | --- |
| Ali Muhammad | 24F-AI-203 |
| Muhammad Gulab | 24F-AI-204 |

## Desktop preview

![AssemblyOS desktop](Screenshots/01_Desktop.png)

## Applications

| Key | Application | Features |
| --- | --- | --- |
| 1 | System Information | INT 80h signature and arithmetic self-tests |
| 2 | About | Project information and group members |
| 3 | Calculator | Four integer operations, DEL, Backspace, range and divide-by-zero checks |
| 4 | Notepad | ASCII text entry, editing at end, save and open NOTE.TXT |
| 5 | Paint | Mouse drawing, six colors, eraser, clear and Bresenham line drawing |
| 6 | CPU Lab | Actual 16-bit ADD, operand values, flags and DS-relative offsets |
| 7 | Clock | Live DOS date and time |
| 8 | Tic-Tac-Toe | Local two-player game with win and draw detection |
| 9 | File Manager | Check NOTE.TXT, display size and open in Notepad |

## Technologies

- 8086-compatible 16-bit Assembly Language
- NASM (Netwide Assembler)
- DOSBox
- VGA mode 13h (320 × 200, 256-color indexed graphics)
- BIOS and DOS interrupt services
- Visual Studio Code (optional editor)

## Setup and run (Windows)

1. Install [NASM](https://www.nasm.us/) and [DOSBox](https://www.dosbox.com/download.php?main=1).
2. Download this repository and extract its contents into `C:\AssemblyOS`.
3. Open PowerShell in that directory and build:

```powershell
.\build.bat
```

Or use NASM directly:

```powershell
nasm -f bin assemblyos.asm -o ASMOS.COM
```

4. Open DOSBox and run:

```text
mount c c:\AssemblyOS
c:
ASMOS.COM
```

If the drive is already mounted, press Ctrl+F4 to refresh the files before running the program again. The included executable is also available for running without rebuilding. For a source-based demonstration, rebuild with NASM first.

## Controls

- Click a desktop tile or press 1–9 on the desktop.
- S opens Start on the desktop; Esc returns to the desktop or exits from it.
- Calculator: digits, +, -, *, /, Enter, C, Backspace/Delete.
- Notepad: Ctrl+S saves, Ctrl+O opens, Ctrl+L clears; DEL edits the end of the text.
- Paint: drag with left mouse button; 1–7 select colors/eraser, C clears.
- CPU Lab: A/B increment operands, D demonstrates carry, R resets.
- Tic-Tac-Toe: click cells or use keys 1–9; R resets.
- DOSBox: Ctrl+F10 captures/releases the mouse, Alt+Enter toggles fullscreen.

## Interrupt services

| Interrupt | Purpose |
| --- | --- |
| INT 10h | VGA video mode, BIOS font and palette |
| INT 16h | Keyboard input |
| INT 21h | File handling, time/date, interrupt vector management |
| INT 33h | Mouse position, button state and cursor |
| INT 80h | Custom application-defined system signature and arithmetic |
| INT 20h | DOS COM program termination |

Custom INT 80h interface: AH selects the operation, BX and CX hold operands, AX returns the result and DX returns status (0 = success, 1 = range error, 2 = division by zero, 3 = unsupported service).

| AH | Service |
| --- | --- |
| 00h | Signature (AX = A501h) |
| 01h | Addition |
| 02h | Subtraction |
| 03h | Multiplication |
| 04h | Integer division |

The original INT 80h vector is saved on startup and restored before normal exit. This is a custom DOS interrupt, not the Linux INT 80h API.

## Project structure

```text
assemblyos.asm                 Core desktop, graphics, input, ISR, calculator
apps.inc                       Other apps and their state
ASMOS.COM                      Prebuilt DOS executable
build.bat                      NASM build script
README.txt                     Original technical instructions
TESTING.txt                    Manual test plan
CHANGELOG.txt                  Version history
AssemblyOS_Final_Report.docx   Semester report
Screenshots/                   Actual application screenshots
```

## Technical highlights

- Direct VGA framebuffer access at segment A000h, with offset `y * 320 + x`.
- Custom VGA palette and transparent 8×8 font rendering.
- Table-driven screen selection, mouse hit testing and application dispatch.
- CPU flags captured using PUSHF after a real ADD instruction.
- Integer Bresenham line drawing with a persistent in-memory Paint buffer.
- DOS file handles and carry-flag checks for file operations.

## Testing and limitations

See [TESTING.txt](TESTING.txt) for reproducible manual tests. The desktop has been reported running in DOSBox by the project team; verify each individual test on the uploaded build before submission.

- Calculator accepts unsigned integers from 0 to 65535; division discards the remainder and operations evaluate left to right.
- Notepad stores up to 240 bytes and uses one fixed filename, NOTE.TXT. Saving replaces the previous file.
- Paint drawings are retained only during the current session.
- File Manager is a limited single-file browser.
- Tic-Tac-Toe is a local two-player game, not an AI opponent.
- The project is a DOS application, not an independent OS kernel.

## Report

[Download the semester project report](AssemblyOS_Final_Report.docx).

Developed for the COAL semester project, Department of Artificial Intelligence, DUET Karachi.
