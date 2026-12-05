/// Central API configuration for the VMS Frontend.
/// Supports configurable base URL for local development and production.
class ApiConfig {
  ApiConfig._();

  /// Raw backend REST API Base URL.
  /// Overridable at compile time using: --dart-define=API_BASE_URL=http://your-host:port
  static const String _rawBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://localhost:8081',
  );

  /// Backend REST API Base URL with trailing slash stripped to prevent double-slash routing issues.
  static String get baseUrl => _rawBaseUrl.endsWith('/')
      ? _rawBaseUrl.substring(0, _rawBaseUrl.length - 1)
      : _rawBaseUrl;

  /// Default timeout for HTTP requests.
  static const Duration timeout = Duration(seconds: 90);

  /// Whether the current configured API base URL enforces HTTPS.
  static bool get isHttps => baseUrl.toLowerCase().startsWith('https://');

  /// Whether the target base URL points to a local development loopback host.
  static bool get isLocalhost {
    try {
      final uri = Uri.parse(baseUrl);
      return uri.host == 'localhost' ||
          uri.host == '127.0.0.1' ||
          uri.host == '0.0.0.0';
    } catch (_) {
      return false;
    }
  }

  /// Whether the configuration is secure for the current environment.
  static bool get isSecureForEnvironment => isLocalhost || isHttps;

  /// Base paths
  static const String vehiclesPath = '/vehicles';
  static const String driversPath = '/drivers';
  static const String documentsPath = '/documents';
  static const String maintenancePath = '/maintenance';
  static const String dashboardPath = '/dashboard';

  /// Authentication endpoints
  static const String loginPath = '/auth/login';
  static const String mePath = '/auth/me';

  static Uri loginUri() => Uri.parse('$baseUrl$loginPath');
  static Uri meUri() => Uri.parse('$baseUrl$mePath');

  /// Vehicles URI with server-side pagination, search, and multi-criteria filtering
  static Uri vehiclesUri({
    int page = 0,
    int size = 10,
    String? sort,
    String? search,
    String? type,
    String? status,
    int? driverId,
  }) {
    final queryParams = <String, String>{
      'page': page.toString(),
      'size': size.toString(),
    };
    if (sort != null && sort.isNotEmpty) queryParams['sort'] = sort;
    if (search != null && search.trim().isNotEmpty) queryParams['search'] = search.trim();
    if (type != null && type.isNotEmpty && type != 'All') queryParams['type'] = type;
    if (status != null && status.isNotEmpty && status != 'All') queryParams['status'] = status;
    if (driverId != null) queryParams['driverId'] = driverId.toString();

    return Uri.parse('$baseUrl$vehiclesPath').replace(queryParameters: queryParams);
  }

  static Uri vehicleByIdUri(dynamic id) => Uri.parse('$baseUrl$vehiclesPath/$id');

  static Uri assignDriverUri(dynamic vehicleId, dynamic driverId) =>
      Uri.parse('$baseUrl$vehiclesPath/$vehicleId/assign-driver/$driverId');

  static Uri unassignDriverUri(dynamic vehicleId) =>
      Uri.parse('$baseUrl$vehiclesPath/$vehicleId/unassign-driver');

  /// Drivers URIs
  static Uri driversUri({
    int page = 0,
    int size = 10,
    String? sort,
    String? search,
    String? status,
  }) {
    final queryParams = <String, String>{
      'page': page.toString(),
      'size': size.toString(),
    };
    if (sort != null && sort.isNotEmpty) queryParams['sort'] = sort;
    if (search != null && search.trim().isNotEmpty) queryParams['search'] = search.trim();
    if (status != null && status.isNotEmpty && status != 'All') queryParams['status'] = status;

    return Uri.parse('$baseUrl$driversPath').replace(queryParameters: queryParams);
  }

  static Uri allDriversUri() => Uri.parse('$baseUrl$driversPath/all');
  static Uri driverByIdUri(dynamic id) => Uri.parse('$baseUrl$driversPath/$id');

  /// Documents URIs
  static Uri documentsUri({dynamic vehicleId, bool expiringOnly = false, int days = 30}) {
    if (vehicleId != null) {
      return Uri.parse('$baseUrl$vehiclesPath/$vehicleId/documents');
    }
    if (expiringOnly) {
      return Uri.parse('$baseUrl$documentsPath/expiring').replace(queryParameters: {'days': days.toString()});
    }
    return Uri.parse('$baseUrl$documentsPath');
  }

  static Uri documentUploadUri(dynamic vehicleId) =>
      Uri.parse('$baseUrl$vehiclesPath/$vehicleId/documents/upload');

  static Uri documentFileUri(dynamic id) =>
      Uri.parse('$baseUrl$documentsPath/$id/file');

  static Uri documentByIdUri(dynamic id) => Uri.parse('$baseUrl$documentsPath/$id');

  /// Maintenance URIs
  static Uri maintenanceUri({
    int page = 0,
    int size = 10,
    String? sort,
    dynamic vehicleId,
    String? status,
    String? type,
    String? search,
  }) {
    final queryParams = <String, String>{
      'page': page.toString(),
      'size': size.toString(),
    };
    if (sort != null && sort.isNotEmpty) queryParams['sort'] = sort;
    if (vehicleId != null) queryParams['vehicleId'] = vehicleId.toString();
    if (status != null && status.isNotEmpty && status != 'All') queryParams['status'] = status;
    if (type != null && type.isNotEmpty && type != 'All') queryParams['type'] = type;
    if (search != null && search.trim().isNotEmpty) queryParams['search'] = search.trim();

    return Uri.parse('$baseUrl$maintenancePath').replace(queryParameters: queryParams);
  }

  static Uri vehicleMaintenanceUri(dynamic vehicleId) =>
      Uri.parse('$baseUrl$vehiclesPath/$vehicleId/maintenance');

  static Uri maintenanceByIdUri(dynamic id) => Uri.parse('$baseUrl$maintenancePath/$id');

  /// Dashboard summary URI
  static Uri dashboardSummaryUri() => Uri.parse('$baseUrl$dashboardPath/summary');
}
