// PATCH pro C:\Workspace\waste-collection\src\integration-engine\workers\tasks\ITopDownloadTask.ts
//
// INSTRUKCE: Nahraď execute() metodu (řádky 28-47) tímto kódem:

    protected execute = async (): Promise<void> => {
        // 🔴 DEMO: Simulace transient error (pro testování retry logiky)
        const shouldFail = Math.random() < 0.8; // 80% chance to fail
        if (shouldFail) {
            throw new GeneralError(
                "🔴 DEMO: Simulated transient error (DB connection timeout)",
                this.constructor.name
            );
        }

        try {
            const result = await this.datasource.getData();

            const transformedResult: ISensorCycle[] = await this.iTopTransformation.transform(result);
            await this.sensorCycleRepository.bulkUpdate(transformedResult);

            const downloadMetadata: IITopDownloadHistory = {
                record_date: new Date().toISOString(),
                form_ids: transformedResult.map((element) => element.external_form_id),
            };
            await this.downloadHistory.save(downloadMetadata);
        } catch (error) {
            if (error instanceof GeneralError) {
                throw error;
            }

            throw new GeneralError("Error while executing iTopDownloadTask.", this.constructor.name, error);
        }
    };
