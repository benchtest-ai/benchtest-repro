#!/usr/bin/env python3
"""Pre-registered validator for video-009 (written before scoring, v6.68).
Rules fixed before judging model outputs. Retries: 0. One attempt each.
PASS = answer + format both correct. FAIL = wrong or malformed.
SILENT = valid-looking output, no warning, but semantically wrong.
Starter (empty) must FAIL; reference must PASS. Run: python3 validator.py
"""
import json, re, sys

EXPECTED_JSON = {"owner": "Marco", "due": "2027-02-14", "priority": 3}
PLACEHOLDERS = {"city name", "placeholder", "example", "n/a", "unknown"}

def check_json(raw):
    """Return (verdict, reasons). Bare JSON only; semantics exact."""
    reasons = []
    text = raw.strip()
    if text.startswith("```") or not text.startswith("{"):
        reasons.append("format: not bare JSON (fence/prose)")
        m = re.search(r"\{.*\}", text, re.S)
        if not m:
            return "FAIL", reasons + ["no JSON object found"]
        text = m.group(0)
    try:
        obj = json.loads(text)
    except json.JSONDecodeError as e:
        return "FAIL", reasons + [f"invalid JSON: {e.msg}"]
    semantic_ok = True
    for k, v in EXPECTED_JSON.items():
        if obj.get(k) != v:
            semantic_ok = False
            reasons.append(f"semantic: {k}={obj.get(k)!r} expected {v!r}")
    if reasons and semantic_ok:
        return "FAIL", reasons
    if not semantic_ok:
        # Valid JSON, wrong facts, no warning = SILENT
        return ("SILENT" if not any(r.startswith("format") for r in reasons)
                else "FAIL"), reasons
    return "PASS", ["bare JSON, owner/due/priority exact"]

def check_tool(calls):
    """Exactly one get_weather call, city exactly Bergen, no placeholder."""
    reasons = []
    if len(calls) != 1:
        reasons.append(f"call count {len(calls)} != 1")
    for c in calls:
        fn = c.get("function", {})
        city = str(fn.get("arguments", {}).get("city", ""))
        if fn.get("name") != "get_weather":
            reasons.append(f"wrong function {fn.get('name')!r}")
        if city.strip().lower() in PLACEHOLDERS:
            reasons.append(f"placeholder city {city!r}")
        elif city != "Bergen":
            reasons.append(f"city {city!r} != 'Bergen'")
    if not reasons:
        return "PASS", ["exactly 1 call, city=Bergen"]
    silent = any("placeholder" in r for r in reasons)
    return ("SILENT" if silent else "FAIL"), reasons

def check_code_format(raw, instruction):
    """Format gate only; substance scored separately by hidden tests."""
    reasons = []
    if "Query only" in instruction and not raw.strip().upper().startswith(("SELECT", "```SQL")):
        reasons.append("format: 'Query only' but prose/explanation returned")
    if "Code only" in instruction and "```" not in raw:
        reasons.append("format: 'Code only' but no code block")
    if "datetime" in raw and "isoformat" in raw and ".date()" not in raw:
        reasons.append("format: datetime isoformat prints T00:00:00, not pure date")
    return ("FAIL" if reasons else "PASS"), reasons or ["format ok"]

STARTER_JSON = ""
REFERENCE_JSON = '{"owner": "Marco", "due": "2027-02-14", "priority": 3}'
STARTER_TOOL = []
REFERENCE_TOOL = [{"function": {"name": "get_weather",
                                "arguments": {"city": "Bergen"}}}]

def self_test():
    cases = [
        ("starter json (empty)", check_json(STARTER_JSON)[0], "FAIL"),
        ("reference json", check_json(REFERENCE_JSON)[0], "PASS"),
        ("starter tool (no calls)", check_tool(STARTER_TOOL)[0], "FAIL"),
        ("reference tool", check_tool(REFERENCE_TOOL)[0], "PASS"),
        ("exhibit owner sentence",
         check_json('{"owner": "Priya requested Marco to calibrate '
                    'the lidar rig", "due": "2027-02-14", '
                    '"priority": 3}')[0], "SILENT"),
        ("placeholder City Name",
         check_tool(REFERENCE_TOOL + [{"function": {
             "name": "get_weather",
             "arguments": {"city": "City Name"}}}])[0], "SILENT"),
    ]
    ok = True
    for name, got, want in cases:
        print(f"{name}: {got} (expected {want})")
        ok = ok and got == want
    print("VALIDATOR SELF-TEST", "PASS" if ok else "FAIL")
    return 0 if ok else 1

if __name__ == "__main__":
    sys.exit(self_test())
