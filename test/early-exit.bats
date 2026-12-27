# Run from the repository root with bats test/early-exit.bats (Bats 1.11+).
# Only the CLI parser is under test. Never run the installer.
setup() {
  bats_require_minimum_version 1.11.0
  parser="$BATS_TEST_TMPDIR/parser"
  sed '/^confirm ()/,$d' "$BATS_TEST_DIRNAME/../node-reinstall" > "$parser"
  grep -q '^confirm ()' "$BATS_TEST_DIRNAME/../node-reinstall" || return 1
  printf '\nexit 97\n' >> "$parser"
}

parse() {
  run --separate-stderr env -i PATH=/nonexistent "$BASH" "$parser" "$@"
}

@test "version takes precedence over later help and invalid options" {
  parse --force --nave 18 --version -h --bad
  [ "$status" -eq 0 ]
  [ "$output" = "0.0.17" ]
  [ -z "$stderr" ]
}

@test "help wins before version even after selecting a manager" {
  parse --nvm-latest -f -h -v
  [ "$status" -eq 0 ]
  [[ "$output" == *"Usage:"* ]]
  [ -z "$stderr" ]
}

@test "an invalid option before help writes only to stderr" {
  parse 18 --bad --help
  [ "$status" -eq 1 ]
  [ -z "$output" ]
  [[ "$stderr" == "error: Unknown option "*"--bad"* ]]
  [[ "$stderr" == *"Usage:"* ]]
}

@test "a valid install request reaches the parser boundary" {
  parse --force --nvm 18
  [ "$status" -eq 97 ]
  [ -z "$output" ]
  [ -z "$stderr" ]
}
