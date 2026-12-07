import 'package:flutter_test/flutter_test.dart';
import 'package:nook/core/security/dek_manager.dart';
import 'package:nook/core/security/recovery_key_provider.dart';
import 'package:nook/core/security/secure_kv_store.dart';

/// Entropy whose first BIP-39 word is `once`.
///
/// `once` is a substring of the JSON key `nonce`, so a naive
/// `contains(shownWords.first)` leak check fails on this input. Using it here
/// keeps that regression locked in deterministically instead of leaving it to
/// chance (roughly 3 words of the 2048-word list collide with the envelope's
/// own JSON keys: `once`, `salt` and `text`).
final List<int> _entropyStartingWithOnce = <int>[
  0x9a,
  0x80,
  0x00,
  0x00,
  0x00,
  0x00,
  0x00,
  0x00,
  0x00,
  0x00,
  0x00,
  0x00,
  0x00,
  0x00,
  0x00,
  0x00,
  0x00,
  0x00,
  0x00,
  0x00,
  0x00,
  0x00,
  0x00,
  0x00,
  0x00,
  0x00,
  0x00,
  0x00,
  0x00,
  0x00,
  0x00,
  0x00,
];

/// Entropy that yields a completely different phrase.
final List<int> _otherEntropy = List<int>.filled(32, 7);

/// Matches [word] only when it appears as a standalone token, so words that
/// merely occur inside JSON keys (`once` in `nonce`, `salt` in `salt`, `text`
/// in `ciphertext`) are not reported as leaks.
Matcher containsStandaloneWord(String word) => predicate<String>(
      (value) => RegExp(
        '(?<![a-z])${RegExp.escape(word)}(?![a-z])',
      ).hasMatch(value),
      'contains the standalone word "$word"',
    );

void main() {
  test('Recovery key unwraps DEK alone; wrong words or missing key fail',
      () async {
    final store = InMemorySecureKeyValueStore();
    await store.write(DekManager.dbEncryptionKeyStorageKey, 'vault-dek-123');
    final dekManager = DekManager(
      store: store,
      iterations: 100,
      argon2Memory: 1024,
      argon2Iterations: 1,
    );

    final shownWords = generateRecoveryKey(entropy: _entropyStartingWithOnce);
    final otherWords = generateRecoveryKey(entropy: _otherEntropy);

    await dekManager.wrapDekWithPassword(
      'strong-vault-pass',
      recoveryWords: shownWords,
    );

    // Recovery key is NOT stored in plaintext anywhere in store.
    final phrase = shownWords.join(' ');
    for (final v in store.debugData.values) {
      expect(v, isNot(contains(phrase)));
      expect(v, isNot(contains('vault-dek-123')));
      // Four-letter words are skipped: they collide with the envelope's own
      // JSON keys and with random base64 runs, which would make the check
      // flaky without indicating an actual leak.
      for (final word in shownWords.where((w) => w.length >= 5)) {
        expect(
          v,
          isNot(containsStandaloneWord(word)),
          reason: 'recovery word "$word" leaked into stored value',
        );
      }
    }

    // The envelope carries a "nonce" key, which must not read as the word
    // "once" leaking out of the recovery key.
    expect(shownWords.first, 'once');
    expect(
      store.debugData.values.any((v) => v.contains('"nonce"')),
      isTrue,
    );
    expect(
      store.debugData.values
          .any((v) => containsStandaloneWord('once').matches(v, {})),
      isFalse,
    );

    // Shown words unwrap DEK; mismatched words fail.
    expect(
      await dekManager.unwrapDekWithRecoveryKey(shownWords),
      'vault-dek-123',
    );
    expect(
      await dekManager.unwrapDekWithRecoveryKey(otherWords),
      isNull,
    );
  });
}
