#!/usr/bin/env bash
# Install the wheel for one interpreter into a pristine python:<version>-trixie container (no
# compilers, no repository sources on the path), then run the Python test suite against it. This is
# what a team installing from PyPI gets, so it catches missing/unresolvable robotpy libraries.
#
#   docker/test-wheel.sh [python version, default 3.14]
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
pyver="${1:-3.14}"
tag="cp${pyver/./}"
ls "$root"/dist/*-"$tag"-"$tag"-*.whl >/dev/null

docker run --rm -v "$root:/work:ro" -e "WHEEL_TAG=$tag" -w /tmp "python:${pyver}-trixie" bash -c '
set -euo pipefail
python -m venv /tmp/v && . /tmp/v/bin/activate
pip install -q --pre /work/dist/*-"$WHEEL_TAG"-"$WHEEL_TAG"-*.whl pytest pytest-cov
pip list 2>/dev/null | grep -i -E "^(cpy6107|wpilib) "
python -c "import cpy6107; print(cpy6107.__file__)"
cp -r /work/tests/python /tmp/t && cd /tmp/t
python -m pytest -q -p no:cacheprovider --no-cov .
'
