{{flutter_js}}
{{flutter_build_config}}

// Unregister any old offline Service Worker & clear cached bundles so returning
// QR customers always receive the latest UI & app version on every deploy.
(async function () {
  const version = {{flutter_service_worker_version}};
  try {
    if ('serviceWorker' in navigator) {
      const regs = await navigator.serviceWorker.getRegistrations();
      if (regs.length > 0) {
        await Promise.all(regs.map((r) => r.unregister()));
      }
      if ('caches' in window) {
        const keys = await caches.keys();
        await Promise.all(keys.map((k) => caches.delete(k)));
      }
    }
  } catch (_) {}

  if (version && _flutter.buildConfig && Array.isArray(_flutter.buildConfig.builds)) {
    for (const b of _flutter.buildConfig.builds) {
      if (b && b.mainJsPath && !String(b.mainJsPath).includes('?')) {
        b.mainJsPath = `${b.mainJsPath}?v=${encodeURIComponent(version)}`;
      }
      if (b && b.mainWasmPath && !String(b.mainWasmPath).includes('?')) {
        b.mainWasmPath = `${b.mainWasmPath}?v=${encodeURIComponent(version)}`;
      }
      if (b && b.jsSupportRuntimePath && !String(b.jsSupportRuntimePath).includes('?')) {
        b.jsSupportRuntimePath = `${b.jsSupportRuntimePath}?v=${encodeURIComponent(version)}`;
      }
    }
  }

  _flutter.loader.load();
})();
