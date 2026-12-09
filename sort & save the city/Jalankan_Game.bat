@echo off
REM Menjalankan game sebagai jendela Windows biasa (BUKAN di dalam editor),
REM sehingga tombol maximize / minimize benar-benar mengubah ukuran layar game.
REM Jika lokasi Godot Anda berbeda, ubah baris GODOT di bawah ini.

set "GODOT=C:\Users\ASUS\Downloads\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64.exe"

if not exist "%GODOT%" (
    echo Godot tidak ditemukan di: %GODOT%
    echo Buka file ini dengan Notepad lalu ubah baris "set GODOT=" ke lokasi Godot Anda.
    pause
    exit /b 1
)

"%GODOT%" --path "%~dp0"
if errorlevel 1 pause
