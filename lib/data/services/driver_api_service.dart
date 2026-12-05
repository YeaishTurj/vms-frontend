import '../../core/config/api_config.dart';
import '../../models/driver.dart';
import 'api_client.dart';

class DriverApiService {
  final ApiClient _client;

  DriverApiService({ApiClient? client}) : _client = client ?? ApiClient();

  Future<List<Driver>> getDrivers({
    int page = 0,
    int size = 100,
    String? sort,
    String? search,
    String? status,
  }) async {
    final uri = ApiConfig.driversUri(
      page: page,
      size: size,
      sort: sort,
      search: search,
      status: status,
    );
    final json = await _client.get(uri);
    if (json is Map<String, dynamic> && json['content'] is List) {
      return (json['content'] as List)
          .map((e) => Driver.fromJson(e as Map<String, dynamic>))
          .toList();
    }
    return [];
  }

  Future<List<Driver>> getAllDrivers() async {
    final uri = ApiConfig.allDriversUri();
    final json = await _client.get(uri);
    if (json is List) {
      return json.map((e) => Driver.fromJson(e as Map<String, dynamic>)).toList();
    }
    return [];
  }

  Future<Driver> getDriverById(String id) async {
    final uri = ApiConfig.driverByIdUri(id);
    final json = await _client.get(uri);
    return Driver.fromJson(json as Map<String, dynamic>);
  }

  Future<Driver> createDriver(Driver driver) async {
    final uri = ApiConfig.driversUri();
    final json = await _client.post(uri, body: driver.toJson());
    return Driver.fromJson(json as Map<String, dynamic>);
  }

  Future<Driver> updateDriver(String id, Driver driver) async {
    final uri = ApiConfig.driverByIdUri(id);
    final json = await _client.put(uri, body: driver.toJson());
    return Driver.fromJson(json as Map<String, dynamic>);
  }

  Future<void> deleteDriver(String id) async {
    final uri = ApiConfig.driverByIdUri(id);
    await _client.delete(uri);
  }
}
