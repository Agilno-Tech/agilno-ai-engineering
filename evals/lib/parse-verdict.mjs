// parse-verdict.mjs. Parse a guardian verdict block into a structured object.
//
// Guardians emit a strict, machine-parseable verdict (see
// .claude/agents/security-guardian.md "Verdict format"). This reads that block
// and returns { guardian, status, headers, codes, blocking }.
//
// Fail-closed by contract. The guardian's own rule is "if the verdict cannot be
// parsed, treat as FAIL", so a mangled verdict can never score as a pass here.

const STATUSES = new Set(["PASS", "FAIL", "SKIPPED"]);

/**
 * @param {string} text  raw guardian output
 * @returns {{guardian:string|null, status:"PASS"|"FAIL"|"SKIPPED", headers:string[], codes:string[], blocking:boolean|null, parsed:boolean}}
 */
export function parseVerdict(text) {
  const src = String(text || "");

  const guardian = match1(src, /^\s*Guardian:\s*(\S+)\s*$/im);

  const rawStatus = match1(src, /^\s*Status:\s*([A-Z]+)\s*$/im);
  const statusOk = rawStatus && STATUSES.has(rawStatus);
  // Fail-closed. An unreadable or non-canonical status scores as FAIL, never a pass.
  const status = statusOk ? rawStatus : "FAIL";

  const headers = parseList(match1(src, /^\s*Headers:\s*(.+?)\s*$/im));

  const blockingRaw = match1(src, /^\s*Blocking:\s*(YES|NO)\s*$/im);
  const blocking = blockingRaw ? blockingRaw === "YES" : null;

  // Finding codes appear two ways. As header flags (Headers: X, Y) and as the
  // leading token of each numbered finding line ("1. CODE | severity=..."). A
  // canonical code is UPPER_SNAKE. Collect both, de-duplicated, order-stable.
  const findingCodes = [];
  const re = /^\s*\d+\.\s*([A-Z][A-Z0-9_]+)\s*\|/gim;
  let m;
  while ((m = re.exec(src)) !== null) findingCodes.push(m[1]);

  const codes = dedupe([...headers.filter(isCode), ...findingCodes]);

  return { guardian, status, headers, codes, blocking, parsed: Boolean(statusOk) };
}

function match1(s, re) {
  const m = s.match(re);
  return m ? m[1].trim() : null;
}

function parseList(v) {
  if (!v || /^none$/i.test(v.trim())) return [];
  return v
    .split(",")
    .map((x) => x.trim())
    .filter(Boolean);
}

function isCode(s) {
  return /^[A-Z][A-Z0-9_]+$/.test(s);
}

function dedupe(arr) {
  const seen = new Set();
  const out = [];
  for (const x of arr) {
    if (!seen.has(x)) {
      seen.add(x);
      out.push(x);
    }
  }
  return out;
}
