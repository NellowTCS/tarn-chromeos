#!/usr/bin/env bash
curl -s --max-time 2 http://127.0.0.1:8777/status >/dev/null 2>&1 && exit 0
nohup python3 /usr/local/tmp/tarn/tarnd.py > /tmp/tarnd.log 2>&1 &
