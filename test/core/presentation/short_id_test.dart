import 'package:flutter_test/flutter_test.dart';
import 'package:ulimaespress/core/presentation/short_id.dart';

void main() {
  test('acorta IDs con prefijo y UUID', () {
    expect(shortId('ord-43b359df-1f52-4937-943c-ec9b76dad52b'), '#43B359');
    expect(shortId('delivery-daef1321-a2dd-4209-9008-079c9ec3e2e8'), '#DAEF13');
  });

  test('IDs cortos o sin prefijo se muestran completos', () {
    expect(shortId('abc'), '#ABC');
    expect(shortId('43b359df'), '#43B359');
  });
}
