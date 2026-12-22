@echo on

REM
REM Setup the following values as required for the installation
REM

SET APPVENDOR=The pgAdmin Development Team
SET APPNAME=pgAdmin III
SET APPKEYWORDS=PostgreSQL, pgAdmin
SET APPCOMMENTS=PostgreSQL Tools
SET APPDESCRIPTION=Management and administration tools for the PostgreSQL DBMS
IF "%WIX%"=="" GOTO ERR_NOWIX

SET BUILDTREE="../.."

SET BRANDED=0
SET BRANDINGDIR="../../branding"

REM
REM END OF CONFIG SECTION
REM

if NOT "%1"=="" GOTO REGEN_GUIDS

GOTO ERR_USAGE



:REGEN_GUIDS

if NOT "%1"=="REGENGUIDS" GOTO BUILD_PACKAGE

echo.

echo Regenerating GUIDs in src/pgadmin3.wxs...
perl utils\regenguids.pl src/pgadmin3.wxs
move src\pgadmin3.wxs.out src\pgadmin3.wxs

echo Regenerating GUIDs in src/i18ndata.wxs...
perl utils\regenguids.pl ./src/i18ndata.wxs
move src\i18ndata.wxs.out src\i18ndata.wxs

echo.
echo Done!

GOTO EXIT



:BUILD_PACKAGE

if (%3)==() GOTO ERR_USAGE

echo.
echo Building %APPNAME% Installer...

SET PLATFORM=%4
IF "%PLATFORM%"=="" SET PLATFORM=x86

REM Full product version from version.h (VERSION_NUM 1,23,4,0 gives 1.23.4.0); the installer upgrades on it
SET PRODUCTVERSION=%1
FOR /F "tokens=3" %%V IN ('findstr /B /C:"#define VERSION_NUM" ..\..\pgadmin\include\version.h') DO SET PRODUCTVERSION=%%V
SET PRODUCTVERSION=%PRODUCTVERSION:,=.%

REM The help file needs Sphinx and the HTML Help compiler; include it only if it was built
SET CHMDEF=
IF EXIST ..\..\docs\en_US\_build\htmlhelp\pgadmin3.chm SET CHMDEF=-dHAVE_CHM=1

IF "%PLATFORM%"=="x64" GOTO BUILD_X64
IF NOT "%PLATFORM%"=="x86" GOTO ERR_USAGE

"%WIX%\bin\candle" -nologo -dPLATFORM=x86 %CHMDEF% -dLIBSSH2DIR="%LIBSSH2DIR%" -dWXDIR="%WXWIN%" -dPLATFORM_TOOLSET_VERSION=%2 -dVC_TOOLS_REDIST_INSTALL_DIR=%3 -dPGDIR="%PGDIR%" -dBUILDTREE="%BUILDTREE%" -dBRANDED=%BRANDED% -dBRANDINGDIR="%BRANDINGDIR%" -dAPPVENDOR="%APPVENDOR%" -dAPPNAME="%APPNAME%" -dAPPKEYWORDS="%APPKEYWORDS%" -dAPPCOMMENTS="%APPCOMMENTS%" -dAPPDESCRIPTION="%APPDESCRIPTION%" -dAPPVERSION="%1" -dPRODUCTVERSION="%PRODUCTVERSION%" -dSYSTEM32DIR="%SystemRoot%\System32" -dPFILESDIR="%ProgramFiles%" src/pgadmin3.wxs
IF ERRORLEVEL 1 GOTO ERR_HANDLER

"%WIX%\bin\light" -sice:ICE03 -sice:ICE25 -sice:ICE82 -sw1101 -nologo -ext WixUIExtension -cultures:en-us pgadmin3.wixobj
IF ERRORLEVEL 1 GOTO ERR_HANDLER

echo.
echo Done!
GOTO EXIT



:BUILD_X64

REM The 64-bit package ships the Visual C++ runtime app-locally, from <VCToolsRedistInstallDir>\x64\Microsoft.VC14x.CRT
SET CRTDIR=
FOR /D %%D IN ("%~3\x64\Microsoft.VC*.CRT") DO SET CRTDIR=%%D
IF "%CRTDIR%"=="" GOTO ERR_NOCRT

REM Give the 64-bit package its own GUIDs so it can be installed next to the 32-bit one
powershell -NoProfile -ExecutionPolicy Bypass -File utils\x64guids.ps1 obj\x64
IF ERRORLEVEL 1 GOTO ERR_HANDLER

"%WIX%\bin\candle" -nologo -arch x64 -dPLATFORM=x64 -dCRTDIR="%CRTDIR%" %CHMDEF% -dLIBSSH2DIR="%LIBSSH2DIR%" -dWXDIR="%WXWIN%" -dPLATFORM_TOOLSET_VERSION=%2 -dVC_TOOLS_REDIST_INSTALL_DIR=%3 -dPGDIR="%PGDIR%" -dBUILDTREE="%BUILDTREE%" -dBRANDED=%BRANDED% -dBRANDINGDIR="%BRANDINGDIR%" -dAPPVENDOR="%APPVENDOR%" -dAPPNAME="%APPNAME%" -dAPPKEYWORDS="%APPKEYWORDS%" -dAPPCOMMENTS="%APPCOMMENTS%" -dAPPDESCRIPTION="%APPDESCRIPTION%" -dAPPVERSION="%1" -dPRODUCTVERSION="%PRODUCTVERSION%" -dSYSTEM32DIR="%SystemRoot%\System32" -dPFILESDIR="%ProgramFiles%" -out obj\x64\pgadmin3.wixobj obj\x64\pgadmin3.wxs
IF ERRORLEVEL 1 GOTO ERR_HANDLER

"%WIX%\bin\light" -sice:ICE03 -sice:ICE25 -sice:ICE82 -sw1101 -nologo -ext WixUIExtension -cultures:en-us -out pgadmin3-x64.msi obj\x64\pgadmin3.wixobj
IF ERRORLEVEL 1 GOTO ERR_HANDLER

echo.
echo Done!
GOTO EXIT

:ERR_HANDLER
echo.
echo Aborting build!
GOTO EXIT

:ERR_USAGE
echo Invalid command line options.
echo Usage: "Make.bat <Major.Minor version number> <Platform toolset version> <VCToolsRedistInstallDir> [x86|x64]"
echo        "Make.bat REGENGUIDS"
echo.
GOTO EXIT

:ERR_NOCRT
echo Could not find the Visual C++ runtime in %~3\x64\Microsoft.VC*.CRT
echo Please pass the VCToolsRedistInstallDir of a Visual Studio installation.
GOTO EXIT

:ERR_NOWIX
echo WiX directory not configured!
echo Please make sure the environment variable WIX points to the correct location.
GOTO EXIT



:EXIT