CREATE TABLE IF NOT EXISTS activation_requests (
  device_id TEXT PRIMARY KEY,
  request_code TEXT NOT NULL,
  created_at TEXT NOT NULL,
  app_version TEXT NOT NULL DEFAULT '5'
);
CREATE TABLE IF NOT EXISTS licenses (
  device_id TEXT PRIMARY KEY,
  plan TEXT NOT NULL,
  status TEXT NOT NULL DEFAULT 'active',
  activated_at TEXT NOT NULL,
  expires_at TEXT
);
CREATE INDEX IF NOT EXISTS idx_requests_created ON activation_requests(created_at);
