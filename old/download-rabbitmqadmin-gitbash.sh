#!/bin/bash
# Stahne rabbitmqadmin CLI (Git Bash na Windows)
# Spust: bash /c/Workspace/download-rabbitmqadmin-gitbash.sh

echo "Downloading rabbitmqadmin CLI from local RabbitMQ..."
echo ""

curl -o /c/Workspace/rabbitmqadmin http://localhost:15672/cli/rabbitmqadmin

if [ $? -eq 0 ]; then
    echo ""
    echo "✅ rabbitmqadmin downloaded successfully!"
    echo "Testing..."
    python /c/Workspace/rabbitmqadmin --version
    echo ""
    echo "✅ Ready to use!"
else
    echo ""
    echo "❌ ERROR: Failed to download rabbitmqadmin"
    echo "Make sure RabbitMQ is running on localhost:15672"
    echo "Try opening: http://localhost:15672/cli/rabbitmqadmin in browser and save manually"
fi
