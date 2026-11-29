@echo off
rem KLBF Lab v26.11.3 (PastiiJay/klbf-lab, built from source), Series S profile with AMD FSR.
rem Uses its own folders and a copy of the save; the usual save and build are not touched.
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0perf\Run-Klbf.ps1"
