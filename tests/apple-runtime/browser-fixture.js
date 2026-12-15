// Test-only controls. Generated HTML must be served on an isolated localhost origin.
const fixtureNetworkFetch = window.fetch.bind(window);
function fixtureLaunch(mode) {
  localStorage.setItem('mrt-fixture-launch',mode);
  sessionStorage.removeItem('reading-tracker-open-offline');
  sessionStorage.removeItem('reading-tracker-offline-exit');
  location.href='./';
}
async function fixtureCloudChange() {
  const response=await fixtureNetworkFetch('./fixture-control/change',{method:'POST'});
  document.getElementById('fixture-status').textContent=response.ok ? 'Cloud title changed by another device.' : 'Fixture change failed.';
}
async function fixtureInspect() {
  const copy=await deviceLibraryRecord('get');
  const controlled=!!navigator.serviceWorker?.controller;
  showAppDialog('Test Storage Inspection',JSON.stringify({
    standalone:!!navigator.standalone,controlled,
    saved:!!copy,dirty:!!copy?.localDirty,books:copy?.tables.books.map(book=>book.title),
    sessions:copy?.tables.reading_sessions.length,localRevision:copy?.localRevision || 0
  },null,2),'<button class="account-primary" onclick="closeAppDialog()">Close</button>');
}
async function initBrowserFixture() {
  const bar=document.createElement('aside');
  bar.id='fixture-controls';
  bar.style.cssText='position:fixed;bottom:0;left:0;right:0;z-index:100001;background:#17365e;color:white;padding:8px;display:flex;flex-wrap:wrap;gap:8px;font:14px system-ui';
  bar.innerHTML='<strong>Isolated Test Library</strong><button onclick="fixtureLaunch(\'online\')">Connect Test Account</button><button onclick="fixtureLaunch(\'offline\')">Offline Launch</button><button onclick="fixtureCloudChange()">Change Cloud Title</button><button onclick="fixtureInspect()">Inspect Test Storage</button><button onclick="startGuestDemo()">Guest Demo</button><span id="fixture-status"></span>';
  document.body.append(bar);
  document.body.style.paddingBottom='110px';
  try {
    await navigator.serviceWorker.register('./offline-worker.js');
    await navigator.serviceWorker.ready;
    document.getElementById('fixture-status').textContent='Page cache ready.';
  } catch(error) { document.getElementById('fixture-status').textContent='Page cache: '+error.message; }
  deviceLibrary=await deviceLibraryRecord('get');
  renderDeviceLibraryStatus();
  if(sessionStorage.getItem('reading-tracker-open-offline')==='1') {
    sessionStorage.removeItem('reading-tracker-open-offline');
    localStorage.setItem('mrt-fixture-launch','offline');
    await startOfflineLibrary();return;
  }
  if(localStorage.getItem('mrt-fixture-launch')==='offline') {
    showLoginGate('Test network offline. Open the saved device library.');return;
  }
  supabaseSession={access_token:'fixture-token',user:{id:'6fb22e3b-c742-4e4f-8790-32e2c7028628',email:'runtime@example.invalid'}};
  unlockTracker();updateAccountUI();
  await startTracker();
}
