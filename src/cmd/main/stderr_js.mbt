///|
extern "js" fn write_stderr_line(msg : String) -> Unit =
  #| (s) => { if (typeof process !== 'undefined' && process.stderr) { process.stderr.write(s + '\n'); } else { console.error(s); } }
