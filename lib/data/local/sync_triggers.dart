const _syncTableFields = <String, List<String>>{
  'categories': [
    'id',
    'shop_id',
    'name',
    'created_at',
    'updated_at',
    'deleted_at',
  ],
  'products': [
    'id',
    'shop_id',
    'category_id',
    'name',
    'base_stock_unit',
    'reorder_threshold',
    'active',
    'created_at',
    'updated_at',
    'deleted_at',
    'base_revision',
  ],
  'product_units': [
    'id',
    'product_id',
    'label',
    'unit_type',
    'quantity_in_stock_units',
    'selling_price_santim',
    'unit_role',
    'is_default_for_sale',
    'is_default_for_purchase',
    'created_at',
    'updated_at',
  ],
  'stock_batches': [
    'id',
    'product_id',
    'received_at',
    'expiry_date',
    'received_quantity',
    'purchase_cost_santim_per_stock_unit',
    'created_at',
  ],
  'customers': [
    'id',
    'shop_id',
    'name',
    'phone',
    'created_at',
    'updated_at',
    'deleted_at',
  ],
  'sales': [
    'id',
    'shop_id',
    'sold_at',
    'user_id',
    'payment_method',
    'customer_id',
    'created_at',
  ],
  'sale_items': [
    'id',
    'sale_id',
    'product_id',
    'product_name_snapshot',
    'unit_label_snapshot',
    'quantity_in_base_units',
    'quantity_per_sale_unit_at_sale',
    'selling_price_santim_at_sale',
    'cost_price_santim_at_sale',
    'created_at',
  ],
  'stock_movements': [
    'id',
    'product_id',
    'batch_id',
    'movement_type',
    'quantity_delta',
    'occurred_at',
    'user_id',
    'related_sale_id',
    'related_sale_item_id',
    'note',
    'created_at',
  ],
  'payments': [
    'id',
    'customer_id',
    'amount_santim',
    'paid_at',
    'user_id',
    'payment_method',
    'note',
    'created_at',
  ],
};

String _triggerSql(String tableName, String operation) {
  final fields = _syncTableFields[tableName]!;
  final payload = fields
      .map((field) {
        final key = field == 'base_revision' ? 'base_revision' : field;
        final value = field == 'base_revision'
            ? 'NEW.server_revision'
            : 'NEW.$field';
        return "'$key', $value";
      })
      .join(', ');
  final triggerName = 'sync_${tableName}_$operation';

  return '''
CREATE TRIGGER IF NOT EXISTS $triggerName
AFTER $operation ON $tableName
WHEN NOT EXISTS (
  SELECT 1 FROM sync_state WHERE suppress_outbox = 1
)
BEGIN
  DELETE FROM sync_outbox
  WHERE record_type = '$tableName'
    AND record_id = NEW.id
    AND synced_at IS NULL;
  INSERT INTO sync_outbox (
    id, record_type, record_id, operation, payload, created_at
  ) VALUES (
    lower(hex(randomblob(4))) || '-' ||
    lower(hex(randomblob(2))) || '-4' ||
    substr(lower(hex(randomblob(2))), 2) || '-a' ||
    substr(lower(hex(randomblob(2))), 2) || '-' ||
    lower(hex(randomblob(6))),
    '$tableName',
    NEW.id,
    'upsert',
    json_object($payload),
    CAST(strftime('%s', 'now') AS INTEGER)
  );
END
''';
}

final syncTrackedTables = _syncTableFields.keys.toList(growable: false);

final syncTriggerStatements = [
  for (final tableName in _syncTableFields.keys)
    _triggerSql(tableName, 'INSERT'),
  for (final tableName in _syncTableFields.keys)
    _triggerSql(tableName, 'UPDATE'),
];
