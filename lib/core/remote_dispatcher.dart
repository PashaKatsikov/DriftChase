import 'dart:convert';

import '../models/remote_verdict.dart';
import '../setup/app_config.dart';
import 'local_cache.dart';
import 'ua_disguise.dart';

// ============================================================
// REMOTE DISPATCHER — POST the attribution body, read the verdict
// ============================================================
// Sends the composed body to the remote endpoint. On an approved
// reply the destination URL + expiry are cached so the next launch
// (or a future network failure) can fall back to the last-known
// good link. Everything else → rejected verdict, which routes the
// user to the native drift game.
// ============================================================

class RemoteDispatcher {
  RemoteDispatcher(this._cache);

  final LocalCache _cache;

  Future<RemoteVerdict> query(Map<String, dynamic> body) async {
    final String endpoint = DriftEnv.remoteEndpoint;
    if (endpoint.isEmpty) {
      return RemoteVerdict.rejected('missing-endpoint');
    }

    try {
      final dynamic response = await driftHttp
          .post(
            Uri.parse(endpoint),
            headers: <String, String>{
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode != 200) {
        return RemoteVerdict.rejected('http-${response.statusCode}');
      }

      final Map<String, dynamic> raw =
          jsonDecode(response.body) as Map<String, dynamic>;
      final RemoteVerdict verdict = RemoteVerdict.fromJson(raw);

      if (verdict.approved && verdict.hasDestination) {
        await _cache.saveDestination(verdict.destination!);
        if (verdict.expiresAt != null) {
          await _cache.saveExpiry(verdict.expiresAt!);
        }
      }
      return verdict;
    } catch (e) {
      return RemoteVerdict.rejected(e.toString());
    }
  }

  Future<String?> cachedDestination() => _cache.readDestination();
}
