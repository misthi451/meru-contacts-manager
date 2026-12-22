import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/contact_model.dart';

/// dummyjson.com/users API client (pagination + search + detail + CRUD echo).
class RemoteApi {
  final http.Client _client;
  static const _base = 'https://dummyjson.com';
  RemoteApi([http.Client? client]) : _client = client ?? http.Client();

  Future<List<ContactModel>> fetchUsers({int limit = 30, int skip = 0, String query = ''}) async {
    final uri = query.isEmpty
        ? Uri.parse('$_base/users?limit=$limit&skip=$skip')
        : Uri.parse('$_base/users/search?q=${Uri.encodeQueryComponent(query)}&limit=$limit&skip=$skip');
    final res = await _client.get(uri);
    if (res.statusCode != 200) throw Exception('API ${res.statusCode}');
    final users = (jsonDecode(res.body)['users'] as List).cast<Map<String, dynamic>>();
    return users.map(ContactModel.fromRemoteJson).toList();
  }

  Future<ContactModel> fetchUser(int id) async {
    final res = await _client.get(Uri.parse('$_base/users/$id'));
    if (res.statusCode != 200) throw Exception('API ${res.statusCode}');
    return ContactModel.fromRemoteJson(jsonDecode(res.body));
  }

  // dummyjson write endpoints simulate persistence (echo response).
  Future<void> createUser(ContactModel c) async =>
      _ensureOk(await _client.post(Uri.parse('$_base/users/add'),
          headers: {'Content-Type': 'application/json'}, body: jsonEncode(c.toRemoteJson())));
  Future<void> updateUser(ContactModel c) async =>
      _ensureOk(await _client.put(Uri.parse('$_base/users/${c.remoteId}'),
          headers: {'Content-Type': 'application/json'}, body: jsonEncode(c.toRemoteJson())));
  Future<void> deleteUser(int remoteId) async =>
      _ensureOk(await _client.delete(Uri.parse('$_base/users/$remoteId')));

  void _ensureOk(http.Response r) {
    if (r.statusCode < 200 || r.statusCode >= 300) throw Exception('API ${r.statusCode}');
  }
}
