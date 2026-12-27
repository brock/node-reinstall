#!/usr/bin/env bats

# Compile only the option parser, version selection and confirmation sites.
# Replace discovery with data, omit sudo and stop before either cleanup path.
# A changed or missing boundary fails setup before Bash sees any of the file.
extract_preflight() {
  awk '
    /^# get sudo$/ { in_sudo = 1; start++; next }
    /^# if node is installed,/ { in_sudo = 0 }
    in_sudo { next }
    /^INSTALLED_NODE_VERSION=/ { print "INSTALLED_NODE_VERSION=$installed"; node++; next }
    /^IS_NPM_MISSING=/ { print "IS_NPM_MISSING=$npm_path"; npm++; next }
    /^  GLOBAL_MODULES=/ { print "  GLOBAL_MODULES=$modules"; listing++; next }
    /^if \(\( \$USE_NVM \)\); then$/ { boundary++; exit }
    /^[[:space:]]*(sudo|rm|curl|wget|source)[[:space:]]/ { forbidden = 1; exit }
    { print }
    END {
      if (forbidden || start != 1 || node != 1 || npm != 1 || listing != 1 || boundary != 1) {
        print "Unexpected preflight layout" > "/dev/stderr"
        exit 1
      }
    }
  ' "$1"
}

setup() {
  bats_require_minimum_version 1.5.0
  fixture="$BATS_TEST_TMPDIR/preflight"
  extract_preflight "$BATS_TEST_DIRNAME/../node-reinstall" > "$fixture" || return 1
  printf '%s\n' 'printf "READY %s nvm=%s nave=%s\n" "$NODE_VERSION" "$USE_NVM" "$USE_NAVE"' >> "$fixture"
  mkdir "$BATS_TEST_TMPDIR/empty"
  installed=v18.20.0
  npm_path=/fixture/npm
  modules=example-cli
}

preflight() {
  run --separate-stderr env -i HOME="$BATS_TEST_TMPDIR" PREFIX="$BATS_TEST_TMPDIR/prefix" \
    PATH="$BATS_TEST_TMPDIR/empty" installed="$installed" npm_path="$npm_path" modules="$modules" \
    "$BASH" --noprofile --norc "$fixture" "$@"
}

# Bash 3.2 can continue after a failed [[ ... ]] before the last assertion.
# Return explicitly so a later successful check cannot conceal a failure.
@test "No at the first question stops before the npm summary" {
  preflight 22 <<< 2
  [ "$status" -eq 0 ]
  [[ "$output" == *"replace it with Node.js version 22"* ]] || return 1
  [[ "$output" != *"reinstalling Node"* ]] || return 1
  [[ "$output" != *READY* ]] || return 1
}

@test "Yes to replacing node is not consent to reinstall the listed modules" {
  preflight 22 <<< $'1\n2'
  [ "$status" -eq 0 ]
  [[ "$output" == *"replace it with Node.js version 22"*example-cli* ]] || return 1
  [[ "$output" != *READY* ]] || return 1
}

@test "rejecting the empty-list warning stops even after an initial Yes" {
  modules=""
  preflight <<< $'1\n2'
  [ "$status" -eq 0 ]
  [[ "$output" == *"did not find any global node modules"* ]] || return 1
  [[ "$output" != *READY* ]] || return 1
}

@test "invalid input at the second question can still be followed by No" {
  preflight <<< $'1\n9\n2'
  [ "$status" -eq 0 ]
  [[ "$output" == *example-cli* ]] || return 1
  [[ "$output" != *READY* ]] || return 1
}

@test "two explicit Yes answers reach the marker with the installed version" {
  preflight --nave <<< $'1\n1'
  [ "$status" -eq 0 ]
  [[ "$output" == *example-cli*"READY v18.20.0 nvm=0 nave=1" ]] || return 1
}

@test "npm alone still asks for consent" {
  installed=""
  preflight <<< 2
  [ "$status" -eq 0 ]
  [[ "$output" == *example-cli* ]] || return 1
  [[ "$output" != *"Found Node.js"* ]] || return 1
  [[ "$output" != *READY* ]] || return 1
}

@test "node alone needs only the version confirmation" {
  npm_path=""
  preflight 22 <<< $'1\n2'
  [ "$status" -eq 0 ]
  [[ "$output" == *"Installing Node, npm."*"READY 22 nvm=1 nave=0" ]] || return 1
  [[ "$output" != *"global node modules"* ]] || return 1
}

@test "a fresh install does not consume the queued No" {
  installed=""
  npm_path=""
  preflight <<< 2
  [ "$status" -eq 0 ]
  [[ "$output" == *"READY 5 nvm=1 nave=0" ]] || return 1
  [[ "$output" != *"Would you like"* ]] || return 1
}

@test "force bypasses both questions without overriding the requested version" {
  preflight --force 20 <<< $'2\n2'
  [ "$status" -eq 0 ]
  [[ "$output" == *"READY 20 nvm=1 nave=0" ]] || return 1
  [[ "$output" != *"Would you like"* ]] || return 1
}

@test "unknown options report usage only on stderr before any confirmation" {
  preflight --unknown <<< 1
  [ "$status" -eq 1 ]
  [ -z "$output" ]
  [[ "$stderr" == *"Unknown option"*"--unknown"*"Usage:"* ]] || return 1
}

@test "the fixture builder refuses an input with no cleanup boundary" {
  awk '/^if \(\( \$USE_NVM \)\); then$/ {exit} {print}' \
    "$BATS_TEST_DIRNAME/../node-reinstall" > "$BATS_TEST_TMPDIR/truncated"
  run extract_preflight "$BATS_TEST_TMPDIR/truncated"
  [ "$status" -eq 1 ]
  [[ "$output" == *"Unexpected preflight layout"* ]] || return 1
}
