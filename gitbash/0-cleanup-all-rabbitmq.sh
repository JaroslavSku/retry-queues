#!/bin/bash
# Cleanup ALL RabbitMQ resources (exchanges, queues, bindings)
# Spust: bash /c/Workspace/rabbit-scripts/gitbash/0-cleanup-all-rabbitmq.sh
#
# ⚠️ POUŽIJ PŘED PRVNÍM SETUPEM nebo když máš konfliktní definice!

ADMIN="python /c/Workspace/rabbit-scripts/rabbitmqadmin"

echo "========================================="
echo "  CLEANUP: Smazat VŠE z RabbitMQ"
echo "========================================="
echo ""
echo "⚠️  WARNING: Tato operace smaže:"
echo "   - Všechny dataplatform.* queues"
echo "   - Všechny dataplatform.* exchanges"
echo "   - Všechny bindings"
echo ""
read -p "Pokračovat? (y/N): " -n 1 -r
echo
if [[ ! $REPLY =~ ^[Yy]$ ]]; then
    echo "Cancelled."
    exit 0
fi
echo ""

# 1. Delete all dataplatform queues
echo "[1/3] Deleting all dataplatform.* queues..."
QUEUES=$($ADMIN list queues name | grep "^| dataplatform\." | awk '{print $2}')
for queue in $QUEUES; do
    echo "  Deleting queue: $queue"
    $ADMIN delete queue name=$queue || true
done
echo "  ✓ All queues deleted"
echo ""

# 2. Delete all dataplatform exchanges
echo "[2/3] Deleting all dataplatform.* exchanges..."
EXCHANGES=$($ADMIN list exchanges name | grep "^| dataplatform" | awk '{print $2}')
for exchange in $EXCHANGES; do
    echo "  Deleting exchange: $exchange"
    $ADMIN delete exchange name=$exchange || true
done
echo "  ✓ All exchanges deleted"
echo ""

# 3. Verify cleanup
echo "[3/3] Verifying cleanup..."
REMAINING_QUEUES=$($ADMIN list queues name | grep -c "^| dataplatform\." || echo "0")
REMAINING_EXCHANGES=$($ADMIN list exchanges name | grep -c "^| dataplatform" || echo "0")

if [ "$REMAINING_QUEUES" -eq "0" ] && [ "$REMAINING_EXCHANGES" -eq "0" ]; then
    echo "  ✓ Cleanup complete!"
else
    echo "  ⚠️  Some resources still exist:"
    echo "     Queues: $REMAINING_QUEUES"
    echo "     Exchanges: $REMAINING_EXCHANGES"
fi
echo ""

echo "========================================="
echo "  NEXT STEPS:"
echo "========================================="
echo ""
echo "1. Spusť setup script:"
echo "   bash /c/Workspace/rabbit-scripts/gitbash/2-setup-retry.sh"
echo ""
echo "2. TEPRVE PAK spusť integration-engine:"
echo "   cd /c/Workspace/integration-engine"
echo "   npm run dev-start"
echo ""
echo "3. Ověř v RabbitMQ UI:"
echo "   http://localhost:15672/#/queues"
echo ""
