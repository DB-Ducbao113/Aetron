#!/usr/bin/env python3
"""Pre-render the registries as a self-contained, script-optional report."""

from base64 import b64encode
from html import escape
import json
from pathlib import Path
import re

HERE = Path(__file__).resolve().parent
EVIDENCE = HERE.parent / "evidence"
RUNTIME = "6579d87ca5a98b16307905926d09b44c44c75d19"
GOVERNANCE = "ca18f524b72b4911fe390758a5cc2c425835e168"
P7 = "5cfbbacbc699a59643e5cb94f261e9e337f2b613"
P8 = "c62fc93c7135407cc69169b752083d6f1999775b"
THESIS = "ba5c516d6f05f3091a03ed970bc02872a16a0257"
REPO = "https://github.com/DB-Ducbao113/Aetron"
CATEGORIES = (
    ("methodology", "Research Methodology", "How evidence moves from source to integration."),
    ("gnss", "GNSS & Positioning", "Acquisition, admission, state estimation, and route geometry."),
    ("motion", "Motion & Step Estimation", "Measured steps, nuisance motion, cadence, and scalar distance."),
    ("context", "Context & Sensor Fusion", "Stop state, advisory indoor/outdoor context, and outage propagation."),
    ("metrics", "Metrics & Persistence", "Exact time support, gross energy, and client-to-worker custody."),
    ("conclusions", "Scientific Conclusions", "The bounded hypothesis decisions, software validation, and field boundary."),
)
COLUMNS = (
    ("problem", "Research problem"), ("reference", "Selected reference"), ("year", "Year"),
    ("doi", "DOI"), ("locator", "Source locator"), ("dataset", "Dataset"), ("metric", "Metric"),
    ("published", "Published Y"), ("reference_replay", "Reference Y′"),
    ("component", "Component Z1"), ("integrated", "Integrated Z2"),
    ("difference", "Difference"), ("tolerance", "Tolerance"), ("negative", "Negative control"),
    ("current", "Current algorithm"), ("selection", "Selection"), ("implementation", "Production source"),
    ("reproduction", "Execution source"), ("limitations", "Evidence and limitations"),
)
SCENARIOS = (
    ("R01 Walking", "F01", "Stand still"),
    ("R01 Walking", "F02", "Shake while stationary"),
    ("R01 Walking", "F03", "Walk 100 manually counted slow steps"),
    ("R01 Walking", "F04", "Walk a known-length segment"),
    ("R01 Walking", "F05", "Change walking speed"),
    ("R01 Walking", "F06", "Walk, stop, and resume"),
    ("R01 Walking", "F07", "Shake, then walk"),
    ("R01 Walking", "F10", "Outdoors, indoors, outdoors"),
    ("R02 Running", "F08", "Run a known-length segment"),
    ("R02 Running", "F11", "Observe natural weak GNSS and recovery"),
    ("R02 Running", "F12", "Lock screen while recording"),
    ("R03 Cycling", "F09", "Cycle a known-length route"),
    ("R03 Cycling", "F13", "Offline save and ordinary reconnect"),
    ("R03 Cycling", "F14", "Continuous ride"),
)


def e(value):
    return escape(str(value if value is not None else "NOT AVAILABLE"))


def link(url, text):
    return f'<a href="{e(url)}">{e(text)}</a>' if url else e(text)


def source(pin, path, section=""):
    return f"{REPO}/blob/{pin}/{path}{section}"


def read(name):
    return json.loads((EVIDENCE / (name + ".json")).read_text())


def lookup(items):
    result = {item["id"]: item for item in items}
    if len(result) != len(items):
        raise ValueError("Registry IDs must be unique")
    return result


def joined(value, delimiter=", "):
    return delimiter.join(map(str, value)) if isinstance(value, list) else str(value or "NOT AVAILABLE")


def status(label):
    key = label.lower().replace(" ", "-")
    css = {
        "fail": "fail", "blocked": "blocked", "defer": "defer", "deferred": "defer",
        "experimental": "experimental", "not-tested": "untested",
    }
    state_class = css.get(key)
    if state_class is None:
        if "fail" in key:
            state_class = "fail"
        elif "defer" in key:
            state_class = "defer"
    classes = f' {state_class}' if state_class else ""
    return f'<span class="state{classes}">{e(label)}</span>'


def result(entry):
    value = entry.get("value")
    if value is None:
        return entry.get("unavailable_reason") or entry.get("availability") or (
            "NOT TESTED" if entry.get("evidence_tier") == "F" else "NOT AVAILABLE"
        )
    if isinstance(value, str):
        return value
    digits = entry.get("display_decimals", entry.get("decimals"))
    if entry.get("display_notation") == "scientific" or (digits is None and 0 < abs(value) < 0.0001):
        mantissa, exponent = f"{value:.2e}".split("e")
        shown = mantissa.rstrip("0").rstrip(".") + "e" + str(int(exponent))
    elif digits is None:
        shown = f"{value:,}" if isinstance(value, int) else f"{value:,.4f}".rstrip("0").rstrip(".")
    else:
        shown = f"{value:,.{digits}f}"
    unit = entry.get("unit")
    denominator = entry.get("denominator")
    if isinstance(denominator, int) and unit in ("checks", "cases", "epochs", "recordings", "trials", "routes", "gaps", "sessions"):
        shown += f"/{denominator:,}"
    return f"{shown}%" if unit == "%" else f"{shown} {unit}" if unit and unit != "1" else shown


def table(headers, rows, name, css=""):
    cols = "".join(f'<th scope="col">{e(col)}</th>' for col in headers)
    body = "".join("<tr>" + "".join(f"<td>{cell}</td>" for cell in row) + "</tr>" for row in rows)
    return (
        f'<div class="table-wrap" tabindex="0" role="region" aria-label="{e(name)}">'
        f'<table class="{css}"><caption>{e(name)}</caption><thead><tr>{cols}</tr></thead><tbody>{body}</tbody></table></div>'
    )


def citation(item):
    number = str(item.get("number") or item["id"].lstrip("C")).zfill(2)
    detail = " · ".join(str(item[key]) for key in ("year", "venue") if item.get(key))
    doi = link(f"https://doi.org/{item['doi']}", "DOI " + item["doi"]) if item.get("doi") else link(item.get("url"), "Official source")
    return (
        f'<li><span class="cite-no">[{e(number)}]</span> {e(joined(item.get("authors")))}. '
        f'<strong>{e(item["title"])}</strong> <span class="meta">{e(detail)}</span><br>'
        f'{doi} · {e(joined(item.get("locator")))} <span class="meta">· {e(item.get("access"))}</span></li>'
    )


def display_command(item):
    ident = "command-" + item["id"]
    evidence = link(item.get("evidence_url"), "Execution evidence")
    metadata = " · ".join(
        f"{label} {e(joined(item[key]))}"
        for key, label in (
            ("commit", "Pin"), ("toolchain", "Toolchain"), ("fixture", "Fixture"),
            ("sha256", "SHA-256"), ("metric", "Metric"),
        )
        if item.get(key)
    )
    text = item.get("command")
    code = f'<pre><code id="{e(ident)}">{e(joined(text, chr(10)))}</code></pre>' if text else '<p>Exact executable command NOT AVAILABLE.</p>'
    button = f'<button class="button copy" type="button" data-copy="{e(ident)}" aria-live="polite">Copy command</button>' if text else ""
    return (
        f'<div class="command">{code}{button}'
        f'<p class="meta">{e(joined(item.get("prerequisites")))}</p>'
        f'<p class="small"><strong>Historical output</strong> {e(joined(item.get("expected")))}</p>'
        f'<p class="meta">{metadata} · {evidence}</p></div>'
    )


def chart(item, entries):
    groups = [(group["label"], [entries[id_] for id_ in group["entries"]]) for group in item["groups"]]
    values = [row["value"] for _, rows in groups for row in rows if type(row.get("value")) in (int, float)]
    units = {row.get("unit") for _, rows in groups for row in rows if type(row.get("value")) in (int, float)}
    use_bars = bool(values) and min(values) >= 0 and len(units) <= 1
    use_ratio = item["id"] in ("walking-count-parity", "walking-nuisance", "outage-coverage")
    scale = 100 if units == {"%"} else max(values, default=0)
    if not scale:
        use_bars = False
    sources = {}
    panels = []
    for label, rows in groups:
        lines = []
        for index, row in enumerate(rows):
            current = row["value"]
            url = row.get("evidence_url")
            href = "#" + row["id"]
            method = e(row.get("display_method") or row["method"])
            bar = ""
            if use_bars and type(current) in (int, float):
                alt = " alt" if index % 2 else ""
                denominator = row.get("denominator") if use_ratio else scale
                bar_width = 100 * current / (denominator or scale)
                bar = (
                    f'<span class="bar-track" aria-hidden="true">'
                    f'<span class="bar-mark{alt}" style="--length:{bar_width:.4f}%"></span></span>'
                )
            if url:
                note = row.get("protocol_identity") or "Run receipt"
                sources.setdefault(url, note if len(note) < 34 else row.get("work_package", "Evidence"))
            lines.append(f'<div class="bar-row"><a href="{e(href)}">{method}</a><strong>{e(result(row))}</strong>{bar}</div>')
        panels.append(f'<div class="bar-group"><h4>{e(label)}</h4>{"".join(lines)}</div>')
    evidence_links = " · ".join(link(url, f"Evidence {i}") for i, url in enumerate(sources, 1))
    fields = [item.get("metric"), item.get("unit"), item.get("direction"), item.get("dataset"), item.get("support")]
    summary = " · ".join(joined(field) for field in fields if field)
    ceiling = " · Bars show fraction of denominator" if use_bars and use_ratio else f" · Shared 0–{scale:g} scale" if use_bars else ""
    return (
        f'<figure class="chart" id="{e(item["id"])}" aria-labelledby="{e(item["id"])}-title">'
        f'<h3 id="{e(item["id"])}-title">{e(item["title"])}</h3><p class="meta">{e(summary + ceiling)}</p>'
        f'<div class="chart-body">{"".join(panels)}</div><figcaption>{e(joined(item.get("limitation")))}'
        f'<span class="figure-sources">{evidence_links}</span></figcaption></figure>'
    )


def benchmark_rows(rows):
    head = tuple(e(label) for label in ("Method and tier", "Dataset / support", "Metric and result", "Execution"))
    values = []
    for row in rows:
        ident = row["id"]
        method = row.get("display_method") or row["method"]
        context = str(row["dataset"])
        sample = row.get("sample_count")
        if sample is not None:
            context += f" · n = {sample}"
        extra = row.get("sample_label")
        if extra:
            context += " " + str(extra)
        values.append(
            f'<tr id="{e(ident)}"><th scope="row">{e(method)}<br><span class="meta">{e(row["evidence_tier"])}</span></th>'
            f'<td>{e(context)}</td><td><strong>{e(result(row))}</strong><br>{e(row["metric"])}</td>'
            f'<td>{link(row.get("evidence_url"), "Run evidence")}</td></tr>'
        )
    return (
        '<div class="table-wrap" role="region" tabindex="0" aria-label="Work package benchmark records"><table>'
        f'<caption>Benchmark records</caption><thead><tr>{"".join(f"<th scope=col>{x}</th>" for x in head)}</tr></thead>'
        f'<tbody>{"".join(values)}</tbody></table></div>'
    )


def render_package(wp, entries, citations, impl, repro):
    ident = wp["id"].lower()
    cited = [citations[id_] for id_ in wp.get("citations", [])]
    implementation = [impl[id_] for id_ in wp.get("implementations", [])]
    commands = [repro[id_] for id_ in wp.get("reproductions", [])]
    tags = " ".join(wp.get("tags", []))
    search = " ".join(joined(x) for x in (wp["id"], wp["title"], wp.get("keywords"), wp.get("reason"), wp.get("decision"), tags))
    search += " " + " ".join(f'{joined(c["authors"])} {c["title"]} {c.get("doi", "")} {c["key"]}' for c in cited)
    search += " " + " ".join(f'{row["method"]} {row["dataset"]} {row["metric"]} {row["id"]}' for row in entries)
    side = []
    for item in implementation:
        rev = str(item["commit"])
        label = f'{item["path"]} · {item["symbol"]} · L{item["start"]}–L{item["end"]}'
        code_url = source(rev, item["path"], f'#L{item["excerpt_start"]}-L{item["excerpt_end"]}')
        excerpt_label = f'Excerpt L{item["excerpt_start"]}–L{item["excerpt_end"]}'
        side.append(
            f'<p>{link(item["url"], label)} <code class="small">{e(rev[:7])}</code>'
            f' <span class="meta">· {e(item["status"])}</span></p>'
            f'<details><summary>Code, caller, and flag</summary>'
            f'<p class="meta">Commit <code>{e(rev)}</code> · Caller {e(joined(item["caller"]))} · Flag {e(joined(item["flag"]))} · '
            f'{link(code_url, excerpt_label)}</p>'
            f'<pre><code>{e(joined(item["excerpt"], chr(10)))}</code></pre></details>'
        )
    quote = "".join(citation(item) for item in cited)
    bounds = "".join(f"<li>{e(line)}</li>" for line in wp.get("limitations", []))
    matrix = wp["matrix"]
    records_by_id = lookup(entries)
    cols = "".join(
        f'<div><dt>{e(label)}</dt><dd>{matrix_content(matrix.get(key), records_by_id)}</dd></div>'
        for key, label in COLUMNS
        if key in ("published", "reference_replay", "component", "integrated", "difference", "tolerance", "negative")
    )
    evidence = link(wp.get("evidence_url"), "Work package evidence")
    return f"""
<details class="wp" id="{e(ident)}" data-tags="{e(tags)}" data-search="{e(search.lower())}">
<summary><span class="wp-code">{e(wp["id"])}</span><span class="wp-title">{e(wp["title"])}</span>{status(wp["decision"])}</summary>
<div class="wp-body">
  <div><div class="row-label">Scientific reference</div><ul class="citations">{quote}</ul></div>
  <div><div class="row-label">Method</div><p>{e(joined(wp.get("keywords"), " · "))}</p><div class="formula">{e(wp["formula"])}</div><p class="meta">{e(joined(wp.get("variables")))}</p></div>
  <div><div class="row-label">Benchmark</div><dl class="mini-matrix">{cols}</dl>{evidence}</div>
  <div><div class="row-label">Decision</div><p>{status(wp["decision"])} {e(wp["reason"])}</p><ul class="critical">{bounds}</ul></div>
  <div><div class="row-label">Implementation</div>{"".join(side)}</div>
  <details><summary>Reproduction and original protocol</summary><p>{e(joined(wp.get("protocol")))}</p>{"".join(display_command(x) for x in commands)}</details>
  <details><summary>Numerical evidence and execution receipts</summary>{benchmark_rows(entries) if entries else "<p>No numerical claim for this contract.</p>"}</details>
</div>
</details>"""


def matrix_content(value, entries):
    value = joined(value)
    return re.sub(
        r"@([a-zA-Z0-9_-]+)",
        lambda match: link("#" + match[1], result(entries[match[1]])) if match[1] in entries else e(match[0]),
        e(value),
    )


def matrix_rows(wps, entries):
    rows = []
    for wp in wps:
        ident = wp["id"].lower()
        cells = [f'<tr data-wp-row="{e(ident)}"><th scope="row">{link("#" + ident, wp["id"])}</th>']
        for key, _ in COLUMNS:
            value = wp["matrix"].get(key)
            if key == "implementation":
                content = matrix_content(value, entries) + " · " + link("#" + ident, "Code")
            elif key in ("reproduction", "limitations"):
                content = matrix_content(value, entries) + " · " + link(wp["evidence_url"], "Evidence")
            else:
                content = matrix_content(value, entries)
            cells.append(f"<td>{content}</td>")
        rows.append("".join(cells) + "</tr>")
    return "".join(rows)


def methodology(wps, entries):
    evidence_tiers = (
        ("Y", "Publication", "Published result or numerical specification."),
        ("Y′", "Reference replay", "Author code or independently reconstructed method."),
        ("Z1", "Component", "Isolated Aetron method under its declared inputs."),
        ("Z2", "Integration", "Actual Record/worker path or named host seam."),
        ("Z3", "Protected", "Empty eligible membership. BLOCKED."),
        ("F", "Physical iPhone", "Functional scenarios. NOT TESTED."),
    )
    cells = "".join(
        f'<li><span class="tier">{e(tier)}</span><strong>{e(name)}</strong><span>{e(scope)}</span></li>'
        for tier, name, scope in evidence_tiers
    )
    summary = ('<div class="table-wrap" role="region" tabindex="0" aria-label="Work package index">'
        '<table class="wp-index"><caption>Work package index</caption><thead><tr>'
        '<th scope="col">Work package</th><th scope="col">Disposition</th></tr></thead><tbody>' + "".join(
            f'<tr data-wp-row="{e(wp["id"].lower())}"><td>{link("#" + wp["id"].lower(), wp["id"] + " · " + wp["title"])}</td>'
            f'<td>{status(wp["decision"])}</td></tr>' for wp in wps
        ) + "</tbody></table></div>")
    columns = "".join(f'<th scope="col">{e(label)}</th>' for _, label in COLUMNS)
    matrix = (
        '<details id="selection-matrix" class="matrix-details"><summary>Full algorithm selection matrix</summary>'
        '<div class="table-wrap" role="region" aria-label="Full scientific selection matrix" tabindex="0">'
        f'<table class="matrix"><caption>Work packages, source fidelity, results and adoption</caption>'
        f'<thead><tr><th scope="col">Work package</th>{columns}</tr></thead>'
        f'<tbody>{matrix_rows(wps, entries)}</tbody></table></div></details>'
    )
    return f"""
<section id="methodology">
  <div class="read-grid reader-head">
    <div>
      <h2>Research Methodology</h2>
      <p class="meta">A Mobile Fitness Tracking Application for Indoor and Outdoor Activities</p>
      <p>How do published methods translate into measurable workout behavior on a phone?</p>
    </div>
    <aside class="side-note" aria-label="Research references">
      <h3>Reference documents</h3>
      <ul>
        <li>{link(source(GOVERNANCE, "docs/research/MASTER_RESEARCH_PLAN.md"), "Master plan v1.1")}</li>
        <li>{link(source(GOVERNANCE, "docs/research/SCIENTIFIC_CITATION_APPLICATION_MATRIX.md"), "Citation application matrix")}</li>
        <li>{link(source(GOVERNANCE, "docs/research/P0_ACCEPTANCE_TOLERANCES_20261201.md"), "Per-WP tolerances")}</li>
        <li>{link(source(THESIS, "docs/thesis_overleaf/main.pdf"), "Provisional thesis")}</li>
      </ul>
    </aside>
  </div>
  <div class="tools" id="lookup-tools">
    <label>Search methods or data <input id="search" type="search" placeholder="Try Piché, ShakeUnlock, or WP-14" autocomplete="off"></label>
    <label>Method status <select id="status-filter"><option value="">All statuses</option><option value="active">Active</option><option value="advisory">Advisory</option><option value="experimental">Experimental</option><option value="failed">Failed</option><option value="deferred">Deferred</option></select></label>
    <button type="button" id="clear" class="button">Clear</button>
  </div>
  <p class="found" id="found" role="status">{len(wps)} work packages</p>
  <noscript><p class="meta">Search, filters and automatic copy require JavaScript. The contents, work packages, evidence links and expandable methods remain available.</p></noscript>
  <ol class="methods" aria-label="Scientific evidence tiers">{cells}</ol>
  <details>
    <summary>Protocol, data roles, and reproducibility</summary>
    <ul>
      <li>Register dataset version, license, source artifacts, split and exposure. Group by participant, session, device and overlapping windows.</li>
      <li>Hold ground truth outside estimation. Normalize frames and units. Distinguish requested rates, observed delivery, algorithm input and publication.</li>
      <li>Freeze parameters, membership, metrics and admissible comparisons. The 2 percentage-point and 5% margins are proposed screening defaults. The registered WP criterion governs each comparison.</li>
      <li>Report scored and offered support, abstention, negative controls and participant or session dependencies. Original reproduction and adoption use separate criteria.</li>
      <li>Keep source, fixture and run pins. Reuse accepted receipts and preserve known limits of full-suite command environments and restricted source access.</li>
    </ul>
    <p class="meta">{link(source(GOVERNANCE, "docs/research/P0_HOLDOUT_PROTOCOL_20261201.md"), "Dataset roles and leakage restrictions")} ·
    {link(source(P7, "docs/research/P7_FINAL_INDEPENDENT_VERIFICATION_20261201.md"), "Independent verification")}</p>
  </details>
  {summary}{matrix}
</section>"""


def architecture():
    paths = (
        ("Active", "active", ("Core Location / IMU", "Record admission", "Distance / motion ledger", "Finalizer / Isar", "Sync / worker")),
        ("Presentation", "active", ("Saved workout", "Summary / History")),
        ("Advisory", "advice", ("Context signals", "IOD adviser", "Record hint")),
        ("Experimental", "experiment", ("IMM / PDR / StepMotionGate", "Isolated benchmark")),
        ("Deferred", "inactive", ("D1 / custody envelope", "Local prototype only")),
    )
    rows = []
    for label, classes, nodes in paths:
        content = ' <span class="arrow" aria-hidden="true">→</span> '.join(f'<span class="flow-node {classes}">{e(node)}</span>' for node in nodes)
        rows.append(f'<div class="flow"><strong>{e(label)}</strong>{content}</div>')
    trace = source(THESIS, "docs/thesis_overleaf/review/architecture-trace.md")
    return (
        '<details id="runtime-architecture"><summary>Integrated runtime path</summary>'
        '<div class="lineage">' + "".join(rows) + '</div>'
        '<p class="meta">GNSS meters come from admitted edges. Eligible pedestrian fallback supplies scalar distance. '
        f'Cycling has zero pedestrian distance. {link(trace, "Frozen call paths and flags")}</p></details>'
    )


def conclusions(charts, entries):
    hypotheses = (
        ("H1", "DEFER", "Raw positions have lower common-epoch RMSE. Admitted route totals have lower MAE. Original estimator superiority remains unestablished.", "gnss-position-rmse"),
        ("H2", "DEFER", "IMM improves STOP F1 while increasing false STOP epochs and median matched-resume delay.", "staga-stop"),
        ("H3", "FAIL", "Gyro lowers matched position RMSE but worsens distance MAE and loses offered support. Shared-posterior efficacy is deferred.", "outage-h3"),
        ("H4", "KEEP", "A limited same-support heading result is retained. System efficacy and adoption are deferred.", "outage-h4"),
    )
    hypothesis_table = table(
        ("Hypothesis", "Decision", "Scientific interpretation", "Benchmark"),
        [(e(h), status(s), e(what), link("#" + where, "Comparison")) for h, s, what, where in hypotheses],
        "Hypothesis outcomes",
    )
    physical = table(
        ("Record", "ID", "Scenario", "Outcome"),
        [(e(mode), e(id_), e(action), status(entries["p8-physical-" + id_.lower()]["decision"])) for mode, id_, action in SCENARIOS],
        "Fixed iPhone protocol",
    )
    defense = (
        ("Which paper informed each algorithm?", "Open its work package for the numbered source, exact locator and frozen implementation."),
        ("How was the original benchmark reproduced?", "Identify author replay versus independent reconstruction, then specify the reference, protocol, labels, support and artifact gaps."),
        ("Why do scores differ?", "Compare sampling, padding, windows, modality, capture/receipt time and protocol before attributing a difference to the algorithm."),
        ("How was tolerance defined?", "Use its preregistered WP criterion. Reproduction screening and adoption guards answer different questions."),
        ("Why retain a method with higher error?", "A single metric does not cover availability, fallback, ownership, adverse cases or deployment constraints."),
        ("Why defer the fixed cap?", "Its free-hand count outcome was near the paper and genuine-motion retention failed."),
        ("Which code runs?", "The frozen Record path uses the heading EKF, Oak Walking and Xu Running, with conditional OS fallback and advisory IOD."),
        ("What verifies integration?", "Named host fixtures check source ownership, accounting, persistence and worker boundaries. Transport provenance still fails."),
        ("What remains missing?", "Protected data, a comparable independent Running reference, phone observations and hosted end-to-end custody."),
        ("What is Aetron’s contribution?", "A traceable link from paper and comparator to deployed measurement and explicit limits."),
    )
    questions = "".join(f'<details><summary>{e(q)}</summary><p>{e(a)}</p></details>' for q, a in defense)
    protocol = link(source(GOVERNANCE, "docs/research/P8_IPHONE_FUNCTIONAL_PROTOCOL_20261201.md"), "Approved field protocol")
    readiness = link(source(P8, "docs/research/P8_AUTONOMOUS_READINESS_20261201.md"), "Accepted host readiness")
    hyp_source = link(source(P7, "docs/research/P7_INDEPENDENT_HYPOTHESIS_VERIFICATION_20261201.md"), "Original estimands and derivations")
    tolerance = link(source(GOVERNANCE, "docs/research/P0_ACCEPTANCE_TOLERANCES_20261201.md"), "Acceptance criteria")
    return f"""
<section id="conclusions" class="category">
  <div class="section-head"><h2>Scientific Conclusions</h2><p>The bounded decisions, software regression, and field boundary.</p></div>
  {hypothesis_table}
  <p class="meta">{hyp_source} · {tolerance}</p>
  <h3 id="regression">Software regression</h3>
  <p>Retained matching host receipts. Flutter failures include the shipping Xu stationary defect and two cases with unavailable live iPhone databases. The original and adapted fixtures retain separate assumptions.</p>
  {charts}
  <div class="physical-evidence">
    <h3 id="p8">Physical validation</h3>
    <p>All scenarios are NOT TESTED. An accepted synthetic Walking simulator control demonstrated scoped local UI and persistence. Installed iPhone identity, native delivery and authorized cloud custody remain unobserved.</p>
    <p class="meta">{protocol} · {readiness}</p>
    {physical}
  </div>
  <h3 id="defense">Defense questions</h3>
  {questions}
</section>"""


def app_chart(figure):
    peak = max((bar["value"] for bar in figure["bars"]), default=1.0) or 1.0
    unit = figure["unit"]
    rows = []
    for bar in figure["bars"]:
        val = bar["value"]
        pct = max(2.0, min(100.0, (val / peak) * 100.0))
        shown = f"{val:.2f}%" if unit == "%" else f"{val:.3f} {unit}"
        mark_cls = "bar-mark alt" if bar.get("alt") else "bar-mark"
        rows.append(
            f'<div class="bar-row"><span>{e(bar["label"])}</span><strong>{e(shown)}</strong>'
            f'<div class="bar-track" aria-hidden="true"><span class="{mark_cls}" style="--length:{pct:.1f}%"></span></div></div>'
        )
    return (
        f'<figure id="{e(figure["id"])}" class="app-chart">'
        f'<h4>{e(figure["title"])}</h4>'
        f'<div class="bars">{"".join(rows)}</div>'
        f'<figcaption>{e(figure["caption"])}</figcaption></figure>'
    )


def application_validation():
    reg = read("application-validation-registry")

    # A. Published Validation Methods
    pub_rows = []
    for item in reg["published_validation_methods"]:
        doi_cell = link(item["url"], item["doi"]) if item.get("doi") else e(item["locator"])
        pub_rows.append([
            f'<strong>{e(item["domain"])}</strong><br><span class="meta">{e(item["paper"])}</span>',
            f'{e(item["reference_instrument"])}<br><span class="meta">{e(item["locator"])}</span>',
            f'{e(item["metrics"])}<br><span class="meta">{doi_cell}</span>',
            f'{e(item["published_result"])}<br><span class="meta">{e(item["limitations"])}</span>',
        ])
    pub_table = table(["Paper & Domain", "Reference Instrument & Locator", "Metrics & DOI", "Published Result & Limit"], pub_rows, "Published application validation methods", "app-table")

    # B. AETRON Offline Evaluation
    off_rows = [
        [e(r["dataset"]), e(r["reference"]), e(r["app_output"]), e(r["error"]), status(r["status"])]
        for r in reg["offline_evaluations"]
    ]
    off_table = table(["Dataset", "Reference", "Final App Output", "Error", "Status"], off_rows, "AETRON offline application evaluation", "app-table")
    off_charts = '<div class="chartset">' + "".join(app_chart(c) for c in reg["charts"]) + "</div>"

    # C. Physical Validation (P8 — NOT TESTED, editable inputs + verified JSON import)
    phys_cards = []
    for item in reg["physical_validation"]:
        rec = item["record"]
        rec_id = rec.lower()
        phys_cards.append(
            f'<div class="app-p8-card" data-p8-record="{e(rec)}">'
            f'<div class="app-p8-head"><strong>{e(rec)} · {e(item["mode"])}</strong> <span class="app-badge">MANUAL INPUT</span> {status(item["status"])}</div>'
            f'<p class="meta">Scenarios: {e(item["scenarios"])} · {e(item["reference_method"])}</p>'
            f'<p class="meta">{e(item["restrictions"])}</p>'
            f'<div class="app-p8-inputs">'
            f'<label for="p8-{rec_id}-ref-dist">Ref distance (m)<input id="p8-{rec_id}-ref-dist" type="number" min="0" step="any" placeholder="NOT TESTED" data-p8-field="ref_dist"></label>'
            f'<label for="p8-{rec_id}-aet-dist">AETRON distance (m)<input id="p8-{rec_id}-aet-dist" type="number" min="0" step="any" placeholder="NOT TESTED" data-p8-field="aet_dist"></label>'
            f'<label for="p8-{rec_id}-ref-dur">Ref duration (s)<input id="p8-{rec_id}-ref-dur" type="number" min="0" step="any" placeholder="NOT TESTED" data-p8-field="ref_dur"></label>'
            f'<label for="p8-{rec_id}-ref-steps">Ref steps (matched)<input id="p8-{rec_id}-ref-steps" type="number" min="0" step="1" placeholder="NOT TESTED" data-p8-field="ref_steps"></label>'
            f'<label for="p8-{rec_id}-aet-steps">AETRON steps (matched)<input id="p8-{rec_id}-aet-steps" type="number" min="0" step="1" placeholder="NOT TESTED" data-p8-field="aet_steps"></label>'
            f'</div>'
            f'<dl class="app-p8-out">'
            f'<div><dt>Distance AE / APE (manual)</dt><dd data-p8-out="dist">NOT TESTED</dd></div>'
            f'<div><dt>Steps AE / APE (manual)</dt><dd data-p8-out="steps">NOT TESTED</dd></div>'
            f'<div><dt>Derived Ref Speed / Pace</dt><dd data-p8-out="speed">NOT TESTED</dd></div>'
            f'</dl></div>'
        )
    phys_section = (
        '<div class="app-p8-tools">'
        '<label for="app-p8-import" class="button">Import evaluator JSON (v2)<input id="app-p8-import" type="file" accept=".json,application/json" class="sr-only"></label>'
        '<button type="button" class="button" id="app-p8-reset">Reset to NOT TESTED</button>'
        '<span class="meta" id="app-p8-msg" role="status" aria-live="polite">All physical measurements are NOT TESTED. Manual inputs stay separate from imported/verified evaluator JSON.</span>'
        '</div>'
        '<div id="app-p8-imported-panel" class="app-imported-panel" hidden>'
        '<h4>Imported Evaluator Results (All Trials · No Same-Mode Overwrite · No Silent Recomputation)</h4>'
        '<div id="app-p8-mode-summary" class="table-wrap"></div>'
        '<div id="app-p8-trials-table" class="table-wrap"></div>'
        '</div>'
        f'<div class="app-p8-grid">{"".join(phys_cards)}</div>'
    )

    # D. Reliability
    rel_rows = [[f'<strong>{e(r["area"])}</strong>', e(r["evidence"]), status(r["status"])] for r in reg["reliability"]]
    rel_table = table(["Reliability Domain", "Verified Evidence & Active Defects", "Status"], rel_rows, "Application reliability and integrity", "app-table")

    # E. Final Benchmark Matrix (7 compact columns + expandable technical details)
    mat_rows = []
    tech_details = []
    for idx, row in enumerate(reg["final_benchmark_matrix"], start=1):
        doi_part = f' · {link("https://doi.org/" + row["doi"], row["doi"])}' if row.get("doi") else ""
        ref_cell = f'{e(row["citation"])}<br><span class="meta">{e(row["locator"])}{doi_part}</span>'
        badge_cls = "app-badge derived" if "Derived" in row["metric_class"] else "app-badge"
        metric_cell = f'<strong>{e(row["metric"])}</strong><br><span class="{badge_cls}">{e(row["metric_class"])}</span>'
        mat_rows.append([
            metric_cell,
            ref_cell,
            e(row["reference_value"]),
            e(row["aetron"]),
            e(row["error"]),
            e(row["criterion"]),
            status(row["status"]),
        ])
        cmd_id = f"app-cmd-{idx:02d}"
        src_link = link(source(RUNTIME, row["source_path"]), row["source_path"])
        tech_details.append(
            f'<li><strong>{e(row["metric"])}</strong> ({e(row["metric_class"])}) — Source: {src_link}'
            f'<div class="command"><code id="{cmd_id}">{e(row["command"])}</code>'
            f'<button type="button" class="button copy" data-copy="{cmd_id}">Copy command</button></div></li>'
        )
    mat_table = table(
        ["Metric", "Scientific reference", "Reference value", "AETRON", "Error", "Criterion", "Status"],
        mat_rows,
        "Final application-level benchmark matrix",
        "app-table",
    )

    formula_items = "".join(f'<li><strong>{e(f["name"])}:</strong> <code>{e(f["expr"])}</code></li>' for f in reg["formulas"])

    return f"""
<section id="application-validation" class="category">
  <div class="section-head">
    <h2>Application-Level Accuracy &amp; Reliability</h2>
    <p>Final AETRON workout output versus reference measurements · Frozen runtime <code>{e(RUNTIME[:7])}</code> · No artificial composite score.</p>
  </div>
  <p class="meta">Independent measurements and mathematically derived metrics are strictly separated. Project-specific &lt;5% MAPE targets apply only to justified multi-trial distance and controlled walking step protocols (not universal standards). Physical P8 remains <strong>NOT TESTED</strong>; Z3/G06 remains <strong>BLOCKED</strong>; Global G08 remains <strong>FAIL</strong>.</p>

  <h3 id="app-methods">A. Published Validation Methods</h3>
  {pub_table}

  <h3 id="app-offline">B. AETRON Offline Evaluation</h3>
  <p class="meta">Reused accepted P0–P7 frozen evidence without unnecessary reruns. Revised integrated empirical scoring protocol <code>APP-EMP-20261202-02</code> (with exact dataset membership, verified checksums &amp; synthetic-tested adapters) is awaiting supervisor approval prior to execution.</p>
  {off_charts}
  {off_table}

  <h3 id="app-physical">C. Physical Validation (P8 — Walking, Running, Cycling)</h3>
  <p class="meta">Compatible with the existing 3-record P8 protocol (1 iPhone, Google Maps mapped reference, stopwatch, manual step counting). Google Maps is a mapped reference, not surveyed ground truth. Single-trial results report APE, not multi-trial MAPE.</p>
  {phys_section}

  <h3 id="app-reliability">D. Reliability</h3>
  {rel_table}

  <h3 id="app-matrix">E. Final Benchmark Matrix</h3>
  {mat_table}

  <details class="app-details">
    <summary>Expandable technical details: formulas, production links &amp; copyable commands</summary>
    <div class="app-details-body">
      <h4>Statistical Definitions &amp; Guards</h4>
      <ul>{formula_items}</ul>
      <p class="meta">Guards: omit APE when reference = 0; never substitute elapsed duration for supported moving time; never infer cadence/step length across incompatible intervals; treat unavailable results as unavailable, never zero.</p>
      <h4>Production Source Links &amp; Reproduction Commands (Pinned to <code>{e(RUNTIME[:7])}</code>)</h4>
      <ol class="app-cmd-list">{"".join(tech_details)}</ol>
    </div>
  </details>
</section>"""


def future():
    return """
<section id="future" class="category">
  <div class="section-head"><h2>Optional Future Research</h2></div>
  <p><strong>OPTIONAL · NOT IMPLEMENTED · NOT AUTHORIZED FOR AUTOMATIC ADOPTION</strong></p>
  <ul>
    <li>Running steps and nuisance motion · Registered genuine-motion and negative controls.</li>
    <li>GNSS estimation and drift · Comparable position/route benchmarks and static leakage.</li>
    <li>Auto-Pause · Device-timed onset and resume labels with delivery clocks.</li>
    <li>Cadence and step length · Independent references and availability by mode.</li>
    <li>IOD and PDR · Matched input channels, coverage, and separate integration decisions.</li>
    <li>Transport provenance · Reviewed custody negotiation and rollback before activation.</li>
  </ul>
</section>"""


def main():
    data = read("benchmark-registry")
    wps = read("work-packages")
    entries = lookup(data["entries"])
    citations = lookup(read("citation-registry"))
    impl = lookup(read("implementation-registry"))
    repro = lookup(read("reproduction-registry"))
    all_charts = lookup(data["charts"])
    assert {wp["id"] for wp in wps} == {f"WP-{i:02d}" for i in range(1, 17)}
    assert len(COLUMNS) + 1 == 20
    groups = {
        "gnss": [id_ for id_ in all_charts if id_.startswith("gnss-")],
        "motion": [id_ for id_ in all_charts if id_.startswith(("walking-", "running-", "cadence-", "step-length-"))],
        "context": [id_ for id_ in all_charts if id_.startswith(("staga-", "iod-", "outage-"))],
        "metrics": [id_ for id_ in all_charts if id_.startswith(("p6-", "coverage-", "metrics-")) and "regressions" not in id_],
        "conclusions": [id_ for id_ in all_charts if id_.startswith(("regression-", "software-")) or "regressions" in id_],
    }
    classified = {id_ for bucket in groups.values() for id_ in bucket}
    groups["conclusions"].extend(id_ for id_ in all_charts if id_ not in classified)

    def figures(category):
        items = "".join(chart(all_charts[id_], entries) for id_ in groups[category])
        return f'<div class="chartset">{items}</div>' if items else ""

    nav = "".join(f'<li>{link("#" + id_, title)}</li>' for id_, title, _ in CATEGORIES)
    sections = []
    for key, title, note in CATEGORIES[1:-1]:
        items = [wp for wp in wps if wp["category"] == key]
        inner = "".join(
            render_package(wp, [row for row in entries.values() if str(row["work_package"]).removeprefix("WP-") == wp["id"].removeprefix("WP-")], citations, impl, repro)
            for wp in items
        )
        sections.append(
            f'<section id="{key}" class="category"><div class="section-head"><h2>{e(title)}</h2><p>{e(note)}</p></div>'
            + inner + (architecture() if key == "context" else "") + figures(key) + "</section>"
        )
    logo = b64encode((HERE / "assets/iu-logo.png").read_bytes()).decode()
    css = (HERE / "styles/report.css").read_text()
    js = (HERE / "scripts/report.js").read_text()
    gov_link = link(source(GOVERNANCE, "docs/research/RESEARCH_EXECUTION_STATUS.md", "#528-scientific-supervisor-verdict--provisional-thesis-accepted-physical-p8-pending-2026-12-01"), "§5.28")
    runtime_link = link(f"{REPO}/commit/{RUNTIME}", RUNTIME[:7])
    html = f"""<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Aetron · Scientific Benchmark Reference</title>
<style>{css}</style><noscript><style>#lookup-tools,#theme,#found,.copy{{display:none}}</style></noscript>
</head>
<body>
<a class="skip" href="#main">Skip to report</a>
<header class="masthead">
  <div class="shell">
    <div class="topbar">
      <div class="institution"><img width="35" height="35" alt="" src="data:image/png;base64,{logo}"><div><strong>International University · VNU-HCM</strong><span>School of Computer Science and Engineering</span></div></div>
      <span class="edition">December 2026 · Research review</span>
    </div>
    <div class="mast-body">
      <div><p class="brand">Aetron research</p><h1>Scientific Benchmark Reference</h1>
      <p class="dek">Method selection and implementation evidence for smartphone activity tracking.</p></div>
      <dl class="mast-notes">
        <div><dt>Frozen runtime</dt><dd><code>{runtime_link}</code></dd></div>
        <div><dt>P0–P7</dt><dd>Accepted with restrictions · {gov_link}</dd></div>
        <div><dt>Physical P8</dt><dd>NOT TESTED</dd></div>
        <div><dt>Protected Z3 / G06</dt><dd>BLOCKED</dd></div>
        <div><dt>Global G08</dt><dd>FAIL</dd></div>
        <div><dt>Formal P9</dt><dd>GATED</dd></div>
      </dl>
    </div>
  </div>
</header>
<div class="shell layout">
  <aside class="nav">
    <div class="nav-inner"><details id="toc" open><summary>Contents</summary>
      <nav class="toc" aria-label="Report sections"><ul>{nav}</ul>
      <ul class="secondary"><li>{link("#application-validation", "Application-level validation")}</li><li>{link("#selection-matrix", "Selection matrix")}</li><li>{link("#future", "Optional future research")}</li></ul></nav>
    </details><button type="button" class="button theme-button" id="theme" aria-pressed="false">Dark mode</button></div>
  </aside>
  <main id="main" tabindex="-1">
    {methodology(wps, entries)}
    {"".join(sections)}
    {conclusions(figures("conclusions"), entries)}
    {application_validation()}
    {future()}
    <footer class="bottom">Context-Aware Recursive Bayesian Estimation for Indoor and Outdoor Activity Tracking ·
    {link(source(GOVERNANCE, "docs/research/P7_CONSOLIDATED_CLOSURE_20261201.md"), "P7 evidence synthesis")} ·
    {link(source(GOVERNANCE, "docs/research/RESEARCH_EXECUTION_STATUS.md"), "Scientific ledger")}</footer>
  </main>
</div>
<script>{js}</script>
</body></html>
"""
    (HERE / "index.html").write_text("\n".join(line.rstrip() for line in html.splitlines()) + "\n")
    print(f"{len(wps)} work packages, {len(entries)} scalar entries, {len(all_charts)} charts")


if __name__ == "__main__":
    main()
