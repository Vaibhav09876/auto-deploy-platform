'use strict';

const express = require('express');
const { CosmosClient } = require('@azure/cosmos');

const app  = express();
const port = process.env.PORT || 4000;

// Cosmos DB connection details — injected as env vars by Terraform
const cosmosEndpoint = process.env.COSMOS_ENDPOINT;
const cosmosKey      = process.env.COSMOS_KEY;
const databaseId     = process.env.COSMOS_DATABASE || 'platform-db';

// Single CosmosClient instance shared across all routes (connection pooling)
const cosmosClient = new CosmosClient({ endpoint: cosmosEndpoint, key: cosmosKey });
const database     = cosmosClient.database(databaseId);

// Seed data — used to populate Cosmos DB collections on first startup
const seedData = require('./src/data/platform');

// Seeds a container only if it is empty — prevents duplicate data on restarts
async function seedIfEmpty(containerName, items) {
  const container = database.container(containerName);
  const { resources } = await container.items.readAll().fetchAll();
  if (resources.length === 0) {
    for (const item of items) {
      await container.items.create(item);
    }
    console.log(`Seeded ${items.length} item(s) into '${containerName}'`);
  }
}

async function startServer() {
  // Populate all three Cosmos DB collections with initial data if they are empty
  await seedIfEmpty('features', seedData.features.map(f => ({ ...f, id: String(f.id) })));
  await seedIfEmpty('stats',    [{ id: '1', ...seedData.stats }]);
  await seedIfEmpty('info',     [{ id: '1', ...seedData.info }]);

  app.use(express.json());

  // Pass database reference into routes — routes query Cosmos DB directly
  app.use('/api', require('./src/routes/api')(database));

  // Health check — used by Azure Container Apps liveness/readiness probes
  app.get('/health', (_req, res) => res.status(200).send('OK'));

  app.listen(port, () => {
    console.log(`Backend API running on port ${port}`);
  });
}

// Exit on startup failure so Container Apps restarts the container automatically
startServer().catch(err => {
  console.error('Failed to start backend:', err);
  process.exit(1);
});
