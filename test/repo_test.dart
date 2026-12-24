import 'dart:io';

import 'package:mosaed_eh/data/models.dart';
import 'package:mosaed_eh/data/repo.dart';
import 'package:mosaed_eh/services/files.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late Directory dir;
  late Repo repo;
  Future<Repo> open(String name) => Repo.open(
    databaseFactoryFfi,
    '${dir.path}/$name.db',
    Directory('${dir.path}/$name-images'),
  );

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('mosaed');
    repo = await open('a');
  });
  tearDown(() async {
    await repo.db.close();
    await dir.delete(recursive: true);
  });

  test('a group keeps each number once', () async {
    final g = await repo.addGroup('يناير');
    expect(
      await repo.addContacts(g, {'+201005550142': 'EG', '+971505550118': 'AE'}),
      2,
    );
    expect(await repo.addContacts(g, {'+201005550142': 'EG'}), 0);
    expect((await repo.group(g))!.contacts, 2);
  });

  test(
    'campaign skips blocked numbers, runs one at a time, then can repeat',
    () async {
      final g = await repo.addGroup('يناير');
      await repo.addContacts(g, {'+201005550142': 'EG', '+971505550118': 'AE'});
      await repo.setBlocked('+971505550118', true);
      final c = await repo.startCampaign(g, 'أهلًا', null);
      final r = await repo.recipients(c);
      expect(r.map((x) => x.phone), ['+201005550142']);
      expect(r.single.status, SendStatus.pending);
      await expectLater(repo.startCampaign(g, 'x', null), throwsStateError);
      await repo.setStatus(r.single.id, SendStatus.delivered);
      await repo.finishCampaign(c);
      expect((await repo.group(g))!.doneCampaigns, 1);
      expect((await repo.group(g))!.activeCampaign, isNull);
      await repo.startCampaign(g, 'تاني', null);
    },
  );

  test('a campaign with nobody to message is not created', () async {
    final g = await repo.addGroup('فاضي');
    await expectLater(repo.startCampaign(g, 'x', null), throwsStateError);
    expect(await repo.campaigns(g), isEmpty);
  });

  test('backup restores everything, and a bad one changes nothing', () async {
    final src = File('${dir.path}/p.png')..writeAsBytesSync([1, 2, 3]);
    final image = await repo.importImage(src.path);
    await repo.saveTemplate(title: 'ترحيب', body: 'أهلًا', image: image);
    final g = await repo.addGroup('يناير');
    await repo.addContacts(g, {'+201005550142': 'EG'});
    await repo.startCampaign(g, 'x', image);
    final bytes = await makeBackup(repo);

    final other = await open('b');
    await other.addGroup('قديم');
    await expectLater(other.restore({'groups': []}), throwsA(anything));
    expect((await other.groups()).single.name, 'قديم');
    await restoreBackup(other, bytes);
    expect((await other.groups()).single.name, 'يناير');
    expect((await other.templates()).single.body, 'أهلًا');
    expect(other.imageFile(image).readAsBytesSync(), [1, 2, 3]);
    await other.db.close();
  });

  test('writes the Excel file', () async {
    final g = await repo.addGroup('يناير');
    await repo.addContacts(g, {'+201005550142': 'EG'});
    File('/tmp/out.xlsx')
        .writeAsBytesSync(contactsToXlsx(await repo.contacts(g)));
  });
}
