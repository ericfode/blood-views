#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")"
export PATH="$HOME/.blood/bin:$PATH"

if git grep --untracked -nE '(^|[^:"])//' -- '*.blood'; then
  echo "gate: comments are forbidden" >&2
  exit 1
fi

if ! diff <(sed -n '/^```blood$/,/^```$/p' README.md | sed '1d;$d') <(tail -n +3 pkg/views/example_tests.blood); then
  echo "gate: the README example differs from pkg/views/example_tests.blood" >&2
  exit 1
fi

blood test
blood check
blood lint
echo "gate ok ($(blood --version))"
