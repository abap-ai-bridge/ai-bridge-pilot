#!/usr/bin/env python3
"""Acceptance test of the pilot against a running system. Python standard library only, read-only.

Environment variables:
  AIB_URL                    address including the access point, e.g. https://host:50001/sap/bc/http/sap/zaib_mcp/demo?sap-client=001
  AIB_USER_A, AIB_PASS_A     may use the tool and sales organization 1000
  AIB_USER_B, AIB_PASS_B     may not use the tool (no authorization ZAIB_TOOL)
  AIB_USER_C, AIB_PASS_C     may use the tool and sales organization 2000
  SSL_CERT_FILE              certificate of your own CA, if needed
"""
import base64
import json
import os
import sys
import time
import urllib.error
import urllib.request

VERSION = "2026-07-28"
TOOL = "demo_order_search"
failed = 0


class NoRedirect(urllib.request.HTTPRedirectHandler):
    """Otherwise the credentials would follow a redirect."""

    def redirect_request(self, *args):
        return None


OPENER = urllib.request.build_opener(NoRedirect)


def send(user, body, headers):
    token = base64.b64encode(f"{os.environ['AIB_USER_' + user]}:{os.environ['AIB_PASS_' + user]}".encode()).decode()
    request = urllib.request.Request(os.environ["AIB_URL"], json.dumps(body).encode(), {
        "Authorization": "Basic " + token, "Content-Type": "application/json",
        "Accept": "application/json, text/event-stream", **headers}, method="POST")
    try:
        with OPENER.open(request, timeout=60) as response:
            status, raw = response.status, response.read()
    except urllib.error.HTTPError as error:
        status, raw = error.code, error.read()
    try:
        return status, json.loads(raw)
    except ValueError:
        return status, {"no_json": raw[:300].decode("utf-8", "replace")}


def rpc(user, method, params=None, headers=None):
    params = dict(params or {}, _meta={
        "io.modelcontextprotocol/protocolVersion": VERSION,
        "io.modelcontextprotocol/clientInfo": {"name": "acceptance", "version": "1"},
        "io.modelcontextprotocol/clientCapabilities": {}})
    base = {"MCP-Protocol-Version": VERSION, "Mcp-Method": method}
    if "name" in params:
        base["Mcp-Name"] = params["name"]
    return send(user, {"jsonrpc": "2.0", "id": 1, "method": method, "params": params}, {**base, **(headers or {})})


def call(user, arguments, headers=None):
    return rpc(user, "tools/call", {"name": TOOL, "arguments": arguments}, headers)


def check(text, ok, detail=""):
    global failed
    print(("OK      " if ok else "FAILED  ") + text + ("" if ok else f"\n        {str(detail)[:600]}"))
    failed += not ok


def orders(answer):
    return sorted(row["salesOrder"] for row in answer[1]["result"]["structuredContent"]["rows"])


def tools(answer):
    return [tool["name"] for tool in answer[1]["result"]["tools"]]


def guarded(text, answer, test):
    try:
        check(text, test(answer), answer)
    except (KeyError, TypeError, IndexError):
        check(text, False, answer)


def main():
    if not all(os.environ.get(name) for name in ("AIB_URL", "AIB_USER_A", "AIB_PASS_A")):
        sys.exit(__doc__)
    guarded("server/discover names " + VERSION, rpc("A", "server/discover"),
            lambda a: a[0] == 200 and VERSION in a[1]["result"]["supportedVersions"])
    guarded("A sees the tool", rpc("A", "tools/list"), lambda a: tools(a) == [TOOL])
    guarded("A gets only orders of sales organization 1000", call("A", {"soldToParty": "17"}),
            lambda a: orders(a) == ["101", "102"])
    guarded("Missing mandatory filter is a tool error", call("A", {}),
            lambda a: a[0] == 200 and a[1]["result"]["isError"] is True)
    guarded("Unknown filter is rejected", call("A", {"soldToParty": "17", "x' OR 1 = 1": "1"}),
            lambda a: a[1]["result"]["isError"] is True)
    guarded("Quote inside a value stays a value", call("A", {"soldToParty": "1' OR '1'='1"[:10]}),
            lambda a: orders(a) == [])
    guarded("Headers and body must match",
            call("A", {"soldToParty": "17"}, {"Mcp-Name": "other_tool"}),
            lambda a: a[0] == 400 and a[1]["error"]["code"] == -32020)
    guarded("Foreign origin is rejected", rpc("A", "tools/list", headers={"Origin": "https://evil.example"}),
            lambda a: a[0] == 403)
    guarded("Current clients (initialize) get through",
            send("A", {"jsonrpc": "2.0", "id": 1, "method": "initialize", "params": {
                "protocolVersion": "2025-11-25", "capabilities": {},
                "clientInfo": {"name": "acceptance", "version": "1"}}}, {}),
            lambda a: a[0] == 200 and a[1]["result"]["protocolVersion"] == "2025-11-25")
    if os.environ.get("AIB_USER_B"):
        guarded("B sees no tool", rpc("B", "tools/list"), lambda a: tools(a) == [])
        guarded("B cannot call it either", call("B", {"soldToParty": "17"}),
                lambda a: a[1]["error"]["message"] == "Unknown tool: " + TOOL)
    else:
        print("MISSING User B: tool authorization not checked")
    if os.environ.get("AIB_USER_C"):
        guarded("C gets other rows with the same call (DCL)", call("C", {"soldToParty": "17"}),
                lambda a: orders(a) == ["201"])
        guarded("JPY amount is not off by a factor of 100", call("C", {"soldToParty": "17"}),
                lambda a: a[1]["result"]["structuredContent"]["rows"][0]["netAmount"] in ("120000", "120000.00"))
    else:
        print("MISSING User C: data authorization (DCL) and JPY amount not checked")
    times = []
    for _ in range(10):
        start = time.perf_counter()
        call("A", {"soldToParty": "17"})
        times.append((time.perf_counter() - start) * 1000)
    print(f"Response time per call: median {sorted(times)[5]:.0f} ms, maximum {max(times):.0f} ms")
    print("Now check table ZAIB_AUDIT: one row with TS_END per call, for B with REASON 5.")
    sys.exit(1 if failed else 0)


main()
