CREATE TABLE sync_receipts (
  device_id UUID NOT NULL,
  outbox_id UUID NOT NULL,
  record_type TEXT NOT NULL,
  record_id UUID NOT NULL,
  payload_hash TEXT NOT NULL,
  result JSONB NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  PRIMARY KEY (device_id, outbox_id)
);

CREATE TABLE sync_changes (
  cursor BIGSERIAL PRIMARY KEY,
  shop_id UUID NOT NULL REFERENCES shops(id),
  record_type TEXT NOT NULL,
  record_id UUID NOT NULL,
  payload JSONB NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX sync_changes_shop_cursor_idx ON sync_changes(shop_id, cursor);
