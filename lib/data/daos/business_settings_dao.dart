import 'package:inventory_management_system/data/database/database_helper.dart';

class BusinessSettingsDao {
  static Future<Map<String, dynamic>?> getSettings(int businessId) async {
    final db = await DatabaseHelper.instance.database;
    final res = await db.query(
      'business_settings',
      where: 'business_id = ? AND is_deleted = 0',
      whereArgs: [businessId],
      limit: 1,
    );
    if (res.isNotEmpty) return res.first;
    return null;
  }

  static Future<void> saveSettings(int businessId, Map<String, dynamic> settings) async {
    final existing = await getSettings(businessId);
    
    final map = Map<String, dynamic>.from(settings);
    map['business_id'] = businessId;

    if (existing == null) {
      await DatabaseHelper.instance.insertSync('business_settings', map);
    } else {
      await DatabaseHelper.instance.updateSync(
        'business_settings',
        map,
        where: 'id = ?',
        whereArgs: [existing['id']],
      );
    }
  }

  static Future<List<Map<String, dynamic>>> getFeatures(int businessId) async {
    final db = await DatabaseHelper.instance.database;
    return db.query(
      'business_features',
      where: 'business_id = ? AND is_deleted = 0',
      whereArgs: [businessId],
    );
  }

  static Future<void> toggleFeature(int businessId, String featureName, bool enabled) async {
    final db = await DatabaseHelper.instance.database;
    final res = await db.query(
      'business_features',
      where: 'business_id = ? AND feature_name = ? AND is_deleted = 0',
      whereArgs: [businessId, featureName],
      limit: 1,
    );

    if (res.isEmpty) {
      await DatabaseHelper.instance.insertSync('business_features', {
        'business_id': businessId,
        'feature_name': featureName,
        'enabled': enabled ? 1 : 0,
      });
    } else {
      await DatabaseHelper.instance.updateSync(
        'business_features',
        {'enabled': enabled ? 1 : 0},
        where: 'id = ?',
        whereArgs: [res.first['id']],
      );
    }
  }
}
