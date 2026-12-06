import 'package:inventory_management_system/data/database/database_helper.dart';
import 'package:inventory_management_system/core/utils/logger_service.dart';



class ProductDao {

  /// ==============================

  /// INSERT PRODUCT (SAFE)

  /// ==============================

  static Future<int> insertProduct({

    required int businessId,

    required String name,

    required String saleUnit, // default selling unit

    required double salePrice,

    required double costPrice,

    double retailPrice = 0.0,

    String? barcode,

    double wholesaleMinQty = 1.0,

    String? subUnit,

    double? conversionRate,

    bool isSubUnitEnabled = false,

    double openingStock = 0.0,

    bool isManufactured = false,

  }) async {

    final productId = await DatabaseHelper.instance.insertSync('products', {

      'business_id': businessId,

      'name': name,

      'unit': saleUnit, // 👈 ONLY column that exists

      'sale_price': salePrice,

      'cost_price': costPrice,

      'retail_price': retailPrice,

      'barcode': (barcode != null && barcode.trim().isNotEmpty) ? barcode.trim() : null,

      'wholesale_min_qty': wholesaleMinQty,

      'sub_unit': subUnit,

      'conversion_rate': conversionRate ?? 1.0,

      'is_sub_unit_enabled': isSubUnitEnabled ? 1 : 0,

      'is_manufactured': isManufactured ? 1 : 0,

      'stock': openingStock,

    });



    if (openingStock > 0) {

      final now = DateTime.now().toIso8601String();

      await DatabaseHelper.instance.insertSync('stock_batches', {

        'business_id': businessId,

        'product_id': productId,

        'supplier_id': null,

        'container_no': 'OPENING',

        'received_qty': openingStock,

        'remaining_qty': openingStock,

        'purchase_rate': costPrice,

        'received_at': now,

        'created_at': now,

        'source_transaction_id': 0,

        'investor_id': null,

      });

    }



    return productId;

  }



  static Future<bool> deleteProduct(int productId) async {

    final db = await DatabaseHelper.instance.database;

    

    // Check if product has any sales/purchases

    final txRes = await db.rawQuery(

      'SELECT COUNT(*) as count FROM transaction_items WHERE product_id = ? AND is_deleted = 0',

      [productId],

    );

    final txCount = (txRes.first['count'] as num).toInt();

    if (txCount > 0) return false;



    // Check if product has any stock batches

    final stockRes = await db.rawQuery(

      'SELECT COUNT(*) as count FROM stock_batches WHERE product_id = ? AND is_deleted = 0',

      [productId],

    );

    final stockCount = (stockRes.first['count'] as num).toInt();

    if (stockCount > 0) return false;



    await db.update(

      'products',

      {'is_deleted': 1},

      where: 'id = ?',

      whereArgs: [productId],

    );

    return true;

  }



  /// ==============================

  /// UPDATE PRODUCT (SAFE)

  /// ==============================

  static Future<void> updateProduct({

    required int productId,

    required String name,

    required String saleUnit,

    required double salePrice,

    required double costPrice,

    double retailPrice = 0.0,

    String? barcode,

    double wholesaleMinQty = 1.0,

    String? subUnit,

    double? conversionRate,

    bool isSubUnitEnabled = false,

    bool isManufactured = false,

    bool updateBatchRates = false,

  }) async {

    await DatabaseHelper.instance.updateSync(

      'products',

      {

        'name': name, 

        'unit': saleUnit, 

        'sale_price': salePrice, 

        'cost_price': costPrice,

        'retail_price': retailPrice,

        'barcode': (barcode != null && barcode.trim().isNotEmpty) ? barcode.trim() : null,

        'wholesale_min_qty': wholesaleMinQty,

        'sub_unit': subUnit,

        'conversion_rate': conversionRate ?? 1.0,

        'is_sub_unit_enabled': isSubUnitEnabled ? 1 : 0,

        'is_manufactured': isManufactured ? 1 : 0,

      },

      where: 'id = ?',

      whereArgs: [productId],

    );

    if (updateBatchRates && costPrice > 0) {
      final now = DateTime.now().toIso8601String();

      // Update remaining stock batches for this product so future sales use this buy price.
      // Crucial: Already created sales invoices and historical profits are NEVER touched or changed.
      await DatabaseHelper.instance.updateSync(
        'stock_batches',
        {
          'purchase_rate': costPrice,
          'updated_at': now,
        },
        where: 'product_id = ? AND remaining_qty > 0 AND is_deleted = 0',
        whereArgs: [productId],
      );
    }

  }



  /// ==============================

  /// GET ALL PRODUCTS

  /// ==============================

  static Future<List<Map<String, dynamic>>> getAll({

    required int businessId,

  }) async {

    final db = await DatabaseHelper.instance.database;



    return db.rawQuery(

      '''

      SELECT 

        p.*,

        (SELECT ROUND(IFNULL(SUM(sb.remaining_qty), 0), 4) 

         FROM stock_batches sb 

         WHERE sb.product_id = p.id AND sb.is_deleted = 0) AS stock,

        (SELECT ROUND(IFNULL(SUM(CASE WHEN t.is_return = 1 THEN -ti.base_quantity ELSE ti.base_quantity END), 0), 4)

         FROM transaction_items ti

         JOIN transactions t ON t.id = ti.transaction_id

         WHERE ti.product_id = p.id 

           AND ti.is_deleted = 0 

           AND t.is_deleted = 0 

           AND t.type = 'sale') AS total_sold,

        (SELECT ROUND(IFNULL(SUM(

            (CASE WHEN t.is_return = 1 THEN -ti.base_quantity ELSE ti.base_quantity END) * pm.quantity_per_unit

         ), 0), 4)

         FROM product_materials pm

         JOIN transaction_items ti ON ti.product_id = pm.parent_product_id AND ti.is_deleted = 0

         JOIN transactions t ON t.id = ti.transaction_id AND t.is_deleted = 0 AND t.type = 'sale'

         WHERE pm.material_product_id = p.id

           AND pm.is_deleted = 0) AS consumed_in_mfr,

        (SELECT GROUP_CONCAT(

            CAST(ROUND(

              (SELECT IFNULL(SUM(CASE WHEN t.is_return = 1 THEN -ti.base_quantity ELSE ti.base_quantity END), 0)

               FROM transaction_items ti

               JOIN transactions t ON t.id = ti.transaction_id

               WHERE ti.product_id = p.id AND ti.is_deleted = 0 AND t.is_deleted = 0 AND t.type = 'sale'

              ) * pm.quantity_per_unit, 2

            ) AS TEXT) || ' ' || IFNULL(m.unit, '') || ' ' || m.name,

            ', '

         )

         FROM product_materials pm

         JOIN products m ON m.id = pm.material_product_id

         WHERE pm.parent_product_id = p.id AND pm.is_deleted = 0 AND m.is_deleted = 0

        ) AS materials_consumed_text

      FROM products p

      WHERE p.business_id = ? 

        AND p.is_deleted = 0

      ORDER BY p.name

    ''',

      [businessId],

    );

  }



  /// ==============================

  /// PRODUCTS + STOCK (BATCH BASED)

  /// ==============================

  static Future<List<Map<String, dynamic>>> getProductsWithStock({

    required int businessId,

  }) async {

    final db = await DatabaseHelper.instance.database;



    return db.rawQuery(

      '''

      SELECT

        p.*,

        (SELECT ROUND(IFNULL(SUM(sb.remaining_qty), 0), 4) 

         FROM stock_batches sb 

         WHERE sb.product_id = p.id AND sb.is_deleted = 0) AS stock,

        (SELECT ROUND(IFNULL(SUM(CASE WHEN t.is_return = 1 THEN -ti.base_quantity ELSE ti.base_quantity END), 0), 4)

         FROM transaction_items ti

         JOIN transactions t ON t.id = ti.transaction_id

         WHERE ti.product_id = p.id 

           AND ti.is_deleted = 0 

           AND t.is_deleted = 0 

           AND t.type = 'sale') AS total_sold,

        (SELECT ROUND(IFNULL(SUM(

            (CASE WHEN t.is_return = 1 THEN -ti.base_quantity ELSE ti.base_quantity END) * pm.quantity_per_unit

         ), 0), 4)

         FROM product_materials pm

         JOIN transaction_items ti ON ti.product_id = pm.parent_product_id AND ti.is_deleted = 0

         JOIN transactions t ON t.id = ti.transaction_id AND t.is_deleted = 0 AND t.type = 'sale'

         WHERE pm.material_product_id = p.id

           AND pm.is_deleted = 0) AS consumed_in_mfr,

        (SELECT GROUP_CONCAT(

            CAST(ROUND(

              (SELECT IFNULL(SUM(CASE WHEN t.is_return = 1 THEN -ti.base_quantity ELSE ti.base_quantity END), 0)

               FROM transaction_items ti

               JOIN transactions t ON t.id = ti.transaction_id

               WHERE ti.product_id = p.id AND ti.is_deleted = 0 AND t.is_deleted = 0 AND t.type = 'sale'

              ) * pm.quantity_per_unit, 2

            ) AS TEXT) || ' ' || IFNULL(m.unit, '') || ' ' || m.name,

            ', '

         )

         FROM product_materials pm

         JOIN products m ON m.id = pm.material_product_id

         WHERE pm.parent_product_id = p.id AND pm.is_deleted = 0 AND m.is_deleted = 0

        ) AS materials_consumed_text

      FROM products p

      WHERE p.business_id = ?

        AND p.is_deleted = 0

      ORDER BY p.name

    ''',

      [businessId],

    );

  }



  /// ==============================

  /// GET CURRENT STOCK (BASE UNIT)

  /// ==============================

  static Future<double> getCurrentStockBaseUnit({

    required int productId,

  }) async {

    final db = await DatabaseHelper.instance.database;



    final res = await db.rawQuery(

      '''

      SELECT ROUND(IFNULL(SUM(remaining_qty), 0), 4) AS stock

      FROM stock_batches

      WHERE product_id = ? AND is_deleted = 0

    ''',

      [productId],

    );



    return (res.first['stock'] as num).toDouble();

  }



  /// =========================================================

  /// RECONCILE ALL PRODUCT STOCK & BATCHES FROM TRANSACTION LEDGER

  /// =========================================================

  static Future<void> reconcileAllProductStock({int? businessId, bool markUnsynced = false}) async {

    final db = await DatabaseHelper.instance.database;

    await db.transaction((txn) async {

      // 🛡️ SAFETY GUARD: Verify no completed transactions are missing line items (e.g. pending sync/download).
      // Ledger reconciliation when items are missing would calculate 0 sales and falsely inflate stock!
      // Only check businesses that have inventory products, scoped to the requested businessId if provided.
      final String bFilter = businessId != null
          ? 'AND (t.business_id = ? OR t.business_id IS NULL)'
          : 'AND t.business_id IN (SELECT DISTINCT business_id FROM products WHERE (is_deleted = 0 OR is_deleted IS NULL))';
      final List<dynamic> bArgs = businessId != null ? [businessId] : [];

      final orphanedTxRes = await txn.rawQuery('''
        SELECT COUNT(t.id) AS count
        FROM transactions t
        LEFT JOIN transaction_items ti ON ti.transaction_id = t.id AND (ti.is_deleted = 0 OR ti.is_deleted IS NULL)
        WHERE (t.is_deleted = 0 OR t.is_deleted IS NULL)
          AND (t.sale_status = 'COMPLETED' OR t.sale_status IS NULL)
          AND (t.type IN ('sale', 'purchase'))
          $bFilter
          AND ti.id IS NULL
      ''', bArgs);
      final orphanedCount = (orphanedTxRes.first['count'] as num?)?.toInt() ?? 0;
      if (orphanedCount > 0) {
        AppLogger.w(
          '🛡️ Stock reconciliation deferred: $orphanedCount transactions have no line items yet (sync in progress).',
        );
        return;
      }


      final whereClause = businessId != null ? 'WHERE (p.business_id = ? OR p.business_id IS NULL) AND (p.is_deleted = 0 OR p.is_deleted IS NULL)' : 'WHERE (p.is_deleted = 0 OR p.is_deleted IS NULL)';

      final args = businessId != null ? [businessId] : <dynamic>[];



      final products = await txn.rawQuery('''

        SELECT 

            p.id AS product_id,

            p.name AS product_name,

            COALESCE(p.stock, 0) AS current_stock,

            ROUND(

              COALESCE(SUM(CASE WHEN t.type = 'purchase' AND (t.is_return = 0 OR t.is_return IS NULL) THEN COALESCE(ti.base_quantity, ti.quantity, 0) ELSE 0 END), 0) -

              COALESCE(SUM(CASE WHEN t.type = 'purchase' AND t.is_return = 1 THEN COALESCE(ti.base_quantity, ti.quantity, 0) ELSE 0 END), 0) -

              COALESCE(SUM(CASE WHEN t.type = 'sale' AND (t.is_return = 0 OR t.is_return IS NULL) THEN COALESCE(ti.base_quantity, ti.quantity, 0) ELSE 0 END), 0) +

              COALESCE(SUM(CASE WHEN t.type = 'sale' AND t.is_return = 1 THEN COALESCE(ti.base_quantity, ti.quantity, 0) ELSE 0 END), 0) +

              COALESCE((SELECT SUM(sa.difference_qty) FROM stock_adjustments sa WHERE sa.product_id = p.id AND (sa.is_deleted = 0 OR sa.is_deleted IS NULL)), 0)

            , 4) AS true_stock

        FROM products p

        LEFT JOIN transaction_items ti ON ti.product_id = p.id AND (ti.is_deleted = 0 OR ti.is_deleted IS NULL)

        LEFT JOIN transactions t ON t.id = ti.transaction_id AND (t.is_deleted = 0 OR t.is_deleted IS NULL)

        $whereClause

        GROUP BY p.id, p.name, p.stock

      ''', args);



      final now = DateTime.now().toUtc().toIso8601String();

      final isSyncedVal = markUnsynced ? 0 : 1;



      for (final row in products) {

        final productId = row['product_id'] as int;

        final currentStock = (row['current_stock'] as num?)?.toDouble() ?? 0.0;

        final trueStock = (row['true_stock'] as num?)?.toDouble() ?? 0.0;



        // 1. Update product stock only if discrepancy exists

        if ((currentStock - trueStock).abs() > 0.0001) {

          await txn.rawUpdate('''

            UPDATE products 

            SET stock = ?, is_synced = ?, updated_at = ? 

            WHERE id = ?

          ''', [trueStock, isSyncedVal, now, productId]);

        }



        // 2. Reconcile batches based on true transaction ledger movements
        final batches = await txn.rawQuery('''
          SELECT 
            sb.id,
            sb.product_id,
            COALESCE(sb.received_qty, 0) AS received_qty,
            COALESCE(sb.remaining_qty, 0) AS remaining_qty,
            COALESCE(SUM(CASE WHEN t.type = 'sale' AND (t.is_return = 0 OR t.is_return IS NULL) THEN COALESCE(ti.base_quantity, ti.quantity, 0) ELSE 0 END), 0) AS sold_qty,
            COALESCE(SUM(CASE WHEN t.type = 'sale' AND t.is_return = 1 THEN COALESCE(ti.base_quantity, ti.quantity, 0) ELSE 0 END), 0) AS return_qty,
            COALESCE(SUM(CASE WHEN t.type = 'purchase' AND t.is_return = 1 THEN COALESCE(ti.base_quantity, ti.quantity, 0) ELSE 0 END), 0) AS pur_return_qty
          FROM stock_batches sb
          LEFT JOIN transaction_items ti ON ti.batch_id = sb.id AND (ti.is_deleted = 0 OR ti.is_deleted IS NULL)
          LEFT JOIN transactions t ON t.id = ti.transaction_id AND (t.is_deleted = 0 OR t.is_deleted IS NULL)
          WHERE sb.product_id = ? AND (sb.is_deleted = 0 OR sb.is_deleted IS NULL)
          GROUP BY sb.id, sb.product_id, sb.received_qty, sb.remaining_qty, sb.received_at
          ORDER BY sb.received_at ASC, sb.id ASC
        ''', [productId]);

        if (batches.isEmpty) continue;

        // Baseline remaining per batch from direct ledger tracking
        final Map<int, double> targetBatchQtys = {};
        for (final b in batches) {
          final batchId = b['id'] as int;
          final double receivedQty = (b['received_qty'] as num).toDouble();
          final double soldQty = (b['sold_qty'] as num).toDouble();
          final double returnQty = (b['return_qty'] as num).toDouble();
          final double purReturnQty = (b['pur_return_qty'] as num).toDouble();

          final double rem = (receivedQty - soldQty + returnQty - purReturnQty).clamp(0.0, double.infinity);
          targetBatchQtys[batchId] = rem;
        }

        // Deduct any unbatched sales in FIFO order across batches with available stock
        final unbatchedSalesRes = await txn.rawQuery('''
          SELECT COALESCE(SUM(COALESCE(ti.base_quantity, ti.quantity, 0)), 0) AS unbatched_sold
          FROM transaction_items ti
          JOIN transactions t ON t.id = ti.transaction_id
          WHERE ti.product_id = ? 
            AND ti.batch_id IS NULL
            AND t.type = 'sale'
            AND (t.is_return = 0 OR t.is_return IS NULL)
            AND (ti.is_deleted = 0 OR ti.is_deleted IS NULL)
            AND (t.is_deleted = 0 OR t.is_deleted IS NULL)
        ''', [productId]);
        double unbatchedSold = (unbatchedSalesRes.first['unbatched_sold'] as num?)?.toDouble() ?? 0.0;

        if (unbatchedSold > 0.0001) {
          for (final b in batches) {
            if (unbatchedSold <= 0.0001) break;
            final batchId = b['id'] as int;
            final currentTarget = targetBatchQtys[batchId] ?? 0.0;
            if (currentTarget <= 0.0001) continue;

            final deduct = unbatchedSold >= currentTarget ? currentTarget : unbatchedSold;
            targetBatchQtys[batchId] = currentTarget - deduct;
            unbatchedSold -= deduct;
          }
        }

        // Ensure sum of batches matches trueStock (accounting for adjustments/opening surplus)
        final double batchSum = targetBatchQtys.values.fold(0.0, (s, q) => s + q);
        final double residual = trueStock - batchSum;
        if (residual.abs() > 0.001 && batches.isNotEmpty) {
          // Adjust residual on the latest active batch
          final latestBatchId = batches.last['id'] as int;
          final updatedLatest = (targetBatchQtys[latestBatchId] ?? 0.0) + residual;
          targetBatchQtys[latestBatchId] = updatedLatest >= 0 ? updatedLatest : 0.0;
        }

        // Only update batches where remaining_qty actually differs
        for (final b in batches) {
          final batchId = b['id'] as int;
          final currentRemaining = (b['remaining_qty'] as num).toDouble();
          final targetQty = targetBatchQtys[batchId] ?? 0.0;

          if ((currentRemaining - targetQty).abs() > 0.0001) {
            await txn.rawUpdate('''
              UPDATE stock_batches 
              SET remaining_qty = ?, is_synced = ?, updated_at = ? 
              WHERE id = ?
            ''', [targetQty, isSyncedVal, now, batchId]);
          }
        }

      }

    });

  }

  /// ==============================

  /// GET BY BARCODE

  /// ==============================

  static Future<Map<String, dynamic>?> getByBarcode({

    required int businessId,

    required String barcode,

  }) async {

    final db = await DatabaseHelper.instance.database;

    final res = await db.rawQuery(

      '''

      SELECT p.*,

        (SELECT ROUND(IFNULL(SUM(sb.remaining_qty), 0), 4) 

         FROM stock_batches sb 

         WHERE sb.product_id = p.id AND sb.is_deleted = 0) AS stock

      FROM products p

      WHERE p.business_id = ? AND p.is_deleted = 0 AND p.barcode = ?

      LIMIT 1

      ''',

      [businessId, barcode.trim()],

    );

    if (res.isNotEmpty) return res.first;

    return null;

  }

}

