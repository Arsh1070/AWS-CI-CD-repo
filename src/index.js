const express = require('express');

const app = express();
const PORT = process.env.PORT || 3000;
const ENV = process.env.NODE_ENV || 'development';
const MESSAGE = process.env.APP_MESSAGE || 'default message';

app.get('/', (req, res) => {
  res.status(200).json({
    message: `Hello from ${ENV} environment - ${MESSAGE}`,
    version: '1.0.0',
  });
});

// Used by CodeDeploy's ValidateService hook
app.get('/health', (req, res) => {
  res.status(200).json({ status: 'ok' });
});

// Only start listening when run directly (not when required by tests)
if (require.main === module) {
  app.listen(PORT, () => {
    console.log(`Server running on port ${PORT} in ${ENV} mode`);
  });
}

module.exports = app;
