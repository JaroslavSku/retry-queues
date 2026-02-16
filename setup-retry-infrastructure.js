/**
 * Setup retry infrastructure programaticky v Node.js
 * Spust: node /c/Workspace/rabbit-scripts/setup-retry-infrastructure.js
 *
 * Ekvivalent 2-setup-retry.sh, ale v Node.js místo bash scriptu
 *
 * ⚠️ DŮLEŽITÉ: Retry je OPT-IN!
 * Tento script vytvoří retry infrastrukturu (exchanges, retry queue).
 * Pak JEN VYBRANÉ fronty (např. iTopDownloadTaskRetry) budou mít x-dead-letter-exchange.
 * Ostatní fronty NEBUDOU mít retry mechanismus.
 */

const amqplib = require('amqplib');

// Konfiguraci
const RABBIT_URL = process.env.RABBIT_URL || 'amqp://guest:guest@localhost:5672';
const EXCHANGE_MAIN = 'dataplatform';
const EXCHANGE_RETRY = 'dataplatform.retry';
const EXCHANGE_DLQ = 'dataplatform.dlq';
const QUEUE_MAIN = 'dataplatform.wastecollection.iTopDownloadTaskRetry';
const QUEUE_RETRY = 'dataplatform.retry.shared';
const QUEUE_POISON = 'dataplatform.poison';

async function setupRetryInfrastructure() {
    let connection;
    let channel;

    try {
        console.log('========================================');
        console.log('  Nastavuji RabbitMQ Retry Fronty');
        console.log('========================================\n');

        // 1. Připoj se k RabbitMQ
        console.log('Connecting to RabbitMQ...');
        connection = await amqplib.connect(RABBIT_URL);
        channel = await connection.createChannel();
        console.log('[✓] Connected\n');

        // 2. KROK 1: Vytvoř 3 exchanges
        console.log('[1/6] Creating exchanges...');

        // Main exchange (existuje snad už)
        await channel.assertExchange(EXCHANGE_MAIN, 'topic', {
            durable: true,  // ← DŮLEŽITÉ: durable=true aby přežil restart
        });
        console.log(`  ✓ ${EXCHANGE_MAIN}`);

        // Retry exchange
        await channel.assertExchange(EXCHANGE_RETRY, 'topic', {
            durable: true,
        });
        console.log(`  ✓ ${EXCHANGE_RETRY}`);

        // DLQ exchange
        await channel.assertExchange(EXCHANGE_DLQ, 'topic', {
            durable: true,
        });
        console.log(`  ✓ ${EXCHANGE_DLQ}\n`);

        // 3. KROK 2: Vytvoř retry queue se TTL
        console.log('[2/6] Creating retry queue (10s delay)...');
        await channel.assertQueue(QUEUE_RETRY, {
            durable: true,
            arguments: {
                'x-message-ttl': 10000,  // 10 sekund - jak dlouho čekat než retry
                'x-dead-letter-exchange': EXCHANGE_MAIN,  // Po TTL jít zpět do main exchange
                'x-queue-type': 'quorum',  // Quorum queue = distribuovaný, fault-tolerant
            },
        });
        console.log(`  ✓ ${QUEUE_RETRY}\n`);

        // 4. KROK 3: Bind retry queue k retry exchange
        console.log('[3/6] Binding retry queue...');
        await channel.bindQueue(QUEUE_RETRY, EXCHANGE_RETRY, '#');  // '#' = všechny routing keys
        console.log(`  ✓ Bound ${QUEUE_RETRY} to ${EXCHANGE_RETRY}\n`);

        // 5. KROK 4: Vytvoř poison DLQ
        console.log('[4/6] Creating poison DLQ...');
        await channel.assertQueue(QUEUE_POISON, {
            durable: true,
            arguments: {
                'x-queue-type': 'quorum',
            },
        });
        console.log(`  ✓ ${QUEUE_POISON}`);

        // Bind poison queue
        await channel.bindQueue(QUEUE_POISON, EXCHANGE_DLQ, '#');
        console.log(`  ✓ Bound ${QUEUE_POISON} to ${EXCHANGE_DLQ}\n`);

        // 6. KROK 5: Vytvoř main queue s DLX (Dead Letter Exchange)
        console.log('[5/6] Creating main queue with retry enabled...');
        console.log('⚠️  Pouze tato fronta MÁ retry (x-dead-letter-exchange)');
        console.log('⚠️  Ostatní fronty NEMAJÍ retry - přidej je ručně pokud potřebuješ\n');
        await channel.assertQueue(QUEUE_MAIN, {
            durable: true,
            arguments: {
                'x-queue-type': 'quorum',
                'x-dead-letter-exchange': EXCHANGE_RETRY,  // ← KLÍČOVÉ!
                // Když se zpráva nackuje (fail), jde do EXCHANGE_RETRY
                // Tam čeká 10s (TTL) a pak se vrací do EXCHANGE_MAIN
            },
        });
        console.log(`  ✓ ${QUEUE_MAIN} (WITH RETRY)\n`);

        // 7. KROK 6: Bind main queue
        console.log('[6/6] Binding main queue...');
        await channel.bindQueue(
            QUEUE_MAIN,
            EXCHANGE_MAIN,
            `*.${QUEUE_MAIN}` // Pattern: * = libovolný prefix
        );
        console.log(`  ✓ Bound ${QUEUE_MAIN} to ${EXCHANGE_MAIN}\n`);

        // 8. Výpis výsledků
        console.log('========================================');
        console.log('[✓] Retry infrastructure ready!');
        console.log('========================================\n');
        console.log('Created queues:');
        console.log(`  - ${QUEUE_MAIN} (✅ WITH RETRY)`);
        console.log(`  - ${QUEUE_RETRY} (10s TTL, returns to ${EXCHANGE_MAIN})`);
        console.log(`  - ${QUEUE_POISON} (final DLQ)\n`);
        console.log('⚠️  POZNÁMKA: Ostatní fronty (pokud je vytváříš) NEMAJÍ retry!');
        console.log('   Pokud chceš retry pro další frontu, přidej x-dead-letter-exchange ručně.\n');
        console.log('Check: http://localhost:15672/#/queues\n');

    } catch (error) {
        console.error('[✗] Error:', error.message);
        process.exit(1);
    } finally {
        // 9. Zavři connection
        if (channel) await channel.close();
        if (connection) await connection.close();
    }
}

// Spusť
setupRetryInfrastructure()
    .then(() => {
        console.log('[✓] Done!');
        process.exit(0);
    })
    .catch((err) => {
        console.error('[✗] Fatal error:', err);
        process.exit(1);
    });
