CREATE TABLE shops (
  id UUID PRIMARY KEY,
  shop_key TEXT NOT NULL UNIQUE,
  name TEXT NOT NULL,
  currency_code TEXT NOT NULL DEFAULT 'ETB',
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE users (
  id UUID PRIMARY KEY,
  shop_id UUID NOT NULL REFERENCES shops(id),
  display_name TEXT NOT NULL,
  phone TEXT NOT NULL UNIQUE,
  password_hash TEXT NOT NULL,
  active BOOLEAN NOT NULL DEFAULT TRUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE categories (
  id UUID PRIMARY KEY,
  shop_id UUID NOT NULL REFERENCES shops(id),
  name TEXT NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  deleted_at TIMESTAMPTZ
);

CREATE TABLE products (
  id UUID PRIMARY KEY,
  shop_id UUID NOT NULL REFERENCES shops(id),
  category_id UUID REFERENCES categories(id),
  name TEXT NOT NULL,
  base_stock_unit TEXT NOT NULL,
  reorder_threshold INTEGER NOT NULL,
  active BOOLEAN NOT NULL DEFAULT TRUE,
  revision INTEGER NOT NULL DEFAULT 1,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  deleted_at TIMESTAMPTZ
);

CREATE TABLE product_units (
  id UUID PRIMARY KEY,
  product_id UUID NOT NULL REFERENCES products(id),
  label TEXT NOT NULL,
  unit_type TEXT NOT NULL,
  quantity_in_stock_units INTEGER NOT NULL,
  selling_price_santim INTEGER,
  unit_role TEXT NOT NULL,
  is_default_for_sale BOOLEAN NOT NULL DEFAULT FALSE,
  is_default_for_purchase BOOLEAN NOT NULL DEFAULT FALSE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE stock_batches (
  id UUID PRIMARY KEY,
  product_id UUID NOT NULL REFERENCES products(id),
  received_at TIMESTAMPTZ NOT NULL,
  expiry_date TIMESTAMPTZ,
  received_quantity INTEGER NOT NULL,
  purchase_cost_santim_per_stock_unit INTEGER NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE customers (
  id UUID PRIMARY KEY,
  shop_id UUID NOT NULL REFERENCES shops(id),
  name TEXT NOT NULL,
  phone TEXT NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  deleted_at TIMESTAMPTZ
);

CREATE TABLE sales (
  id UUID PRIMARY KEY,
  shop_id UUID NOT NULL REFERENCES shops(id),
  sold_at TIMESTAMPTZ NOT NULL,
  user_id UUID NOT NULL REFERENCES users(id),
  payment_method TEXT NOT NULL CHECK (payment_method IN ('cash', 'credit')),
  customer_id UUID REFERENCES customers(id),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE sale_items (
  id UUID PRIMARY KEY,
  sale_id UUID NOT NULL REFERENCES sales(id),
  product_id UUID REFERENCES products(id),
  product_name_snapshot TEXT NOT NULL,
  unit_label_snapshot TEXT NOT NULL,
  quantity_in_base_units INTEGER NOT NULL,
  quantity_per_sale_unit_at_sale INTEGER NOT NULL,
  selling_price_santim_at_sale INTEGER NOT NULL,
  cost_price_santim_at_sale INTEGER NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE payments (
  id UUID PRIMARY KEY,
  customer_id UUID NOT NULL REFERENCES customers(id),
  amount_santim INTEGER NOT NULL,
  paid_at TIMESTAMPTZ NOT NULL,
  user_id UUID NOT NULL REFERENCES users(id),
  payment_method TEXT,
  note TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE stock_movements (
  id UUID PRIMARY KEY,
  product_id UUID NOT NULL REFERENCES products(id),
  batch_id UUID REFERENCES stock_batches(id),
  movement_type TEXT NOT NULL,
  quantity_delta INTEGER NOT NULL,
  occurred_at TIMESTAMPTZ NOT NULL,
  user_id UUID NOT NULL REFERENCES users(id),
  related_sale_id UUID REFERENCES sales(id),
  related_sale_item_id UUID REFERENCES sale_items(id),
  note TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX products_shop_id_idx ON products(shop_id);
CREATE INDEX customers_shop_id_idx ON customers(shop_id);
CREATE INDEX sales_shop_sold_at_idx ON sales(shop_id, sold_at);
CREATE INDEX stock_movements_product_occurred_at_idx
  ON stock_movements(product_id, occurred_at);
CREATE INDEX payments_customer_paid_at_idx ON payments(customer_id, paid_at);
