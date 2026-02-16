#!/bin/bash
# Setup retry infrastructure pro RabbitMQ (Git Bash na Windows)
# Spust: bash /c/Workspace/rabbit-scripts/gitbash/2-setup-retry.sh
#
# ⚠️ DŮLEŽITÉ: Retry je OPT-IN!
# Tento script vytvoří retry infrastrukturu (exchanges, retry queue).
# Pak JEN VYBRANÉ fronty (např. iTopDownloadTaskRetry) budou mít x-dead-letter-exchange.
# Ostatní fronty NEBUDOU mít retry mechanismus.

ADMIN="python /c/Workspace/rabbit-scripts/rabbitmqadmin"

echo "========================================"
echo "  KROK 2: Nastavit RabbitMQ Retry Fronty"
echo "========================================"
echo ""

# 1. Vytvoř exchanges
echo "[1/6] Vytvarim exchanges..."
# POZNÁMKA: dataplatform exchange vytvoří integration-engine automaticky
# Vytvoříme pouze retry-specific exchanges
$ADMIN declare exchange name=dataplatform.retry type=topic durable=true
$ADMIN declare exchange name=dataplatform.dlq type=topic durable=true

# 2. Vytvoř shared retry queue s 10s TTL
echo "[2/5] Vytvarim retry queue (10s delay)..."
$ADMIN declare queue name=dataplatform.retry.shared durable=true \
  arguments='{"x-message-ttl":10000,"x-dead-letter-exchange":"dataplatform","x-queue-type":"quorum"}'

# 3. Bind retry queue
echo "[3/5] Binduju retry queue..."
$ADMIN declare binding source=dataplatform.retry destination=dataplatform.retry.shared routing_key="#"

# 4. Vytvoř poison DLQ
echo "[4/5] Vytvarim poison DLQ..."
$ADMIN declare queue name=dataplatform.poison durable=true arguments='{"x-queue-type":"quorum"}'
$ADMIN declare binding source=dataplatform.dlq destination=dataplatform.poison routing_key="#"

# 5. Hotovo - žádné aplikační fronty nevytváříme
echo "[5/5] Setup dokončen"
echo ""
echo "⚠️  DŮLEŽITÉ:"
echo "   - Setup script nevytváří aplikační fronty"
echo "   - Integration-engine je vytvoří automaticky při startu"
echo "   - Fronty z whitelistu dostanou DLX automaticky"
echo "   - Ostatní fronty NEBUDOU mít retry"

echo ""
echo "========================================"
echo "[✓] Retry infrastructure ready!"
echo "========================================"
echo ""
echo "Vytvořená retry infrastruktura:"
echo "  - dataplatform.retry exchange"
echo "  - dataplatform.dlq exchange"
echo "  - dataplatform.retry.shared queue (10s TTL)"
echo "  - dataplatform.poison queue (DLQ)"
echo ""
echo "⚠️  POZNÁMKA:"
echo "   - Aplikační fronty vytvoří integration-engine automaticky"
echo "   - Fronty z RETRY_ENABLED_QUEUES whitelistu dostanou DLX automaticky"
echo "   - Ostatní fronty NEBUDOU mít retry mechanismus"
echo ""
echo "Zkontroluj: http://localhost:15672/#/queues"
echo ""
