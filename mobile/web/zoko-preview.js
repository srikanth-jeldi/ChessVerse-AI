(function () {
  'use strict';

  // CanvasKit can fall back to CPU rasterisation even on a powerful PC.
  // Probe once, release the probe context and keep the same piece assets.
  function needsReducedEffects() {
    try {
      const canvas = document.createElement('canvas');
      const gl = canvas.getContext('webgl2', { failIfMajorPerformanceCaveat: true });
      if (!gl) return true;
      gl.getExtension('WEBGL_lose_context')?.loseContext();
      return false;
    } catch (_) {
      return true;
    }
  }
  // Do not allocate a second WebGL context before Flutter starts loading.
  // Keep the same result for every square, including direct game launches.
  let reducedEffects;
  Object.defineProperty(window, 'chessverseReduceBoardEffects', {
    get() {
      if (reducedEffects === undefined) reducedEffects = needsReducedEffects();
      return reducedEffects;
    }
  });

  if (window.parent !== window && 'IntersectionObserver' in window) {
    // This marker covers the iframe even when Flutter insets its own content.
    const marker = document.createElement('div');
    marker.style.cssText = 'position:fixed;inset:0;pointer-events:none';
    marker.setAttribute('aria-hidden', 'true');
    // IntersectionObserver measures clipping, rather than the sticky console
    // toolbar painted over the frame. Reserve room for that bar in QA only.
    const consoleFrame = document.referrer.startsWith('https://developer.zokogames.com/') ||
      new URLSearchParams(window.location.search).has('zk_preview_token');
    const toolbarInset = consoleFrame ? 72 : 0;
    let topInset = toolbarInset;
    let bottomInset = 0;
    let reportInsets;
    window.chessverseZokoObserveInsets = callback => {
      reportInsets = callback;
      reportInsets(topInset, bottomInset);
    };
    const observer = new IntersectionObserver(entries => {
      const entry = entries[entries.length - 1];
      if (!entry.isIntersecting || entry.intersectionRect.height <= 0) return;
      const hiddenTop = entry.intersectionRect.top - entry.boundingClientRect.top;
      const hiddenBottom = entry.boundingClientRect.bottom - entry.intersectionRect.bottom;
      const inset = hidden => hidden > 1 ? Math.ceil(hidden) + 8 : 0;
      const nextTop = toolbarInset + inset(hiddenTop);
      const nextBottom = inset(hiddenBottom);
      if (nextTop === topInset && nextBottom === bottomInset) return;
      topInset = nextTop;
      bottomInset = nextBottom;
      reportInsets?.(topInset, bottomInset);
    }, { threshold: Array.from({ length: 129 }, (_, i) => i / 128) });
    const observeFrame = () => {
      document.body.appendChild(marker);
      observer.observe(marker);
      if (/Android/i.test(window.navigator?.userAgent || '')) {
        // Chrome can report intermediate iframe sizes during rotation. Force
        // a fresh sample even if the visible ratio stays in the same bucket.
        let pendingFrame;
        const refresh = () => {
          if (pendingFrame != null) return;
          pendingFrame = window.requestAnimationFrame(() => {
            pendingFrame = null;
            observer.takeRecords();
            observer.unobserve(marker);
            observer.observe(marker);
          });
        };
        window.addEventListener('resize', refresh);
        window.visualViewport?.addEventListener('resize', refresh);
        window.screen?.orientation?.addEventListener('change', refresh);
      }
    };
    if (document.body) observeFrame();
    else document.addEventListener('DOMContentLoaded', observeFrame, { once: true });
  }

  // The portal can return a transient HTTP error before Flutter's first
  // frame. Retry only the CanvasKit loader, never game/API requests.
  window.chessverseFetchCanvasKit = async url => {
    try {
      const response = await fetch(url);
      if (response.ok || ![408, 500, 502, 503, 504].includes(response.status)) {
        return response;
      }
    } catch (error) {
      if (error.name !== 'TypeError') throw error;
    }
    await new Promise(resolve => setTimeout(resolve, 400));
    return fetch(url, { cache: 'reload' });
  };

  const sdkReady = new Promise((resolve, reject) => {
    const script = document.createElement('script');
    script.src = 'https://sdk.zokogames.com/zokogames-sdk-v1.js';
    script.async = true;
    script.onload = resolve;
    script.onerror = () => reject(new Error('Could not load the ZokoGames SDK.'));
    document.head.appendChild(script);
  }).then(async () => {
    const sdk = window.ZokoGames.SDK;
    await sdk.init();
    if (typeof sdk.game.loadingStart === 'function') {
      try {
        await sdk.game.loadingStart();
      } catch (error) {
        console.warn('ChessVerseAI: ZokoGames loadingStart failed.', error);
      }
    }
    return sdk;
  }).catch(error => {
    console.warn('ChessVerseAI: ZokoGames SDK unavailable.', error);
    return null;
  });

  let pending = sdkReady.then(() => {});
  let readyReported = false;
  async function reportReady() {
    if (readyReported) return;
    await window.ZokoGames.SDK.game.loadingStop();
    readyReported = true;
  }
  window.chessverseZokoEvent = event => {
    pending = pending.then(async () => {
      const sdk = await sdkReady;
      if (!sdk) return;
      // Keep the SDK calls explicit for the portal's static integration check.
      switch (event) {
        case 'loadingStop':
          await reportReady();
          break;
        case 'gameplayStart':
          // A direct entry may skip Home. Retry a rejected readiness call
          // at real input availability without dropping the start event.
          if (!readyReported) {
            await reportReady().catch(error => console.warn('ZokoGames loadingStop failed', error));
          }
          await window.ZokoGames.SDK.game.gameplayStart();
          break;
        case 'gameplayStop':
          await window.ZokoGames.SDK.game.gameplayStop();
          break;
      }
    }).catch(error => console.warn('ChessVerseAI: ZokoGames event failed.', event, error));
  };

  const royalPack = 'royal-board-premium-3d';
  const gameplayOwnershipWindowMs = 3 * 60 * 1000;
  const inventoryRetryCodes = new Set([
    'timeout', 'requestInProgress', 'inventoryFetchFailed', 'unexpectedError',
    'other',
  ]);
  let inventoryRequest;
  let gameplayOwnershipRequest;
  let purchaseInProgress = false;
  const wait = milliseconds =>
    new Promise(resolve => window.setTimeout(resolve, milliseconds));

  async function findRoyalPack(loadPage) {
    const limit = 50;
    for (let offset = 0; ; offset += limit) {
      const page = await loadPage({ limit, offset });
      const pack = page.find(item => item.sku === royalPack);
      if (pack || page.length < limit) return pack;
    }
  }

  function ownsRoyalPack(store) {
    inventoryRequest ??= readRoyalPackOwnership(store)
      .finally(() => { inventoryRequest = undefined; });
    return inventoryRequest;
  }

  async function readRoyalPackOwnership(store) {
    for (let attempt = 0; ; attempt++) {
      try {
        const item = await findRoyalPack(page => store.getPlayerInventory(page));
        return (item?.quantity ?? 0) > 0;
      } catch (error) {
        if (error?.code === 'userNotAuthenticated') return false;
        if (!inventoryRetryCodes.has(error?.code) || attempt >= 2) throw error;
        await wait(500 * (attempt + 1));
      }
    }
  }

  async function waitForGameplayOwnership(sdk) {
    const deadline = Date.now() + gameplayOwnershipWindowMs;
    for (let delay = 1000; ; delay = Math.min(delay * 2, 8000)) {
      if (!sdk.game.isOffline) {
        try {
          return (await ownsRoyalPack(sdk.store)) ? 'owned' : '';
        } catch (error) {
          if (!inventoryRetryCodes.has(error?.code)) throw error;
        }
      }
      const remaining = deadline - Date.now();
      if (remaining <= 0) return 'error';
      await wait(Math.min(delay, remaining));
    }
  }

  window.chessverseZokoStore = async action => {
    try {
      const sdk = await sdkReady;
      if (!sdk?.store?.isAvailable) return '';
      // Keep the game's original request alive across transport timeouts and
      // temporary offline periods so Flutter can update the open board.
      if (action === 'owns') {
        gameplayOwnershipRequest ??= waitForGameplayOwnership(sdk)
          .finally(() => { gameplayOwnershipRequest = undefined; });
        return await gameplayOwnershipRequest;
      }
      if (sdk.game.isOffline) return '';
      const store = sdk.store;
      if (action === 'status') {
        if (await ownsRoyalPack(store)) return 'owned';
        const item = await findRoyalPack(page => store.getCatalogItems(page));
        return item?.consumable === false && item.price
          ? new Intl.NumberFormat(undefined, {
            style: 'currency', currency: item.price.currency,
          }).format(item.price.amount)
          : '';
      }
      if (action !== 'buy' || purchaseInProgress) return '';
      purchaseInProgress = true;
      try {
        await store.buyItem(royalPack);
        // A concurrent read may predate payment. Wait for it, then read again.
        await inventoryRequest?.catch(() => {});
        return await ownsRoyalPack(store) ? 'owned' : 'pending';
      } catch (error) {
        if (error.code === 'purchaseCancelled') return '';
        if (error.pending) return 'pending';
        if (error.code === 'userNotAuthenticated') {
          await sdk.user.showAuthPrompt();
          return 'refresh';
        }
        return 'error';
      } finally {
        purchaseInProgress = false;
      }
    } catch (_) {
      return 'error';
    }
  };
}());
