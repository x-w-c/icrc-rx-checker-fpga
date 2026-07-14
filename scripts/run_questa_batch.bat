@echo off
cd /d %~dp0
"D:\xilinx\win64\vsim.exe" -c -do scripts\run_questa.do
pause
