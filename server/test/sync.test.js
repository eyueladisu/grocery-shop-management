import assert from 'node:assert/strict';
import { test } from 'node:test';
import { syncShop } from '../src/sync.js';

const shopId = '5eecf74a-69d1-49a5-82a8-574f2a2de366';
const deviceId = '1ec5a44b-c8c7-45f5-9cad-a23d6eadbc05';
const userId = 'd104b13c-10b3-4c50-8f04-233c7e7ae155';

function fakePool({ products = [] } = {}) {
  const receipts = new Map();
  const categories = new Map();
  const productRows = new Map(products.map((product) => [product.id, product]));
  const changes = [];
  let categoryInsertCount = 0;
  let cursor = 0;

  const client = {
    async query(sql, values = []) {
      const statement = sql.trim().replace(/\s+/g, ' ');
      if (/^(BEGIN|COMMIT|ROLLBACK|SAVEPOINT|RELEASE|ROLLBACK TO)/.test(statement)) {
        return { rows: [], rowCount: 0 };
      }
      if (statement.startsWith('SELECT pg_advisory_xact_lock')) {
        return { rows: [], rowCount: 0 };
      }
      if (statement.startsWith('SELECT payload_hash, result FROM sync_receipts')) {
        const receipt = receipts.get(`${values[0]}:${values[1]}`);
        return { rows: receipt ? [receipt] : [], rowCount: receipt ? 1 : 0 };
      }
      if (statement.startsWith('INSERT INTO categories')) {
        categoryInsertCount++;
        categories.set(values[0], values);
        return { rows: [{ id: values[0] }], rowCount: 1 };
      }
      if (statement.startsWith('INSERT INTO sync_changes')) {
        changes.push({
          cursor: ++cursor,
          record_type: values[1],
          record_id: values[2],
          payload: values[3],
        });
        return { rows: [], rowCount: 1 };
      }
      if (statement.startsWith('INSERT INTO sync_receipts')) {
        receipts.set(`${values[0]}:${values[1]}`, {
          payload_hash: values[4],
          result: values[5],
        });
        return { rows: [], rowCount: 1 };
      }
      if (statement.startsWith('SELECT cursor, record_type, record_id, payload FROM sync_changes')) {
        const selected = changes
          .filter((change) => change.cursor > Number(values[1]))
          .slice(0, 500);
        return { rows: selected, rowCount: selected.length };
      }
      if (statement.startsWith('SELECT id, shop_id, display_name, phone, active, created_at, updated_at FROM users')) {
        return { rows: [], rowCount: 0 };
      }
      if (statement.startsWith('SELECT revision FROM products')) {
        const product = productRows.get(values[0]);
        return {
          rows: product ? [{ revision: product.revision }] : [],
          rowCount: product ? 1 : 0,
        };
      }
      if (
        statement.startsWith(
          'SELECT id, shop_id, category_id, name, base_stock_unit, reorder_threshold, active, revision, created_at, updated_at, deleted_at FROM products',
        )
      ) {
        const product = productRows.get(values[0]);
        return { rows: product ? [product] : [], rowCount: product ? 1 : 0 };
      }
      assert.fail(`Unexpected query: ${statement}`);
    },
    release() {},
  };

  return {
    pool: { async connect() { return client; } },
    categoryInsertCount: () => categoryInsertCount,
  };
}

test('retrying the same outbox record returns its receipt without another insert', async () => {
  const fake = fakePool();
  const record = {
    outboxId: '4c568367-74fb-4dd0-a732-2321798e0c73',
    recordType: 'categories',
    recordId: '69e911c9-1edf-4175-a023-a6311a387de5',
    operation: 'upsert',
    payload: {
      id: '69e911c9-1edf-4175-a023-a6311a387de5',
      shop_id: shopId,
      name: 'Snacks',
      created_at: '2026-10-01T10:00:00.000Z',
      updated_at: '2026-10-01T10:00:00.000Z',
      deleted_at: null,
    },
  };
  const body = { deviceId, cursor: '0', records: [record] };
  const auth = { shopId, userId };

  const first = await syncShop(fake.pool, auth, body);
  const retry = await syncShop(fake.pool, auth, body);

  assert.equal(first.status, 200);
  assert.equal(first.body.accepted.length, 1);
  assert.equal(retry.body.accepted.length, 1);
  assert.equal(fake.categoryInsertCount(), 1);
});

test('a stale product edit is returned as a conflict without overwriting it', async () => {
  const productId = '69e911c9-1edf-4175-a023-a6311a387de5';
  const fake = fakePool({
    products: [
      {
        id: productId,
        shop_id: shopId,
        category_id: null,
        name: 'Server product',
        base_stock_unit: 'piece',
        reorder_threshold: 3,
        active: true,
        revision: 2,
        created_at: new Date('2026-10-01T10:00:00.000Z'),
        updated_at: new Date('2026-10-02T10:00:00.000Z'),
        deleted_at: null,
      },
    ],
  });
  const result = await syncShop(
    fake.pool,
    { shopId, userId },
    {
      deviceId,
      cursor: '0',
      records: [
        {
          outboxId: '4c568367-74fb-4dd0-a732-2321798e0c73',
          recordType: 'products',
          recordId: productId,
          operation: 'upsert',
          payload: {
            id: productId,
            shop_id: shopId,
            category_id: null,
            name: 'Offline product edit',
            base_stock_unit: 'piece',
            reorder_threshold: 3,
            active: true,
            base_revision: 1,
            created_at: '2026-10-01T10:00:00.000Z',
            updated_at: '2026-10-03T10:00:00.000Z',
            deleted_at: null,
          },
        },
      ],
    },
  );

  assert.equal(result.body.conflicts.length, 1);
  assert.equal(result.body.conflicts[0].currentRevision, 2);
  assert.equal(result.body.conflicts[0].currentRecord.name, 'Server product');
  assert.equal(fake.categoryInsertCount(), 0);
});
