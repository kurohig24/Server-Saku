/* ServerSaku site interactions: tema, reveal, tab, misi demo, rilis. */
(function () {
  "use strict";

  var root = document.documentElement;
  var body = document.body;
  var reduceMotion = window.matchMedia("(prefers-reduced-motion: reduce)");
  var canHover = window.matchMedia("(hover: hover) and (pointer: fine)");
  var lang = root.lang || "id";

  /* ---------- Tema ---------- */

  function currentTheme() {
    return root.getAttribute("data-theme") === "dark" ? "dark" : "light";
  }

  function applyTheme(theme) {
    if (theme === "dark") {
      root.setAttribute("data-theme", "dark");
    } else {
      root.removeAttribute("data-theme");
    }
    try {
      localStorage.setItem("ss-theme", theme);
    } catch (e) {}
    var toggle = document.querySelector("[data-theme-toggle]");
    if (toggle) {
      toggle.setAttribute("aria-pressed", theme === "dark" ? "true" : "false");
    }
    var frame = document.querySelector("[data-demo-frame]");
    if (frame && frame.contentWindow) {
      frame.contentWindow.postMessage(
        { type: "ss-theme", dark: theme === "dark" },
        "*"
      );
    }
  }

  var toggle = document.querySelector("[data-theme-toggle]");
  if (toggle) {
    toggle.addEventListener("click", function () {
      applyTheme(currentTheme() === "dark" ? "light" : "dark");
    });
    toggle.setAttribute(
      "aria-pressed",
      currentTheme() === "dark" ? "true" : "false"
    );
  }

  /* ---------- Menu navigasi mobile ---------- */

  var navToggle = document.querySelector("[data-nav-toggle]");
  var siteNav = document.getElementById("site-nav");
  if (navToggle && siteNav) {
    var setNav = function (open) {
      navToggle.setAttribute("aria-expanded", open ? "true" : "false");
      siteNav.classList.toggle("open", open);
    };
    navToggle.addEventListener("click", function (event) {
      event.stopPropagation();
      setNav(navToggle.getAttribute("aria-expanded") !== "true");
    });
    siteNav.querySelectorAll("a").forEach(function (link) {
      link.addEventListener("click", function () {
        setNav(false);
      });
    });
    document.addEventListener("click", function (event) {
      if (!siteNav.contains(event.target) && !navToggle.contains(event.target)) {
        setNav(false);
      }
    });
    document.addEventListener("keydown", function (event) {
      if (event.key === "Escape") setNav(false);
    });
    var desktop = window.matchMedia("(min-width: 761px)");
    var onBreakpoint = function () {
      if (desktop.matches) setNav(false);
    };
    if (desktop.addEventListener) desktop.addEventListener("change", onBreakpoint);
  }

  /* ---------- Header + progress scroll ---------- */

  var header = document.querySelector(".site-header");
  var progress = document.querySelector(".progress");
  var ticking = false;

  function onScroll() {
    var y = window.scrollY || window.pageYOffset;
    if (header) header.classList.toggle("scrolled", y > 8);
    if (progress) {
      var max = document.documentElement.scrollHeight - window.innerHeight;
      var ratio = max > 0 ? Math.min(1, y / max) : 0;
      progress.style.transform = "scaleX(" + ratio + ")";
    }
    ticking = false;
  }
  window.addEventListener(
    "scroll",
    function () {
      if (!ticking) {
        ticking = true;
        window.requestAnimationFrame(onScroll);
      }
    },
    { passive: true }
  );
  onScroll();

  /* ---------- Reveal saat masuk viewport ---------- */

  var reveals = document.querySelectorAll(".reveal");
  if ("IntersectionObserver" in window && !reduceMotion.matches) {
    var io = new IntersectionObserver(
      function (entries) {
        entries.forEach(function (entry) {
          if (entry.isIntersecting) {
            entry.target.classList.add("in");
            io.unobserve(entry.target);
          }
        });
      },
      { rootMargin: "0px 0px -8% 0px", threshold: 0.08 }
    );
    reveals.forEach(function (el) {
      io.observe(el);
    });
  } else {
    reveals.forEach(function (el) {
      el.classList.add("in");
    });
  }

  /* ---------- Kartu fitur mekar ---------- */

  document.querySelectorAll(".feature").forEach(function (card) {
    card.addEventListener("click", function () {
      var open = card.getAttribute("aria-expanded") === "true";
      card.setAttribute("aria-expanded", open ? "false" : "true");
    });
  });

  /* ---------- Tab screenshot ---------- */

  var shotButtons = document.querySelectorAll("[data-shot]");
  var shotImages = document.querySelectorAll("[data-shot-img]");
  shotButtons.forEach(function (button) {
    button.addEventListener("click", function () {
      var key = button.getAttribute("data-shot");
      shotButtons.forEach(function (other) {
        other.setAttribute(
          "aria-pressed",
          other === button ? "true" : "false"
        );
      });
      shotImages.forEach(function (img) {
        img.classList.toggle("on", img.getAttribute("data-shot-img") === key);
      });
    });
  });

  /* ---------- Tilt kartu hero ---------- */

  var tilt = document.querySelector("[data-tilt]");
  if (tilt && canHover.matches && !reduceMotion.matches) {
    tilt.addEventListener("pointermove", function (event) {
      var rect = tilt.getBoundingClientRect();
      var dx = (event.clientX - rect.left) / rect.width - 0.5;
      var dy = (event.clientY - rect.top) / rect.height - 0.5;
      tilt.style.transform =
        "rotate(-1.4deg) rotateY(" + dx * 7 + "deg) rotateX(" + -dy * 7 + "deg)";
    });
    tilt.addEventListener("pointerleave", function () {
      tilt.style.transform = "";
    });
  }

  /* ---------- Rilis dari GitHub (fallback statis di HTML) ---------- */

  var repo = body.getAttribute("data-repo");
  var releaseNodes = document.querySelectorAll("[data-release], [data-asset]");

  function classifyAsset(name) {
    if (!/\.apk$/i.test(name)) return null;
    if (/arm64/i.test(name)) return "arm64";
    if (/armeabi|armv7/i.test(name)) return "armv7";
    if (/x86/i.test(name)) return null;
    return "universal";
  }

  function prettySize(bytes) {
    if (!bytes) return "";
    return (bytes / 1048576).toFixed(1) + " MB";
  }

  function paintRelease(release) {
    var date = new Date(release.published_at);
    var dateText = isNaN(date.getTime())
      ? ""
      : date.toLocaleDateString(lang === "en" ? "en-GB" : "id-ID", {
          day: "numeric",
          month: "long",
          year: "numeric",
        });
    document.querySelectorAll("[data-release]").forEach(function (el) {
      var field = el.getAttribute("data-release");
      if (field === "tag") el.textContent = release.tag_name;
      if (field === "date") el.textContent = dateText;
    });

    var assets = release.assets || [];
    var byAbi = {};
    assets.forEach(function (asset) {
      var abi = classifyAsset(asset.name);
      if (abi && !byAbi[abi]) byAbi[abi] = asset;
    });

    document.querySelectorAll("[data-asset]").forEach(function (el) {
      var abi = el.getAttribute("data-asset");
      var asset = byAbi[abi];
      var row = el.closest(".download-row");
      if (!asset) {
        if (row) row.hidden = true;
        return;
      }
      el.href = asset.browser_download_url;
      var size = row ? row.querySelector("[data-asset-size]") : null;
      if (size) size.textContent = prettySize(asset.size);
    });

    var universal = byAbi.universal;
    document.querySelectorAll("[data-download]").forEach(function (el) {
      el.href = universal
        ? universal.browser_download_url
        : release.html_url;
    });
  }

  if (repo && releaseNodes.length) {
    fetch("https://api.github.com/repos/" + repo + "/releases/latest", {
      headers: { Accept: "application/vnd.github+json" },
    })
      .then(function (response) {
        return response.ok ? response.json() : null;
      })
      .then(function (release) {
        if (release) paintRelease(release);
      })
      .catch(function () {});
  }

  /* ---------- Statistik GitHub (bintang, fork, unduhan) ---------- */

  var statNodes = document.querySelectorAll("[data-stat]");

  function formatCount(value) {
    if (value < 1000) return String(value);
    try {
      return new Intl.NumberFormat(lang === "en" ? "en" : "id", {
        notation: "compact",
        maximumFractionDigits: 1,
      }).format(value);
    } catch (e) {
      return String(value);
    }
  }

  function setStat(name, value) {
    document.querySelectorAll('[data-stat="' + name + '"]').forEach(function (el) {
      if (reduceMotion.matches || value === 0) {
        el.textContent = formatCount(value);
        return;
      }
      var started = performance.now();
      var duration = 900;
      function tick(now) {
        var t = Math.min(1, (now - started) / duration);
        var eased = 1 - Math.pow(1 - t, 3);
        el.textContent = formatCount(Math.round(value * eased));
        if (t < 1) requestAnimationFrame(tick);
      }
      requestAnimationFrame(tick);
    });
  }

  if (repo && statNodes.length) {
    fetch("https://api.github.com/repos/" + repo, {
      headers: { Accept: "application/vnd.github+json" },
    })
      .then(function (response) {
        return response.ok ? response.json() : null;
      })
      .then(function (data) {
        if (!data) return;
        setStat("stars", data.stargazers_count || 0);
        setStat("forks", data.forks_count || 0);
      })
      .catch(function () {});

    // Total unduhan = jumlah download_count semua aset di semua rilis.
    fetch("https://api.github.com/repos/" + repo + "/releases?per_page=100", {
      headers: { Accept: "application/vnd.github+json" },
    })
      .then(function (response) {
        return response.ok ? response.json() : null;
      })
      .then(function (releases) {
        if (!Array.isArray(releases)) return;
        var total = 0;
        releases.forEach(function (release) {
          (release.assets || []).forEach(function (asset) {
            total += asset.download_count || 0;
          });
        });
        setStat("downloads", total);
      })
      .catch(function () {});
  }

  /* ---------- ABI picker ---------- */

  var abiButtons = document.querySelectorAll("[data-abi-pick]");
  abiButtons.forEach(function (button) {
    button.addEventListener("click", function () {
      var abi = button.getAttribute("data-abi-pick");
      abiButtons.forEach(function (other) {
        other.setAttribute(
          "aria-pressed",
          other === button ? "true" : "false"
        );
      });
      document.querySelectorAll(".download-row[data-abi]").forEach(function (row) {
        var hot = row.getAttribute("data-abi") === abi;
        row.classList.toggle("hot", hot);
        if (hot) syncChecksum(row);
      });
    });
  });

  function syncChecksum(row) {
    var hash = document.querySelector("[data-hash]");
    if (!hash) return;
    hash.textContent = row.getAttribute("data-checksum") || "";
    var label = document.querySelector("[data-hash-label]");
    if (label) {
      var name = row.getAttribute("data-abi");
      label.textContent = name === "universal"
        ? "universal"
        : name === "arm64"
        ? "arm64-v8a"
        : "armeabi-v7a";
    }
  }

  var initialRow = document.querySelector(".download-row.hot[data-abi]");
  if (initialRow) syncChecksum(initialRow);

  /* ---------- Tombol salin ---------- */

  document.querySelectorAll("[data-copy]").forEach(function (button) {
    button.addEventListener("click", function () {
      var target = document.querySelector(button.getAttribute("data-copy"));
      if (!target) return;
      var text = target.textContent.trim();
      var done = function () {
        var old = button.textContent;
        button.textContent = lang === "en" ? "Copied" : "Tersalin";
        setTimeout(function () {
          button.textContent = old;
        }, 1400);
      };
      if (navigator.clipboard && navigator.clipboard.writeText) {
        navigator.clipboard.writeText(text).then(done, function () {});
      } else {
        var area = document.createElement("textarea");
        area.value = text;
        document.body.appendChild(area);
        area.select();
        try {
          document.execCommand("copy");
          done();
        } catch (e) {}
        document.body.removeChild(area);
      }
    });
  });

  /* ---------- Misi demo peta ---------- */

  var frame = document.querySelector("[data-demo-frame]");
  var missionList = document.querySelector("[data-mission-list]");
  var missionBar = document.querySelector("[data-mission-bar]");
  var missionCount = document.querySelector("[data-mission-count]");
  var missionDone = document.querySelector("[data-mission-done]");
  var mission = [];
  var found = new Set();

  var missionText = {
    singleProxy: function (p) {
      return lang === "en"
        ? "Single proxy: " + p.proxy + " serves " + p.count + " sites"
        : "Proxy tunggal: " + p.proxy + " menopang " + p.count + " situs";
    },
    dbShared: function (p) {
      return lang === "en"
        ? "Shared database: " + p.db + " used by " + p.count + " apps"
        : "Database bersama: " + p.db + " dipakai " + p.count + " aplikasi";
    },
    publicPort: function (p) {
      return lang === "en"
        ? "Public port: " + p.port + " (" + p.process + ") exposed"
        : "Port publik: " + p.port + " (" + p.process + ") terbuka";
    },
  };

  function labelFor(issue) {
    var make = missionText[issue.code];
    if (!make) return issue.code;
    return make(issue.params || {});
  }

  function restoreFound() {
    try {
      var saved = JSON.parse(sessionStorage.getItem("ss-mission") || "[]");
      if (Array.isArray(saved)) {
        saved.forEach(function (code) {
          found.add(code);
        });
      }
    } catch (e) {}
  }

  function saveFound() {
    try {
      sessionStorage.setItem("ss-mission", JSON.stringify(Array.from(found)));
    } catch (e) {}
  }

  function renderMission() {
    if (!missionList) return;
    missionList.innerHTML = "";
    mission.forEach(function (issue) {
      var item = document.createElement("li");
      var isFound = found.has(issue.code);
      if (isFound) item.className = "found";
      var dot = document.createElement("span");
      dot.className = "m-dot";
      dot.textContent = isFound ? "✓" : "";
      item.appendChild(dot);
      item.appendChild(document.createTextNode(labelFor(issue)));
      missionList.appendChild(item);
    });
    var total = mission.length || 1;
    if (missionBar) missionBar.style.width = (found.size / total) * 100 + "%";
    if (missionCount) {
      missionCount.textContent = found.size + "/" + mission.length;
    }
    if (missionDone) {
      missionDone.classList.toggle(
        "show",
        mission.length > 0 && found.size >= mission.length
      );
    }
  }

  function checkFound(id) {
    mission.forEach(function (issue) {
      if ((issue.nodeIds || []).indexOf(id) !== -1 && !found.has(issue.code)) {
        found.add(issue.code);
        saveFound();
        renderMission();
      }
    });
  }

  if (frame) {
    restoreFound();
    window.addEventListener("message", function (event) {
      if (event.source !== frame.contentWindow) return;
      var data = event.data || {};
      if (data.type === "ss-ready" && Array.isArray(data.mission)) {
        mission = data.mission;
        // Buang status tersimpan dari versi misi lama.
        Array.from(found).forEach(function (code) {
          var still = mission.some(function (issue) {
            return issue.code === code;
          });
          if (!still) found.delete(code);
        });
        renderMission();
      }
      if (data.type === "ss-node" && data.id) {
        checkFound(data.id);
      }
    });
    frame.addEventListener("load", function () {
      if (frame.contentWindow) {
        frame.contentWindow.postMessage(
          { type: "ss-theme", dark: currentTheme() === "dark" },
          "*"
        );
      }
    });
  }

  /* ---------- Changelog ---------- */

  var changelog = document.querySelector("[data-changelog]");
  if (changelog && repo) {
    fetch(
      "https://api.github.com/repos/" + repo + "/releases?per_page=6",
      { headers: { Accept: "application/vnd.github+json" } }
    )
      .then(function (response) {
        return response.ok ? response.json() : null;
      })
      .then(function (releases) {
        if (!Array.isArray(releases) || releases.length === 0) {
          changelog.querySelector(".loading-text").textContent =
            lang === "en"
              ? "Could not load releases. Open GitHub for the full list."
              : "Gagal memuat rilis. Buka GitHub untuk daftar lengkap.";
          return;
        }
        changelog.innerHTML = "";
        releases.forEach(function (release) {
          changelog.appendChild(releaseCard(release));
        });
      })
      .catch(function () {});
  }

  function releaseCard(release) {
    var article = document.createElement("article");
    article.className = "release";

    var title = document.createElement("h2");
    title.appendChild(document.createTextNode(release.name || release.tag_name));
    var tag = document.createElement("span");
    tag.className = "tag";
    tag.textContent = release.tag_name;
    title.appendChild(tag);
    article.appendChild(title);

    var time = document.createElement("time");
    var date = new Date(release.published_at);
    time.dateTime = release.published_at || "";
    time.textContent = isNaN(date.getTime())
      ? ""
      : date.toLocaleDateString(lang === "en" ? "en-GB" : "id-ID", {
          day: "numeric",
          month: "long",
          year: "numeric",
        });
    article.appendChild(time);

    var bodyEl = document.createElement("div");
    bodyEl.className = "body";
    bodyEl.textContent = release.body || "";
    article.appendChild(bodyEl);

    var assets = release.assets || [];
    if (assets.length) {
      var row = document.createElement("div");
      row.className = "assets";
      assets.forEach(function (asset) {
        var link = document.createElement("a");
        link.href = asset.browser_download_url;
        link.textContent =
          asset.name.replace(/^ServerSaku-/, "") +
          " · " +
          (asset.size / 1048576).toFixed(1) +
          " MB";
        row.appendChild(link);
      });
      article.appendChild(row);
    }
    return article;
  }
})();
