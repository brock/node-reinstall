#!/usr/bin/env bats
load helper

@test "help exits before setup" {
  invoke --help
  [ "$status" -eq 0 ]
  [[ $output == *Usage:* && $output == *--nave* ]]
  [ ! -s "$log" ]
}

@test "both version switches print only the program version" {
  for flag in -v --version; do
    invoke "$flag"
    [ "$status" -eq 0 ]
    [[ $output =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]
  done
  [ ! -s "$log" ]
}

@test "invalid options print a diagnostic before sudo" {
  invoke --unknown
  [ "$status" -eq 1 ]
  [[ $output == *"Unknown option"* && $output == *--unknown* ]]
  [ ! -s "$log" ]
}

@test "fresh install selects the default version and nvm" {
  invoke
  [ "$status" -eq 0 ]
  called "nvm install 5"
  called "nvm alias default 5"
  absent '^npm '
}

@test "declining the first prompt stops before removal or downloads" {
  installed=v18.0.0 answers=2
  invoke
  [ "$status" -eq 0 ]
  [[ $output == *"already installed"* ]]
  absent '^(sudo rm|rm|curl|nvm|nave) '
}

@test "accepting keeps the installed version unless overridden" {
  installed=v18.0.0 answers=1
  invoke --nvm
  [ "$status" -eq 0 ]
  called "nvm install $installed"
  called "nvm alias default $installed"
}

@test "force skips prompts, explicit version wins, last manager wins" {
  installed=v18.0.0 answers=2
  invoke --nvm --nave --force 20
  [ "$status" -eq 0 ]
  [[ $output != *"Would you like"* ]]
  called "nave usemain 20"
  called "sudo rm -rf $sandbox/home/.nave"
  absent '^nvm '
}

@test "empty module list warns and the second prompt can still cancel" {
  installed=v18.0.0 has_npm=yes modules=/prefix/lib answers=$'1\n2'
  invoke
  [ "$status" -eq 0 ]
  [[ $output == *"did not find any global node modules"* ]]
  called "npm -g list --depth 0 --parseable"
  absent '^(sudo rm|rm|curl|nvm|nave) '
}

@test "one discovered global package is reinstalled" {
  has_npm=yes modules=/prefix/lib/node_modules/eslint
  invoke -f 22
  [ "$status" -eq 0 ]
  called "nvm install 22"
  called "npm install --global eslint"
}

@test "a populated HOME triggers the directory check before removal" {
  mkdir "$sandbox/home/lib"
  touch "$sandbox/home/lib/"{one,two}
  answers=2
  invoke
  [ "$status" -eq 0 ]
  [[ $output == *"has files or directories"* ]]
  absent '^(rm|curl|nvm|nave) '
}
