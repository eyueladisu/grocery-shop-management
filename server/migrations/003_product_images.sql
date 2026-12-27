CREATE TABLE product_image_changes (
  cursor BIGSERIAL PRIMARY KEY,
  shop_id UUID NOT NULL REFERENCES shops(id),
  product_id UUID NOT NULL REFERENCES products(id),
  image_data BYTEA,
  deleted BOOLEAN NOT NULL DEFAULT FALSE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  CHECK ((deleted AND image_data IS NULL) OR
         (NOT deleted AND image_data IS NOT NULL))
);

CREATE INDEX product_image_changes_shop_cursor_idx
  ON product_image_changes(shop_id, cursor);
