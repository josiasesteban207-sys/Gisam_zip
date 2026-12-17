from pathlib import Path
root=Path(r"C:\Users\User\Documents\gisi")
p=root/"mobile"/"lib"/"core"/"services"/"api_service.dart"
s=p.read_text(encoding="utf-8")
needle="  void _check(http.Response response) {"
addition="""  Future<List<Map<String, dynamic>>> getAdminUsers() async {
    final response = await http
        .get(
          Uri.parse('$baseUrl/admin/users'),
          headers: await _authorizedHeaders(),
        )
        .timeout(_requestTimeout);
    _check(response);
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    return (data['users'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList(growable: false);
  }

  Future<Map<String, dynamic>> updateAdminUserRole(
    String userId,
    String role,
  ) async {
    final response = await http
        .patch(
          Uri.parse('$baseUrl/admin/users/$userId/role'),
          headers: await _authorizedHeaders(),
          body: jsonEncode({'role': role}),
        )
        .timeout(_requestTimeout);
    _check(response);
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final user = data['user'];
    if (user is! Map<String, dynamic>) {
      throw const FormatException('La respuesta del cambio de rol no es válida.');
    }
    return user;
  }

"""
assert needle in s
p.write_text(s.replace(needle, addition+needle), encoding="utf-8")
print("Admin API client methods added.")
