import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:chkobba_tn/features/reactions/data/reaction_service.dart';
import 'package:chkobba_tn/features/reactions/domain/reaction_models.dart';

void main() {
  group('King MP4 & Queen WebP Mascot Reaction Catalog & Rate-Limit Service', () {
    test(
        'all 3 King MP4 reaction videos exist with valid ISO BMFF ftyp headers and 16:9 metadata',
        () {
      expect(
        ReactionCatalog.kingVideoAssetPaths.length,
        ReactionCatalog.expectedKingVideoAssets,
      );
      expect(
        ReactionCatalog.definitionsFor(MascotCharacter.king)
            .map((d) => d.id)
            .toList(),
        equals([ReactionId.laughing, ReactionId.crying, ReactionId.angry]),
      );

      for (final def in ReactionCatalog.definitionsFor(MascotCharacter.king)) {
        final asset = def.assetFor(MascotCharacter.king);
        expect(asset.isVideo, isTrue);
        expect(asset.aspectRatio, closeTo(16 / 9, 1e-4));
        expect(asset.durationMs, greaterThan(9000));

        final file = File(asset.assetPath);
        expect(file.existsSync(), isTrue,
            reason: 'Missing King video asset: ${asset.assetPath}');
        final bytes = file.readAsBytesSync();
        expect(bytes.length, greaterThan(1024 * 1024),
            reason: 'King video unexpectedly small: ${asset.assetPath}');

        // Verify MP4 ISO BMFF `ftyp` box signature at bytes 4..8
        final boxType = ascii.decode(bytes.sublist(4, 8));
        expect(boxType, 'ftyp',
            reason: 'Invalid MP4 header in ${asset.assetPath}');
      }
    });

    test(
        'all 6 Queen animated WebP mascot files remain intact and independent of King videos',
        () {
      expect(
        ReactionCatalog.queenWebpAssetPaths.length,
        ReactionCatalog.expectedQueenWebpAssets,
      );
      expect(
        ReactionCatalog.allAssetPaths.length,
        ReactionCatalog.totalExpectedAssets,
      );

      for (final def in ReactionCatalog.definitionsFor(MascotCharacter.queen)) {
        final asset = def.assetFor(MascotCharacter.queen);
        expect(asset.isVideo, isFalse);

        final file = File(asset.assetPath);
        expect(file.existsSync(), isTrue,
            reason: 'Missing Queen WebP asset: ${asset.assetPath}');
        final bytes = file.readAsBytesSync();
        expect(bytes.length, greaterThan(1024),
            reason: 'Asset too small: ${asset.assetPath}');

        // Verify RIFF ... WEBP container + ANIM + >= 20 ANMF chunks
        final headerRiff = ascii.decode(bytes.sublist(0, 4));
        final headerWebp = ascii.decode(bytes.sublist(8, 12));
        expect(headerRiff, 'RIFF');
        expect(headerWebp, 'WEBP');

        final rawLatin = latin1.decode(bytes, allowInvalid: true);
        expect(rawLatin.contains('ANIM'), isTrue,
            reason: 'Static WebP (no ANIM): ${asset.assetPath}');
        final frameCount = 'ANMF'.allMatches(rawLatin).length;
        expect(frameCount, greaterThanOrEqualTo(20),
            reason: 'Too few frames in ${asset.assetPath}');
      }
    });

    test(
        'ReactionService enforces cooldown, sliding-window cap, allowlist, blocklist & video completion',
        () {
      var now = DateTime(2026, 12, 15, 12, 0, 0);
      final service = ReactionService(
        displayDuration: const Duration(milliseconds: 2400),
        senderCooldown: const Duration(milliseconds: 3500),
        rateLimitWindow: const Duration(seconds: 20),
        maxEventsInWindow: 3,
        nowProvider: () => now,
      );

      // 1. King video reaction extends expiry to cover full video playback and supports completion
      final p1 = service.triggerLocalReaction(
        senderId: 'u1',
        senderName: 'Amine',
        reactionId: ReactionId.laughing,
        character: MascotCharacter.king,
      );
      expect(p1, isNotNull);
      expect(p1!['reactionId'], 'laughing');
      expect(p1['character'], 'king');
      expect(service.canSend('u1'), isFalse);

      final activeKing = service.activeBySender['u1']!;
      expect(activeKing.asset.assetPath,
          'assets/animations/reactions/king/King_Laughing.mp4');
      expect(
        activeKing.expiresAt.difference(now).inMilliseconds,
        greaterThanOrEqualTo(10000),
      );

      // Completing playback dismisses active slot cleanly
      service.completeReaction(senderId: 'u1', eventKey: activeKing.eventKey);
      expect(service.activeBySender.containsKey('u1'), isFalse);

      // Blocked during cooldown
      now = now.add(const Duration(seconds: 2));
      expect(
        service.triggerLocalReaction(
          senderId: 'u1',
          senderName: 'Amine',
          reactionId: ReactionId.crying,
          character: MascotCharacter.king,
        ),
        isNull,
      );

      // Advance past cooldown -> 2nd and 3rd succeed, 4th inside 20s window blocked
      now = now.add(const Duration(seconds: 3));
      expect(
        service.triggerLocalReaction(
          senderId: 'u1',
          senderName: 'Amine',
          reactionId: ReactionId.crying,
          character: MascotCharacter.king,
        ),
        isNotNull,
      );
      now = now.add(const Duration(seconds: 4));
      expect(
        service.triggerLocalReaction(
          senderId: 'u1',
          senderName: 'Amine',
          reactionId: ReactionId.angry,
          character: MascotCharacter.king,
        ),
        isNotNull,
      );
      now = now.add(const Duration(seconds: 4));
      expect(
        service.triggerLocalReaction(
          senderId: 'u1',
          senderName: 'Amine',
          reactionId: ReactionId.laughing,
          character: MascotCharacter.king,
        ),
        isNull,
      );

      // Remote allowlist & blocked user enforcement
      expect(
        service.handleRemotePayload(
          {
            'reactionId': 'unknown_emoji',
            'character': 'king',
            'senderId': 'u2'
          },
          reactionsEnabled: true,
        ),
        isFalse,
      );
      expect(
        service.handleRemotePayload(
          {
            'reactionId': 'respect',
            'character': 'queen',
            'senderId': 'blocked_1'
          },
          reactionsEnabled: true,
          blockedUserIds: {'blocked_1'},
        ),
        isFalse,
      );
      expect(
        service.handleRemotePayload(
          {
            'reactionId': 'respect',
            'character': 'queen',
            'senderId': 'u2',
            'senderName': 'Yasmine'
          },
          reactionsEnabled: true,
        ),
        isTrue,
      );
      service.dispose();
    });
  });
}
