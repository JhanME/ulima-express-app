/// Short, readable code for long technical IDs such as
/// `ord-43b359df-1f52-…` → `#43B359`. Only for display: copy or send the
/// full ID wherever the backend needs it.
String shortId(String id) {
  final withoutPrefix = id.replaceFirst(RegExp(r'^[A-Za-z]+-'), '');
  final compact = withoutPrefix.replaceAll('-', '');
  final code = compact.length > 6 ? compact.substring(0, 6) : compact;
  return '#${code.toUpperCase()}';
}
