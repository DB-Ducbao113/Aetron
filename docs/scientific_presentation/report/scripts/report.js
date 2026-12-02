(() => {
  const root = document.documentElement;
  const theme = document.querySelector("#theme");
  const setTheme = (value) => {
    root.dataset.theme = value;
    theme.textContent = value === "dark" ? "Light mode" : "Dark mode";
    theme.setAttribute("aria-pressed", String(value === "dark"));
  };
  try { setTheme(localStorage.getItem("aetron-research-theme") === "dark" ? "dark" : "light"); } catch { setTheme("light"); }
  theme.addEventListener("click", () => {
    const value = root.dataset.theme === "dark" ? "light" : "dark";
    setTheme(value);
    try { localStorage.setItem("aetron-research-theme", value); } catch { /* Local storage is browser-dependent for local files. */ }
  });

  const search = document.querySelector("#search");
  const mode = document.querySelector("#status-filter");
  const fold = (value) => value.toLowerCase().normalize("NFD").replace(/\p{Mark}/gu, "");
  const update = () => {
    const terms = fold(search.value).trim().split(/\s+/).filter(Boolean);
    const matches = new Set();
    document.querySelectorAll("details.wp").forEach((element) => {
      const found = terms.every((term) => fold(element.dataset.search).includes(term));
      const selected = !mode.value || element.dataset.tags.split(" ").includes(mode.value);
      element.hidden = !(found && selected);
      if (!element.hidden) matches.add(element.id);
    });
    document.querySelectorAll("[data-wp-row]").forEach((row) => { row.hidden = !matches.has(row.dataset.wpRow); });
    document.querySelector("#found").textContent = matches.size + (matches.size === 1 ? " matching work package" : " matching work packages");
  };
  search.addEventListener("input", update);
  mode.addEventListener("change", update);
  document.querySelector("#clear").addEventListener("click", () => {
    search.value = "";
    mode.value = "";
    update();
    search.focus();
  });

  document.querySelectorAll(".copy").forEach((button) => {
    button.addEventListener("click", async () => {
      const element = document.getElementById(button.dataset.copy);
      const text = element.textContent;
      try {
        await navigator.clipboard.writeText(text);
        button.textContent = "Copied";
      } catch {
        const range = document.createRange();
        range.selectNodeContents(element);
        window.getSelection().removeAllRanges();
        window.getSelection().addRange(range);
        button.textContent = "Selected. Copy with keyboard";
      }
      setTimeout(() => { button.textContent = "Copy command"; }, 2200);
    });
  });

  const revealTarget = () => {
    if (!window.location.hash) return;
    const element = document.getElementById(window.location.hash.slice(1));
    if (!element) return;
    const work = element.closest("details.wp");
    if (work?.hidden) {
      search.value = "";
      mode.value = "";
      update();
    }
    for (let node = element; node; node = node.parentElement) {
      if (node.tagName === "DETAILS") node.open = true;
    }
    element.scrollIntoView({block: "start"});
    const category = element.closest("section[id]");
    document.querySelectorAll(".toc a").forEach((anchor) => {
      if (anchor.hash === window.location.hash || anchor.hash === "#" + category?.id) anchor.setAttribute("aria-current", "location");
      else anchor.removeAttribute("aria-current");
    });
  };
  addEventListener("hashchange", revealTarget);
  const compact = matchMedia("(max-width: 780px)");
  const toc = document.querySelector("#toc");
  const syncToc = () => { toc.open = !compact.matches; };
  syncToc();
  compact.addEventListener("change", syncToc);
  toc.querySelectorAll("a").forEach((link) => link.addEventListener("click", () => {
    if (compact.matches) toc.open = false;
  }));
  let printStates = [];
  addEventListener("beforeprint", () => {
    printStates = Array.from(document.querySelectorAll("details"), (detail) => [detail, detail.open]);
    printStates.forEach(([detail]) => { detail.open = detail.classList.contains("wp"); });
  });
  addEventListener("afterprint", () => { printStates.forEach(([detail, open]) => { detail.open = open; }); });

  // Offline P8 physical validation calculator & AV-05 evaluator JSON viewer
  const escHtml = (v) => String(v ?? "").replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c]));
  const numVal = (el) => {
    if (!el || el.value.trim() === "") return null;
    const n = Number(el.value);
    return Number.isFinite(n) && n >= 0 ? n : null;
  };
  const fmtErr = (est, ref, unit) => {
    if (est === null || ref === null) return "NOT TESTED";
    const ae = Math.abs(est - ref);
    const bias = est - ref;
    const sign = bias >= 0 ? "+" : "";
    if (ref === 0) return `${ae.toFixed(2)} ${unit} (APE omitted: ref=0)`;
    const ape = (100 * ae) / ref;
    return `${ae.toFixed(2)} ${unit} (${ape.toFixed(2)}% APE, bias ${sign}${bias.toFixed(2)})`;
  };
  const recomputeCard = (card) => {
    const q = (f) => card.querySelector(`[data-p8-field="${f}"]`);
    const refDist = numVal(q("ref_dist"));
    const aetDist = numVal(q("aet_dist"));
    const refDur = numVal(q("ref_dur"));
    const refSteps = numVal(q("ref_steps"));
    const aetSteps = numVal(q("aet_steps"));
    card.querySelector('[data-p8-out="dist"]').textContent = fmtErr(aetDist, refDist, "m");
    card.querySelector('[data-p8-out="steps"]').textContent = fmtErr(aetSteps, refSteps, "steps");
    const speedOut = card.querySelector('[data-p8-out="speed"]');
    if (refDist !== null && refDur !== null && refDur > 0) {
      const kmh = (refDist / refDur) * 3.6;
      const pace = refDist > 0 ? `${(refDur / (refDist / 1000) / 60).toFixed(2)} min/km` : "n/a";
      speedOut.textContent = `${kmh.toFixed(2)} km/h · ${pace} (derived)`;
    } else {
      speedOut.textContent = "NOT TESTED";
    }
  };
  const fmtEvalMetric = (m, unit) => {
    if (!m || typeof m !== "object") return "UNAVAILABLE";
    if (m.status !== "EVALUATED") return `${m.status || "UNAVAILABLE"}${m.guard_note ? " (" + m.guard_note + ")" : ""}`;
    const ape = m.absolute_percentage_error_pct !== null && m.absolute_percentage_error_pct !== undefined
      ? `${Number(m.absolute_percentage_error_pct).toFixed(2)}% APE`
      : (m.ape_omitted_reason ? `APE omitted: ${m.ape_omitted_reason}` : "APE n/a");
    const avail = m.availability_state && m.availability_state !== "available" ? ` [${m.availability_state}]` : "";
    return `ref=${m.reference} · est=${m.estimated} · AE=${m.absolute_error} ${unit} (${ape})${avail}`;
  };
  const validateImportedReport = (parsed) => {
    if (!parsed || typeof parsed !== "object" || Array.isArray(parsed)) return "Expected JSON object.";
    if (parsed.schema_version !== "aetron.app_validation.v2") return `Unsupported schema_version: ${parsed.schema_version} (expected aetron.app_validation.v2).`;
    if (!Array.isArray(parsed.trials) || parsed.trials.length === 0) return "Report must include a non-empty 'trials' array.";
    const seen = new Set();
    for (const t of parsed.trials) {
      if (!t || typeof t !== "object" || !t.trial_id || typeof t.trial_id !== "string") return "Each trial requires a string trial_id.";
      if (seen.has(t.trial_id)) return `Duplicate trial_id in imported report: ${t.trial_id}`;
      seen.add(t.trial_id);
      if (!["walking", "running", "cycling"].includes(String(t.activity_mode || "").toLowerCase())) return `Invalid activity_mode in ${t.trial_id}.`;
      if (!t.independent_metrics || !t.derived_correlated_metrics || !t.data_integrity) return `Missing metric or integrity blocks in ${t.trial_id}.`;
    }
    return null;
  };
  const renderImportedReport = (parsed) => {
    const panel = document.querySelector("#app-p8-imported-panel");
    const modeBox = document.querySelector("#app-p8-mode-summary");
    const trialsBox = document.querySelector("#app-p8-trials-table");
    if (!panel || !modeBox || !trialsBox) return;

    // Mode-specific aggregates + denominators (no global PASS)
    const byMode = parsed.by_mode || {};
    const modeRows = ["walking", "running", "cycling"].map((mode) => {
      const m = byMode[mode];
      if (!m || !m.n_trials) return `<tr><td><strong>${escHtml(mode)}</strong></td><td>0</td><td colspan="3">NOT TESTED</td></tr>`;
      const d = m.distance || {};
      const denoms = `offered=${d.n_offered ?? 0}, eval=${d.n_evaluated ?? 0}, ape=${d.n_ape_eligible ?? 0}, zero_ref=${d.n_excluded_zero_reference ?? 0}, incomp=${d.n_incompatible ?? 0}, unavail=${d.n_unavailable ?? 0}`;
      const score = d.mape_pct !== null && d.mape_pct !== undefined
        ? `MAPE ${Number(d.mape_pct).toFixed(2)}% (MAE ${d.mae} m)`
        : (d.single_trial_ape_pct !== null && d.single_trial_ape_pct !== undefined
          ? `Single-trial APE ${Number(d.single_trial_ape_pct).toFixed(2)}%`
          : d.verdict || "NOT_TESTED");
      return `<tr><td><strong>${escHtml(mode)}</strong></td><td>${escHtml(m.n_trials)}</td><td>${escHtml(score)}</td><td>${escHtml(d.verdict || "NOT_TESTED")}</td><td><span class="meta">${escHtml(denoms)}</span></td></tr>`;
    }).join("");
    modeBox.innerHTML = `<table class="app-table"><caption>Mode-specific aggregates (global_application_pass=${escHtml(parsed.global_application_pass)}; EC-P6-03=${escHtml(parsed.ec_p6_03_active_defect || "FAIL")})</caption><thead><tr><th>Mode</th><th>Trials</th><th>Distance Error</th><th>Verdict</th><th>Denominators</th></tr></thead><tbody>${modeRows}</tbody></table>`;

    // All imported trials (never overwrites same-mode trials; displays evaluator results verbatim)
    const trialRows = parsed.trials.map((t) => {
      const integ = t.data_integrity || {};
      const provBadge = integ.complete_verification === true
        ? '<span class="app-badge verified">INDEPENDENTLY VERIFIED</span>'
        : (integ.status === "FAIL"
          ? '<span class="app-badge fail">IMPORTED · INTEGRITY FAIL</span>'
          : '<span class="app-badge">IMPORTED EVIDENCE</span>');
      const ind = t.independent_metrics || {};
      const der = t.derived_correlated_metrics || {};
      const restr = Array.isArray(t.restrictions) && t.restrictions.length ? t.restrictions.join(" | ") : "None";
      return `<tr>`
        + `<td><strong>${escHtml(t.trial_id)}</strong><br>${provBadge}<br><span class="meta">${escHtml(t.activity_mode)} · ${escHtml(t.protocol_identity || "unspecified")}</span></td>`
        + `<td>${escHtml(fmtEvalMetric(ind.distance, "m"))}</td>`
        + `<td>${escHtml(fmtEvalMetric(ind.steps, "steps"))}</td>`
        + `<td>${escHtml(fmtEvalMetric(der.avg_speed, "km/h"))}<br><span class="meta">Cadence: ${escHtml(fmtEvalMetric(der.cadence, "spm"))}</span></td>`
        + `<td><strong>${escHtml(integ.status || "NOT_AVAILABLE")}</strong><br><span class="meta">EC-P6-03: ${escHtml(integ.ec_p6_03_active_defect || "FAIL")}</span></td>`
        + `<td><span class="meta">${escHtml(restr)}</span></td>`
        + `</tr>`;
    }).join("");
    trialsBox.innerHTML = `<table class="app-table"><caption>All imported trials (${parsed.trials.length})</caption><thead><tr><th>Trial &amp; Provenance</th><th>Distance</th><th>Steps</th><th>Derived Speed / Cadence</th><th>Integrity</th><th>Restrictions</th></tr></thead><tbody>${trialRows}</tbody></table>`;
    panel.hidden = false;
  };

  if (typeof window !== "undefined") {
    window.__aetronAppValidation = { validateImportedReport, fmtEvalMetric, fmtErr };
  }

  document.querySelectorAll(".app-p8-card").forEach((card) => {
    card.querySelectorAll("input").forEach((inp) => inp.addEventListener("input", () => recomputeCard(card)));
  });
  const p8Reset = document.querySelector("#app-p8-reset");
  const p8Msg = document.querySelector("#app-p8-msg");
  const p8Import = document.querySelector("#app-p8-import");
  if (p8Reset) {
    p8Reset.addEventListener("click", () => {
      document.querySelectorAll(".app-p8-card").forEach((card) => {
        card.querySelectorAll("input").forEach((inp) => { inp.value = ""; });
        recomputeCard(card);
      });
      const panel = document.querySelector("#app-p8-imported-panel");
      if (panel) panel.hidden = true;
      if (p8Msg) p8Msg.textContent = "Reset complete. All physical measurements are NOT TESTED.";
    });
  }
  if (p8Import) {
    p8Import.addEventListener("change", async () => {
      const file = p8Import.files?.[0];
      if (!file) return;
      try {
        const parsed = JSON.parse(await file.text());
        const err = validateImportedReport(parsed);
        if (err) {
          if (p8Msg) p8Msg.textContent = `Rejected import: ${err}`;
        } else {
          renderImportedReport(parsed);
          if (p8Msg) p8Msg.textContent = `Imported ${parsed.trials.length} trial(s) from ${parsed.schema_version} (offline; no silent recomputation).`;
        }
      } catch {
        if (p8Msg) p8Msg.textContent = "Rejected import: malformed JSON file. Physical results unchanged.";
      }
      p8Import.value = "";
    });
  }
  revealTarget();
})();
