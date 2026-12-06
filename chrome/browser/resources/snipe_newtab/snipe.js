(function () {
  "use strict";

  // Tiles + search are static HTML (index.html). The search form posts via its
  // own action=GET, so it works with JS disabled. This script only powers the
  // "Check for updates" button and a graceful icon fallback for any missing PNG.

  const UPDATE_CHECK_BTN_ID = "snipe-update-check";
  const UPDATE_CHECK_VERSION_ID = "snipe-version-label";
  const UPDATE_CHECK_URL = "https://snipebrowser.com/check";
  const SNIPE_FALLBACK = "assets/product_logo_64.png";

  function snipeVersion() {
    // Always prefer the live browser UA — staged HTML used to bake a stale
    // version string (e.g. 140.0.7339.129) into window.SNIPE_VERSION.
    const ua = navigator.userAgent || "";
    let m = ua.match(/\bSnipe\/([\d.]+)/);
    if (m) return m[1];
    m = ua.match(/\bChrome\/([\d.]+)/);
    if (m) return m[1];
    const v = window.SNIPE_VERSION;
    if (typeof v === "string" && v && v.indexOf("{{") !== 0) return v;
    return "dev";
  }

  function snipeArch() {
    const ua = (navigator.userAgent || "").toLowerCase();
    if (ua.indexOf("win64") !== -1 || ua.indexOf("x64") !== -1 || ua.indexOf("amd64") !== -1) {
      return "x64";
    }
    if (ua.indexOf("arm64") !== -1 || ua.indexOf("aarch64") !== -1) {
      return "arm64";
    }
    // x86 Vista/XP SKUs omit Win64/WOW64 from the UA on purpose.
    if (ua.indexOf("windows") !== -1) return "x86";
    const m = document.querySelector('meta[name="snipe-arch"]');
    if (!m) return "unknown";
    const v = m.getAttribute("content") || "";
    if (!v || v.indexOf("{{") === 0) return "unknown";
    return v;
  }

  function snipeOs() {
    const p = (navigator.platform || "").toLowerCase();
    if (p.indexOf("win") === 0) return "windows";
    if (p.indexOf("mac") === 0) return "mac";
    if (p.indexOf("linux") === 0) return "linux";
    return "unknown";
  }

  function initials(label) {
    return label
      .split(/\s+/)
      .map(function (w) { return w[0]; })
      .join("")
      .slice(0, 2)
      .toUpperCase();
  }

  function bindIconFallback() {
    const imgs = document.querySelectorAll("img.tile__icon");
    imgs.forEach(function (img) {
      let triedFallback = false;
      img.addEventListener("error", function () {
        if (!triedFallback) {
          triedFallback = true;
          img.src = SNIPE_FALLBACK;
          return;
        }
        const tile = img.closest(".tile");
        const labelEl = tile ? tile.querySelector(".tile__label") : null;
        const label = labelEl ? labelEl.textContent : "";
        const span = document.createElement("span");
        span.className = "tile__icon tile__icon--fallback";
        span.textContent = initials(label);
        img.replaceWith(span);
      });
    });
  }

  function bindUpdateCheck() {
    const btn = document.getElementById(UPDATE_CHECK_BTN_ID);
    const label = document.getElementById(UPDATE_CHECK_VERSION_ID);
    if (!btn) return;

    const v = snipeVersion();
    if (label) label.textContent = "v" + v;

    btn.addEventListener("click", function () {
      const params =
        "?product=snipe" +
        "&version=" + encodeURIComponent(v) +
        "&os=" + encodeURIComponent(snipeOs()) +
        "&arch=" + encodeURIComponent(snipeArch());
      window.location.href = UPDATE_CHECK_URL + params;
    });
  }

  bindIconFallback();
  bindUpdateCheck();
})();

