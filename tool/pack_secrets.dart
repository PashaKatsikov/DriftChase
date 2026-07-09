// ignore_for_file: avoid_print

// ============================================================
// PACK SECRETS — offline byte-encoder for `packed_secrets.dart`
// ============================================================
// Mirrors `lib/hidden/byte_veil.dart` exactly. Run with:
//
//   dart run tool/pack_secrets.dart
//
// Then paste the printed arrays into `lib/setup/packed_secrets.dart`.
//
// This script is a working file — the plaintext fields at the bottom
// of `main()` MUST NEVER be committed with real values. When shipping,
// clear them out or keep this file gitignored.
// ============================================================

import 'dart:typed_data';

const List<String> seedTokens = <String>[
  'dR', 'ft', '_', 'Ch', '@', 's', 'e', '_', 'v1', '_', 'z9',
];
const int boxSize = 256;

String joinSeed() {
  final StringBuffer sb = StringBuffer();
  for (final String s in seedTokens) {
    sb.write(s);
  }
  return sb.toString();
}

int absorb(int acc, int byte) {
  int v = (acc + byte) & 0xFFFFFFFF;
  v = (v ^ (v << 11)) & 0xFFFFFFFF;
  v = (v + 0x9E3779B1) & 0xFFFFFFFF;
  v = (v ^ (v >> 7)) & 0xFFFFFFFF;
  v = (v * 0x27D4EB2D) & 0xFFFFFFFF;
  return v & 0xFFFFFFFF;
}

Uint8List deriveBox() {
  final Uint8List box = Uint8List(boxSize);
  for (int i = 0; i < boxSize; i++) {
    box[i] = i;
  }
  int acc = 0xA5A5A5A5;
  final String seed = joinSeed();
  for (final int c in seed.codeUnits) {
    acc = absorb(acc, c);
  }
  int j = 0;
  for (int i = 0; i < boxSize; i++) {
    acc = absorb(acc, box[i]);
    j = (j + box[i] + (acc & 0xFF)) & 0xFF;
    final int tmp = box[i];
    box[i] = box[j];
    box[j] = tmp;
  }
  return box;
}

final Uint8List box = deriveBox();
final int rot = joinSeed().codeUnits.fold<int>(0, (int a, int b) => (a + b) & 0xFF);

List<int> pack(String plain) {
  final List<int> data = plain.codeUnits;
  final List<int> out = List<int>.filled(data.length, 0);
  for (int i = 0; i < data.length; i++) {
    final int mask = box[(i + rot) & 0xFF] ^ ((i * 0x9E) & 0xFF);
    out[i] = (data[i] ^ mask) & 0xFF;
  }
  return out;
}

void emit(String label, String plain) {
  if (plain.isEmpty) {
    print('// $label — (empty, awaiting manager)');
    print('const <int>[];\n');
    return;
  }
  final List<int> packed = pack(plain);
  print('// $label  <= "$plain"');
  print('const <int>[${packed.join(', ')}],\n');
}

void main() {
  // Plaintext values — DO NOT commit real credentials.
  const String remoteEndpoint = 'https://driftchasse.com/config.php';
  const String gcdBase = 'https://gcdsdk.appsflyer.com/install_data/v4.0/';

  // Chrome version — freshly generated for this project, MUST differ
  // from every previous project (see `.cursor/rules/gray_user_agent.mdc`).
  const String chromeFrag = '149.0.7712.94';
  const String webkitFrag = '537.36';

  // Provided by the manager — cleared after encoding (never commit plaintext).
  const String attributionKey = '';
  const String messagingProject = '';

  print('=== Drift Chase pack_secrets ===\n');
  emit('remoteEndpoint', remoteEndpoint);
  emit('gcdBase', gcdBase);
  emit('chromeFrag', chromeFrag);
  emit('webkitFrag', webkitFrag);
  emit('attributionKey', attributionKey);
  emit('messagingProject', messagingProject);
}
