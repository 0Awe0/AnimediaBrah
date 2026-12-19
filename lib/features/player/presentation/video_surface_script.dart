/// Runs independently in each frame. Keep the original video and subtitle
/// renderer attached: moving a MediaSource video can restart playback.
const videoSurfaceScript = r'''
(() => {
  let active;
  // Only signal readiness and fullscreen intent to the immediate parent.
  const ready = 'animediabrah:video-ready';
  const toggle = 'animediabrah:toggle-fullscreen';
  window.addEventListener('message', event => {
    if (event.data !== ready && event.data !== toggle) return;
    const frame = [...document.querySelectorAll('iframe')]
      .find(el => el.contentWindow === event.source);
    if (!frame) return;
    if (event.data === ready) frame.setAttribute('data-ab-ready', '');
    else if (frame.hasAttribute('data-ab-selected')) console.info(toggle);
  });
  // A site's fullscreen wrapper can cover the isolated frame on Android,
  // and WebView2 may reject requestFullscreen. Keep the same video surface.
  function toggleFullscreen(event) {
    if (!event.isTrusted || !active?.isConnected ||
        !event.target.closest?.('[data-ab-surface] :is(.art-control-fullscreen, .vjs-fullscreen-control, [data-plyr="fullscreen"])')) return;
    event.preventDefault();
    event.stopImmediatePropagation();
    if (window === window.parent) console.info(toggle);
    else window.parent.postMessage(toggle, '*');
  }
  // Mobile players can request fullscreen on touchend, before click.
  document.addEventListener('touchend', toggleFullscreen, {capture:true, passive:false});
  document.addEventListener('click', toggleFullscreen, true);
  function isolate(video) {
    if (active === video || !video.videoWidth || video.clientWidth < 160 ||
        video.clientHeight < 90 || video.closest('aside,footer')) return;
    if (active?.isConnected && active.clientWidth >= video.clientWidth) return;
    active?.removeAttribute('data-ab-video');
    active = video;
    // Keep the controls that own the actual stream variants and subtitle
    // renderer. A MediaSource video alone has neither list.
    const player = video.closest('.art-video-player, .plyr, .video-js');
    const container = player || video.parentElement;
    video.setAttribute('data-ab-video', '');
    video.controls = !player;
    video.playsInline = true;
    video.setAttribute('controlslist', 'nodownload noremoteplayback');
    container.setAttribute('data-ab-surface', '');
    const style = document.createElement('style');
    style.textContent = `
      html, body { background: black !important; overflow: hidden !important; margin: 0 !important; }
      body *:not([data-ab-surface], [data-ab-surface] *) {
        visibility: hidden !important; pointer-events: none !important;
      }
      [data-ab-surface] { visibility: visible !important; pointer-events: auto !important; }
      [data-ab-surface] > :not([data-ab-video], .art-bottom, .art-settings,
        .art-notice, .art-loading, .art-layers, .art-subtitle, [class*="libass" i],
        .plyr__controls, .plyr__video-wrapper, .plyr__captions, .plyr__control,
        .vjs-control-bar, .vjs-text-track-display, .vjs-loading-spinner,
        .vjs-big-play-button, .vjs-modal-dialog),
      [data-ab-surface] .art-layer:not(.art-layer-soundPrompt, .art-layer-skipIntro,
        .art-layer-skipOutro, .art-layer-subtitleLoading),
      [data-ab-surface] :is(.art-control-download, .art-control-screenshot, a[href]) {
        display: none !important;
      }
      [data-ab-surface], video[data-ab-video] {
        position: fixed !important; inset: 0 !important; margin: 0 !important;
        width: 100vw !important; height: 100vh !important; max-width: none !important;
        max-height: none !important; padding: 0 !important; transform: none !important;
        border: 0 !important; border-radius: 0 !important; background: black !important;
      }
      video[data-ab-video] {
        visibility: visible !important; object-fit: contain !important;
        pointer-events: auto !important; cursor: auto !important;
      }
      [data-ab-surface] :is([class*="libass" i], [class$="-subtitle"], [class$="-captions"]),
      [data-ab-surface] :is([class*="libass" i], [class$="-subtitle"], [class$="-captions"]) * {
        visibility: visible !important; pointer-events: none !important;
      }
    `;
    document.head.appendChild(style);
    if (window !== window.parent) window.parent.postMessage(ready, '*');
    if (player) return;
    // Only the plain HTML fallback needs to suppress duplicate click handlers.
    for (const event of ['click','dblclick','pointerdown','pointerup','touchstart','touchend']) {
      video.addEventListener(event, e => e.stopPropagation(), true);
    }
  }
  for (const event of ['loadedmetadata','playing','resize']) {
    document.addEventListener(event, e => {
      if (e.target instanceof HTMLVideoElement) isolate(e.target);
    }, true);
  }
  document.querySelectorAll('video').forEach(isolate);
})()
''';
