import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:path/path.dart' as p;

import '../data/models.dart';
import '../data/repo.dart';
import '../phone/countries.dart';

String _x(String s) => const HtmlEscape(HtmlEscapeMode.element).convert(s);

/// A small .xlsx with the numbers stored as text, so Excel keeps the +.
Uint8List contactsToXlsx(List<Contact> contacts) {
  String cell(String v) => '<c t="inlineStr"><is><t>${_x(v)}</t></is></c>';
  final rows = [
    ['الرقم', 'الدولة', 'الحالة'],
    for (final c in contacts)
      [c.phone, countryName(c.iso), c.blocked ? 'لا تراسلني' : ''],
  ].map((r) => '<row>${r.map(cell).join()}</row>').join();
  const head = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>';
  const main = 'http://schemas.openxmlformats.org/spreadsheetml/2006/main';
  const rel =
      'http://schemas.openxmlformats.org/officeDocument/2006/relationships';
  const pkg = 'http://schemas.openxmlformats.org/package/2006';
  const ct = 'application/vnd.openxmlformats-officedocument.spreadsheetml';
  final files = {
    '[Content_Types].xml':
        '$head<Types xmlns="$pkg/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/xl/workbook.xml" ContentType="$ct.sheet.main+xml"/><Override PartName="/xl/worksheets/sheet1.xml" ContentType="$ct.worksheet+xml"/></Types>',
    '_rels/.rels':
        '$head<Relationships xmlns="$pkg/relationships"><Relationship Id="rId1" Type="$rel/officeDocument" Target="xl/workbook.xml"/></Relationships>',
    'xl/workbook.xml':
        '$head<workbook xmlns="$main" xmlns:r="$rel"><sheets><sheet name="الأرقام" sheetId="1" r:id="rId1"/></sheets></workbook>',
    'xl/_rels/workbook.xml.rels':
        '$head<Relationships xmlns="$pkg/relationships"><Relationship Id="rId1" Type="$rel/worksheet" Target="worksheets/sheet1.xml"/></Relationships>',
    'xl/worksheets/sheet1.xml':
        '$head<worksheet xmlns="$main"><sheetViews><sheetView rightToLeft="1" workbookViewId="0"/></sheetViews><cols><col min="1" max="3" width="22" customWidth="1"/></cols><sheetData>$rows</sheetData></worksheet>',
  };
  final a = Archive();
  files.forEach(
    (name, text) => a.addFile(ArchiveFile.bytes(name, utf8.encode(text))),
  );
  return Uint8List.fromList(ZipEncoder().encode(a));
}

Future<Uint8List> makeBackup(Repo repo) async {
  final a = Archive()
    ..addFile(
      ArchiveFile.bytes(
        'backup.json',
        utf8.encode(jsonEncode({'version': 1, 'tables': await repo.dump()})),
      ),
    );
  for (final name in await repo.usedImages()) {
    final f = repo.imageFile(name);
    if (await f.exists()) {
      a.addFile(ArchiveFile.bytes('images/$name', await f.readAsBytes()));
    }
  }
  return Uint8List.fromList(ZipEncoder().encode(a));
}

Future<void> restoreBackup(Repo repo, Uint8List bytes) async {
  final a = ZipDecoder().decodeBytes(bytes);
  final json = a.findFile('backup.json');
  if (json == null) throw const FormatException('not a backup');
  final data = jsonDecode(utf8.decode(json.content)) as Map<String, dynamic>;
  if (data['version'] != 1) throw const FormatException('unknown version');
  await repo.restore(data['tables'] as Map<String, dynamic>);
  for (final f in a.files) {
    if (f.isFile && f.name.startsWith('images/')) {
      await repo.imageFile(p.basename(f.name)).writeAsBytes(f.content);
    }
  }
}
