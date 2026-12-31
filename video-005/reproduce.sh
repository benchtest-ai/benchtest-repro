#!/usr/bin/env bash
# BenchTest AI — video-005 offline local AI reproduction pack
# Reproduces: llama.cpp b13368 + Qwen2.5-1.5B-Instruct Q4_K_M GGUF,
# 8 scored tasks + 1 speed sample, temp 0, seed 42, inside a Linux
# network namespace (unshare -rn, loopback only, zero routes).
#
# Download URLs are intentionally NOT hard-coded: the local production
# records (test-log.md / README.md) do not contain the original download
# URLs, so this script refuses to invent them. Either point LLAMA_DIR /
# MODEL_PATH at existing local copies, or fill LLAMA_CPP_URL / MODEL_URL
# with the official upstream sources yourself before running for real.
#
# Usage:
#   ./reproduce.sh --dry-run     # print plan + check local files, no download, no inference
#   ./reproduce.sh               # full run (downloads only if URLs are set and files missing)
#   ./reproduce.sh --bench-only  # only llama-bench pp512/tg128 (still inside namespace)
#
# Env overrides:
#   LLAMA_DIR     dir containing llama-server / llama-bench (default: ../../video-005-offline/tools/llama-b13368 if present, else ./tools/llama-b13368)
#   MODEL_PATH    path to the GGUF model (default: ../../video-005-offline/models/qwen2.5-1.5b-instruct-q4_k_m.gguf if present, else ./models/...)
#   LLAMA_CPP_URL official llama.cpp b13368 Ubuntu x64 tarball URL (MUST fill from official source; empty = never download)
#   MODEL_URL     official Qwen2.5-1.5B-Instruct Q4_K_M GGUF URL (MUST fill from official source; empty = never download)
#   OUT_JSON      results output path (default: ./results-repro.json)
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MODEL_SHA256="6a1a2eb6d15622bf3c96857206351ba97e1af16c30d7a74ee38970e434e9407e"
MODEL_BYTES="1117320736"
LLAMA_TARBALL_BYTES="24501903"
PORT="18080"
THREADS="4"
CTX="4096"
DRY_RUN=0
BENCH_ONLY=0

for arg in "$@"; do
  case "$arg" in
    --dry-run) DRY_RUN=1 ;;
    --bench-only) BENCH_ONLY=1 ;;
    -h|--help)
      sed -n '2,30p' "${BASH_SOURCE[0]}"
      exit 0
      ;;
    *)
      echo "Unknown argument: $arg (use --dry-run, --bench-only, --help)" >&2
      exit 2
      ;;
  esac
done

# --- resolve local paths (prefer the original video-005 copies if present) ---
DEFAULT_LLAMA_DIR="$SCRIPT_DIR/../../video-005-offline/tools/llama-b13368"
DEFAULT_MODEL="$SCRIPT_DIR/../../video-005-offline/models/qwen2.5-1.5b-instruct-q4_k_m.gguf"
if [ -z "${LLAMA_DIR:-}" ]; then
  if [ -x "$DEFAULT_LLAMA_DIR/llama-server" ]; then
    LLAMA_DIR="$DEFAULT_LLAMA_DIR"
  else
    LLAMA_DIR="$SCRIPT_DIR/tools/llama-b13368"
  fi
fi
if [ -z "${MODEL_PATH:-}" ]; then
  if [ -f "$DEFAULT_MODEL" ]; then
    MODEL_PATH="$DEFAULT_MODEL"
  else
    MODEL_PATH="$SCRIPT_DIR/models/qwen2.5-1.5b-instruct-q4_k_m.gguf"
  fi
fi
LLAMA_CPP_URL="${LLAMA_CPP_URL:-}"
MODEL_URL="${MODEL_URL:-}"
OUT_JSON="${OUT_JSON:-$SCRIPT_DIR/results-repro.json}"
PROMPTS_JSON="$SCRIPT_DIR/prompts.json"

echo "== BenchTest video-005 reproduction =="
echo "llama dir : $LLAMA_DIR"
echo "model     : $MODEL_PATH"
echo "prompts   : $PROMPTS_JSON"
echo "output    : $OUT_JSON"
echo "server    : llama-server --host 127.0.0.1 --port $PORT -t $THREADS -c $CTX --no-webui"
echo "requests  : temperature 0, seed 42, per-task max_tokens from prompts.json"
echo "bench     : llama-bench -m <model> -t $THREADS -p 512 -n 128"
echo "isolation : unshare -rn (network namespace, loopback only, zero routes)"

if [ ! -f "$PROMPTS_JSON" ]; then
  echo "ERROR: prompts.json not found next to this script." >&2
  exit 1
fi

# --- check / download phase (network allowed ONLY here, never during inference) ---
need_download=0
if [ ! -x "$LLAMA_DIR/llama-server" ] || [ ! -x "$LLAMA_DIR/llama-bench" ]; then
  echo "llama.cpp binaries: MISSING in $LLAMA_DIR"
  need_download=1
else
  echo "llama.cpp binaries: present (llama-server, llama-bench)"
fi
if [ ! -f "$MODEL_PATH" ]; then
  echo "model GGUF: MISSING at $MODEL_PATH"
  need_download=1
else
  echo "model GGUF: present"
fi

if [ "$need_download" -eq 1 ]; then
  if [ "$DRY_RUN" -eq 1 ]; then
    echo "[dry-run] Would download missing pieces, but URLs are not hard-coded."
    echo "[dry-run] Fill LLAMA_CPP_URL / MODEL_URL from the OFFICIAL upstream sources"
    echo "[dry-run] (llama.cpp b13368 Ubuntu x64 tarball, $LLAMA_TARBALL_BYTES bytes;"
    echo "[dry-run]  Qwen2.5-1.5B-Instruct Q4_K_M GGUF, $MODEL_BYTES bytes),"
    echo "[dry-run] or set LLAMA_DIR / MODEL_PATH to existing local copies."
  else
    if [ ! -x "$LLAMA_DIR/llama-server" ]; then
      if [ -z "$LLAMA_CPP_URL" ]; then
        echo "ERROR: llama.cpp missing and LLAMA_CPP_URL is empty." >&2
        echo "Fill LLAMA_CPP_URL with the official llama.cpp b13368 release URL; this script will not invent one." >&2
        exit 1
      fi
      mkdir -p "$SCRIPT_DIR/tools"
      echo "Downloading llama.cpp tarball from LLAMA_CPP_URL ..."
      curl -fL "$LLAMA_CPP_URL" -o "$SCRIPT_DIR/tools/llama.tar.gz"
      mkdir -p "$LLAMA_DIR"
      tar -xzf "$SCRIPT_DIR/tools/llama.tar.gz" -C "$LLAMA_DIR" --strip-components=1 || \
        tar -xzf "$SCRIPT_DIR/tools/llama.tar.gz" -C "$LLAMA_DIR"
    fi
    if [ ! -f "$MODEL_PATH" ]; then
      if [ -z "$MODEL_URL" ]; then
        echo "ERROR: model missing and MODEL_URL is empty." >&2
        echo "Fill MODEL_URL with the official Qwen2.5-1.5B-Instruct Q4_K_M GGUF URL; this script will not invent one." >&2
        exit 1
      fi
      mkdir -p "$(dirname "$MODEL_PATH")"
      echo "Downloading model GGUF from MODEL_URL (about 1.12 GB) ..."
      curl -fL "$MODEL_URL" -o "$MODEL_PATH"
    fi
  fi
fi

# --- verify model integrity whenever it exists (also in dry-run) ---
if [ -f "$MODEL_PATH" ]; then
  actual_bytes="$(stat -c%s "$MODEL_PATH")"
  echo "model bytes: $actual_bytes (expected $MODEL_BYTES)"
  if [ "$actual_bytes" != "$MODEL_BYTES" ]; then
    echo "ERROR: model size mismatch." >&2
    exit 1
  fi
  echo "verifying sha256 (reads the full 1.12 GB file) ..."
  actual_sha="$(sha256sum "$MODEL_PATH" | awk '{print $1}')"
  echo "model sha256: $actual_sha"
  if [ "$actual_sha" != "$MODEL_SHA256" ]; then
    echo "ERROR: model sha256 mismatch (expected $MODEL_SHA256)." >&2
    exit 1
  fi
  echo "model sha256: OK"
fi

if [ "$DRY_RUN" -eq 1 ]; then
  echo "[dry-run] Plan only: no download performed, no inference run, no benchmark run."
  echo "[dry-run] Full run would: (1) fetch missing pieces if URLs are set,"
  echo "[dry-run] (2) verify model sha256, (3) enter unshare -rn namespace,"
  echo "[dry-run] (4) bring loopback up, record ip link/route + curl/DNS failure evidence,"
  echo "[dry-run] (5) start llama-server on 127.0.0.1:$PORT (-t $THREADS -c $CTX),"
  echo "[dry-run] (6) POST the 9 prompts from prompts.json (temp 0, seed 42),"
  echo "[dry-run] (7) run llama-bench -t $THREADS -p 512 -n 128, (8) write $OUT_JSON."
  exit 0
fi

command -v unshare >/dev/null 2>&1 || { echo "ERROR: unshare not found (util-linux required)." >&2; exit 1; }
command -v python3 >/dev/null 2>&1 || { echo "ERROR: python3 not found." >&2; exit 1; }

# --- inference phase: everything below runs inside the network namespace ---
# The embedded runner mirrors video-005-offline/run_tests.py: it records net
# evidence, starts llama-server on loopback only, posts each prompt, and
# actually executes the generated is_palindrome code against 5 cases.
export LLAMA_DIR MODEL_PATH PROMPTS_JSON OUT_JSON PORT THREADS CTX BENCH_ONLY
unshare -rn bash -euo pipefail -c '
  ip link set lo up 2>/dev/null || true
  if [ "$BENCH_ONLY" = "1" ]; then
    echo "== llama-bench (inside namespace) =="
    "$LLAMA_DIR/llama-bench" -m "$MODEL_PATH" -t "$THREADS" -p 512 -n 128
    exit 0
  fi
  python3 - <<PYEOF
import json, os, subprocess, sys, time, urllib.request

llama_dir = os.environ["LLAMA_DIR"]
model = os.environ["MODEL_PATH"]
port = int(os.environ["PORT"])

def sh(cmd):
    r = subprocess.run(cmd, shell=True, capture_output=True, text=True, timeout=30)
    return (r.stdout + r.stderr).strip()

pack = json.load(open(os.environ["PROMPTS_JSON"]))
results = {"started": time.strftime("%Y-%m-%dT%H:%M:%S%z"), "net": {
    "ip_link": sh("ip -o link"),
    "ip_route": sh("ip route"),
    "curl_external": sh("curl -sS -m 4 https://example.com -o /dev/null -w \"%{http_code}\" ; echo exit=\$?"),
    "dns": sh("getent hosts example.com ; echo exit=\$?"),
}}
t0 = time.time()
proc = subprocess.Popen(
    [os.path.join(llama_dir, "llama-server"), "-m", model,
     "--host", "127.0.0.1", "--port", str(port),
     "-t", os.environ["THREADS"], "-c", os.environ["CTX"], "--no-webui"],
    stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
ready = None
while time.time() - t0 < 900:
    if proc.poll() is not None:
        break
    try:
        with urllib.request.urlopen(f"http://127.0.0.1:{port}/health", timeout=2) as r:
            if r.status == 200:
                ready = time.time() - t0
                break
    except Exception:
        time.sleep(1)
results["server_ready_s"] = ready
results["ss_listen_during"] = sh("ss -tlnp 2>/dev/null | head -20")
if ready is None:
    proc.kill()
    json.dump(results, open(os.environ["OUT_JSON"], "w"), indent=1)
    print("SERVER FAILED", flush=True)
    sys.exit(1)
print(f"server ready in {ready:.2f}s", flush=True)

results["tasks"] = []
for task in pack["tasks"]:
    body = json.dumps({
        "model": "qwen2.5-1.5b-instruct-q4_k_m",
        "messages": [{"role": "user", "content": task["prompt"]}],
        "temperature": task["temperature"], "seed": task["seed"],
        "max_tokens": task["max_tokens"],
    }).encode()
    req = urllib.request.Request(f"http://127.0.0.1:{port}/v1/chat/completions",
                                 data=body, headers={"Content-Type": "application/json"})
    t1 = time.time()
    with urllib.request.urlopen(req, timeout=900) as r:
        data = json.load(r)
    rec = {"name": task["name"], "prompt": task["prompt"],
           "output": data["choices"][0]["message"]["content"],
           "wall_s": round(time.time() - t1, 2),
           "usage": data.get("usage", {}), "timings": data.get("timings", {})}
    print(task["name"], rec["wall_s"], "s", flush=True)
    results["tasks"].append(rec)

code_out = next((t["output"] for t in results["tasks"] if t["name"] == "code"), "")
code = code_out
if "\`\`\`" in code_out:
    for part in code_out.split("\`\`\`"):
        if "def is_palindrome" in part:
            code = part.replace("python", "", 1).strip()
            break
test_src = code + "\n\ncases = [(\"Racecar\", True), (\"A man, a plan, a canal: Panama\", True), (\"hello\", False), (\"No lemon, no melon\", True), (\"\", True)]\nfor s, want in cases:\n    got = is_palindrome(s)\n    print(repr(s), got, \"OK\" if got == want else f\"WRONG want {want}\")\n"
r = subprocess.run([sys.executable, "-c", test_src], capture_output=True, text=True, timeout=60)
results["code_verification"] = {"stdout": r.stdout, "stderr": r.stderr[-500:], "returncode": r.returncode}
print(r.stdout, flush=True)

proc.terminate()
try:
    proc.wait(timeout=20)
except Exception:
    proc.kill()
results["finished"] = time.strftime("%Y-%m-%dT%H:%M:%S%z")
json.dump(results, open(os.environ["OUT_JSON"], "w"), indent=1)
print("DONE ->", os.environ["OUT_JSON"], flush=True)
PYEOF
  echo "== llama-bench (inside namespace) =="
  "$LLAMA_DIR/llama-bench" -m "$MODEL_PATH" -t "$THREADS" -p 512 -n 128
'
echo "Reproduction run finished. Compare $OUT_JSON against outputs.json + rubric.json."
