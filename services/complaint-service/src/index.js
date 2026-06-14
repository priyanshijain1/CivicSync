const express = require('express');
const app = express();
const PORT = process.env.PORT || 3001;

app.use(express.json());

app.get('/health', (req, res) => {
  res.json({ status: 'ok', service: 'complaint-service', timestamp: new Date().toISOString() });
});

app.listen(PORT, () => {
  console.log(`Complaint Service running on port ${PORT}`);
});

module.exports = app;
