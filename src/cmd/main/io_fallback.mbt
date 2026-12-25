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
  let bytes = @fs.read_file_to_bytes(path) catch {
    _ => return Err(@model.TraceError::new(E_IO, "Failed to read input file"))
  }
  if bytes.length() > @input.MAX_INPUT_BYTES {
    return Err(
      @model.TraceError::new(
        E_LIMIT,
        "Input exceeds maximum size limit of 65536 bytes",
      ),
    )
  }
  Ok(bytes)
}
