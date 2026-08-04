// parse-verdict.mjs. Parse a guardian verdict block into a structured object.
//
// Guardians emit a strict, machine-parseable verdict (see
// .claude/agents/security-guardian.md "Verdict format"). This reads that block
// and returns { guardian, status, headers, codes, blocking }.
//
// Fail-closed by contract. The guardian's own rule is "if the verdict cannot be
// parsed, treat as FAIL", so a mangled verdict can never score as a pass here.
//
// THE ENUMERATED FINDINGS ARE THE AUTHORITY, and the summary lines are checked
// against them rather than believed. Until 2026-08-04 it was the other way
// round: Status and Blocking were read as facts, so a verdict could enumerate a
// CRITICAL finding and still be reported as a clean pass.
//
//   Status: PASS   Findings total: 0   Blocking: NO
//   1. MISSING_OWNERSHIP_FILTER | severity=CRITICAL
//
// That parsed to status PASS, blocking false, and nothing anywhere objected.
// docs/guardians.md rule 3 already said Blocking: YES is forced whenever a
// CRITICAL or HIGH finding is present, and rule 4 already said the
// VERDICT_INCOMPLETE header is an automatic FAIL. Neither was implemented, and
// rule 3 could not be, because this module used to discard the severity while
// reading the finding line. It kept the code and threw away the one field the
// rule turns on.
//
// The counters are deliberately not parsed. They are guardian-specific, from
// "Findings total: M" through "Findings: M" to a prose line, so keying anything
// on them would make the rule as reliable as the spelling. The numbered finding
// lines are the one shape every guardian that enumerates shares.
//
// WHAT IS DECLARED IS KEPT BESIDE WHAT IS DERIVED. If the derived value simply
// overwrote the declared one, the contradiction would vanish and with it the
// only evidence that a guardian misreported itself. Keeping both is what lets
// VERDICT_INCOMPLETE be raised rather than guessed at.

const STATUSES = new Set(["PASS", "FAIL", "SKIPPED"]);

/** Severities that force Blocking: YES, per docs/guardians.md rule 3. */
const BLOCKING_SEVERITIES = new Set(["CRITICAL", "HIGH"]);

const INCOMPLETE = "VERDICT_INCOMPLETE";

/**
 * @param {string} text  raw guardian output
 * @returns {{guardian:string|null, status:"PASS"|"FAIL"|"SKIPPED", headers:string[],
 *           codes:string[], findings:Array<{code:string, severity:string|null}>,
 *           blocking:boolean|null, declaredStatus:"PASS"|"FAIL"|"SKIPPED",
 *           declaredBlocking:boolean|null, contradictions:string[], parsed:boolean}}
 */
export function parseVerdict(text) {
  const src = String(text || "");

  const guardian = match1(src, /^\s*Guardian:\s*(\S+)\s*$/im);

  const rawStatus = match1(src, /^\s*Status:\s*([A-Z]+)\s*$/im);
  const statusOk = rawStatus && STATUSES.has(rawStatus);
  // Fail-closed. An unreadable or non-canonical status scores as FAIL, never a pass.
  const declaredStatus = statusOk ? rawStatus : "FAIL";

  const headers = parseList(match1(src, /^\s*Headers:\s*(.+?)\s*$/im));

  const blockingRaw = match1(src, /^\s*Blocking:\s*(YES|NO)\s*$/im);
  const declaredBlocking = blockingRaw ? blockingRaw === "YES" : null;

  // Findings appear as numbered lines, "1. CODE | severity=CRITICAL", and the
  // rest of the line is captured so the severity survives. A canonical code is
  // UPPER_SNAKE. The tail is matched to end-of-line rather than across the text,
  // so a stray pipe further down cannot be read as this finding's fields.
  const findings = [];
  const re = /^[ \t]*\d+\.[ \t]*([A-Z][A-Z0-9_]+)[ \t]*\|([^\n]*)$/gim;
  let m;
  while ((m = re.exec(src)) !== null) {
    const sev = match1(m[2], /severity\s*=\s*([A-Za-z]+)/);
    findings.push({ code: m[1], severity: sev ? sev.toUpperCase() : null });
  }

  // Rule 3, derived rather than trusted. A finding whose severity is missing or
  // unreadable counts as blocking: every guardian that emits this line shape
  // declares a severity on it, so an absent one is a malformed finding, and the
  // fail-closed reading of "cannot tell how bad this is" is that it blocks.
  const mustBlock = findings.some(
    (f) => f.severity === null || BLOCKING_SEVERITIES.has(f.severity),
  );

  // A summary that disagrees with the findings under it is not a verdict, it is
  // two verdicts. Both directions are recorded, because which one a guardian got
  // wrong is the useful part of the report.
  const contradictions = [];
  if (mustBlock && declaredStatus !== "FAIL") {
    contradictions.push(
      `a blocking finding is enumerated but Status says ${declaredStatus}`,
    );
  }
  if (mustBlock && declaredBlocking === false) {
    contradictions.push("a blocking finding is enumerated but Blocking says NO");
  }

  // Codes come from header flags (Headers: X, Y) and from the finding lines,
  // de-duplicated and order-stable. A derived VERDICT_INCOMPLETE goes in front,
  // where a declared one already sits.
  const codes = dedupe([...headers.filter(isCode), ...findings.map((f) => f.code)]);
  if (contradictions.length && !codes.includes(INCOMPLETE)) codes.unshift(INCOMPLETE);

  // Rule 4, also derived rather than trusted. The header was documented as an
  // automatic FAIL and was previously honoured by nobody, so a guardian could
  // declare its own analysis incomplete and still be reported as passing.
  const status = codes.includes(INCOMPLETE) ? "FAIL" : declaredStatus;

  return {
    guardian,
    status,
    headers,
    codes,
    findings,
    blocking: mustBlock ? true : declaredBlocking,
    declaredStatus,
    declaredBlocking,
    contradictions,
    parsed: Boolean(statusOk),
  };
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
