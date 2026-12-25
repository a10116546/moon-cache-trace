///|
priv struct CliConfig {
  file_path : String
  response_status : Int?
  as_json : Bool
}

///|
fn fail_cli(err : @model.TraceError) -> Unit {
  write_stderr_line(@mct.render_error(err))
  @env.exit(2)
}

///|
fn parse_http_status(s : String) -> Int? {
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
fn parse_args(argv : Array[String]) -> Result[CliConfig, @model.TraceError] {
  // Find `inspect` subcommand (works whether argv[0] is node/exe or script)
  let mut start = -1
  for i = 0; i < argv.length(); i = i + 1 {
    if argv[i] == "inspect" {
      start = i + 1
      break
    }
  }
  if start < 0 || start >= argv.length() {
    return Err(
      @model.TraceError::new(
        E_IO,
        "Usage: moon-cache-trace inspect <file> [--status <code>] [--json]",
      ),
    )
  }
  let mut file_path : String? = None
  let mut response_status : Int? = None
  let mut as_json = false
  let mut i = start
  while i < argv.length() {
    let arg = argv[i]
    if arg == "--json" {
      as_json = true
      i = i + 1
    } else if arg == "--status" {
      if i + 1 >= argv.length() {
        return Err(
          @model.TraceError::new(E_TYPE, "Missing integer value for --status"),
        )
      }
      let raw_status = argv[i + 1]
      match parse_http_status(raw_status) {
        Some(code) => {
          response_status = Some(code)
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
      return Err(
        @model.TraceError::new(E_IO, "Unknown CLI option provided"),
      )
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
    Some(p) => Ok({ file_path: p, response_status, as_json })
    None =>
      Err(
        @model.TraceError::new(
          E_IO,
          "Missing input file path. Usage: inspect <file> [--status <code>] [--json]",
        ),
      )
  }
}

///|
fn read_bounded_file(path : String) -> Result[String, @model.TraceError] {
  if !@fs.path_exists(path) {
    return Err(
      @model.TraceError::new(E_IO, "Input file does not exist or cannot be opened"),
    )
  }
  let raw_bytes_res : Result[Bytes, @model.TraceError] = Ok(
    @fs.read_file_to_bytes(path),
  ) catch {
    _ =>
      Err(
        @model.TraceError::new(E_IO, "Failed to read input file"),
      )
  }
  match raw_bytes_res {
    Err(e) => Err(e)
    Ok(bytes) => {
      if bytes.length() > @input.MAX_INPUT_BYTES {
        return Err(
          @model.TraceError::new(
            E_LIMIT,
            "Input exceeds maximum size limit of 65536 bytes",
          ),
        )
      }
      let text_res : Result[String, @model.TraceError] = Ok(
        @fs.read_file_to_string(path),
      ) catch {
        _ =>
          Err(
            @model.TraceError::new(E_IO, "Failed to decode input file as UTF-8"),
          )
      }
      text_res
    }
  }
}

///|
fn main {
  let cfg = match parse_args(@env.args()) {
    Ok(c) => c
    Err(e) => {
      fail_cli(e)
      return
    }
  }
  let raw = match read_bounded_file(cfg.file_path) {
    Ok(s) => s
    Err(e) => {
      fail_cli(e)
      return
    }
  }
  match @mct.analyze_raw(raw, response_status=cfg.response_status) {
    Err(e) => fail_cli(e)
    Ok(report) => {
      if cfg.as_json {
        println(@mct.render_json(report))
      } else {
        println(@mct.render_text(report))
      }
      if report.exit_code != 0 {
        @env.exit(report.exit_code)
      }
    }
  }
}
