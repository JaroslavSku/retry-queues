#!/bin/bash
# Poslat testovaci zpravu do retry fronty (Git Bash na Windows)
# Spust: bash /c/Workspace/rabbit-scripts/gitbash/3-send-test-message.sh

ADMIN="python /c/Workspace/rabbit-scripts/rabbitmqadmin"

echo "========================================"
echo "  KROK 3: Poslat Testovaci Zpravu"
echo "========================================"
echo ""

echo "Posilam testovaci zpravu do iTopDownloadTaskRetry queue..."
$ADMIN publish \
  exchange=dataplatform \
  routing_key="cron.dataplatform.wastecollection.iTopDownloadTaskRetry" \
  payload='{"test":"retry-demo","timestamp":"'$(date +%s)'"}' \
  properties='{"delivery_mode":2,"content_type":"application/json"}'

echo ""
echo "[✓] Zprava odeslana!"
echo ""
echo "========================================"
echo "  Ocekavany Prubeh:"
echo "========================================"
echo ""
echo "  1. Zprava dorazi do dataplatform.wastecollection.iTopDownloadTaskRetry"
echo "  2. Integration-engine zpracuje -> fail -> nack"
echo "  3. Zprava jde do dataplatform.retry.shared (10s TTL)"
echo "  4. Po 10s se vraci do main queue (retry 1/3)"
echo "  5. Opakuje se az do max retries (3)"
echo "  6. Konecny fail -> zprava jde do dataplatform.poison (DLQ)"
echo ""
echo "Sleduj:"
echo "  - RabbitMQ UI: http://localhost:15672/#/queues"
echo "  - Integration-engine logy"
echo ""
