#!/bin/bash
# ── Additions for /teamspace/studios/this_studio/.lightning_studio/on_start.sh ──
# Append these lines AFTER the existing OpenClaw gateway start block.

# Utopia data service (self-healing + observability)
mkdir -p /teamspace/studios/this_studio/.utopia-project/.utopia
cd /teamspace/studios/this_studio/.utopia-project && utopia serve -b 2>/dev/null || true

# Utopia runtime for Python (needed by utopia_generate.py)
pip install -q utopia-runtime 2>/dev/null || true
