CREATE TABLE IF NOT EXISTS polls (
  id TEXT PRIMARY KEY,
  host_token_hash TEXT NOT NULL,
  ciphertext TEXT NOT NULL,
  expires_at INTEGER NOT NULL,
  updated_at INTEGER NOT NULL
);

CREATE TABLE IF NOT EXISTS responses (
  id TEXT PRIMARY KEY,
  poll_id TEXT NOT NULL REFERENCES polls(id) ON DELETE CASCADE,
  voter_token_hash TEXT NOT NULL,
  ciphertext TEXT NOT NULL,
  updated_at INTEGER NOT NULL,
  UNIQUE(poll_id, voter_token_hash)
);

CREATE INDEX IF NOT EXISTS idx_polls_expires ON polls(expires_at);
CREATE INDEX IF NOT EXISTS idx_responses_poll ON responses(poll_id);
