#!/bin/bash
# Setup retry infrastructure pro lokalni RabbitMQ (Git Bash na Windows)
# Spust: bash /c/Workspace/setup-retry-local-gitbash.sh

ADMIN="python /c/Workspace/rabbitmqadmin"

echo "🔧 Setting up RabbitMQ retry infrastructure..."

# 1. Vytvoř exchanges
echo "📦 Creating exchanges..."
$ADMIN declare exchange name=dataplatform type=topic durable=true
$ADMIN declare exchange name=dataplatform.retry type=topic durable=true
$ADMIN declare exchange name=dataplatform.dlq type=topic durable=true

# 2. Vytvoř shared retry queue s 10s TTL
echo "⏱️  Creating retry queue (10s delay)..."
$ADMIN declare queue name=dataplatform.retry.shared durable=true \
  arguments='{"x-message-ttl":10000,"x-dead-letter-exchange":"dataplatform","x-queue-type":"quorum"}'

# 3. Bind retry queue
echo "🔗 Binding retry queue..."
$ADMIN declare binding source=dataplatform.retry destination=dataplatform.retry.shared routing_key="#"

# 4. Vytvoř poison DLQ
echo "☠️  Creating poison DLQ..."
$ADMIN declare queue name=dataplatform.poison durable=true arguments='{"x-queue-type":"quorum"}'
$ADMIN declare binding source=dataplatform.dlq destination=dataplatform.poison routing_key="#"

# 5. Vytvoř testovací main queue pro iTopDownloadTask
echo "📮 Creating main queue with retry enabled..."
$ADMIN declare queue name=dataplatform.wastecollection.iTopDownloadTask durable=true \
  arguments='{"x-queue-type":"quorum","x-dead-letter-exchange":"dataplatform.retry"}'

# 6. Bind main queue
echo "🔗 Binding main queue..."
$ADMIN declare binding source=dataplatform destination=dataplatform.wastecollection.iTopDownloadTask \
  routing_key="*.dataplatform.wastecollection.iTopDownloadTask"

echo ""
echo "✅ Retry infrastructure ready!"
echo "📊 Check queues: http://localhost:15672/#/queues"
echo ""
echo "Queues created:"
echo "  - dataplatform.wastecollection.iTopDownloadTask (main queue with DLX)"
echo "  - dataplatform.retry.shared (10s TTL, returns to dataplatform)"
echo "  - dataplatform.poison (final DLQ)"
