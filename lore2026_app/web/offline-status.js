(() => {
  const status = document.createElement("div");
  status.id = "offline-status";
  status.setAttribute("role", "status");
  status.style.cssText = "position:fixed;top:max(8px,env(safe-area-inset-top));"
    + "right:8px;z-index:10000;padding:5px 9px;border-radius:5px;"
    + "background:#18212e;color:#fff;font:12px system-ui;pointer-events:none";
  document.body.append(status);

  const workers = navigator.serviceWorker;
  if (!workers) {
    status.textContent = "이 브라우저에서는 오프라인 준비를 할 수 없습니다";
    return;
  }

  const workerUrl = new URL("offline-worker.js", document.baseURI).href;
  const ready = () => workers.controller?.scriptURL === workerUrl;
  let hideTimer;
  const showStatus = (message, duration = 0) => {
    clearTimeout(hideTimer);
    status.hidden = false;
    status.textContent = message;
    if (duration) {
      hideTimer = setTimeout(() => { status.hidden = true; }, duration);
    }
  };
  const showReady = () => showStatus("오프라인 준비 완료", 3500);
  const showFailure = () => {
    showStatus(ready()
      ? "오프라인 준비 완료 · 업데이트 실패"
      : "오프라인 준비 실패 · 인터넷 연결 후 새로고침");
  };
  const observe = (worker) => {
    if (!worker || worker.scriptURL !== workerUrl) return;
    const showState = () => {
      if (worker.state === "installing") {
        showStatus(ready() ? "오프라인 업데이트 중…" : "오프라인 파일 다운로드 중…");
      } else if (worker.state === "installed" && workers.controller) {
        showStatus("업데이트 준비 완료 · 게임 창을 모두 닫고 다시 열기");
      } else if (worker.state === "redundant") {
        showFailure();
      }
    };
    worker.addEventListener("statechange", showState);
    showState();
  };

  workers.addEventListener("controllerchange", () => {
    if (ready()) showReady();
  });
  if (ready()) showReady();
  else showStatus("오프라인 파일 다운로드 중…");

  workers.register(workerUrl, { updateViaCache: "none" }).then((registration) => {
    registration.addEventListener("updatefound", () => observe(registration.installing));
    observe(registration.installing || registration.waiting);
  }).catch(showFailure);
})();
