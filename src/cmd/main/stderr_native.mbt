///|
#borrow(data)
extern "c" fn mct_write_stderr_bytes(data : Bytes, len : Int32) -> Unit = "mct_write_stderr_bytes"

///|
fn write_stderr_line(msg : String) -> Unit {
  let bytes = @utf8.encode(msg)
  mct_write_stderr_bytes(bytes, bytes.length())
}
