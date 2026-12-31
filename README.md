# ABAP AI Bridge: Pilot

One read-only tool that runs through all layers of an MCP server inside the ABAP stack. It targets ABAP Platform 2023 (7.58) with ABAP Cloud and MCP protocol version 2026-07-28. Older clients connect through `initialize` (2025-11-25, 2025-06-18).

> **Replaced, do not install.** The pilot has done its job. The code lives on in [ai-bridge-base](https://github.com/abap-ai-bridge/ai-bridge-base) and [ai-bridge-mcp](https://github.com/abap-ai-bridge/ai-bridge-mcp), which use the same object names and cannot be installed next to it. The acceptance test with three users was done there and passed in December 2026. Everything below describes the state of 29 December 2026.

**Status:** finished prototype. Installed on one ABAP Platform 2023 system, a tool call over HTTP worked there. The acceptance test with three users was not done with the pilot. See below for what has been checked.

## What the pilot shows

| Layer | Package | Content |
| --- | --- | --- |
| HTTP entry point | `ZAIB_PILOT_CLOUD` | `ZCL_AIB_HTTP`, commit and rollback (`ZCL_AIB_TX`) and the view handler `ZCL_AIB_TOOL_VIEW` |
| Protocol | `ZAIB_PILOT_MCP` | `ZCL_AIB_MCP_PROTOCOL`, knows neither HTTP classes nor tools |
| Adapter | `ZAIB_PILOT_ADAPTER` | connects the protocol and the tool layer |
| Tool layer | `ZAIB_PILOT_BASE` | catalog, authorization, call chain, audit. Does not know MCP |
| JSON | `ZAIB_PILOT_JSON` | reading and writing without `/UI2/CL_JSON` (released only from 2023 FPS02) |
| Pilot tool | `ZAIB_PILOT_DEMO` | `demo_order_search` on the view `ZC_AIB_DEMOORDER` with DCL and four demo orders |

`JSON`, `BASE`, `MCP` and `ADAPTER` use ABAP 7.40 SP08 syntax. They are the foundation for a later legacy package.

Deliberately left out: writing tools, approval per agent, rate limits, user confirmation, processes and outbound calls, a maintenance UI, OAuth.

## Conventions

- Tables, authorization objects and packages start with `ZAIB_`, CDS views with `ZI_AIB_`, `ZR_AIB_` or `ZC_AIB_` (`ZR_AIB_<Name>TP` in a RAP business object), classes with `ZCL_AIB_`, interfaces with `ZIF_AIB_`, exceptions with `ZCX_AIB_`.
- Variables, parameters and attributes have no prefixes. Local types keep `ty_` and `tt_`, local test classes `ltcl_` and `ltd_`.
- Everything is in English, including the original language of the objects. abapGit folder logic is `FULL`.

## Installation

You need the [abapgit-installation-kit](https://github.com/brandeis-consulting/abapgit-installation-kit) with the developer version of abapGit. According to its README the kit is tested on ABAP Platform 2025, **not on 7.58**. So do a test run first.

1. Create a root package with language version *ABAP for Cloud Development*, for example `ZAIB`. It must be the package **above** `ZAIB_PILOT`, not `ZAIB_PILOT` itself: the kit creates that one and stops if it is entered as root package.
2. In report `ZAIK_INSTALL_AND_REPAIR` enter `https://github.com/abap-ai-bridge/ai-bridge-pilot` as entry repository, do a test run, then the real run with "Run all steps". A private repository needs the one-time [setup](https://github.com/brandeis-consulting/abapgit-installation-kit/blob/main/docs/private-repositories.md) first.
3. The kit creates package `ZAIB_PILOT` and then starts `ZCL_AIB_PILOT_SETUP`. The class writes configuration and demo data. It can run as often as you like, also in ADT with F9.
4. **Create the HTTP service manually:** in ADT, package `ZAIB_PILOT_CLOUD`, create HTTP service `ZAIB_MCP` with handler class `ZCL_AIB_HTTP` and activate it. On-premise also press **Publish Locally** in the ADT editor of the service. The button gives no feedback and stays visible, ADT does not show whether the service is enabled. Table `UCONHTTPSERVACT` tells: it needs an entry `ZAIB_MCP` with `ACTIVE` set. And `SICF` never shows a node for the service: the generic handler of `/sap/bc/http` finds it by name. If calls still end with `403 Service cannot be reached`, enable the service in transaction `UCON_HTTP_SERVICES`, then check that the nodes `/sap/bc/http` and, if it exists, `/sap/bc/http/sap` are active in `SICF`. Then add the service to the repository with abapGit, so the next system does not need this step. A handwritten file would have been a guess, that is why it is missing.
5. Create roles:

| User | `ZAIB_TOOL` (`ZAIB_TSET` / `ZAIB_TNAM` / `ACTVT`) | `ZAIB_DEMO` (`ZAIB_VKORG` / `ACTVT`) |
| --- | --- | --- |
| A | `DEMO` / `DEMO_ORDER_SEARCH` / `03` | `1000` / `03` |
| B | none | none |
| C | `DEMO` / `DEMO_ORDER_SEARCH` / `03` | `2000` / `03` |

All three also need the start authorization for the HTTP service. `STAUTHTRACE` shows the values the system asks for. Maintain `ZAIB_TNAM` in upper case, the check converts the tool name. A, B and C must not have `SAP_ALL`, otherwise the test proves nothing.

Uninstall with the kit. Configuration, demo data and audit rows are lost together with the tables.

### ABAP Cloud Developer Trial 2023

This is the intended first test system (`sapse/abap-cloud-developer-trial:2023`).

- It contains no S/4HANA. The pilot brings its own demo table and runs there, the [sales order example](#sales-order-example) does not.
- All SAP classes and interfaces the pilot uses are released in SAP's lists for 2023 from the initial shipment stack on. These are the lists for S/4HANA Private Edition, SAP publishes none for the trial. The support package level of the trial is not documented, look it up under *System > Status*. For the pilot it should not matter.
- Client is `001`, HTTP port `50000`, HTTPS port `50001`. The HTTPS certificate is self-signed. For the acceptance script export it and set `SSL_CERT_FILE`, or use HTTP as long as the container runs on your own machine.
- Do not use `DEVELOPER` as test user A, B or C. On the 2025 trial that user has `SAP_ALL`, on 2023 this is likely. Create three users of your own.
- The JPY check needs the entry for JPY in table `TCURX`. Whether the trial delivers it is unknown.

## Acceptance test

`test/acceptance.py` needs only Python 3 and does not change any business data. PowerShell:

```powershell
$env:AIB_URL = "https://<host>:<port>/sap/bc/http/sap/zaib_mcp/demo?sap-client=001"
$env:AIB_USER_A = "..."; $env:AIB_PASS_A = "..."   # same for B and C
python test/acceptance.py
```

ADT shows the exact address at the HTTP service, append the access point `/demo`.

The pilot has succeeded when

1. all objects are active, ATC reports nothing with the cloud check variant and the 36 unit tests are green,
2. the script finishes without `FAILED` and without `MISSING`: B does not see the tool and cannot call it, A and C get different rows with the same call, the JPY amount is 120000,
3. `ZAIB_AUDIT` has one row with `TS_END` per tool call, the one of B with `REASON` 5,
4. a real client uses the tool, for example Claude Code:

```powershell
claude mcp add --transport http abap $env:AIB_URL --header "Authorization: Basic <Base64 of user:password>"
```

Basic authentication is meant only for testing in a development system, Claude Code stores the header in plain text.

## Checked and open

Checked outside SAP (abaplint, transpiler on Node.js with SQLite):

- abaplint without findings against 7.58, against ABAP Cloud and, for the shared layers, against 7.40 SP08
- 36 unit tests green
- calls over HTTP with the official MCP client 2.6.0 in both protocol versions
- `test/acceptance.py` completely green. Filtering by sales organization and the JPY conversion were **simulated** there, so they are not proven

Checked on ABAP Platform 2023, with one user:

- import with the installation kit, syntax check without errors, unit tests green
- `tools/call` over HTTP with version 2025-11-25 returns the demo orders, so the access point in the path arrives
- the JPY amount is 120000, so `curr_to_decfloat_amount` and the cast in the view work
- a `POST` with Basic authentication needs no CSRF token
- the DCL also filters in the dynamic `SELECT` of the view handler. `ZCL_AIB_DEMO_ACCESS_TEST` proves it with simulated role authorizations: one sales organization, the other one, none, wrong activity

Still open:

- the check of `ZAIB_TOOL` for a user without it
- a real MCP client and version 2026-07-28 against the SAP system
- the origin comparison behind a reverse proxy
- the audit rows in `ZAIB_AUDIT`, and with them `COMMIT WORK` and `ROLLBACK WORK` in the HTTP handler under ABAP Cloud

## Development

Needs Node.js 24, no SAP system:

```
npm ci
npm run lint   # ABAP Cloud, then the shared layers against 7.40 SP08
npm run unit   # ABAP Unit tests, transpiled to JavaScript, with SQLite
```

GitHub Actions runs both on every push. Access control, client handling and real authorizations can only be tested in the system, so the tests in `ZAIB_PILOT_DEMO` are left out here.

## Sales order example

`examples/sales-order` contains the same kind of tool on `I_SalesOrder` (`sales_order_search`, access point `sales`). It runs only on S/4HANA and is not installed with the pilot. Create view, DCL and class in ADT, then start `ZCL_AIB_SD_SETUP` with F9. The role also needs `V_VBAK_VKO` and `V_VBAK_AAT` with activity 03.

## License

Apache 2.0, see [LICENSE](LICENSE).
