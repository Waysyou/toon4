///|
test "version exposes the library version" {
  @test.assert_eq(@web_bridge.version(), "0.2.1")
}

///|
test "encode preserves numeric digits and uses the explicit delimiter and indent" {
  let result = @json.parse(
    @web_bridge.encode_json(
      "{\"items\":[{\"id\":9007199254740993,\"name\":\"雪\"}]}", "pipe", false,
      4,
    ),
  )
  guard result
    is {
      "ok": true,
      "delimiter": "pipe",
      "toon": String(toon),
      "report": {
        "formats": { "toonPipe": { "delimiter": "pipe", .. }, .. },
        ..
      },
      "rendered": String(rendered),
      ..
    } else {
    fail("unexpected encode response: \{result.stringify()}")
  }
  @test.assert_eq(toon, "items[1|]{id|name}:\n    9007199254740993|雪")
  assert_true(rendered.contains("Verdict ["))
}

///|
test "auto delimiter flag and name both use the advisor selection" {
  // Commas require quotes here. Tab and pipe tie, so the advisor picks tab.
  let input = "{\"items\":[\"alpha,beta\",\"gamma,delta\",\"epsilon,zeta\"]}"
  let by_flag = @json.parse(@web_bridge.encode_json(input, "pipe", true, 2))
  let by_name = @json.parse(@web_bridge.encode_json(input, "auto", false, 2))
  @test.assert_eq(by_flag, by_name)
  assert_true(
    by_name
    is {
      "ok": true,
      "delimiter": "tab",
      "toon": "items[3\t]: alpha,beta\tgamma,delta\tepsilon,zeta",
      ..
    },
  )
}

///|
test "encode and analyze return JSON errors for invalid input or options" {
  let invalid_json = "{broken"
  let encode = @json.parse(
    @web_bridge.encode_json(invalid_json, "auto", true, 2),
  )
  let analyze = @json.parse(@web_bridge.analyze_json(invalid_json, 2))
  guard encode is { "ok": false, "error": String(parse_error), .. } else {
    fail("expected a JSON parse error")
  }
  assert_true(parse_error.contains("JSON parse error"))
  @test.assert_eq(encode, analyze)
  assert_true(
    @json.parse(@web_bridge.encode_json("{}", "unknown", false, 2))
    is { "ok": false, "error": "Unknown delimiter: unknown", .. },
  )
  assert_true(
    @json.parse(@web_bridge.analyze_json("{}", 0))
    is { "ok": false, "error": String(_), .. },
  )
}

///|
test "decode formats keyed nested fields with the requested indentation" {
  let input = "users[2:]{name,geo{lat,lon}}:\n    u1: Ada,1,2\n    u2: Lin,3,4"
  let result = @json.parse(@web_bridge.decode_toon(input, 4, true))
  guard result is { "ok": true, "json": String(output), .. } else {
    fail("unexpected decode response: \{result.stringify()}")
  }
  let expected : Json = {
    "users": {
      "u1": { "name": "Ada", "geo": { "lat": 1, "lon": 2 } },
      "u2": { "name": "Lin", "geo": { "lat": 3, "lon": 4 } },
    },
  }
  @test.assert_eq(output, expected.stringify(indent=4))
}

///|
test "check and decode share exact diagnostics for row width and tab indent" {
  let width = "users[2:]{a,b}:\n  alice: 1,2\n  bob: 3"
  let width_error = @json.parse(@web_bridge.decode_toon(width, 2, true))
  guard width_error
    is {
      "ok": false,
      "code": "E_WIDTH",
      "line": 3,
      "column": 8,
      "error": "expected 2 keyed entry cells, but got 1",
      "formatted": String(formatted),
      ..
    } else {
    fail("unexpected width diagnostic: \{width_error.stringify()}")
  }
  @test.assert_eq(
    formatted,
    (
      #|DecodeError[E_WIDTH] at line 3, column 8: expected 2 keyed entry cells, but got 1
      #|  3 |   bob: 3
      #|    |        ^
    ),
  )
  @test.assert_eq(
    width_error,
    @json.parse(@web_bridge.check_toon(width, 2, false)),
  )
  let tab = "a:\n\tb: 1"
  let indent_error = @json.parse(@web_bridge.check_toon(tab, 2, true))
  guard indent_error
    is {
      "ok": false,
      "code": "E_INDENT",
      "line": 2,
      "column": 1,
      "error": String(_),
      "formatted": String(excerpt),
      ..
    } else {
    fail("unexpected indentation diagnostic: \{indent_error.stringify()}")
  }
  assert_true(excerpt.contains("  2 | →b: 1\n    | ^"))
  @test.assert_eq(
    indent_error,
    @json.parse(@web_bridge.decode_toon(tab, 2, true)),
  )
}

///|
test "non-strict mode recovers declared counts according to §14.4" {
  let input = "tags[5]: a,b,c"
  assert_true(
    @json.parse(@web_bridge.check_toon(input, 2, true))
    is { "ok": false, "code": "E_COUNT", .. },
  )
  let decoded : Json = { "tags": ["a", "b", "c"] }
  let response = @json.parse(@web_bridge.decode_toon(input, 2, false))
  guard response is { "ok": true, "json": String(output), .. } else {
    fail("non-strict decode did not recover")
  }
  @test.assert_eq(@json.parse(output), decoded)
  assert_true(
    @json.parse(@web_bridge.check_toon(input, 2, false))
    is {
      "ok": true,
      "message": "OK: valid TOON v4.4 document (non-strict, indent=2)",
      ..
    },
  )
  assert_true(
    @json.parse(@web_bridge.check_toon("tags[3]: a,b,c", 2, true))
    is {
      "ok": true,
      "message": "OK: valid TOON v4.4 document (strict, indent=2)",
      ..
    },
  )
}

///|
test "analyze returns the same full report and text as encode" {
  let input = "{\"items\":[{\"id\":1},{\"name\":\"😀\"}]}"
  let analyze = @json.parse(@web_bridge.analyze_json(input, 2))
  let encode = @json.parse(@web_bridge.encode_json(input, "comma", false, 2))
  guard analyze
    is {
      "ok": true,
      "report": {
        "fallbacks": [{ "path": "items", .. }],
        "formats": { .. },
        ..
      } as report,
      "rendered": String(rendered),
      ..
    } else {
    fail("unexpected analysis response: \{analyze.stringify()}")
  }
  guard encode
    is {
      "ok": true,
      "report": encoded_report,
      "rendered": String(encoded_rendered),
      ..
    } else {
    fail("unexpected encode response: \{encode.stringify()}")
  }
  @test.assert_eq(report, encoded_report)
  @test.assert_eq(rendered, encoded_rendered)
  assert_true(rendered.contains("Fallback paths:"))
}
