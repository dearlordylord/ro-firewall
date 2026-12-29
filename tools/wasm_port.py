#!/usr/bin/env python3
"""Turn the C that Bend emits into a WebAssembly service. usage: wasm_port.py IN.c OUT.c

- a heap of 64 MB and a stack of 16 MB; no guard page;
- 64 lanes of buffers in place of the GPU's 16384, since everything runs on one thread;
- the environment goes as two plain arguments: a wasm tail call cannot carry a struct;
- main() gives way to core_open(), once, and core_call(line), which runs the program's main with the
  words of the line as its arguments, as often as wanted."""
import sys

s = open(sys.argv[1]).read()


def sub(a, b):
    global s
    assert a in s, a
    s = s.replace(a, b, 1)


sub("!gpu ? 1ull << 33 :", "!gpu ? 1ull << 26 :")
sub("#define CUBE_T    128", "#define CUBE_T    8")
sub("u64   len = 1ull << 31;", "u64   len = 1ull << 24;")
sub("for (u64 hint = 1ull << 45; hint > size; hint /= 2)", "for (u64 hint = 0; hint > size; hint /= 2)")
sub("if (mprotect(p + len, 16384, PROT_NONE)) {", "if (0) {")
sub("#define WL_CASE(F) WL_FN WL_##F(WL_SIG) {", "#define WL_CASE(F) WL_FN WL_##F(WL_SIG) { Env e = { env_mem, env_alc };")
sub("#define WL_SIG Env e,", "#define WL_SIG DEV u64* env_mem, DEV u64* env_alc,")
sub("#define WL_ALL e,", "#define WL_ALL e.mem, e.alc,")
sub("""  io_stk = pool_stack();
  signal(SIGPIPE, SIG_IGN);
  if (pipe(io_wake_fd) || fcntl(io_wake_fd[0], F_SETFL, O_NONBLOCK)) {""", """  if (io_stk == NULL) {
    io_stk = pool_stack();
  }
  if (0) {""")
at = s.index("int main(int argc, char** argv) {")
end = s.index("\n}\n", at) + 3
s = s[:at] + """#include <emscripten.h>

static u64* core_heap;

EMSCRIPTEN_KEEPALIVE void core_open(void) {
  core_heap = corpus_setup(false, 1, 0);
}

EMSCRIPTEN_KEEPALIVE u32 core_pages(void) {
  return a32_load(a32_at(core_heap, H_BUMP));
}

EMSCRIPTEN_KEEPALIVE void core_call(char* line) {
  static char* words[4096];
  int n = 0;
  words[n++] = "core";
  for (char* w = strtok(line, " "); w != NULL && n < 4096; w = strtok(NULL, " ")) {
    words[n++] = w;
  }
  io_argv = words;
  io_argc = n;
  io_loop(core_heap);
  io_sync();
  fflush(stdout);
}
""" + s[end:]
open(sys.argv[2], "w").write(s)
