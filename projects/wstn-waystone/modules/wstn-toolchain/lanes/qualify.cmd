@echo off
rem Qualifies every tree of a bundle with MSVC. Nothing is generated here: each
rem tree is checked against its record's digest and built.
rem
rem usage: qualify.cmd CAMPC BUNDLE.tar WORK
rem   CAMPC       the bootstrap compiler
rem   BUNDLE.tar  an archive pack.sh wrote
rem   WORK        a directory that does not exist yet
rem Run it from a developer prompt for the machine to build. For the 32-bit
rem machine, also set WSTN_FIXTURE_ARCH=x86.
setlocal enabledelayedexpansion
if "%~3"=="" (
	echo usage: %~nx0 CAMPC BUNDLE.tar WORK
	exit /b 2
)
if exist "%~f3" (
	echo %~f3 already exists
	exit /b 2
)
mkdir "%~f3\trees" || exit /b 1
mkdir "%~f3\out" || exit /b 1
tar -xf "%~f2" -C "%~f3\trees" || exit /b 1
"%~f1" --version
set "ROOT=%~f3"
set "ROOT=!ROOT:\=/!"
set /a COUNT=0
set /a FAILED=0
for /d %%D in ("%~f3\trees\*") do (
	set /a COUNT+=1
	echo == %%~nxD
	set "WSTN_QUALIFY_TREE=!ROOT!/trees/%%~nxD"
	set "WSTN_QUALIFY_WORK=!ROOT!/out/%%~nxD"
	set "BAD=0"
	"%~f1" test "%~dp0..\wstn-toolchain.campbuild" --filter theLaneTreeAgreesWithItsRecord > "%~f3\out\%%~nxD.log" 2>&1
	if errorlevel 1 (
		set "BAD=1"
		type "%~f3\out\%%~nxD.log"
	)
	if exist "%~f3\out\%%~nxD\qualification.txt" (
		type "%~f3\out\%%~nxD\qualification.txt"
	) else (
		set "BAD=1"
	)
	set /a FAILED+=BAD
)
echo qualified !COUNT! trees, !FAILED! failed
if !COUNT!==0 exit /b 1
if not !FAILED!==0 exit /b 1
exit /b 0
