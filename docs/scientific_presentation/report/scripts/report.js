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

  // Offline P8 physical validation calculator (Workstream E)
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
      if (p8Msg) p8Msg.textContent = "Reset complete. All physical measurements are NOT TESTED.";
    });
  }
  if (p8Import) {
    p8Import.addEventListener("change", async () => {
      const file = p8Import.files?.[0];
      if (!file) return;
      try {
        const parsed = JSON.parse(await file.text());
        const trials = Array.isArray(parsed.trials) ? parsed.trials : [];
        let loaded = 0;
        trials.forEach((t) => {
          const mode = String(t.activity_mode || "").toLowerCase();
          const rec = mode === "walking" ? "R01" : mode === "running" ? "R02" : mode === "cycling" ? "R03" : null;
          const card = rec ? document.querySelector(`.app-p8-card[data-p8-record="${rec}"]`) : null;
          if (!card) return;
          const setF = (f, v) => { const el = card.querySelector(`[data-p8-field="${f}"]`); if (el) el.value = (v !== null && v !== undefined) ? String(v) : ""; };
          const ind = t.independent_metrics || {};
          setF("ref_dist", ind.distance?.reference ?? t.reference_distance_m);
          setF("aet_dist", ind.distance?.estimated);
          setF("ref_dur", ind.elapsed_duration?.reference ?? t.reference_duration_sec);
          setF("ref_steps", ind.steps?.reference ?? t.reference_steps);
          setF("aet_steps", ind.steps?.estimated);
          recomputeCard(card);
          loaded += 1;
        });
        if (p8Msg) p8Msg.textContent = loaded ? `Imported ${loaded} verified trial(s) offline.` : "No matching R01/R02/R03 trials found in JSON.";
      } catch {
        if (p8Msg) p8Msg.textContent = "Invalid JSON file. Physical results unchanged.";
      }
      p8Import.value = "";
    });
  }
  revealTarget();
})();
