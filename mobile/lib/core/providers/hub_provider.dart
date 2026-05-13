import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/hub_api_client.dart';
import '../services/hub_discovery_service.dart';

/// B13: FutureProvider that discovers the hub URL via mDNS once per app session.
final hubBaseUrlProvider = FutureProvider<String>((ref) async {
  return HubDiscoveryService().discoverHubUrl();
});

/// B13: Derives a [HubApiClient] from the discovered base URL.
final hubApiClientProvider = FutureProvider<HubApiClient>((ref) async {
  final baseUrl = await ref.watch(hubBaseUrlProvider.future);
  return HubApiClient(baseUrl: baseUrl);
});
