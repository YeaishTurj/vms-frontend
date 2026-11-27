import '../../core/config/api_config.dart';
import '../../models/dashboard_summary.dart';
import 'api_client.dart';

class DashboardApiService {
  final ApiClient _client;

  DashboardApiService({ApiClient? client}) : _client = client ?? ApiClient();

  Future<DashboardSummary> getSummary() async {
    final uri = ApiConfig.dashboardSummaryUri();
    final json = await _client.get(uri);
    if (json is Map<String, dynamic>) {
      return DashboardSummary.fromJson(json);
    }
    return const DashboardSummary();
  }
}
