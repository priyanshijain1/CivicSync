const express = require('express');
const app = express();
const PORT = process.env.PORT || 3004;

app.use(express.json());

app.get('/health', (req, res) => {
  res.json({ status: 'ok', service: 'file-service', timestamp: new Date().toISOString() });
});

app.listen(PORT, () => {
  console.log(`File Service running on port ${PORT}`);
});

module.exports = app;
