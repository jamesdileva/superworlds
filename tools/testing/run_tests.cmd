@echo off
rem gdUnit4 CLI runner (Sprint 01, M0). GODOT_BIN defaults to the winget
rem Godot 4.7.2 install on this machine; override by setting GODOT_BIN
rem to your own godot exe path. %* passes through, e.g. -a tests/core
rem for a single suite directory. -c runs the complete set.
if "%GODOT_BIN%"=="" set "GODOT_BIN=C:\Users\j\AppData\Local\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.7.2-stable_win64.exe"
call "%~dp0..\..\addons\gdUnit4\runtest.cmd" --ignoreHeadlessMode -c -a tests %*
