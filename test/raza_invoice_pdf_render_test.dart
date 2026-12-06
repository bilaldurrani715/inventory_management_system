import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:inventory_management_system/core/utils/urdu_reshaper.dart';

void main() {
  test('Test Mixed Urdu English Phone Branch in PDF', () async {
    final pdf = pw.Document();

    final amiriData = await File('assets/fonts/Amiri-Regular.ttf').readAsBytes();
    final amiriFont = pw.Font.ttf(amiriData.buffer.asByteData());

    final branch1 = 'شاپ نمبر 1 مین برانچ کوہاٹ روڈ بنوں';
    final contacts1 = 'حکمت A: 0332-0959652, ایڈ سلام A: 0336-5311042, فون: 0928-620010';

    final branch2 = 'شاپ نمبر 3 میریان گیٹ بنوں';
    final contacts2 = 'رضا A، ایوب A: 0334-0959652, 0334-0312301';

    final branch3 = 'شاپ نمبر 2 میرانشاہ بازار شمالی وزیرستان ضلع میرانشاہ';
    final contacts3 = 'اختر M، قمر: 0336-5242599, 0306-3169009, 0928-300179';

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        build: (pw.Context context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: [
              pw.Text(
                UrduReshaper.reshape(branch1),
                textDirection: pw.TextDirection.rtl,
                style: pw.TextStyle(font: amiriFont, fontSize: 11),
              ),
              pw.Text(
                UrduReshaper.reshape(contacts1),
                textDirection: pw.TextDirection.rtl,
                style: pw.TextStyle(font: amiriFont, fontSize: 9),
              ),
              pw.SizedBox(height: 10),
              pw.Text(
                UrduReshaper.reshape(branch2),
                textDirection: pw.TextDirection.rtl,
                style: pw.TextStyle(font: amiriFont, fontSize: 11),
              ),
              pw.Text(
                UrduReshaper.reshape(contacts2),
                textDirection: pw.TextDirection.rtl,
                style: pw.TextStyle(font: amiriFont, fontSize: 9),
              ),
              pw.SizedBox(height: 10),
              pw.Text(
                UrduReshaper.reshape(branch3),
                textDirection: pw.TextDirection.rtl,
                style: pw.TextStyle(font: amiriFont, fontSize: 11),
              ),
              pw.Text(
                UrduReshaper.reshape(contacts3),
                textDirection: pw.TextDirection.rtl,
                style: pw.TextStyle(font: amiriFont, fontSize: 9),
              ),
            ],
          );
        },
      ),
    );

    final bytes = await pdf.save();
    final outFile = File('C:/Users/durrani/.gemini/antigravity/brain/999f72d1-b4a4-432d-b87b-95c537adf780/test_mixed_rendering.pdf');
    await outFile.writeAsBytes(bytes);
    print('Saved test PDF to ${outFile.path}');
  });
}
