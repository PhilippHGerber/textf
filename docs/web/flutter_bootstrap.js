{{flutter_js}}
{{flutter_build_config}}

// Flutter 3.50 loads the Wasm build by default in Chromium only. Opt Safari
// (WebKit) and Firefox (Gecko) in as well; the loader still checks for the
// required Wasm features (Safari 26.2+, Firefox 147+) and falls back to the
// JS build in older versions.
_flutter.loader.load({
  config: {
    wasmAllowList: { webkit: true, gecko: true },
  },
  serviceWorkerSettings: {
    serviceWorkerVersion: {{flutter_service_worker_version}},
  },
});
