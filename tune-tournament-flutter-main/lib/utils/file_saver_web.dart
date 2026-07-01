import 'dart:html' as html;

Future<String?> saveFile(List<int> bytes, String fileName, {String? subDir}) async {
  try {
    final blob = html.Blob([bytes]);
    final url = html.Url.createObjectUrlFromBlob(blob);
    final anchor = html.AnchorElement(href: url)
      ..setAttribute("download", fileName)
      ..click();
    html.Url.revokeObjectUrl(url);
    return "Downloaded: $fileName";
  } catch (e) {
    print("Error saving file on web: $e");
    return null;
  }
}
