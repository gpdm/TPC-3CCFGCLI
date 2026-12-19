@echo off
REM Example: require at least 256 KB of free conventional memory.
REM if %1 is provided, it will be used as the required memory in KB.

if "%1/"=="/" SET REQ_MEM=256
if not "%1/"=="/" SET REQ_MEM=%1

echo Checking for at least %REQ_MEM% KB of free conventional memory...
chkmem %REQ_MEM%
if errorlevel 99 goto usage
if errorlevel 1 goto lowmem

echo Enough memory available. Proceeding...
goto done

:lowmem
echo Not enough conventional memory (need %REQ_MEM% KB).
goto done

:usage
echo CHKMEM was called with an invalid argument.

:done
