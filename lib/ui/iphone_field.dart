/// The browser's own text field, for the web app on an iPhone.
///
/// Flutter keeps its web text field off the screen and moves it into place
/// after a tap. On iOS that loses taps, and often the paste menu too.
library;

export 'iphone_field_none.dart'
    if (dart.library.js_interop) 'iphone_field_web.dart';
