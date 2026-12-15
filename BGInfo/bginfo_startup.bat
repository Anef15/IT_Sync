@echo off

set "BAT=%ProgramData%\Microsoft\Windows\Start Menu\Programs\Startup\bginfo_startup.bat"
if exist "%BAT%" del /f /q "%BAT%"

cd /d "C:\IT\Sync\BGInfo"
bginfo64.exe anef15.bgi /timer:0 /silent /accepteula
