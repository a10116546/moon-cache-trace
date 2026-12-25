///|
/// Independent downstream consumer verifying that calling the public library
/// API produces the exact same JSON report as the CLI across JS, Wasm-GC, and Native.
fn main {
  let args = user_args()
  if args.length() != 1 {
    println("Usage: consumer <fixture-file>")
    @env.exit(2)
  }
  let path = args[0]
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
