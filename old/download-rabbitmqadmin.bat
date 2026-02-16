@echo off
REM Stahne rabbitmqadmin CLI (Windows verze)
REM Spust: C:\Workspace\download-rabbitmqadmin.bat

echo Downloading rabbitmqadmin CLI from local RabbitMQ...
echo.

curl -o C:\Workspace\rabbitmqadmin http://localhost:15672/cli/rabbitmqadmin

if %errorlevel% equ 0 (
    echo.
    echo rabbitmqadmin downloaded successfully!
    echo Testing...
    python C:\Workspace\rabbitmqadmin --version
    echo.
    echo Ready to use!
) else (
    echo.
    echo ERROR: Failed to download rabbitmqadmin
    echo Make sure RabbitMQ is running on localhost:15672
    echo Try opening: http://localhost:15672/cli/rabbitmqadmin in browser and save manually
)

pause
