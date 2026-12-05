///|
fn macos_text_test_document(value : String) -> @text.TextDocument {
  match @text.TextDocument::new(value) {
    Ok(document) => document
    Err(_) => abort("valid macOS test document rejected")
  }
}

///|
test "CoreText measure returns copied metrics and scalar carets" {
  match require_grayscale_raster() {
    Err(UnsupportedPlatform) => ()
    Err(_) => abort("CoreText grayscale raster unavailable")
    Ok(_) => {
      let document = macos_text_test_document("office e\u{301}")
      let measurement = match measure(document, "sans", 16.0) {
        Ok(value) => value
        Err(_) => abort("CoreText measurement failed")
      }
      assert_eq(measurement.document().text(), document.text())
      assert_eq(measurement.line_count(), 1)
      assert_eq(measurement.unknown_glyph_count(), 0)
      assert_true(measurement.logical_rect().size().width() > 0.0)
      assert_eq(measurement.carets().length(), 10)
      assert_true(measurement.caret_at(0).unwrap().is_cursor_position())
      assert_true(measurement.caret_at(9).unwrap().is_cursor_position())
    }
  }
}

///|
test "CoreText measure rejects multiline and preserves empty text" {
  match require_grayscale_raster() {
    Err(UnsupportedPlatform) => ()
    Err(_) => abort("CoreText grayscale raster unavailable")
    Ok(_) => {
      assert_true(
        measure(macos_text_test_document("first\nsecond"), "sans", 16.0)
        is Err(UnsupportedMultiline),
      )
      let empty = match measure(macos_text_test_document(""), "sans", 16.0) {
        Ok(value) => value
        Err(_) => abort("empty CoreText measurement failed")
      }
      assert_eq(empty.line_count(), 1)
      assert_eq(empty.carets().length(), 1)
      assert_eq(empty.carets()[0].utf16_offset(), 0)
    }
  }
}

///|
test "CoreText measure covers Japanese, mixed scripts, combining marks, emoji, bidi, and missing font" {
  match require_grayscale_raster() {
    Err(UnsupportedPlatform) => ()
    Err(_) => abort("CoreText grayscale raster unavailable")
    Ok(_) => {
      let jp = macos_text_test_document("日本語テスト")
      let jp_m = measure(jp, "sans", 16.0).unwrap()
      assert_eq(jp_m.line_count(), 1)
      assert_eq(jp_m.unknown_glyph_count(), 0)
      assert_true(jp_m.logical_rect().size().width() > 0.0)
      assert_true(jp_m.logical_rect().size().height() > 0.0)
      assert_eq(jp_m.carets().length(), 7)
      let mut prev_x = -1.0
      for caret in jp_m.carets() {
        let x = caret.strong().left()
        assert_true(x >= prev_x)
        prev_x = x
      }
      assert_true(jp_m.caret_at(0).unwrap().is_cursor_position())
      assert_true(jp_m.caret_at(6).unwrap().is_cursor_position())

      let mixed = macos_text_test_document("gpui 日本語 123")
      let mixed_m = measure(mixed, "sans", 16.0).unwrap()
      assert_eq(mixed_m.unknown_glyph_count(), 0)
      assert_eq(mixed_m.carets().length(), 13)
      prev_x = -1.0
      for caret in mixed_m.carets() {
        let x = caret.strong().left()
        assert_true(x >= prev_x)
        prev_x = x
      }

      let combining = macos_text_test_document("e\u{301}")
      let comb_m = measure(combining, "sans", 16.0).unwrap()
      assert_eq(comb_m.carets().length(), 3)
      assert_true(comb_m.caret_at(0).unwrap().is_cursor_position())
      assert_false(comb_m.caret_at(1).unwrap().is_cursor_position())
      assert_true(comb_m.caret_at(2).unwrap().is_cursor_position())

      assert_true(
        measure(macos_text_test_document("😀"), "sans", 16.0)
        is Err(UnsupportedColor),
      )
      assert_true(
        measure(macos_text_test_document("שלום"), "sans", 16.0)
        is Err(UnsupportedBidi),
      )
      assert_true(
        measure(macos_text_test_document("\u{202E}abc"), "sans", 16.0)
        is Err(UnsupportedBidi),
      )
      match
        measure(
          macos_text_test_document("abc"),
          "GpuiNonExistentFontFamily_9999",
          16.0,
        ) {
        Ok(fallback) => assert_eq(fallback.line_count(), 1)
        Err(InvalidFontFamily) => ()
        Err(_) => abort("unexpected error for nonexistent font family")
      }
    }
  }
}
