///|
fn read_bounded_bytes(path : String) -> Result[Bytes, @model.TraceError] {
  if !@fs.path_exists(path) {
    return Err(
      @model.TraceError::new(
        E_IO,
        "Input file does not exist or cannot be opened",
      ),
    )
  }
  let file = @fs.open(path, mode=ReadOnly) catch {
    _ =>
      return Err(
        @model.TraceError::new(
          E_IO,
          "Input file does not exist or cannot be opened",
        ),
      )
  }
  let limit = @input.MAX_INPUT_BYTES
  let max_read = limit + 1
  let chunk = FixedArray::make(4096, b'\x00')
  let out : Array[Byte] = []
  let mut total = 0
  let mut io_failed = false
  while total < max_read {
    let remaining = max_read - total
    let to_read = if remaining < 4096 { remaining } else { 4096 }
    let view = chunk.mut_view(start=0, end=to_read)
    let n = file.read_into(view) catch {
      _ => {
        io_failed = true
        0
      }
    }
    if io_failed || n <= 0 {
      break
    }
    for i = 0; i < n; i = i + 1 {
      out.push(chunk[i])
    }
    total = total + n
  }
  file.close()
  if io_failed {
    return Err(@model.TraceError::new(E_IO, "Failed to read input file"))
  }
  if total > limit {
    return Err(
      @model.TraceError::new(
        E_LIMIT,
        "Input exceeds maximum size limit of 65536 bytes",
      ),
    )
  }
  Ok(Bytes::from_array(out))
}
