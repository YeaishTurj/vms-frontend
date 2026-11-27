import '../../core/config/api_config.dart';
import '../../models/maintenance_record.dart';
import 'api_client.dart';

class MaintenanceApiService {
  final ApiClient _client;

  MaintenanceApiService({ApiClient? client}) : _client = client ?? ApiClient();

  Future<List<MaintenanceRecord>> getMaintenanceList({
    int page = 0,
    int size = 50,
    String? sort,
    String? vehicleId,
    String? status,
    String? type,
    String? search,
  }) async {
    final uri = ApiConfig.maintenanceUri(
      page: page,
      size: size,
      sort: sort,
      vehicleId: vehicleId,
      status: status,
      type: type,
      search: search,
    );
    final json = await _client.get(uri);
    if (json is Map<String, dynamic> && json['content'] is List) {
      return (json['content'] as List)
          .map((e) => MaintenanceRecord.fromJson(e as Map<String, dynamic>))
          .toList();
    }
    return [];
  }

  Future<List<MaintenanceRecord>> getMaintenanceByVehicle(String vehicleId) async {
    final uri = ApiConfig.vehicleMaintenanceUri(vehicleId);
    final json = await _client.get(uri);
    if (json is List) {
      return json.map((e) => MaintenanceRecord.fromJson(e as Map<String, dynamic>)).toList();
    }
    return [];
  }

  Future<MaintenanceRecord> createMaintenance(MaintenanceRecord record) async {
    final uri = ApiConfig.maintenanceUri();
    final json = await _client.post(uri, body: record.toJson());
    return MaintenanceRecord.fromJson(json as Map<String, dynamic>);
  }

  Future<MaintenanceRecord> updateMaintenance(String id, MaintenanceRecord record) async {
    final uri = ApiConfig.maintenanceByIdUri(id);
    final json = await _client.put(uri, body: record.toJson());
    return MaintenanceRecord.fromJson(json as Map<String, dynamic>);
  }

  Future<void> deleteMaintenance(String id) async {
    final uri = ApiConfig.maintenanceByIdUri(id);
    await _client.delete(uri);
  }
}
