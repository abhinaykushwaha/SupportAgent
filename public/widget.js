(function () {
  var script = document.currentScript;
  if (!script) return;

  var appSlug = script.getAttribute("data-app");
  if (!appSlug) return;

  var host = script.getAttribute("data-host") || new URL(script.src).origin;
  var token = script.getAttribute("data-token") || "";
  var initialColor = script.getAttribute("data-color") || "#0f172a";
  if (!/^#(?:[0-9a-fA-F]{3}|[0-9a-fA-F]{6})$/.test(initialColor)) initialColor = "#0f172a";
  var isOpen = false;
  var isExpanded = false;

  var btn = document.createElement("button");
  btn.type = "button";
  btn.setAttribute("aria-label", "Open support chat");
  btn.textContent = "Support";
  Object.assign(btn.style, {
    position: "fixed",
    bottom: "20px",
    right: "20px",
    zIndex: "2147483000",
    padding: "12px 18px",
    borderRadius: "9999px",
    border: "none",
    backgroundColor: initialColor,
    color: "#ffffff",
    fontFamily: "system-ui, sans-serif",
    fontSize: "14px",
    fontWeight: "600",
    cursor: "pointer",
    boxShadow: "inset 0 1px 0 rgba(255,255,255,0.2), 0 10px 24px -4px rgba(15,23,42,0.35)",
    transition: "transform 180ms cubic-bezier(0.16, 1, 0.3, 1)"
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
    }
  }

  iframe.addEventListener("load", sendAuthToken);
  window.addEventListener("resize", applyResponsiveLayout);
  window.addEventListener("message", function (event) {
    if (event.origin !== new URL(host).origin) return;
    if (event.data && event.data.type === "support:close") {
      isOpen = false;
      iframe.style.display = "none";
    } else if (event.data && event.data.type === "support:resize") {
      isExpanded = Boolean(event.data.expanded);
      applyResponsiveLayout();
    } else if (event.data && event.data.type === "support:theme" && typeof event.data.color === "string") {
      if (/^#(?:[0-9a-fA-F]{3}|[0-9a-fA-F]{6})$/.test(event.data.color)) {
        btn.style.backgroundColor = event.data.color;
      }
    }
  });

  btn.addEventListener("click", function () {
    isOpen = !isOpen;
    applyResponsiveLayout();
    iframe.style.display = isOpen ? "block" : "none";
    if (isOpen) sendAuthToken();
  });

  window.SupportWidget = {
    open: function () {
      isOpen = true;
      applyResponsiveLayout();
      iframe.style.display = "block";
      sendAuthToken();
    },
    close: function () {
      isOpen = false;
      iframe.style.display = "none";
    },
    setToken: function (newToken) {
      token = String(newToken || "");
      sendAuthToken();
    }
  };

  document.body.appendChild(iframe);
  document.body.appendChild(btn);
})();
