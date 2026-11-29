#!/usr/bin/env bash
# Compile the report into build/main.pdf.
#   ./build.sh         build
#   ./build.sh clean   delete build/
# A local latexmk is used when there is one; otherwise the texlive/texlive Docker image.
set -euo pipefail
cd "$(dirname "$0")"

if [[ "${1:-}" == "clean" ]]; then
  rm -rf build
  echo "build/ deleted"
  exit 0
fi

if command -v latexmk >/dev/null 2>&1; then
  latexmk main.tex
elif command -v docker >/dev/null 2>&1; then
  # Without MSYS_NO_PATHCONV, Git Bash on Windows turns "/doc" into a Windows path
  MSYS_NO_PATHCONV=1 docker run --rm -v "$PWD:/doc" -w /doc texlive/texlive:latest latexmk main.tex
else
  echo "Found neither latexmk nor docker: install TeX Live (or MiKTeX) or Docker Desktop." >&2
  exit 1
fi
echo "PDF ready: build/main.pdf"
