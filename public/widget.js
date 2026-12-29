(function () {
  var script = document.currentScript;
  if (!script) return;

  var appSlug = script.getAttribute("data-app");
  if (!appSlug) return;

  var host = script.getAttribute("data-host") || new URL(script.src).origin;
  var token = script.getAttribute("data-token") || "";
  var initialColor = script.getAttribute("data-color") || "#0f172a";
  if (!/^#(?:[0-9a-fA-F]{3}|[0-9a-fA-F]{6})$/.test(initialColor)) initialColor = "#0f172a";
  var initialTextColor = "#ffffff";
  var isOpen = false;
  var isExpanded = false;
  var isHovered = false;
  var unreadCount = 0;
  var reducedMotion = window.matchMedia && window.matchMedia("(prefers-reduced-motion: reduce)").matches;

  function createSvgIcon(paths) {
    var svg = document.createElementNS("http://www.w3.org/2000/svg", "svg");
    svg.setAttribute("width", "24");
    svg.setAttribute("height", "24");
    svg.setAttribute("viewBox", "0 0 24 24");
    svg.setAttribute("fill", "none");
    svg.setAttribute("stroke", "currentColor");
    svg.setAttribute("stroke-width", "1.9");
    svg.setAttribute("stroke-linecap", "round");
    svg.setAttribute("stroke-linejoin", "round");
    svg.setAttribute("aria-hidden", "true");
    paths.forEach(function (d) {
      var path = document.createElementNS("http://www.w3.org/2000/svg", "path");
      path.setAttribute("d", d);
      svg.appendChild(path);
    });
    return svg;
  }

  var chatIcon = createSvgIcon([
    "M21 11.5a8.38 8.38 0 0 1-.9 3.8 8.5 8.5 0 0 1-7.6 4.7 8.38 8.38 0 0 1-3.8-.9L3 21l1.9-5.7a8.38 8.38 0 0 1-.9-3.8 8.5 8.5 0 0 1 4.7-7.6 8.38 8.38 0 0 1 3.8-.9h.5a8.48 8.48 0 0 1 8 8v.5z"
  ]);
  var closeIcon = createSvgIcon([
    "M18 6 6 18",
    "m6 6 12 12"
  ]);

  var btn = document.createElement("button");
  btn.type = "button";
  btn.setAttribute("aria-label", "Open support chat");
  Object.assign(btn.style, {
    position: "fixed",
    bottom: "20px",
    right: "20px",
    zIndex: "2147483000",
    width: "56px",
    height: "56px",
    padding: "0",
    display: "inline-flex",
    alignItems: "center",
    justifyContent: "center",
    borderRadius: "9999px",
    border: "1px solid rgba(255,255,255,0.18)",
    backgroundColor: initialColor,
    color: initialTextColor,
    cursor: "pointer",
    boxShadow: "inset 0 1px 0 rgba(255,255,255,0.22), 0 10px 26px -4px rgba(15,23,42,0.38)",
    transition: reducedMotion ? "none" : "transform 200ms cubic-bezier(0.16, 1, 0.3, 1), box-shadow 200ms ease, filter 180ms ease"
  });

  var iconWrap = document.createElement("span");
  Object.assign(iconWrap.style, {
    display: "inline-flex",
    alignItems: "center",
    justifyContent: "center",
    transition: reducedMotion ? "none" : "transform 200ms cubic-bezier(0.16, 1, 0.3, 1)"
  });
  iconWrap.appendChild(chatIcon);
  btn.appendChild(iconWrap);

  var badge = document.createElement("span");
  badge.setAttribute("aria-hidden", "true");
  Object.assign(badge.style, {
    position: "absolute",
    top: "-3px",
    right: "-3px",
    minWidth: "20px",
    height: "20px",
    padding: "0 5px",
    borderRadius: "9999px",
    backgroundColor: "#ef4444",
    color: "#ffffff",
    border: "2px solid #ffffff",
    fontFamily: "system-ui, sans-serif",
    fontSize: "10px",
    fontWeight: "700",
    lineHeight: "16px",
    textAlign: "center",
    display: "none",
    boxShadow: "0 2px 6px rgba(0,0,0,0.25)"
  });
  btn.appendChild(badge);

  function renderButtonState() {
    iconWrap.replaceChildren(isOpen ? closeIcon : chatIcon);
    btn.setAttribute("aria-label", isOpen ? "Close support chat" : "Open support chat");
    if (!reducedMotion) {
      iconWrap.style.transform = isOpen ? "rotate(90deg)" : "rotate(0deg)";
    }
    if (!isOpen && unreadCount > 0) {
      badge.textContent = unreadCount > 9 ? "9+" : String(unreadCount);
      badge.style.display = "inline-flex";
      badge.style.alignItems = "center";
      badge.style.justifyContent = "center";
    } else {
      badge.style.display = "none";
    }
  }

  function applyHoverStyle(active, pressed) {
    if (reducedMotion) return;
    if (pressed) {
      btn.style.transform = "translateY(0px)";
      btn.style.boxShadow = "inset 0 1px 0 rgba(255,255,255,0.16), 0 6px 16px -4px rgba(15,23,42,0.34)";
    } else if (active) {
      btn.style.transform = "translateY(-2px)";
      btn.style.boxShadow = "inset 0 1px 0 rgba(255,255,255,0.28), 0 14px 30px -4px rgba(15,23,42,0.46)";
      btn.style.filter = "brightness(1.08)";
    } else {
      btn.style.transform = "translateY(0px)";
      btn.style.boxShadow = "inset 0 1px 0 rgba(255,255,255,0.22), 0 10px 26px -4px rgba(15,23,42,0.38)";
      btn.style.filter = "none";
    }
  }

  btn.addEventListener("mouseenter", function () {
    isHovered = true;
    applyHoverStyle(true, false);
  });
  btn.addEventListener("mouseleave", function () {
    isHovered = false;
    applyHoverStyle(false, false);
  });
  btn.addEventListener("mousedown", function () {
    applyHoverStyle(true, true);
  });
  btn.addEventListener("mouseup", function () {
    applyHoverStyle(isHovered, false);
  });
  btn.addEventListener("focus", function () {
    applyHoverStyle(true, false);
  });
  btn.addEventListener("blur", function () {
    isHovered = false;
    applyHoverStyle(false, false);
  });

  var iframe = document.createElement("iframe");
  iframe.title = "Support Chat";
  iframe.src = host.replace(/\/$/, "") + "/widget?app=" + encodeURIComponent(appSlug);
  iframe.allow = "clipboard-write";
  Object.assign(iframe.style, {
    position: "fixed",
    bottom: "76px",
    right: "20px",
    width: "380px",
    height: "580px",
    maxWidth: "calc(100vw - 24px)",
    maxHeight: "calc(100vh - 96px)",
    border: "1px solid #e2e8f0",
    borderRadius: "16px",
    backgroundColor: "#ffffff",
    boxShadow: "0 12px 32px rgba(0,0,0,0.18)",
    zIndex: "2147483000",
    display: "none"
  });

  function applyResponsiveLayout() {
    if (window.innerWidth <= 640) {
      Object.assign(iframe.style, {
        top: "0",
        left: "0",
        right: "0",
        bottom: "0",
        width: "100vw",
        height: "100vh",
        maxWidth: "100vw",
        maxHeight: "100vh",
        borderRadius: "0"
      });
    } else {
      var targetWidth = isExpanded ? "520px" : "380px";
      var targetHeight = isExpanded ? "660px" : "580px";
      Object.assign(iframe.style, {
        top: "auto",
        left: "auto",
        bottom: "76px",
        right: "20px",
        width: targetWidth,
        height: targetHeight,
        maxWidth: "calc(100vw - 24px)",
        maxHeight: "calc(100vh - 96px)",
        borderRadius: "16px",
        transition: "width 220ms cubic-bezier(0.16, 1, 0.3, 1), height 220ms cubic-bezier(0.16, 1, 0.3, 1)"
      });
    }
  }

  function sendAuthToken() {
    if (token && iframe.contentWindow) {
      iframe.contentWindow.postMessage({ type: "support:auth", token: token }, host);
      iframe.contentWindow.postMessage({ type: "support:visibility", open: isOpen }, host);
    }
  }

  iframe.addEventListener("load", sendAuthToken);
  window.addEventListener("resize", applyResponsiveLayout);
  window.addEventListener("message", function (event) {
    if (event.origin !== new URL(host).origin) return;
    if (event.data && event.data.type === "support:close") {
      isOpen = false;
      iframe.style.display = "none";
      renderButtonState();
    } else if (event.data && event.data.type === "support:resize") {
      isExpanded = Boolean(event.data.expanded);
      applyResponsiveLayout();
    } else if (event.data && event.data.type === "support:theme" && typeof event.data.color === "string") {
      if (/^#(?:[0-9a-fA-F]{3}|[0-9a-fA-F]{6})$/.test(event.data.color)) {
        btn.style.backgroundColor = event.data.color;
      }
      if (typeof event.data.textColor === "string" && /^#(?:[0-9a-fA-F]{3}|[0-9a-fA-F]{6})$/.test(event.data.textColor)) {
        btn.style.color = event.data.textColor;
      }
    } else if (event.data && event.data.type === "support:unread") {
      var nextCount = parseInt(event.data.count, 10);
      unreadCount = isNaN(nextCount) || nextCount < 0 ? 0 : nextCount;
      renderButtonState();
    }
  });

  function notifyVisibility() {
    if (iframe.contentWindow) {
      iframe.contentWindow.postMessage({ type: "support:visibility", open: isOpen }, host);
    }
  }

  btn.addEventListener("click", function () {
    isOpen = !isOpen;
    applyResponsiveLayout();
    iframe.style.display = isOpen ? "block" : "none";
    renderButtonState();
    if (isOpen) sendAuthToken();
    notifyVisibility();
  });

  window.SupportWidget = {
    open: function () {
      isOpen = true;
      applyResponsiveLayout();
      iframe.style.display = "block";
      renderButtonState();
      sendAuthToken();
      notifyVisibility();
    },
    close: function () {
      isOpen = false;
      iframe.style.display = "none";
      renderButtonState();
      notifyVisibility();
    },
    setToken: function (newToken) {
      token = String(newToken || "");
      sendAuthToken();
    }
  };

  document.body.appendChild(iframe);
  document.body.appendChild(btn);
})();
