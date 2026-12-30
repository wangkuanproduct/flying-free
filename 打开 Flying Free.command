#!/bin/zsh
set -e
cd "$(dirname "$0")"
if [[ ! -x "$PWD/app/build/FlyingFree.app/Contents/MacOS/FlyingFree" ]]; then
    echo "请先在项目目录执行 make app-adhoc，再打开 Flying Free。"
    exit 1
fi
open "$PWD/app/build/FlyingFree.app"
