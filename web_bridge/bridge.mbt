///|
/// Returns the toon4 library version as a string.
#export_name("version")
pub fn version() -> String {
  "0.2.1"
}

///|
fn error_response(message : String) -> String {
  let response : Json = { "ok": false, "error": Json::string(message) }
  response.stringify()
}

///|
fn decode_error_response(err : @toon4.DecodeError) -> String {
  let DecodeError(kind~, message~, span~, ..) = err
  let response : Json = {
    "ok": false,
    "error": Json::string(message),
    "formatted": Json::string(@toon4.format_decode_error(err)),
    "line": Json::number(span.line.to_double()),
    "column": Json::number(span.column.to_double()),
    "code": Json::string(kind.code()),
  }
  response.stringify()
}

///|
/// Encodes JSON as TOON and returns the output and cost report as JSON text.
#export_name("encode_json")
pub fn encode_json(
  json_text : String,
  delimiter : String,
  auto_delimiter : Bool,
  indent_size : Int32,
) -> String {
  let value = @json.parse(json_text, preserve_number_repr=true) catch {
    err => return error_response("JSON parse error: \{err}")
  }
  let report = @toon4.analyze(value, indent_size~) catch {
    err => return error_response(@toon4.format_encode_error(err))
  }
  let delimiter : @toon4.Delimiter = if auto_delimiter || delimiter == "auto" {
    report.best_toon.delimiter.unwrap_or(Comma)
  } else {
    match delimiter {
      "comma" | "," => Comma
      "tab" | "\t" | "\\t" => Tab
      "pipe" | "|" => Pipe
      _ => return error_response("Unknown delimiter: \{delimiter}")
    }
  }
  let toon = @toon4.encode(
    value,
    options=@toon4.EncodeOptions::new(indent_size~, delimiter~),
  ) catch {
    err => return error_response(@toon4.format_encode_error(err))
  }
  let response : Json = {
    "ok": true,
    "toon": Json::string(toon),
    "delimiter": Json::string(delimiter.label()),
    "report": report.to_json(),
    "rendered": Json::string(report.render_report()),
  }
  response.stringify()
}

///|
/// Returns formatted JSON or a structured TOON diagnostic as JSON text.
#export_name("decode_toon")
pub fn decode_toon(
  toon_text : String,
  indent_size : Int32,
  strict : Bool,
) -> String {
  let decoded = @toon4.decode(
    toon_text,
    options=@toon4.DecodeOptions::new(indent_size~, strict~),
  ) catch {
    err => return decode_error_response(err)
  }
  let response : Json = {
    "ok": true,
    "json": Json::string(decoded.stringify(indent=indent_size)),
  }
  response.stringify()
}

///|
/// Validates a TOON document and returns the status or diagnostic as JSON text.
#export_name("check_toon")
pub fn check_toon(
  toon_text : String,
  indent_size : Int32,
  strict : Bool,
) -> String {
  let _ = @toon4.decode(
    toon_text,
    options=@toon4.DecodeOptions::new(indent_size~, strict~),
  ) catch {
    err => return decode_error_response(err)
  }
  let mode = if strict { "strict" } else { "non-strict" }
  let response : Json = {
    "ok": true,
    "message": Json::string(
      "OK: valid TOON v4.4 document (\{mode}, indent=\{indent_size})",
    ),
  }
  response.stringify()
}

///|
/// Returns the cost report and its text rendering as JSON text.
#export_name("analyze_json")
pub fn analyze_json(json_text : String, indent_size : Int32) -> String {
  let value = @json.parse(json_text, preserve_number_repr=true) catch {
    err => return error_response("JSON parse error: \{err}")
  }
  let report = @toon4.analyze(value, indent_size~) catch {
    err => return error_response(@toon4.format_encode_error(err))
  }
  let response : Json = {
    "ok": true,
    "report": report.to_json(),
    "rendered": Json::string(report.render_report()),
  }
  response.stringify()
}
