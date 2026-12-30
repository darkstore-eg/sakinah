/// The app's display name, in one place.
///
/// Written with its diacritics (سَ كِ ي نَ ة) because the name is read
/// wrongly without them: "سكينة" can be read as "sakīna" or "sakīnah", and
/// the marks settle it. The marks are combining characters, so they add no
/// width: the label under the launcher icon is exactly as wide as the
/// unvocalised form.
///
/// The platforms cannot import this: `AndroidManifest.xml`,
/// `Info.plist` and the web manifest carry the same string literally, and
/// `test/app_name_test.dart` fails if any of them drifts from this value.
const String kAppNameAr = 'سَكِينَة';
