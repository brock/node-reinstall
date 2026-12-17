# Run only under cli.bats with a private HOME and a three-command PATH.
[[ -n "$HOME" && "$PATH" == "$HOME/bin" && "$PREFIX" == "$HOME/prefix" ]] || exit 91

node() { echo v18.0.0; }
which() { [[ "$1" == npm ]] && echo "$HOME/bin/npm"; }
npm() {
  [[ "$*" == "-g list --depth 0 --parseable" ]] || return 91
  echo "inventory status=$INVENTORY_STATUS" >&2
  echo "$PREFIX/lib/node_modules/demo-package"
  return "$INVENTORY_STATUS"
}

# Do not dispatch anything to sudo, even on the success path.
sudo() {
  if [[ "$*" == "-v" ]]; then
    echo "sudo preflight"
    return 0
  fi
  echo "blocked sudo $*"
  exit 90
}

source "${BASH_SOURCE[0]%/*}/../node-reinstall"
