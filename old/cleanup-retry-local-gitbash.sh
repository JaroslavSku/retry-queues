#!/bin/bash
# Cleanup retry infrastructure (Git Bash na Windows)
# Spust: bash /c/Workspace/cleanup-retry-local-gitbash.sh

ADMIN="python /c/Workspace/rabbitmqadmin"

echo "🧹 Cleaning up retry infrastructure..."

# Delete queues
echo "Deleting queues..."
$ADMIN delete queue name=dataplatform.wastecollection.iTopDownloadTask 2>/dev/null || true
$ADMIN delete queue name=dataplatform.retry.shared 2>/dev/null || true
$ADMIN delete queue name=dataplatform.poison 2>/dev/null || true

echo "Note: Exchanges (dataplatform, dataplatform.retry, dataplatform.dlq) not deleted (might be in use)"

echo ""
echo "✅ Cleanup complete!"
echo "📊 Verify: http://localhost:15672/#/queues"
