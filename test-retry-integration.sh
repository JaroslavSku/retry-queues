#!/bin/bash
# Test script pro ověření RabbitMQ retry mechanismu
# Spust: bash /c/Workspace/rabbit-scripts/test-retry-integration.sh

set -e  # Exit on any error

ADMIN="python /c/Workspace/rabbit-scripts/rabbitmqadmin"
INTEGRATION_ENGINE_DIR="/c/Workspace/integration-engine"
LOG_FILE="/c/Workspace/rabbit-scripts/test-retry.log"

echo "========================================="
echo "  TEST: RabbitMQ Retry Mechanism"
echo "========================================="
echo ""

# Step 1: Verify RabbitMQ infrastructure
echo "[1/6] Verifying RabbitMQ infrastructure..."
if ! $ADMIN list queues | grep -q "dataplatform.retry.shared"; then
    echo "❌ ERROR: Retry queue not found!"
    echo "   Please run: bash /c/Workspace/rabbit-scripts/gitbash/2-setup-retry.sh"
    exit 1
fi

if ! $ADMIN list queues | grep -q "dataplatform.wastecollection.iTopDownloadTaskRetry"; then
    echo "❌ ERROR: Main queue not found!"
    echo "   Please run: bash /c/Workspace/rabbit-scripts/gitbash/2-setup-retry.sh"
    exit 1
fi
echo "  ✓ RabbitMQ infrastructure ready"
echo ""

# Step 2: Check queue has DLX
echo "[2/6] Verifying queue has x-dead-letter-exchange..."
QUEUE_ARGS=$(curl -s -u guest:guest http://localhost:15672/api/queues/%2F/dataplatform.wastecollection.iTopDownloadTaskRetry | grep -o "x-dead-letter-exchange")
if [ -z "$QUEUE_ARGS" ]; then
    echo "❌ ERROR: Queue doesn't have x-dead-letter-exchange!"
    echo "   Main queue must have DLX set to 'dataplatform.retry'"
    echo "   Please run: bash /c/Workspace/rabbit-scripts/gitbash/2-setup-retry.sh"
    exit 1
fi
echo "  ✓ Queue has DLX configured"
echo ""

# Step 3: Start integration-engine
echo "[3/6] Starting integration-engine..."
cd $INTEGRATION_ENGINE_DIR

# Kill existing process if any
pkill -f "node.*integration-engine" || true
sleep 2

# Start in background, redirect output to log
npm run dev-start > $LOG_FILE 2>&1 &
ENGINE_PID=$!
echo "  ✓ Integration-engine started (PID: $ENGINE_PID)"
echo "  ✓ Logs: $LOG_FILE"
echo ""

# Step 4: Wait for engine to connect to RabbitMQ
echo "[4/6] Waiting for integration-engine to connect..."
TIMEOUT=30
ELAPSED=0
while [ $ELAPSED -lt $TIMEOUT ]; do
    if grep -q "Waiting for messages in dataplatform.wastecollection.iTopDownloadTaskRetry" $LOG_FILE; then
        echo "  ✓ Integration-engine connected to RabbitMQ"
        break
    fi
    sleep 1
    ELAPSED=$((ELAPSED + 1))
    echo -n "."
done
echo ""

if [ $ELAPSED -ge $TIMEOUT ]; then
    echo "❌ ERROR: Timeout waiting for integration-engine to connect"
    echo "   Check logs: $LOG_FILE"
    kill $ENGINE_PID || true
    exit 1
fi

# Check for RETRY log messages
echo "[4.5/6] Checking RETRY log messages..."
if grep -q "\[RETRY\] Enabled for queue: dataplatform.wastecollection.iTopDownloadTaskRetry" $LOG_FILE; then
    echo "  ✓ RETRY is ENABLED for iTopDownloadTaskRetry"
else
    echo "⚠️  WARNING: Didn't find [RETRY] Enabled log message"
    echo "   This might mean the patch wasn't applied correctly"
fi
echo ""

# Step 5: Send test message
echo "[5/6] Sending test message..."
bash /c/Workspace/rabbit-scripts/gitbash/3-send-test-message.sh
echo "  ✓ Test message sent"
echo ""

# Step 6: Monitor retry flow
echo "[6/6] Monitoring retry flow (watching for 40 seconds)..."
echo "  Expected flow:"
echo "    1. Message received → fails (80% chance)"
echo "    2. nack → goes to retry queue (10s wait)"
echo "    3. Returns to main queue (retry 1/3)"
echo "    4. Repeat 2-3 times"
echo "    5. After 3 retries → goes to DLQ"
echo ""
echo "  Watching logs..."
echo ""

# Monitor for 40 seconds (enough for 3 retries with 10s delay each)
for i in {1..40}; do
    # Check for retry messages
    if grep -q "nack (retry 1/3)" $LOG_FILE; then
        echo "  ✓ [$(date +%H:%M:%S)] Retry 1/3 detected"
    fi
    if grep -q "nack (retry 2/3)" $LOG_FILE; then
        echo "  ✓ [$(date +%H:%M:%S)] Retry 2/3 detected"
    fi
    if grep -q "nack (retry 3/3)" $LOG_FILE; then
        echo "  ✓ [$(date +%H:%M:%S)] Retry 3/3 detected"
    fi
    if grep -q "max retries.*reached → DLQ" $LOG_FILE; then
        echo "  ✓ [$(date +%H:%M:%S)] Message sent to DLQ (max retries reached)"
        break
    fi
    if grep -q "done" $LOG_FILE && grep -q "iTopDownloadTaskRetry" $LOG_FILE; then
        echo "  ✓ [$(date +%H:%M:%S)] Message processed successfully (no retry needed)"
        break
    fi
    sleep 1
    echo -n "."
done
echo ""
echo ""

# Step 7: Verify in RabbitMQ
echo "[7/7] Checking RabbitMQ queues..."
echo ""
$ADMIN list queues name messages | grep -E "(iTopDownloadTaskRetry|retry.shared|poison)"
echo ""

# Step 8: Show log tail
echo "========================================="
echo "  Last 20 lines of logs:"
echo "========================================="
tail -20 $LOG_FILE | grep -E "(RETRY|nack|ack|DLQ|iTopDownloadTaskRetry)" || tail -20 $LOG_FILE
echo ""

# Cleanup
echo "========================================="
echo "  Stopping integration-engine..."
echo "========================================="
kill $ENGINE_PID || true
sleep 2
echo "  ✓ Integration-engine stopped"
echo ""

echo "========================================="
echo "  TEST COMPLETE!"
echo "========================================="
echo ""
echo "Next steps:"
echo "  1. Check RabbitMQ UI: http://localhost:15672/#/queues"
echo "  2. Review full logs: cat $LOG_FILE"
echo "  3. If successful, remove demo error from ITopDownloadTask.ts"
echo ""
