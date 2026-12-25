///|
fn extract_user_args(argv : Array[String]) -> Array[String] {
  // Node.js passes [node, script.js, ...user_args];
  // Native and moonrun (wasm-gc) pass [program, ...user_args].
  let start = if argv.length() >= 2 &&
    (argv[1].has_suffix(".js") || argv[1].has_suffix(".mjs")) {
    2
  } else {
    1
  }
  let out : Array[String] = []
  for i = start; i < argv.length(); i = i + 1 {
    out.push(argv[i])
  }
  out
}

///|
/// Independent downstream consumer verifying that calling the public library
/// API produces the exact same JSON report as the CLI across JS, Wasm-GC, and Native.
fn main {
  let user_args = extract_user_args(@env.args())
  if user_args.length() != 1 {
    println("Usage: consumer <fixture-file>")
    @env.exit(2)
  }
  let path = user_args[0]
  let content = @fs.read_file_to_string(path) catch {
    _ => {
      println("[E_IO] failed to read fixture")
      @env.exit(2)
    }
  }
  match @mct.analyze_raw(content) {
    Ok(report) => {
      println(@mct.render_json(report))
      if report.exit_code != 0 {
        @env.exit(report.exit_code)
      }
    }
    Err(err) => {
      println(@mct.render_error(err))
      @env.exit(2)
    }
  }
}
