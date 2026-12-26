{{flutter_js}}
{{flutter_build_config}}

const loading = document.getElementById('loading');

// The app's own language is known only once it runs, so this follows the phone's.
const say = (english, malay) => {
  loading.textContent = navigator.language.startsWith('ms') ? malay : english;
};
say('Opening your budget…', 'Sedang buka bajet anda…');

function start() {
  _flutter.loader.load({
    onEntrypointLoaded: async (initializer) => {
      const runner = await initializer.initializeEngine();
      await runner.runApp();
      loading.remove();
    },
  }).catch(() => {
    say(
      'The app could not load. Check your connection and open it again.',
      'Aplikasi tak dapat dibuka. Semak internet anda dan buka semula.',
    );
  });
}

// Ask the browser not to clear the saved records.
navigator.storage?.persist?.();

// Keeps a copy of the app, so that it opens without a connection.
navigator.serviceWorker?.register('offline.js').catch(() => {});
navigator.serviceWorker?.ready.then(({ active }) => {
  active.postMessage([location.href.split('#')[0]]);
  new PerformanceObserver((list) => {
    active.postMessage(list.getEntries().map((entry) => entry.name));
  }).observe({ type: 'resource', buffered: true });
});

// Two open copies would overwrite each other's records, so only one may run.
if (navigator.locks) {
  navigator.locks.request('budget-tracker', { ifAvailable: true }, async (lock) => {
    if (!lock) {
      say('Your budget is already open in another tab.', 'Bajet anda dah dibuka di tab lain.');
      await navigator.locks.request('budget-tracker', () => location.reload());
      return;
    }
    start();
    await new Promise(() => {}); // Hold the lock until this tab closes.
  });
} else {
  start();
}
