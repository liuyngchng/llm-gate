@echo off
setlocal

echo === Cleaning up previous build artifacts ===
if exist llm-proxy-linux-amd64 del /f llm-proxy-linux-amd64
if exist llm-proxy-windows-amd64.exe del /f llm-proxy-windows-amd64.exe
echo Cleanup done

echo === Building Linux amd64 ===
set CGO_ENABLED=0
set GOOS=linux
set GOARCH=amd64
go build -o llm-proxy-linux-amd64 .
echo Linux amd64 build done: llm-proxy-linux-amd64

echo === Building Windows amd64 ===
set CGO_ENABLED=0
set GOOS=windows
set GOARCH=amd64
go build -o llm-proxy-windows-amd64.exe .
echo Windows amd64 build done:  llm-proxy-windows-amd64.exe

echo === Build complete ===
endlocal