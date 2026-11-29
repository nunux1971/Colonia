#!/bin/sh
printf '\033c\033]0;%s\a' Nouveau Monde
base_path="$(dirname "$(realpath "$0")")"
"$base_path/Nouveau Monde.x86_64" "$@"
