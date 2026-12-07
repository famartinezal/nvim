(() => {
  const port = __NVIM_PORT__;
  const token = "__NVIM_TOKEN__";
  const base = "http://127.0.0.1:" + port + "/jump/" + token + "/";
  document.documentElement.classList.add("nvim-source-sync");
  const style = document.createElement("style");
  style.textContent =
    "[data-nvim-line]{cursor:pointer}" +
    "[data-nvim-line]:hover{outline:1px dotted color-mix(in srgb,currentColor 28%,transparent);outline-offset:2px}";
  document.head.appendChild(style);
  document.addEventListener("click", (event) => {
    if (event.button !== 0 || event.ctrlKey || event.metaKey || event.shiftKey || event.altKey) return;
    const enlace = event.target.closest("a[href]");
    if (enlace && !enlace.getAttribute("href").startsWith("#cb")) return;
    if (event.target.closest("button,input,select,textarea,summary,[role=button]")) return;
    const block = event.target.closest("[data-nvim-line]");
    if (!block) return;
    const line = Number(block.getAttribute("data-nvim-line"));
    if (!Number.isInteger(line) || line < 1) return;
    const beacon = new Image();
    beacon.src = base + line + "?t=" + Date.now();
  }, true);
})();
