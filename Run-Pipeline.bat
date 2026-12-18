@echo off
setlocal EnableExtensions EnableDelayedExpansion

:: --- Audiblez Settings ---
set "VOICE=af_sky"
set "SPEED=1.0"
set "USE_CUDA=--cuda"

set "BASE=%~dp0"
set "GLOSS_DIR=%BASE%glossaries"
set "IN=%~1"
set "GLOSS_ARG=%~2"

if "%IN%"=="" set "IN=%BASE%master.txt"
if not exist "%IN%" (
  echo Put master.txt next to this file, or drag a .txt file onto it.
  pause & exit /b 1
)

:: --- Select IP Glossary ---
set "GLOSS_FILE="
set "GLOSS_NAME=generic"

if not "%GLOSS_ARG%"=="" (
  if exist "%GLOSS_ARG%" (
    set "GLOSS_FILE=%GLOSS_ARG%"
    for %%G in ("%GLOSS_ARG%") do set "GLOSS_NAME=%%~nG"
  ) else if exist "%GLOSS_DIR%\%GLOSS_ARG%.json" (
    set "GLOSS_FILE=%GLOSS_DIR%\%GLOSS_ARG%.json"
    set "GLOSS_NAME=%GLOSS_ARG%"
  ) else (
    echo Glossary not found: %GLOSS_ARG%
    pause & exit /b 1
  )
) else (
  echo.
  echo Select a glossary for "%~nx1":
  echo   [0] None ^(generic cleanup only^)
  set "COUNT=0"
  for %%G in ("%GLOSS_DIR%\*.json") do (
    set "FN=%%~nG"
    if not "!FN:~0,1!"=="_" (
      set /a COUNT+=1
      set "GFILE_!COUNT!=%%~fG"
      set "GNAME_!COUNT!=%%~nG"
      echo   [!COUNT!] %%~nG
    )
  )
  echo.
  set /p "CHOICE=Enter number [0-!COUNT!]: "
  if not "!CHOICE!"=="0" (
    if defined GFILE_!CHOICE! (
      set "GLOSS_FILE=!GFILE_%CHOICE%!"
      set "GLOSS_NAME=!GNAME_%CHOICE%!"
    ) else (
      echo Invalid selection.
      pause & exit /b 1
    )
  )
)

:: Read author metadata from selected glossary (defaults to Unknown)
set "AUTHOR=Unknown"
if defined GLOSS_FILE (
  for /f "usebackq delims=" %%A in (`powershell -NoProfile -Command "(Get-Content -Raw -LiteralPath '%GLOSS_FILE%' -Encoding UTF8 | ConvertFrom-Json).author"`) do (
    if not "%%A"=="" set "AUTHOR=%%A"
  )
)

set "OUT=%BASE%out\%GLOSS_NAME%"
if not exist "%OUT%" mkdir "%OUT%"
for %%F in ("%IN%") do set "STEM=%%~nF"

set "CLEAN_TXT=%OUT%\%STEM%.clean.txt"
set "TTS_TXT=%OUT%\%STEM%.tts.txt"
set "EPUB_FILE=%OUT%\%STEM%.epub"

echo.
echo [1/4] Cleaning text...
powershell -NoProfile -ExecutionPolicy Bypass -File "%BASE%1-Clean.ps1" ^
  -InputPath "%IN%" -OutputPath "%CLEAN_TXT%" || goto :err

if defined GLOSS_FILE (
  echo [2/4] Applying glossary ^(%GLOSS_NAME%^)...
  powershell -NoProfile -ExecutionPolicy Bypass -File "%BASE%2-Glossary.ps1" ^
    -InputPath "%CLEAN_TXT%" -OutputPath "%TTS_TXT%" -GlossaryPath "%GLOSS_FILE%" || goto :err
) else (
  echo [2/4] Skipping glossary ^(generic mode^)...
  copy /y "%CLEAN_TXT%" "%TTS_TXT%" >nul || goto :err
)

echo [3/4] Building EPUB with pandoc ^(Author: %AUTHOR%^)...
where pandoc >nul 2>&1 || (
  echo pandoc not found in PATH - EPUB and Audiblez skipped.
  echo Ready for manual use: %TTS_TXT%
  pause & exit /b 0
)
pandoc "%TTS_TXT%" -f markdown -t epub3 -o "%EPUB_FILE%" --toc ^
  --metadata title="%STEM%" --metadata author="%AUTHOR%" || goto :err

echo [4/4] Generating M4B audiobook with Audiblez ^(%VOICE%, speed %SPEED%^)...
where audiblez >nul 2>&1 || (
  echo audiblez not found in PATH - activate your Audiblez venv or add it to PATH.
  echo EPUB is ready: %EPUB_FILE%
  pause & exit /b 0
)
audiblez "%EPUB_FILE%" -v %VOICE% -s %SPEED% %USE_CUDA% -o "%OUT%" || goto :err

echo.
echo Done! Outputs saved in: %OUT%
pause
exit /b 0

:err
echo.
echo FAILED - see messages above.
pause
exit /b 1
