#!/bin/bash
# Poslat testovaci zpravu do retry fronty (Git Bash na Windows)
# Spust: bash /c/Workspace/test-retry-send-message-gitbash.sh

ADMIN="python /c/Workspace/rabbitmqadmin"

echo "📨 Sending test message to iTopDownloadTask queue..."

$ADMIN publish \
  exchange=dataplatform \
  routing_key="cron.dataplatform.wastecollection.iTopDownloadTask" \
  payload='{"test":"retry-demo","timestamp":"'$(date +%s)'"}' \
  properties='{"delivery_mode":2,"content_type":"application/json"}'

echo "✅ Message sent!"
echo "📊 Watch queues: http://localhost:15672/#/queues"
echo ""
echo "Expected flow:"
echo "  1. Message arrives in dataplatform.wastecollection.iTopDownloadTask"
echo "  2. Worker fails -> nack -> message goes to dataplatform.retry.shared"
echo "  3. After 10s -> message returns to main queue (retry 1/3)"
echo "  4. Repeat until max retries (3)"
echo "  5. Final failure -> message goes to dataplatform.poison"
