@echo off
setlocal
python "%~dp0install_workbuddy.py" %*
set "EXIT_CODE=%ERRORLEVEL%"
if not "%EXIT_CODE%"=="0" (
  echo.
  echo Installation failed with exit code %EXIT_CODE%.
)
pause
exit /b %EXIT_CODE%
