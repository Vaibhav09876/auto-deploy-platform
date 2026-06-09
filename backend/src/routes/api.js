'use strict';

const express = require('express');

// Routes factory — receives the Cosmos DB database reference from index.js
module.exports = function (database) {
  const router = express.Router();

  // GET /api/features — reads all feature card documents from Cosmos DB
  router.get('/features', async (_req, res) => {
    try {
      const { resources } = await database.container('features').items.readAll().fetchAll();
      res.json({ success: true, data: resources });
    } catch (err) {
      console.error('features fetch error:', err.message);
      res.status(500).json({ success: false, error: 'Failed to fetch features' });
    }
  });

  // GET /api/stats — reads the single stats document from Cosmos DB
  router.get('/stats', async (_req, res) => {
    try {
      const { resources } = await database.container('stats').items.readAll().fetchAll();
      res.json({ success: true, data: resources[0] || {} });
    } catch (err) {
      console.error('stats fetch error:', err.message);
      res.status(500).json({ success: false, error: 'Failed to fetch stats' });
    }
  });

  // GET /api/info — reads platform metadata document from Cosmos DB
  router.get('/info', async (_req, res) => {
    try {
      const { resources } = await database.container('info').items.readAll().fetchAll();
      res.json({ success: true, data: resources[0] || {} });
    } catch (err) {
      console.error('info fetch error:', err.message);
      res.status(500).json({ success: false, error: 'Failed to fetch info' });
    }
  });

  return router;
};
