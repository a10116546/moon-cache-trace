///|
fn user_args() -> Array[String] {
  let argv = @env.args()
  let out : Array[String] = []
  for i = 2; i < argv.length(); i = i + 1 {
    out.push(argv[i])
  }
  out
}
