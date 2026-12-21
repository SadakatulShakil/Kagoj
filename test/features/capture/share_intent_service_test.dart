import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kagoj/features/capture/data/share_intent_service.dart';
import 'package:kagoj/features/capture/models/capture_source.dart';

import 'capture_fakes.dart';

class FakeShareSource extends ShareSource {
  FakeShareSource({this.initialPaths = const []});
  List<String> initialPaths;
  final controller = StreamController<List<String>>.broadcast();
  int resets = 0;

  @override
  Future<List<String>> initial() async => initialPaths;

  @override
  Stream<List<String>> get stream => controller.stream;

  @override
  Future<void> resetInitial() async {
    resets++;
    initialPaths = const [];
  }
}

void main() {
  late Directory tmp;
  late List<List<CaptureSource>> delivered;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('kagoj_share_');
    delivered = [];
  });

  tearDown(() => tmp.delete(recursive: true));

  ShareIntentService make(FakeShareSource source) => ShareIntentService(
    source: source,
    enabled: true,
    deliver: (s) async => delivered.add(s),
  );

  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 20));

  test('cold-start share waits until home is ready', () async {
    final photo = await writeFile(tmp, 'IMG-WA0001.jpg', jpegHeader);
    final source = FakeShareSource(initialPaths: [photo]);
    final service = make(source);

    await service.start();
    await settle();
    expect(delivered, isEmpty, reason: 'splash / onboarding still showing');
    expect(service.pending, [photo]);

    service.markReady();
    await settle();
    expect(delivered.single.single.path, photo);
    expect(delivered.single.single.origin, CaptureOrigin.share);
    expect(delivered.single.single.mimeType, 'image/jpeg');
    expect(source.resets, 1, reason: 'no replay on next launch');
  });

  test('shares while running go straight to review', () async {
    final source = FakeShareSource();
    final service = make(source)..markReady();
    await service.start();

    final a = await writeFile(tmp, 'a.jpg', jpegHeader);
    final b = await writeFile(tmp, 'b.pdf', pdfHeader);
    source.controller.add([a]);
    await settle();
    source.controller.add([b]);
    await settle();
    expect(delivered.map((d) => d.single.path), [a, b]);
    expect(delivered.last.single.isPdf, isTrue);
  });

  test('a newer share replaces an undelivered older one', () async {
    final source = FakeShareSource();
    final service = make(source);
    await service.start();
    source.controller.add(['/old.jpg']);
    source.controller.add(['/new.jpg']);
    await settle();
    service.markReady();
    await settle();
    expect(delivered.single.single.path, '/new.jpg');
  });

  test('empty shares and disabled platforms do nothing', () async {
    final source = FakeShareSource();
    final service = make(source)..markReady();
    await service.start();
    source.controller.add(const []);
    await settle();
    expect(delivered, isEmpty);

    final off = ShareIntentService(
      source: FakeShareSource(initialPaths: ['/x.jpg']),
      enabled: false,
      deliver: (s) async => delivered.add(s),
    )..markReady();
    await off.start();
    await settle();
    expect(delivered, isEmpty);
  });
}
