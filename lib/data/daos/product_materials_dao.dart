import 'package:sqflite/sqflite.dart';
import 'package:inventory_management_system/data/database/database_helper.dart';
import 'package:inventory_management_system/data/daos/stock_batch_dao.dart';

class ProductMaterialsDao {
  /// Fetch all raw materials configured for a parent (self-manufactured) product
  static Future<List<Map<String, dynamic>>> getMaterials(
    int parentProductId, {
    DatabaseExecutor? db,
  }) async {
    final executor = db ?? await DatabaseHelper.instance.database;

    return executor.rawQuery(
      '''
      SELECT 
        pm.id,
        pm.uuid,
        pm.parent_product_id,
        pm.material_product_id,
        pm.quantity_per_unit,
        p.name AS material_name,
        p.unit AS material_unit,
        p.cost_price AS material_cost_price,
        p.sale_price AS material_sale_price,
        (SELECT ROUND(IFNULL(SUM(sb.remaining_qty), 0), 4) 
         FROM stock_batches sb 
         WHERE sb.product_id = p.id AND sb.is_deleted = 0) AS material_stock
      FROM product_materials pm
      JOIN products p ON p.id = pm.material_product_id
      WHERE pm.parent_product_id = ? 
        AND pm.is_deleted = 0
        AND p.is_deleted = 0
      ORDER BY p.name ASC
      ''',
      [parentProductId],
    );
  }

  /// Save / Replace the Bill of Materials (Recipe) for a self-manufactured product
  static Future<void> saveMaterials({
    required int businessId,
    required int parentProductId,
    required List<Map<String, dynamic>> materials,
    DatabaseExecutor? db,
  }) async {
    final executor = db ?? await DatabaseHelper.instance.database;
    final now = DateTime.now().toIso8601String();

    // 1. Soft-delete old materials
    await DatabaseHelper.instance.deleteSync(
      'product_materials',
      where: 'parent_product_id = ?',
      whereArgs: [parentProductId],
      executor: executor,
    );

    // 2. Insert new materials
    for (final mat in materials) {
      final materialProductId = mat['material_product_id'] as int?;
      final qtyPerUnit = (mat['quantity_per_unit'] as num?)?.toDouble() ?? 1.0;

      if (materialProductId == null || materialProductId <= 0 || qtyPerUnit <= 0) {
        continue;
      }

      await DatabaseHelper.instance.insertSync(
        'product_materials',
        {
          'business_id': businessId,
          'parent_product_id': parentProductId,
          'material_product_id': materialProductId,
          'quantity_per_unit': qtyPerUnit,
          'created_at': now,
          'updated_at': now,
        },
        executor: executor,
      );
    }
  }

  /// Automatically deduct raw materials when a self-manufactured product is sold
  static Future<void> deductMaterialsOnSale({
    required DatabaseExecutor db,
    required int parentProductId,
    required double saleBaseQty,
  }) async {
    if (saleBaseQty <= 0) return;

    final materials = await getMaterials(parentProductId, db: db);
    if (materials.isEmpty) return;

    final now = DateTime.now().toIso8601String();

    for (final mat in materials) {
      final materialProductId = mat['material_product_id'] as int;
      final qtyPerUnit = (mat['quantity_per_unit'] as num).toDouble();
      final double totalNeeded = saleBaseQty * qtyPerUnit;

      if (totalNeeded <= 0) continue;

      double remainingToDeduct = totalNeeded;

      // 1. Deduct from material product batches FIFO
      final batches = await db.query(
        'stock_batches',
        where: 'product_id = ? AND remaining_qty > 0 AND is_deleted = 0',
        whereArgs: [materialProductId],
        orderBy: 'received_at ASC',
      );

      for (final batch in batches) {
        if (remainingToDeduct <= 0) break;
        final bId = batch['id'] as int;
        final available = (batch['remaining_qty'] as num).toDouble();
        final deduct = available >= remainingToDeduct ? remainingToDeduct : available;

        await StockBatchDao.deductFromBatch(
          db: db,
          batchId: bId,
          quantityBaseUnit: deduct,
        );
        remainingToDeduct -= deduct;
      }

      // 2. Update products.stock cache for raw material
      await db.rawUpdate(
        '''
        UPDATE products 
        SET stock = (SELECT ROUND(IFNULL(SUM(remaining_qty), 0), 4) FROM stock_batches WHERE product_id = ? AND is_deleted = 0),
            is_synced = 0,
            updated_at = ?
        WHERE id = ?
        ''',
        [materialProductId, now, materialProductId],
      );
    }
  }

  /// Restore raw materials when a sale is reversed / deleted / edited
  static Future<void> restoreMaterialsOnSaleReversal({
    required DatabaseExecutor db,
    required int parentProductId,
    required double saleBaseQty,
  }) async {
    if (saleBaseQty <= 0) return;

    final materials = await getMaterials(parentProductId, db: db);
    if (materials.isEmpty) return;

    final now = DateTime.now().toIso8601String();

    for (final mat in materials) {
      final materialProductId = mat['material_product_id'] as int;
      final qtyPerUnit = (mat['quantity_per_unit'] as num).toDouble();
      final double totalToRestore = saleBaseQty * qtyPerUnit;

      if (totalToRestore <= 0) continue;

      double remainingToRestore = totalToRestore;

      // FIFO batch restoration
      while (remainingToRestore > 0) {
        final batch = await db.rawQuery(
          '''
          SELECT id, remaining_qty, received_qty
          FROM stock_batches
          WHERE product_id = ? AND remaining_qty < received_qty AND is_deleted = 0
          ORDER BY received_at DESC LIMIT 1
          ''',
          [materialProductId],
        );

        if (batch.isEmpty) break;

        final bId = batch.first['id'] as int;
        final rem = (batch.first['remaining_qty'] as num).toDouble();
        final rec = (batch.first['received_qty'] as num).toDouble();
        final space = rec - rem;

        final restore = space >= remainingToRestore ? remainingToRestore : space;

        await db.rawUpdate(
          'UPDATE stock_batches SET remaining_qty = ROUND(remaining_qty + ?, 4), is_synced = 0, updated_at = ? WHERE id = ?',
          [restore, now, bId],
        );

        remainingToRestore -= restore;
      }

      // Update cached products.stock
      await db.rawUpdate(
        '''
        UPDATE products 
        SET stock = (SELECT ROUND(IFNULL(SUM(remaining_qty), 0), 4) FROM stock_batches WHERE product_id = ? AND is_deleted = 0),
            is_synced = 0,
            updated_at = ?
        WHERE id = ?
        ''',
        [materialProductId, now, materialProductId],
      );
    }
  }

  /// Consumption summary for reports and product secret details
  static Future<List<Map<String, dynamic>>> getConsumptionSummaryForProduct(
    int parentProductId, {
    DatabaseExecutor? db,
  }) async {
    final executor = db ?? await DatabaseHelper.instance.database;

    return executor.rawQuery(
      '''
      SELECT 
        pm.id,
        pm.material_product_id,
        pm.quantity_per_unit,
        p.name AS material_name,
        p.unit AS material_unit,
        (SELECT ROUND(IFNULL(SUM(sb.remaining_qty), 0), 4) 
         FROM stock_batches sb 
         WHERE sb.product_id = p.id AND sb.is_deleted = 0) AS current_stock,
        (SELECT ROUND(IFNULL(SUM(CASE WHEN t.is_return = 1 THEN -ti.base_quantity ELSE ti.base_quantity END), 0), 4)
         FROM transaction_items ti
         JOIN transactions t ON t.id = ti.transaction_id
         WHERE ti.product_id = pm.parent_product_id 
           AND ti.is_deleted = 0 
           AND t.is_deleted = 0 
           AND t.type = 'sale') AS parent_total_sold,
        ROUND((SELECT ROUND(IFNULL(SUM(CASE WHEN t.is_return = 1 THEN -ti.base_quantity ELSE ti.base_quantity END), 0), 4)
               FROM transaction_items ti
               JOIN transactions t ON t.id = ti.transaction_id
               WHERE ti.product_id = pm.parent_product_id 
                 AND ti.is_deleted = 0 
                 AND t.is_deleted = 0 
                 AND t.type = 'sale') * pm.quantity_per_unit, 4) AS total_consumed
      FROM product_materials pm
      JOIN products p ON p.id = pm.material_product_id
      WHERE pm.parent_product_id = ?
        AND pm.is_deleted = 0
        AND p.is_deleted = 0
      ORDER BY p.name ASC
      ''',
      [parentProductId],
    );
  }

  /// Usage summary when this product is used as raw material in self-manufactured products
  static Future<List<Map<String, dynamic>>> getUsageSummaryForMaterial(
    int materialProductId, {
    DatabaseExecutor? db,
  }) async {
    final executor = db ?? await DatabaseHelper.instance.database;

    return executor.rawQuery(
      '''
      SELECT 
        pm.id,
        pm.parent_product_id,
        pm.quantity_per_unit,
        parent.name AS parent_product_name,
        parent.unit AS parent_product_unit,
        (SELECT ROUND(IFNULL(SUM(CASE WHEN t.is_return = 1 THEN -ti.base_quantity ELSE ti.base_quantity END), 0), 4)
         FROM transaction_items ti
         JOIN transactions t ON t.id = ti.transaction_id
         WHERE ti.product_id = pm.parent_product_id 
           AND ti.is_deleted = 0 
           AND t.is_deleted = 0 
           AND t.type = 'sale') AS parent_total_sold,
        ROUND((SELECT ROUND(IFNULL(SUM(CASE WHEN t.is_return = 1 THEN -ti.base_quantity ELSE ti.base_quantity END), 0), 4)
               FROM transaction_items ti
               JOIN transactions t ON t.id = ti.transaction_id
               WHERE ti.product_id = pm.parent_product_id 
                 AND ti.is_deleted = 0 
                 AND t.is_deleted = 0 
                 AND t.type = 'sale') * pm.quantity_per_unit, 4) AS consumed_qty
      FROM product_materials pm
      JOIN products parent ON parent.id = pm.parent_product_id
      WHERE pm.material_product_id = ?
        AND pm.is_deleted = 0
        AND parent.is_deleted = 0
      ORDER BY parent.name ASC
      ''',
      [materialProductId],
    );
  }
}
