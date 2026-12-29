"""Make the C that Bend emits fit WebAssembly: a smaller heap and stack, no guard page, and the
environment passed as two plain arguments, since a wasm tail call cannot carry a struct."""
import re, sys
s = open(sys.argv[1]).read()
def sub(a, b, n=1):
    global s
    assert s.count(a) >= 1, a
    s = s.replace(a, b, n)
sub("!gpu ? 1ull << 33 :", f"!gpu ? {sys.argv[3]} :")
sub("u64   len = 1ull << 31;", "u64   len = 1ull << 24;")
sub("for (u64 hint = 1ull << 45; hint > size; hint /= 2)", "for (u64 hint = 0; hint > size; hint /= 2)")
sub("if (mprotect(p + len, 16384, PROT_NONE)) {", "if (0) {")
sub("#define WL_CASE(F) WL_FN WL_##F(WL_SIG) {", "#define WL_CASE(F) WL_FN WL_##F(WL_SIG) { Env e = { env_mem, env_alc };")
sub("#define WL_SIG Env e,", "#define WL_SIG DEV u64* env_mem, DEV u64* env_alc,")
sub("#define WL_ALL e,", "#define WL_ALL e.mem, e.alc,")
open(sys.argv[2], "w").write(s)
