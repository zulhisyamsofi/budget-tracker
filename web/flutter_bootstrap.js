{{flutter_js}}
{{flutter_build_config}}

const loading = document.getElementById('loading');

function start() {
  _flutter.loader.load({
    onEntrypointLoaded: async (initializer) => {
      const runner = await initializer.initializeEngine();
      await runner.runApp();
      loading.remove();
    },
  }).catch(() => {
    loading.textContent = 'The app could not load. Check your connection and open it again.';
  });
}

// Ask the browser not to clear the saved records.
navigator.storage?.persist?.();

// Keeps a copy of the app, so that it opens without a connection.
navigator.serviceWorker?.register('offline.js').catch(() => {});

// Two open copies would overwrite each other's records, so only one may run.
if (navigator.locks) {
  navigator.locks.request('budget-tracker', { ifAvailable: true }, async (lock) => {
    if (!lock) {
      loading.textContent = 'Your budget is already open in another tab.';
      await navigator.locks.request('budget-tracker', () => location.reload());
      return;
    }
    start();
    await new Promise(() => {}); // Hold the lock until this tab closes.
  });
} else {
  start();
}
