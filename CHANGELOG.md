# Changelog

## 0.1.0 - 2026-12-16

### added

- Added `abyte`, a byte-stream filter with fail-fast (`-f`) and keep-going (`-k`) modes and optional set inversion (`-c`).
- Added byte-set syntax for literal bytes, inclusive ranges, and escaped bytes, including NUL.
- Added standalone `--help` and `--version` commands.
- Added an English README and adopted the MIT License.
- Added Bats CLI tests, including coverage for inherited `SIGPIPE` behavior, and ShellCheck linting in Ubuntu CI.
