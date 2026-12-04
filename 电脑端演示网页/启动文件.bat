@echo off
setlocal

rem Preserve the original development environment when it is available.
if exist "D:\Tools\Python314\pythonw.exe" (
    start "" "D:\Tools\Python314\pythonw.exe" -E "%~dp0matrix_web.py"
    exit /b
)

rem Otherwise use the installed Python 3 launcher, then Python on PATH.
where pyw.exe >nul 2>&1
if not errorlevel 1 (
    py -3 -E -c "import sys" >nul 2>&1
    if not errorlevel 1 (
        start "" pyw.exe -3 -E "%~dp0matrix_web.py"
        exit /b
    )
)

where pythonw.exe >nul 2>&1
if not errorlevel 1 (
    start "" pythonw.exe -E "%~dp0matrix_web.py"
    exit /b
)

echo Python 3 was not found. Install Python 3, then follow the setup instructions.
pause
exit /b 1
