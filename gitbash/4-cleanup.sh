#!/bin/bash
# Cleanup retry infrastructure (Git Bash na Windows)
# Spust: bash /c/Workspace/rabbit-scripts/gitbash/4-cleanup.sh

ADMIN="python /c/Workspace/rabbit-scripts/rabbitmqadmin"

echo "========================================"
echo "  KROK 4: Cleanup - Smazat Testovaci Fronty"
echo "========================================"
echo ""

echo "Mazani test front..."
$ADMIN delete queue name=dataplatform.wastecollection.iTopDownloadTaskRetry 2>/dev/null || true
$ADMIN delete queue name=dataplatform.retry.shared 2>/dev/null || true
$ADMIN delete queue name=dataplatform.poison 2>/dev/null || true

echo ""
echo "[INFO] Exchanges (dataplatform, dataplatform.retry, dataplatform.dlq)"
echo "       NEBYLY smazany (mohou byt pouzivane jinymi frontami)"
echo ""
echo "[✓] Cleanup dokoncen!"
echo ""
echo "Zkontroluj: http://localhost:15672/#/queues"
echo ""
