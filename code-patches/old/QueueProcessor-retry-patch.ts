// PATCH pro C:\Workspace\core\src\integration-engine\queueprocessors\QueueProcessor.ts
//
// INSTRUKCE:
// 1. Přidej tyto 2 metody pod constructor (za řádek 23)
// 2. Nahraď catch blok v defaultProcessor (řádky 104-120)

// ========== PŘIDAT PO ŘÁDKU 23 (pod constructor) ==========

    /**
     * Get retry count from x-death header
     */
    private getRetryCount(msg: ConsumeMessage): number {
        const death = (msg.properties.headers?.['x-death'] as any) || [];
        if (!Array.isArray(death)) return 0;
        return death.reduce((sum: number, d: any) => sum + (d?.count || 0), 0);
    }

    /**
     * Publish message to DLQ after max retries
     */
    private publishToDlq(routingKey: string, content: Buffer, headers: any = {}): void {
        this.channel.publish('dataplatform.dlq', routingKey, content, {
            persistent: true,
            headers: { ...headers, reason: 'max_retries' },
            contentType: 'application/json',
        });
        log.warn(`[DLQ] Message sent to poison queue: ${routingKey}`);
    }

// ========== NAHRADIT CATCH BLOK (řádky 104-120) ==========

        } catch (err) {
            // Handling critical errors or datasets warnings
            const errObject: IExtendedGolemioErrorObject = IntegrationErrorHandler.handle(
                this.fillQueueAndModuleNames(err, name)
            );

            // Check retry count
            const retries = this.getRetryCount(msg);
            const MAX_RETRIES = Number(process.env.AMQP_MAX_RETRIES ?? 3);

            // If error is not critical the warning is logged and message is acknowledged
            if (errObject.ack) {
                this.channel.ack(msg);
                log.verbose(`[<] ${this.definition.queuePrefix}.${name}: acked (non-critical error)`);
            } else if (retries >= MAX_RETRIES) {
                // Max retries reached -> send to DLQ and ack
                this.channel.ack(msg);
                this.publishToDlq(
                    msg.fields.routingKey,
                    msg.content,
                    { ...msg.properties.headers, 'x-retry-count': retries }
                );
                log.error(`[<] ${this.definition.queuePrefix}.${name}: max retries (${retries}) reached -> DLQ`);
            } else {
                // Critical errors trigger retry via DLX
                this.channel.nack(msg, false, false);
                log.warn(`[<] ${this.definition.queuePrefix}.${name}: nack (retry ${retries + 1}/${MAX_RETRIES})`);
            }

            if (errObject.exit) {
                process.exit(1);
            }
        }
