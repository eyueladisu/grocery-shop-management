import { createHash } from "node:crypto";

const uuidPattern =
  /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

const recordOrder = [
  "categories",
  "products",
  "product_units",
  "stock_batches",
  "customers",
  "sales",
  "sale_items",
  "stock_movements",
  "payments",
];

const tableConfig = {
  categories: {
    columns: [
      "id",
      "shop_id",
      "name",
      "created_at",
      "updated_at",
      "deleted_at",
    ],
    updates: ["shop_id", "name", "updated_at", "deleted_at"],
  },
  product_units: {
    columns: [
      "id",
      "product_id",
      "label",
      "unit_type",
      "quantity_in_stock_units",
      "selling_price_santim",
      "unit_role",
      "is_default_for_sale",
      "is_default_for_purchase",
      "created_at",
      "updated_at",
    ],
    updates: [
      "product_id",
      "label",
      "unit_type",
      "quantity_in_stock_units",
      "selling_price_santim",
      "unit_role",
      "is_default_for_sale",
      "is_default_for_purchase",
      "updated_at",
    ],
  },
  stock_batches: {
    columns: [
      "id",
      "product_id",
      "received_at",
      "expiry_date",
      "received_quantity",
      "purchase_cost_santim_per_stock_unit",
      "created_at",
    ],
    updates: [
      "product_id",
      "received_at",
      "expiry_date",
      "received_quantity",
      "purchase_cost_santim_per_stock_unit",
    ],
  },
  customers: {
    columns: [
      "id",
      "shop_id",
      "name",
      "phone",
      "created_at",
      "updated_at",
      "deleted_at",
    ],
    updates: ["shop_id", "name", "phone", "updated_at", "deleted_at"],
  },
  sales: {
    columns: [
      "id",
      "shop_id",
      "sold_at",
      "user_id",
      "payment_method",
      "customer_id",
      "created_at",
    ],
  },
  sale_items: {
    columns: [
      "id",
      "sale_id",
      "product_id",
      "product_name_snapshot",
      "unit_label_snapshot",
      "quantity_in_base_units",
      "quantity_per_sale_unit_at_sale",
      "selling_price_santim_at_sale",
      "cost_price_santim_at_sale",
      "created_at",
    ],
  },
  stock_movements: {
    columns: [
      "id",
      "product_id",
      "batch_id",
      "movement_type",
      "quantity_delta",
      "occurred_at",
      "user_id",
      "related_sale_id",
      "related_sale_item_id",
      "note",
      "created_at",
    ],
  },
  payments: {
    columns: [
      "id",
      "customer_id",
      "amount_santim",
      "paid_at",
      "user_id",
      "payment_method",
      "note",
      "created_at",
    ],
  },
};

function isObject(value) {
  return value !== null && typeof value === "object" && !Array.isArray(value);
}

function uuid(value) {
  return typeof value === "string" && uuidPattern.test(value);
}

function timestamp(value, field, nullable = false) {
  if (value == null && nullable) return null;
  const date =
    typeof value === "number"
      ? new Date(value < 100_000_000_000 ? value * 1000 : value)
      : typeof value === "string"
        ? new Date(value)
        : null;
  if (!date || Number.isNaN(date.getTime())) {
    throw new Error(`invalid_${field}`);
  }
  return date.toISOString();
}

function requiredString(payload, field) {
  if (typeof payload[field] !== "string" || payload[field].length === 0) {
    throw new Error(`invalid_${field}`);
  }
  return payload[field];
}

function requiredInteger(payload, field) {
  if (!Number.isSafeInteger(payload[field])) {
    throw new Error(`invalid_${field}`);
  }
  return payload[field];
}

function booleanValue(payload, field) {
  const value = payload[field];
  if (value === true || value === 1) return true;
  if (value === false || value === 0) return false;
  throw new Error(`invalid_${field}`);
}

function nullableUuid(payload, field) {
  const value = payload[field];
  if (value == null) return null;
  if (!uuid(value)) throw new Error(`invalid_${field}`);
  return value;
}

function normalizedValues(type, payload) {
  const values = { ...payload };
  for (const field of [
    "created_at",
    "updated_at",
    "deleted_at",
    "sold_at",
    "received_at",
    "expiry_date",
    "paid_at",
    "occurred_at",
  ]) {
    if (field in values) {
      values[field] = timestamp(values[field], field, true);
    }
  }
  for (const field of [
    "active",
    "is_default_for_sale",
    "is_default_for_purchase",
  ]) {
    if (field in values) values[field] = booleanValue(values, field);
  }

  switch (type) {
    case "categories":
      requiredString(values, "name");
      break;
    case "products":
      requiredString(values, "name");
      requiredString(values, "base_stock_unit");
      requiredInteger(values, "reorder_threshold");
      values.active = booleanValue(values, "active");
      values.category_id = nullableUuid(values, "category_id");
      break;
    case "product_units":
      requiredString(values, "label");
      requiredString(values, "unit_type");
      requiredInteger(values, "quantity_in_stock_units");
      requiredString(values, "unit_role");
      if (
        values.selling_price_santim != null &&
        !Number.isSafeInteger(values.selling_price_santim)
      ) {
        throw new Error("invalid_selling_price_santim");
      }
      break;
    case "stock_batches":
      requiredInteger(values, "received_quantity");
      requiredInteger(values, "purchase_cost_santim_per_stock_unit");
      values.expiry_date = timestamp(values.expiry_date, "expiry_date", true);
      break;
    case "customers":
      requiredString(values, "name");
      requiredString(values, "phone");
      break;
    case "sales":
      requiredString(values, "payment_method");
      if (!["cash", "credit"].includes(values.payment_method)) {
        throw new Error("invalid_payment_method");
      }
      values.customer_id = nullableUuid(values, "customer_id");
      break;
    case "sale_items":
      requiredString(values, "product_name_snapshot");
      requiredString(values, "unit_label_snapshot");
      for (const field of [
        "quantity_in_base_units",
        "quantity_per_sale_unit_at_sale",
        "selling_price_santim_at_sale",
        "cost_price_santim_at_sale",
      ]) {
        requiredInteger(values, field);
      }
      values.product_id = nullableUuid(values, "product_id");
      break;
    case "stock_movements":
      requiredString(values, "movement_type");
      requiredInteger(values, "quantity_delta");
      values.batch_id = nullableUuid(values, "batch_id");
      values.related_sale_id = nullableUuid(values, "related_sale_id");
      values.related_sale_item_id = nullableUuid(
        values,
        "related_sale_item_id",
      );
      break;
    case "payments":
      requiredInteger(values, "amount_santim");
      requiredString(values, "paid_at");
      break;
    default:
      throw new Error("unknown_record_type");
  }
  return values;
}

async function mapUserId(client, value, shopId, authenticatedUserId) {
  if (!uuid(value)) throw new Error("invalid_user_id");
  const result = await client.query(
    "SELECT id FROM users WHERE id = $1 AND shop_id = $2",
    [value, shopId],
  );
  return result.rowCount ? value : authenticatedUserId;
}

async function assertRecordScope(client, type, payload, shopId) {
  if (["categories", "products", "customers", "sales"].includes(type)) {
    if (payload.shop_id !== shopId) throw new Error("shop_mismatch");
  }

  const parentChecks = {
    product_units: ["products", payload.product_id],
    stock_batches: ["products", payload.product_id],
    sale_items: ["sales", payload.sale_id],
    stock_movements: ["products", payload.product_id],
  };
  const parent = parentChecks[type];
  if (parent) {
    const [table, id] = parent;
    if (!uuid(id)) throw new Error("invalid_parent_id");
    const result = await client.query(
      `SELECT id FROM ${table} WHERE id = $1 AND shop_id = $2`,
      [id, shopId],
    );
    if (!result.rowCount) throw new Error("dependency_missing");
  }

  if (type === "sales" && payload.customer_id) {
    const customer = await client.query(
      "SELECT id FROM customers WHERE id = $1 AND shop_id = $2",
      [payload.customer_id, shopId],
    );
    if (!customer.rowCount) throw new Error("dependency_missing");
  }
  if (type === "products" && payload.category_id) {
    const category = await client.query(
      "SELECT id FROM categories WHERE id = $1 AND shop_id = $2",
      [payload.category_id, shopId],
    );
    if (!category.rowCount) throw new Error("dependency_missing");
  }
  if (type === "payments") {
    const customer = await client.query(
      "SELECT id FROM customers WHERE id = $1 AND shop_id = $2",
      [payload.customer_id, shopId],
    );
    if (!customer.rowCount) throw new Error("dependency_missing");
  }
  if (type === "stock_movements" && payload.batch_id) {
    const batch = await client.query(
      "SELECT id FROM stock_batches WHERE id = $1 AND product_id = $2",
      [payload.batch_id, payload.product_id],
    );
    if (!batch.rowCount) throw new Error("dependency_missing");
  }
}

async function writeProduct(client, payload) {
  const baseRevision = payload.base_revision;
  if (!Number.isSafeInteger(baseRevision) || baseRevision < 0) {
    throw new Error("invalid_base_revision");
  }

  const existing = await client.query(
    "SELECT revision FROM products WHERE id = $1 FOR UPDATE",
    [payload.id],
  );
  if (existing.rowCount === 0 && baseRevision === 0) {
    const inserted = await client.query(
      `INSERT INTO products (
         id, shop_id, category_id, name, base_stock_unit,
         reorder_threshold, active, revision, created_at, updated_at, deleted_at
       ) VALUES ($1, $2, $3, $4, $5, $6, $7, 1, $8, $9, $10)
       RETURNING revision`,
      [
        payload.id,
        payload.shop_id,
        payload.category_id,
        payload.name,
        payload.base_stock_unit,
        payload.reorder_threshold,
        payload.active,
        payload.created_at,
        payload.updated_at,
        payload.deleted_at,
      ],
    );
    return { revision: inserted.rows[0].revision, changed: true };
  }

  const currentRevision = existing.rows[0]?.revision ?? null;
  if (currentRevision !== baseRevision) {
    if (currentRevision != null && baseRevision < currentRevision) {
      const current = await client.query(
        `SELECT id, shop_id, category_id, name, base_stock_unit,
                reorder_threshold, active, revision, created_at, updated_at,
                deleted_at
         FROM products WHERE id = $1`,
        [payload.id],
      );
      const row = current.rows[0];
      const sameContent =
        row.shop_id === payload.shop_id &&
        row.category_id === payload.category_id &&
        row.name === payload.name &&
        row.base_stock_unit === payload.base_stock_unit &&
        row.reorder_threshold === payload.reorder_threshold &&
        row.active === payload.active &&
        (row.deleted_at?.toISOString() ?? null) === payload.deleted_at;
      if (sameContent) return { revision: currentRevision, changed: false };
    }
    const current = await client.query(
      `SELECT id, shop_id, category_id, name, base_stock_unit,
              reorder_threshold, active, revision, created_at, updated_at,
              deleted_at
       FROM products WHERE id = $1`,
      [payload.id],
    );
    return {
      conflict: true,
      currentRevision,
      currentRecord: current.rows[0] ?? null,
    };
  }

  const updated = await client.query(
    `UPDATE products
     SET shop_id = $2, category_id = $3, name = $4, base_stock_unit = $5,
         reorder_threshold = $6, active = $7, updated_at = $8, deleted_at = $9,
         revision = revision + 1
     WHERE id = $1 AND revision = $10
     RETURNING revision`,
    [
      payload.id,
      payload.shop_id,
      payload.category_id,
      payload.name,
      payload.base_stock_unit,
      payload.reorder_threshold,
      payload.active,
      payload.updated_at,
      payload.deleted_at,
      baseRevision,
    ],
  );
  return { revision: updated.rows[0].revision, changed: true };
}

async function upsertRecord(client, type, payload) {
  const config = tableConfig[type];
  const columns = config.columns;
  const values = columns.map((column) => payload[column]);
  const placeholders = columns.map((_, index) => `$${index + 1}`).join(", ");
  const conflictClause = config.updates
    ? `DO UPDATE SET ${config.updates
        .map((column) => `${column} = EXCLUDED.${column}`)
        .join(", ")}`
    : "DO NOTHING";
  const result = await client.query(
    `INSERT INTO ${type} (${columns.join(", ")})
     VALUES (${placeholders})
     ON CONFLICT (id) ${conflictClause}
     RETURNING id`,
    values,
  );
  return { changed: result.rowCount > 0 };
}

function recordHash(record) {
  return createHash("sha256")
    .update(
      JSON.stringify({
        recordType: record.recordType,
        recordId: record.recordId,
        operation: record.operation,
        payload: record.payload,
      }),
    )
    .digest("hex");
}

async function saveChange(client, shopId, record, payload) {
  await client.query(
    `INSERT INTO sync_changes (shop_id, record_type, record_id, payload)
     VALUES ($1, $2, $3, $4)`,
    [shopId, record.recordType, record.recordId, payload],
  );
}

async function processRecord(client, record, auth) {
  if (
    !uuid(record.outboxId) ||
    !recordOrder.includes(record.recordType) ||
    !uuid(record.recordId) ||
    record.operation !== "upsert" ||
    !isObject(record.payload) ||
    record.payload.id !== record.recordId
  ) {
    throw new Error("invalid_record");
  }

  const hash = recordHash(record);
  const prior = await client.query(
    `SELECT payload_hash, result
     FROM sync_receipts
     WHERE device_id = $1 AND outbox_id = $2`,
    [auth.deviceId, record.outboxId],
  );
  if (prior.rowCount) {
    if (prior.rows[0].payload_hash !== hash) {
      throw new Error("idempotency_key_reused");
    }
    return prior.rows[0].result;
  }

  let payload = normalizedValues(record.recordType, record.payload);
  if (record.recordType in tableConfig && payload.shop_id != null) {
    if (payload.shop_id !== auth.shopId) throw new Error("shop_mismatch");
  }
  if (
    ["categories", "products", "customers", "sales"].includes(record.recordType)
  ) {
    payload.shop_id = auth.shopId;
  }
  if (["sales", "payments", "stock_movements"].includes(record.recordType)) {
    payload.user_id = await mapUserId(
      client,
      payload.user_id,
      auth.shopId,
      auth.userId,
    );
  }

  await assertRecordScope(client, record.recordType, payload, auth.shopId);
  const result =
    record.recordType === "products"
      ? await writeProduct(client, payload)
      : await upsertRecord(client, record.recordType, payload);
  if (result.conflict) {
    return {
      conflict: true,
      outboxId: record.outboxId,
      recordType: record.recordType,
      recordId: record.recordId,
      currentRevision: result.currentRevision,
      currentRecord: result.currentRecord,
    };
  }

  if (result.changed) {
    if (record.recordType === "products") {
      payload = { ...payload, revision: result.revision };
    }
    await saveChange(client, auth.shopId, record, payload);
  }

  const acknowledged = {
    outboxId: record.outboxId,
    recordType: record.recordType,
    recordId: record.recordId,
    ...(record.recordType === "products" ? { revision: result.revision } : {}),
  };
  await client.query(
    `INSERT INTO sync_receipts (
       device_id, outbox_id, record_type, record_id, payload_hash, result
     ) VALUES ($1, $2, $3, $4, $5, $6)`,
    [
      auth.deviceId,
      record.outboxId,
      record.recordType,
      record.recordId,
      hash,
      acknowledged,
    ],
  );
  return acknowledged;
}

export async function syncShop(pool, auth, requestBody) {
  if (!isObject(requestBody)) {
    return { status: 400, body: { error: "invalid_sync_request" } };
  }
  if (!uuid(requestBody?.deviceId)) {
    return { status: 400, body: { error: "invalid_device_id" } };
  }
  if (!Array.isArray(requestBody.records) || requestBody.records.length > 100) {
    return { status: 400, body: { error: "invalid_records" } };
  }
  const cursor = requestBody.cursor ?? "0";
  if (typeof cursor !== "string" || !/^\d+$/.test(cursor)) {
    return { status: 400, body: { error: "invalid_cursor" } };
  }

  const client = await pool.connect();
  try {
    await client.query("BEGIN");
    await client.query("SELECT pg_advisory_xact_lock(hashtext($1))", [
      auth.shopId,
    ]);

    const accepted = [];
    const conflicts = [];
    const errors = [];
    const indexedRecords = requestBody.records
      .map((record, index) => ({ record, index }))
      .sort(
        (first, second) =>
          recordOrder.indexOf(first.record?.recordType) -
          recordOrder.indexOf(second.record?.recordType),
      );

    for (const { record, index } of indexedRecords) {
      const savepoint = `sync_record_${index}`;
      await client.query(`SAVEPOINT ${savepoint}`);
      try {
        const result = await processRecord(client, record, {
          ...auth,
          deviceId: requestBody.deviceId,
        });
        if (result.conflict) conflicts.push(result);
        else accepted.push(result);
        await client.query(`RELEASE SAVEPOINT ${savepoint}`);
      } catch (error) {
        await client.query(`ROLLBACK TO SAVEPOINT ${savepoint}`);
        await client.query(`RELEASE SAVEPOINT ${savepoint}`);
        console.error("Rejected:", record?.recordType, error.message);
        errors.push({
          outboxId: record?.outboxId,
          recordType: record?.recordType,
          recordId: record?.recordId,
          error:
            error.message === "dependency_missing"
              ? "dependency_missing"
              : error.message === "idempotency_key_reused"
                ? "idempotency_key_reused"
                : "record_rejected",
        });
      }
    }

    const changes = await client.query(
      `SELECT cursor, record_type, record_id, payload
       FROM sync_changes
       WHERE shop_id = $1 AND cursor > $2
       ORDER BY cursor
       LIMIT 500`,
      [auth.shopId, cursor],
    );
    const users = await client.query(
      `SELECT id, shop_id, display_name, phone, active, created_at, updated_at
       FROM users
       WHERE shop_id = $1`,
      [auth.shopId],
    );
    const nextCursor =
      changes.rows.length > 0 ? String(changes.rows.at(-1).cursor) : cursor;

    await client.query("COMMIT");
    return {
      status: 200,
      body: {
        accepted,
        conflicts,
        errors,
        changes: changes.rows.map((row) => ({
          cursor: String(row.cursor),
          recordType: row.record_type,
          recordId: row.record_id,
          payload: row.payload,
        })),
        users: users.rows,
        nextCursor,
      },
    };
  } catch (error) {
    await client.query("ROLLBACK");
    throw error;
  } finally {
    client.release();
  }
}
