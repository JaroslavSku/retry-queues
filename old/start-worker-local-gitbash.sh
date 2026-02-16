#!/bin/bash
# Spust integration-engine worker lokalne s retry konfiguraci (Git Bash na Windows)
# Spust: bash /c/Workspace/start-worker-local-gitbash.sh

echo "🚀 Starting integration-engine worker with retry config..."
echo ""
echo "Environment:"
echo "  AMQP_MAX_RETRIES=3"
echo "  RABBIT_EXCHANGE_NAME=dataplatform"
echo "  RABBIT_HOST=localhost"
echo "  LOG_LEVEL=verbose"
echo ""

cd /c/Workspace/integration-engine

export AMQP_MAX_RETRIES=3
export RABBIT_EXCHANGE_NAME=dataplatform
export RABBIT_HOST=localhost
export RABBIT_PORT=5672
export RABBIT_USERNAME=guest
export RABBIT_PASSWORD=guest
export LOG_LEVEL=verbose

# Pokud máš built project:
npm start

# Nebo dev mode:
# npm run dev
