#include <stdint.h>
#include <stdio.h>

void mct_write_stderr_bytes(const uint8_t* data, int32_t len) {
  if (data != NULL && len > 0) {
    fwrite(data, 1, (size_t)len, stderr);
  }
  fputc('\n', stderr);
  fflush(stderr);
}
