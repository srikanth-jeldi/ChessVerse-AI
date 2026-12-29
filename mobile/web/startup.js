// Keep this script readable by older browsers so they can show the help
// screen even when they cannot run the Flutter runtime.
(function () {
  // Browser responseEnd excludes time waiting for a busy Flutter main thread.
  var latest, observer;
  function collect(entries) {
    for (var i = 0; i < entries.length; i++) {
      if (/\/api\/v1\/health$/.test(entries[i].name)) latest = entries[i];
    }
  }
  try {
    observer = new window.PerformanceObserver(function (list) {
      collect(list.getEntries());
    });
    observer.observe({ entryTypes: ['resource'] });
  } catch (_) { observer = null; }
  window.chessverseProbeStart = function () { return performance.now(); };
  window.chessverseProbeDuration = function (url, since) {
    if (observer && observer.takeRecords) collect(observer.takeRecords());
    var entries = performance.getEntriesByName && performance.getEntriesByName(url, 'resource');
    var entry = entries && entries[entries.length - 1];
    if (latest && latest.name === url && (!entry || latest.startTime > entry.startTime)) {
      entry = latest;
    }
    return entry && entry.startTime >= since && entry.duration > 0 ? entry.duration : -1;
  };

  var splash = document.getElementById('splash');
  var help = document.getElementById('startup-help');
  var message = document.getElementById('startup-message');
  var retry = document.getElementById('startup-retry');
  var timer;
  var ready = false;

  function showHelp(text, canRetry) {
    if (ready) return;
    window.clearTimeout(timer);
    splash.hidden = true;
    message.textContent = text;
    retry.hidden = !canRetry;
    help.hidden = false;
  }

  window.chessverseStartupFailed = function () {
    showHelp('The game could not start. Check your connection and try again.', true);
  };
  retry.onclick = function () { window.location.reload(); };

  var wasm = window.WebAssembly;
  if (typeof window.Promise !== 'function' ||
      typeof window.fetch !== 'function' ||
      !wasm || typeof wasm.instantiate !== 'function') {
    showHelp('Update your browser to play ChessVerseAI. Open the site in Chrome, Edge, Firefox or Safari.', false);
    return;
  }

  window.addEventListener('flutter-first-frame', function () {
    ready = true;
    window.clearTimeout(timer);
    splash.hidden = true;
    help.hidden = true;
    document.body.style.background = 'transparent';
  });
  timer = window.setTimeout(function () {
    showHelp('The game is taking longer than expected. You can wait or try again.', true);
  }, 30000);

  var script = document.createElement('script');
  script.src = 'flutter_bootstrap.js?v=daily-coin-rewards';
  script.async = true;
  script.onerror = window.chessverseStartupFailed;
  document.head.appendChild(script);
}());
