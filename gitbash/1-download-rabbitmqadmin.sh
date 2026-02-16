#!/bin/bash
# Stahne rabbitmqadmin CLI z lokalniho RabbitMQ (Git Bash na Windows)
# Spust: bash /c/Workspace/rabbit-scripts/gitbash/1-download-rabbitmqadmin.sh

echo "========================================"
echo "  KROK 1: Stahnout rabbitmqadmin CLI"
echo "========================================"
echo ""

echo "Downloading rabbitmqadmin from http://localhost:15672/cli/rabbitmqadmin ..."
curl -o /c/Workspace/rabbit-scripts/rabbitmqadmin http://localhost:15672/cli/rabbitmqadmin

if [ $? -eq 0 ]; then
    echo ""
    echo "[✓] rabbitmqadmin stazeny uspesne!"
    echo ""
    echo "Testuju..."
    python /c/Workspace/rabbit-scripts/rabbitmqadmin --version
    echo ""
    echo "[✓] Pripraveno k pouziti!"
else
    echo ""
    echo "[✗] Nepodarilo se stahnout rabbitmqadmin"
    echo "Zkontroluj ze RabbitMQ bezi na localhost:15672"
    echo "Nebo otevri v prohlizeci: http://localhost:15672/cli/rabbitmqadmin"
    echo "a uloz rucne do C:\\Workspace\\rabbit-scripts\\rabbitmqadmin"
fi

echo ""
