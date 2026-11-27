@echo off
setlocal
cd /d "%~dp0"
set "ASM=nasm"
where nasm >nul 2>&1
if errorlevel 1 set "ASM=%LOCALAPPDATA%\bin\NASM\nasm.exe"
if exist ASMNEW.COM del ASMNEW.COM
"%ASM%" -f bin assemblyos.asm -o ASMNEW.COM
if errorlevel 1 goto failed
move /y ASMNEW.COM ASMOS.COM >nul
if errorlevel 1 goto failed
echo Build successful: ASMOS.COM
exit /b 0
:failed
echo Build failed. Check the NASM error above. Existing ASMOS.COM may be older.
exit /b 1
