#!/bin/sh
printf '\033c\033]0;%s\a' BigDaddy
base_path="$(dirname "$(realpath "$0")")"
"$base_path/BigDaddy.x86_64" "$@"
