import 'package:flutter/foundation.dart';

import '../models/pc_build.dart';
import '../models/service_request.dart';
import '../services/api_service.dart' show ApiException;
import '../services/service_center_api.dart';

/// Assembly requests of the signed-in customer.
class ServiceProvider extends ChangeNotifier {
  ServiceProvider({required this.api});

  final ServiceCenterApi api;

  List<ServiceRequest> _requests = [];
  bool _loaded = false;
  String? _error;

  bool get isAvailable => api.isConfigured;
  bool get isSignedIn => api.isSignedIn;
  bool get isLoaded => _loaded;
  String? get error => _error;
  List<ServiceRequest> get requests => List.unmodifiable(_requests);

  ServiceRequest? findById(String id) => _requests.where((r) => r.id == id).firstOrNull;

  /// The open request made from this saved build, if there is one.
  ServiceRequest? openRequestFor(String buildId) =>
      _requests.where((r) => r.buildId == buildId && !r.status.isClosed).firstOrNull;

  Future<void> init() async {
    if (!isAvailable) return;
    await api.restore();
    notifyListeners();
    if (isSignedIn) await refresh();
  }

  Future<void> signIn(String email, String password) async {
    await api.signIn(email, password);
    notifyListeners();
    await refresh();
  }

  Future<bool> signUp(String name, String email, String password) async {
    final signedIn = await api.signUp(name, email, password);
    notifyListeners();
    if (signedIn) await refresh();
    return signedIn;
  }

  Future<void> signOut() async {
    await api.signOut();
    _requests = [];
    _loaded = false;
    _error = null;
    notifyListeners();
  }

  /// Never throws: the last known list stays visible next to the error.
  Future<void> refresh() async {
    if (!isSignedIn) return;
    try {
      _requests = await api.fetchRequests();
      _loaded = true;
      _error = null;
    } on ApiException catch (e) {
      _error = e.message;
    } on FormatException {
      _error = 'The server returned an unexpected response.';
    }
    notifyListeners();
  }

  /// A null [deliveryAddress] means the customer collects the computer.
  Future<ServiceRequest> send(
    String id,
    PcBuild build, {
    required String phone,
    required String notes,
    String? deliveryAddress,
    String? deliveryTime,
  }) async {
    final request = await api.sendBuild(
      id: id,
      build: build,
      phone: phone,
      notes: notes,
      deliveryAddress: deliveryAddress,
      deliveryTime: deliveryTime,
    );
    _requests = [request, ..._requests.where((r) => r.id != request.id)];
    _loaded = true;
    notifyListeners();
    return request;
  }
}
