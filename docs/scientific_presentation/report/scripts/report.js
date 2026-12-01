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
  revealTarget();
})();
