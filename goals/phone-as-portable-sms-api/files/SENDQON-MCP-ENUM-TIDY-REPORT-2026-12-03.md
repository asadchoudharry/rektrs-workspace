# Sendqon MCP — `list-messages` direction enum tidy (v1.0.3 → v1.0.4)

**Date:** 2026-12-03 · **Lane:** micro-lane (Phase 7 observation, closed)
**Plugin:** `mcp` v1.0.4 · install zip md5 `c15e61292b4ccc9eb0ed0062260b11ca`

## The defect (verified from running code before touching anything)

The Phase 7 lane recorded that `list-messages` declares a `direction` enum the
messages API does not accept. Re-verified on 2026-12-03 from the live systems:

- Plugin schema (local source, DEV and production — all three identical,
  `ToolRegistry.php:163`): `['inbound', 'outbound']`
- API validation (production `MessageController@index`, line 77):
  `'direction' => ['sometimes', Rule::in(['in', 'out'])]`

An MCP client that followed the schema literally was refused by the API's
validator. Proven behaviourally in DEV before the fix was deployed there:
`direction=inbound` returns the API's **422 `validation_failed`** —
*"The selected direction is invalid."* (surfaced in the tool's content
envelope, the ApiTool class's established error shape).

## The fix

One declared value set, in `src/ToolRegistry.php`:

- `list-messages` `direction` enum: `['inbound', 'outbound']` → **`['in', 'out']`**

Version bumped honestly to **1.0.4** in `plugin.json` and in `McpServer`'s
server version; README gained a v1.0.4 note. The rebuilt zip differs from the
v1.0.3 zip in exactly four files (`ToolRegistry.php`, `McpServer.php`,
`plugin.json`, `README.md`) — no tool added or removed.

**Same-class sweep of the rest of the `list-messages` schema:** `channel` and
`status` are declared as free strings while the API validates them against
value sets (`MessageAccess::CHANNELS` keys; `PublicMessageStatus::VALUES`).
That is under-declaration, not contradiction — the schema advertises no value
the API rejects — so per the lane's charter they were **not** changed; they
are recorded here as a possible future schema-completeness pass (the sibling
`search-messages` tool already declares both enums). All other fields
(`to`/`from`/`since`/`until`/`campaign_id`/pagination) match the API's
validation as declared.

## DEV battery (container `sendqon-dev`, real HTTP to `/mcp`)

Baseline captured on v1.0.3 first (48 tools), then the update ran through
`PluginManager::installFromZip` with the config re-applied verbatim
(config md5 `94257ff3…` identical before/after):

- Server version reports **1.0.4** ✓
- tools/list = **48 tools**; `list-messages` direction enum = `['in','out']` ✓
- tools/list diff vs the captured v1.0.3 surface: **only `list-messages`
  changed** ✓
- `list-messages` with `direction=in` → results, no validation error ✓
- `list-messages` with `direction=out` → results, no validation error ✓
- `direction=inbound` → the API's 422 direction validation error (raw
  response inspected; the property the fix removes from the schema) ✓
- Regression smoke: `get-account` OK; OAuth discovery 200 with CIMD
  (`client_id_metadata_document_supported`) still advertised ✓

The battery's minted PAT and all battery scripts were removed from DEV
afterwards.

## Production deploy + acceptance

- Fresh backup first (2026-12-03 06:02 UTC): `status=OK`, `push=OK`, all
  three artifacts gzip-verified.
- Installed via `PluginManager::installFromZip` (root); config re-applied
  verbatim — **config md5 `94257ff3…` identical before/after**.
- Acceptance as **www-data**: plugin **1.0.4 active**, registry **48**,
  `list-messages` enum **`['in','out']`** live.
- Tree synced into **`sendqon-queue`** and **`sendqon-scheduler`**
  (root:root, files 0644 / dirs 0755, both restarted): each reads registry
  48 with the corrected enum; the queue self-chain (AutomationTickJob)
  cycles normally after the restart.
- Untouched, byte-identical: Postqon OAuth client row md5
  `c7bd6b39163f8471b90335524be0b116` (before = after, in all three
  containers); all six bridge tables still **0 rows**; automations **0/0**;
  `failed_jobs` unchanged at **2,886**; Rektrs Assistant + KB untouched.
- Site **200**; no errors in the deploy-window web-container logs.
- **No plan-flag changes.** All lane scripts/artifacts removed from every
  container and the host.

## Pushes

Filled in at the end of the lane (fresh-temp-clone route, ls-remote verified):

- Plugin source → Sendqon `plugin-mcp`: see lane summary
- This report → Sendqon `rebuild-tree` (`planning/`) and rektrs-workspace
  `main`: see lane summary
