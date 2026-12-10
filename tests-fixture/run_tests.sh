#!/usr/bin/env bash
set -euo pipefail

python3 -m pip install --quiet pytest
python3 -m pytest tests -v
