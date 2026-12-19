import 'dart:convert';
import 'dart:io';

import 'package:fitness_app/policy.dart';
import 'package:fitness_app/sha256.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Sha256', () {
    test('известные векторы FIPS 180-4', () {
      expect(Sha256.hex(''), 'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855');
      expect(Sha256.hex('abc'), 'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad');
      expect(
        Sha256.hex('abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq'),
        '248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1',
      );
    });
  });

  group('PolicyArtifact', () {
    late PolicyArtifact artifact;
    late Map<String, dynamic> fixtures;

    setUpAll(() {
      final raw = File('assets/policy.json').readAsStringSync();
      artifact = PolicyArtifact.parse(raw);
      fixtures = jsonDecode(File('test/fixtures/policy_fixtures.json').readAsStringSync())
          as Map<String, dynamic>;
    });

    test('артефакт проходит checksum и совпадает по схеме', () {
      expect(artifact.schema, 1);
      expect(artifact.featureSchemaVersion, 1);
      expect(artifact.version, greaterThanOrEqualTo(1));
      expect(artifact.checksum, fixtures['artifact_checksum']);
      expect(artifact.features, PolicyArtifact.expectedFeatures);
      expect(artifact.arms, PolicyArtifact.expectedArms);
      expect(artifact.alpha, greaterThan(0.0));
    });

    test('Dart-скоринг совпадает с Python на всех фикстурах', () {
      final cases = (fixtures['cases'] as List).cast<Map<String, dynamic>>();
      expect(cases.length, greaterThanOrEqualTo(50));
      for (final testCase in cases) {
        final context = PolicyContext.fromJson((testCase['context'] as Map).cast<String, dynamic>());
        final features = policyFeatures(context);
        expect(features.length, 14);

        final expectedFeatures =
            (testCase['features'] as List).map((value) => (value as num).toDouble()).toList();
        for (var index = 0; index < features.length; index++) {
          expect(
            (features[index] - expectedFeatures[index]).abs(),
            lessThan(1e-9),
            reason: 'признак $index',
          );
        }

        final allowed = (testCase['allowed_arms'] as List).cast<String>();
        final scores = artifact.scores(features);
        final expectedScores = (testCase['scores'] as Map).cast<String, dynamic>();
        for (final arm in artifact.arms) {
          expect(
            (scores[arm]! - (expectedScores[arm] as num).toDouble()).abs(),
            lessThan(1e-9),
            reason: 'arm $arm, контекст ${testCase['context']}',
          );
        }

        final chosen = artifact.choose(features, allowed);
        expect(chosen, testCase['chosen_arm']);
        expect(allowed, contains(chosen));
      }
    });

    test('tampered-файл не проходит проверку checksum', () {
      final raw = File('assets/policy.json').readAsStringSync();
      final tampered = raw.replaceFirst(
        '"version":${artifact.version}',
        '"version":${artifact.version + 1}',
      );
      expect(() => PolicyArtifact.parse(tampered), throwsFormatException);
    });

    test('пустой список allowed -> null', () {
      final x = List<double>.filled(14, 0.0)..[0] = 1.0;
      expect(artifact.choose(x, const []), isNull);
    });

    test('скоринг детерминирован', () {
      final context = policyFeatures(const PolicyContext(
        phase: 'luteal',
        cycleDay: 20,
        cycleLength: 28,
        pain: 3,
        mood: 6,
        energy: 4,
        stress: 2,
        sleep: 7.5,
        delayed: 0,
        sessionToday: false,
        daysSinceSession: 1,
        checkinPresent: true,
      ));
      final first = artifact.scores(context);
      final second = artifact.scores(policyFeatures(const PolicyContext(
        phase: 'luteal',
        cycleDay: 20,
        cycleLength: 28,
        pain: 3,
        mood: 6,
        energy: 4,
        stress: 2,
        sleep: 7.5,
        delayed: 0,
        sessionToday: false,
        daysSinceSession: 1,
        checkinPresent: true,
      )));
      expect(first, second);
    });
  });
}
