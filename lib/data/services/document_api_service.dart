import '../../core/config/api_config.dart';
import '../../models/vehicle_document.dart';
import 'api_client.dart';

class DocumentApiService {
  final ApiClient _client;

  DocumentApiService({ApiClient? client}) : _client = client ?? ApiClient();

  Future<List<VehicleDocument>> getDocumentsByVehicle(String vehicleId) async {
    final uri = ApiConfig.documentsUri(vehicleId: vehicleId);
    final json = await _client.get(uri);
    if (json is List) {
      return json.map((e) => VehicleDocument.fromJson(e as Map<String, dynamic>)).toList();
    }
    return [];
  }

  Future<List<VehicleDocument>> getAllDocuments() async {
    final uri = ApiConfig.documentsUri();
    final json = await _client.get(uri);
    if (json is List) {
      return json.map((e) => VehicleDocument.fromJson(e as Map<String, dynamic>)).toList();
    }
    return [];
  }

  Future<List<VehicleDocument>> getExpiringDocuments({int days = 30}) async {
    final uri = ApiConfig.documentsUri(expiringOnly: true, days: days);
    final json = await _client.get(uri);
    if (json is List) {
      return json.map((e) => VehicleDocument.fromJson(e as Map<String, dynamic>)).toList();
    }
    return [];
  }

  Future<VehicleDocument> createDocument(String vehicleId, VehicleDocument document) async {
    final uri = ApiConfig.documentsUri(vehicleId: vehicleId);
    final json = await _client.post(uri, body: document.toJson());
    return VehicleDocument.fromJson(json as Map<String, dynamic>);
  }

  Future<void> deleteDocument(String id) async {
    final uri = ApiConfig.documentByIdUri(id);
    await _client.delete(uri);
  }
}
