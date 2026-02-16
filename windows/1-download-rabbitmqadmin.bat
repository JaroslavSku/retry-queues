@echo off
REM Stahne rabbitmqadmin CLI z lokalniho RabbitMQ (Windows verze)
REM Spust: C:\Workspace\rabbit-scripts\windows\1-download-rabbitmqadmin.bat

echo ========================================
echo  KROK 1: Stahnout rabbitmqadmin CLI
echo ========================================
echo.

echo Downloading rabbitmqadmin from http://localhost:15672/cli/rabbitmqadmin ...
curl -o C:\Workspace\rabbit-scripts\rabbitmqadmin http://localhost:15672/cli/rabbitmqadmin

if %errorlevel% equ 0 (
    echo.
    echo [OK] rabbitmqadmin stazeny uspesne!
    echo.
    echo Testuju...
    python C:\Workspace\rabbit-scripts\rabbitmqadmin --version
    echo.
    echo [OK] Pripraveno k pouziti!
) else (
    echo.
    echo [CHYBA] Nepodarilo se stahnout rabbitmqadmin
    echo Zkontroluj ze RabbitMQ bezi na localhost:15672
    echo Nebo otevri v prohlizeci: http://localhost:15672/cli/rabbitmqadmin
    echo a uloz rucne do C:\Workspace\rabbit-scripts\rabbitmqadmin
)

echo.
pause
