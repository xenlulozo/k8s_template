const express = require('express');
const client = require('prom-client');

const app = express();
const PORT = process.env.PORT || 3000;
const APP_NAME = process.env.APP_NAME || 'k8s-demo-app';
const APP_ENV = process.env.APP_ENV || 'development';

// ===== PROMETHEUS METRICS =====
// Tạo metrics để Prometheus scrape
const collectDefaultMetrics = client.collectDefaultMetrics;
collectDefaultMetrics();

const httpRequestDuration = new client.Histogram({
  name: 'http_request_duration_seconds',
  help: 'Duration of HTTP requests in seconds',
  labelNames: ['method', 'route', 'status_code'],
  buckets: [0.01, 0.05, 0.1, 0.5, 1, 5],
});

const httpRequestTotal = new client.Counter({
  name: 'http_requests_total',
  help: 'Total number of HTTP requests',
  labelNames: ['method', 'route', 'status_code'],
});

// Middleware: đo thời gian request
app.use((req, res, next) => {
  const start = Date.now();
  res.on('finish', () => {
    const duration = (Date.now() - start) / 1000;
    httpRequestDuration.observe(
      { method: req.method, route: req.path, status_code: res.statusCode },
      duration
    );
    httpRequestTotal.inc({
      method: req.method,
      route: req.path,
      status_code: res.statusCode,
    });
  });
  next();
});

app.use(express.json());

// ===== ROUTES =====

// Health check - K8s dùng endpoint này cho liveness probe
app.get('/healthz', (req, res) => {
  res.status(200).json({ status: 'ok', timestamp: new Date().toISOString() });
});

// Readiness check - K8s dùng endpoint này cho readiness probe
app.get('/readyz', (req, res) => {
  // Có thể check DB connection, cache, v.v. ở đây
  res.status(200).json({ status: 'ready', timestamp: new Date().toISOString() });
});

// Prometheus metrics endpoint
app.get('/metrics', async (req, res) => {
  res.set('Content-Type', client.register.contentType);
  res.end(await client.register.metrics());
});

// Main endpoint
app.get('/', (req, res) => {
  res.json({
    app: APP_NAME,
    environment: APP_ENV,
    version: process.env.APP_VERSION || '1.0.0',
    message: 'Hello from Kubernetes! 🚀',
    hostname: require('os').hostname(),
  });
});

// API endpoint mẫu
app.get('/api/info', (req, res) => {
  res.json({
    pod: require('os').hostname(),
    node_version: process.version,
    environment: APP_ENV,
    uptime: process.uptime(),
    memory: process.memoryUsage(),
  });
});

// ===== START SERVER =====
app.listen(PORT, '0.0.0.0', () => {
  console.log(`[${APP_NAME}] Server running on port ${PORT} (env: ${APP_ENV})`);
});

module.exports = app;
