@echo off
rem Starts the virtual Android phone. Family book is already installed in it.
set ANDROID_HOME=C:\dev\android-sdk
set ANDROID_AVD_HOME=C:\dev\avd
start "" "C:\dev\android-sdk\emulator\emulator.exe" -avd family_phone
