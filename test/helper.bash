setup() {
  sandbox="$BATS_TEST_TMPDIR"
  mkdir -p "$sandbox"/{bin,home,prefix}
  log="$sandbox/calls"
  : > "$log"

  # Only text processing is real. Never forward a sudo, installer or removal.
  for cmd in grep xargs basename sed ls wc; do
    ln -s "$(command -v "$cmd")" "$sandbox/bin/$cmd"
  done
  cat > "$sandbox/mock" <<'MOCK'
#!/bin/bash
cmd=${0##*/}
printf '%s\n' "$cmd $*" >> "$CALLS"
case "$cmd" in
  node)  [[ -n $NODE ]] && echo "$NODE" ;;
  which) [[ $1 = npm && $HAS_NPM = yes ]] && echo "$PATH/npm" ;;
  npm)   if [[ $1 = -g ]]; then printf '%s\n' "$MODULES"; fi ;;
  curl)  if [[ $* = *releases/latest ]]; then echo '{"tag_name":"v0.40.1"}'; fi ;;
esac
MOCK
  chmod +x "$sandbox/mock"
  for cmd in node which npm curl sudo rm bash nvm nave; do
    ln -s "$sandbox/mock" "$sandbox/bin/$cmd"
  done
  installed='' has_npm=no modules='' answers=''
}

invoke() {
  # Bypass shell initializers, exported functions and the host's PATH.
  run env -i PATH="$sandbox/bin" HOME="$sandbox/home" PREFIX="$sandbox/prefix" \
    CALLS="$log" NODE="$installed" HAS_NPM="$has_npm" MODULES="$modules" \
    /bin/bash "$BATS_TEST_DIRNAME/../node-reinstall" "$@" <<< "$answers"
}

called() { grep -Fxq -- "$1" "$log"; }

absent() {
  if grep -E -- "$1" "$log"; then
    echo "Unexpected command in $log" >&2
    return 1
  fi
}
