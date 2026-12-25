///|
const VERSION : String = "0.1.0"

///|
priv enum OutputFormat {
  TextEn
  TextZh
  Json
  Html
}

///|
priv enum CliAction {
  ShowHelp
  ShowVersion
  Inspect(String, Int32?, OutputFormat)
}

///|
fn usage_text() -> String {
  "moon-cache-trace " +
  VERSION +
  " - RFC 9211 Cache-Status hop-by-hop diagnostic CLI\n\n" +
  "Usage:\n" +
  "  moon-cache-trace inspect <file> [--status <100..599>] [--json | --html | --lang zh]\n" +
  "  moon-cache-trace --help\n" +
  "  moon-cache-trace --version\n\n" +
  "Exit codes:\n" +
  "  0  Analysis passed with no blocking warnings\n" +
  "  1  Analysis completed with blocking semantic warnings (e.g. W_HIT_FWD, W_NEEDS_FWD)\n" +
  "  2  CLI argument, file IO, size limit, SFV syntax, member, or parameter type error"
}

///|
fn fail_cli(err : @model.TraceError) -> Unit {
  write_stderr_line(@mct.render_error(err))
  @env.exit(2)
}

///|
fn parse_http_status(s : String) -> Int32? {
  if s.length() == 0 || s.length() > 3 {
    return None
  }
  let mut acc = 0
  for c in s {
    let code = c.to_int()
    if code < 48 || code > 57 {
      return None
    }
    acc = acc * 10 + (code - 48)
  }
  if acc >= 100 && acc <= 599 {
    Some(acc)
  } else {
    None
  }
}

///|
fn parse_args(args : Array[String]) -> Result[CliAction, @model.TraceError] {
  if args.length() == 0 {
    return Err(
      @model.TraceError::new(
        E_IO,
        "Missing subcommand. Run with --help for usage",
      ),
    )
  }
  if args.length() == 1 && (args[0] == "--help" || args[0] == "-h") {
    return Ok(ShowHelp)
  }
  if args.length() == 1 && (args[0] == "--version" || args[0] == "-V") {
    return Ok(ShowVersion)
  }
  if args[0] != "inspect" {
    return Err(
      @model.TraceError::new(
        E_IO,
        "Unknown subcommand. Expected 'inspect' (run with --help for usage)",
      ),
    )
  }
  let mut file_path : String? = None
  let mut response_status : Int32? = None
  let mut has_status = false
  let mut format : OutputFormat? = None
  let mut i = 1
  while i < args.length() {
    let arg = args[i]
    if arg == "--help" || arg == "-h" {
      return Ok(ShowHelp)
    } else if arg == "--json" {
      if format is Some(_) {
        return Err(
          @model.TraceError::new(
            E_IO,
            "Duplicate or conflicting output format option",
          ),
        )
      }
      format = Some(Json)
      i = i + 1
    } else if arg == "--html" {
      if format is Some(_) {
        return Err(
          @model.TraceError::new(
            E_IO,
            "Duplicate or conflicting output format option",
          ),
        )
      }
      format = Some(Html)
      i = i + 1
    } else if arg == "--lang" {
      if i + 1 >= args.length() {
        return Err(
          @model.TraceError::new(E_IO, "Missing language value for --lang"),
        )
      }
      if format is Some(_) {
        return Err(
          @model.TraceError::new(
            E_IO,
            "Duplicate or conflicting output format option",
          ),
        )
      }
      let lang = args[i + 1]
      if lang == "zh" {
        format = Some(TextZh)
      } else if lang == "en" {
        format = Some(TextEn)
      } else {
        return Err(
          @model.TraceError::new(
            E_TYPE,
            "Unsupported --lang value: expected 'en' or 'zh'",
          ),
        )
      }
      i = i + 2
    } else if arg == "--status" {
      if has_status {
        return Err(
          @model.TraceError::new(
            E_IO,
            "Duplicate --status option is not allowed",
          ),
        )
      }
      if i + 1 >= args.length() {
        return Err(
          @model.TraceError::new(E_TYPE, "Missing integer value for --status"),
        )
      }
      let raw_status = args[i + 1]
      match parse_http_status(raw_status) {
        Some(code) => {
          response_status = Some(code)
          has_status = true
          i = i + 2
        }
        None =>
          return Err(
            @model.TraceError::new(
              E_TYPE,
              "Invalid HTTP status code for --status: expected integer 100..599",
            ),
          )
      }
    } else if arg.has_prefix("-") {
      return Err(@model.TraceError::new(E_IO, "Unknown CLI option provided"))
    } else {
      match file_path {
        None => {
          file_path = Some(arg)
          i = i + 1
        }
        Some(_) =>
          return Err(
            @model.TraceError::new(E_IO, "Expected exactly one input file path"),
          )
      }
    }
  }
  match file_path {
    Some(p) => {
      let chosen = match format {
        Some(f) => f
        None => TextEn
      }
      Ok(Inspect(p, response_status, chosen))
    }
    None =>
      Err(
        @model.TraceError::new(
          E_IO,
          "Missing input file path. Run with --help for usage",
        ),
      )
  }
}

///|
fn read_bounded_file(path : String) -> Result[String, @model.TraceError] {
  match read_bounded_bytes(path) {
    Err(e) => Err(e)
    Ok(bytes) =>
      Ok(@utf8.decode(bytes)) catch {
        _ =>
          Err(
            @model.TraceError::new(
              E_IO,
              "Failed to decode input file as valid UTF-8",
            ),
          )
      }
  }
}

///|
fn main {
  let action = match parse_args(user_args()) {
    Ok(a) => a
    Err(e) => {
      fail_cli(e)
      return
    }
  }
  match action {
    ShowHelp => println(usage_text())
    ShowVersion => println("moon-cache-trace " + VERSION)
    Inspect(file_path, response_status, format) => {
      let raw = match read_bounded_file(file_path) {
        Ok(s) => s
        Err(e) => {
          fail_cli(e)
          return
        }
      }
      match @mct.analyze_raw(raw, response_status~) {
        Err(e) => fail_cli(e)
        Ok(report) => {
          match format {
            Json => println(@mct.render_json(report))
            Html => println(@mct.render_html(report))
            TextZh => println(@mct.render_text_zh(report))
            TextEn => println(@mct.render_text(report))
          }
          if report.exit_code != 0 {
            @env.exit(report.exit_code)
          }
        }
      }
    }
  }
}
