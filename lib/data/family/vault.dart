import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

/// Locks and unlocks what a family shares. The online service only ever holds
/// what [seal] returns.
abstract final class Vault {
  static final _aes = AesGcm.with256bits();
  static final _x25519 = X25519();
  static final _random = Random.secure();

  static Uint8List random(int length) =>
      Uint8List.fromList(List.generate(length, (_) => _random.nextInt(256)));

  /// [about] is not secret. Opening fails unless it is the same, so a locked
  /// record can't be passed off as another one.
  static Future<String> seal(
    List<int> key,
    Object? value, {
    required String about,
  }) => sealBytes(key, utf8.encode(jsonEncode(value)), about: about);

  static Future<String> sealBytes(
    List<int> key,
    List<int> value, {
    required String about,
  }) async {
    final box = await _aes.encrypt(
      value,
      secretKey: SecretKey(key),
      aad: utf8.encode(about),
    );
    return base64Encode(box.concatenation());
  }

  /// Throws when the key is wrong or the text was changed.
  static Future<Object?> open(
    List<int> key,
    String sealed, {
    required String about,
  }) async =>
      jsonDecode(utf8.decode(await openBytes(key, sealed, about: about)));

  static Future<List<int>> openBytes(
    List<int> key,
    String sealed, {
    required String about,
  }) async {
    final box = SecretBox.fromConcatenation(
      base64Decode(sealed),
      nonceLength: _aes.nonceLength,
      macLength: _aes.macAlgorithm.macLength,
    );
    return _aes.decrypt(
      box,
      secretKey: SecretKey(key),
      aad: utf8.encode(about),
    );
  }

  /// Makes a separate key for each [use] of one secret.
  static Future<Uint8List> derive(
    List<int> secret,
    String use, {
    int length = 32,
  }) async {
    final key = await Hkdf(hmac: Hmac.sha256(), outputLength: length).deriveKey(
      secretKey: SecretKey(secret),
      nonce: utf8.encode('budget-tracker'),
      info: utf8.encode(use),
    );
    return Uint8List.fromList(await key.extractBytes());
  }

  /// A new one-time key pair: the private part, and the part to send.
  static Future<({List<int> private, List<int> public})> pair() async {
    final pair = await _x25519.newKeyPair();
    return (
      private: await pair.extractPrivateKeyBytes(),
      public: (await pair.extractPublicKey()).bytes,
    );
  }

  /// The same key on both phones, from one's private and the other's public
  /// part, mixed with the invite's [secret].
  static Future<Uint8List> agree(
    List<int> private,
    List<int> public,
    List<int> secret,
  ) async {
    final shared = await _x25519.sharedSecretKey(
      keyPair: await _x25519.newKeyPairFromSeed(private),
      remotePublicKey: SimplePublicKey(public, type: KeyPairType.x25519),
    );
    return derive([...await shared.extractBytes(), ...secret], 'join');
  }

  /// Four digits that both phones show, so people can compare them.
  static Future<String> number(List<int> public, List<int> secret) async {
    final bytes = await derive([...public, ...secret], 'number', length: 4);
    final value = ByteData.sublistView(bytes).getUint32(0) % 10000;
    return value.toString().padLeft(4, '0');
  }

  static String hex(List<int> bytes) =>
      [for (final b in bytes) b.toRadixString(16).padLeft(2, '0')].join();
}

enum CodeType { invite, recovery, backup }

/// A secret written as seven groups of four letters and digits. The last byte
/// catches typing mistakes, and the wrong type of code.
abstract final class Code {
  // No I, L, O or U: they are easy to misread.
  static const _letters = '0123456789ABCDEFGHJKMNPQRSTVWXYZ';

  static Future<int> _check(CodeType type, List<int> secret) async =>
      (await Vault.derive(secret, 'check ${type.name}', length: 1)).single;

  static Future<String> write(CodeType type, List<int> secret) async {
    var bits = BigInt.zero;
    for (final b in [...secret, await _check(type, secret)]) {
      bits = (bits << 8) | BigInt.from(b);
    }
    bits <<= 4; // 136 bits fill 28 letters of 5 bits, with 4 to spare.
    final text = StringBuffer();
    for (var i = 27; i >= 0; i--) {
      text.write(_letters[((bits >> (5 * i)) & BigInt.from(31)).toInt()]);
      if (i > 0 && i % 4 == 0) text.write('-');
    }
    return '$text';
  }

  /// Finds the code in [text], which may be a whole message. Null when there
  /// is none.
  static Future<Uint8List?> read(CodeType type, String text) async {
    final tidy = text.toUpperCase();
    final found = RegExp(
      r'(?<![0-9A-Z])(?:[0-9A-Z]{4}[\s-]*){6}[0-9A-Z]{4}(?![0-9A-Z])',
    ).allMatches(tidy);
    for (final match in found) {
      final letters = match[0]!
          .replaceAll(RegExp(r'[\s-]'), '')
          .replaceAll('O', '0')
          .replaceAll(RegExp('[IL]'), '1');
      var bits = BigInt.zero;
      var ok = true;
      for (final letter in letters.split('')) {
        final value = _letters.indexOf(letter);
        ok = ok && value >= 0;
        bits = (bits << 5) | BigInt.from(max(value, 0));
      }
      if (!ok || bits & BigInt.from(15) != BigInt.zero) continue;
      bits >>= 4;
      final bytes = Uint8List(17);
      for (var i = 16; i >= 0; i--) {
        bytes[i] = (bits & BigInt.from(255)).toInt();
        bits >>= 8;
      }
      final secret = bytes.sublist(0, 16);
      if (await _check(type, secret) == bytes.last) return secret;
    }
    return null;
  }
}
