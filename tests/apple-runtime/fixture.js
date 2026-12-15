window.__runtimeCloud = JSON.parse(localStorage.getItem('mrt-runtime-cloud') || 'null');
const runtimeTables = ['authors','series','collections','books','editions','reading_sessions','short_stories','book_collections','reading_challenges','reading_challenge_wins','user_settings'];
const runtimeStamp = '2026-12-15T16:00:00Z';
const runtimeOwner = '6fb22e3b-c742-4e4f-8790-32e2c7028628';
if (!window.__runtimeCloud) window.__runtimeCloud = {...Object.fromEntries(runtimeTables.map(t=>[t,[]])),
  authors:[{id:'author',user_id:runtimeOwner,name:'Runtime Author',created_at:runtimeStamp,updated_at:runtimeStamp}],
  books:[{id:'book',user_id:runtimeOwner,author_id:'author',title:'Runtime Original',status:'Read',times_read:1,created_at:runtimeStamp,updated_at:runtimeStamp}],
  reading_sessions:[{id:'session',user_id:runtimeOwner,book_id:'book',status:'Read',finished_on:'2026-12-01',year_read:2026,created_at:runtimeStamp,updated_at:runtimeStamp}],
  user_settings:[{user_id:runtimeOwner,library_updated_at:runtimeStamp}]};
window.confirm = () => true;
window.alert = message => { window.__runtimeAlert=message; };
window.fetch = async (url,options={}) => {
  const parsed = new URL(url,location.href),table=parsed.pathname.split('/').pop(),method=options.method||'GET';
  if (!runtimeTables.includes(table)) throw Error('Unexpected request '+url);
  const rows=window.__runtimeCloud[table], params=parsed.searchParams;
  const matches=row=>[...params].every(([key,val])=>['select','order','limit','offset'].includes(key)||val===`eq.${row[key]}`);
  let result=rows.filter(matches);
  if (method==='GET') result=result.slice(Number(params.get('offset')||0),Number(params.get('offset')||0)+Number(params.get('limit')||100000));
  else {
    const body=options.body&&JSON.parse(options.body),stamp=new Date().toISOString();
    if(method==='POST'){result=body.map(row=>({...row,created_at:stamp,updated_at:stamp}));rows.push(...result);}
    if(method==='PATCH') result.forEach(row=>Object.assign(row,body,{updated_at:stamp}));
    if(method==='DELETE') window.__runtimeCloud[table]=rows.filter(row=>!result.includes(row));
    window.__runtimeCloud.user_settings[0].library_updated_at=stamp;
    localStorage.setItem('mrt-runtime-cloud',JSON.stringify(window.__runtimeCloud));
  }
  return {ok:true,status:200,text:async()=>JSON.stringify(result)};
};
window.runRuntimeTests = async () => {
  const assert=(value,message)=>{if(!value)throw Error(message)};
  const report=result=>window.webkit.messageHandlers.runtimeTest.postMessage(JSON.stringify({...result,userAgent:navigator.userAgent,origin:location.origin,url:location.href}));
  try {
    if(typeof confirmDeviceAction === 'function') {
      const confirmation=confirmDeviceAction('Runtime Confirmation','Confirm local test','Continue');
      assert(document.querySelector('#app-dialog-actions .account-primary'),'In-app confirmation missing');
      resolveDeviceConfirmation(true);
      assert(await confirmation,'In-app confirmation did not accept');
      const canceled=confirmDeviceAction('Runtime Cancel','Cancel local test','Continue');
      closeAppDialog();assert(!await canceled,'Closing confirmation did not cancel');
      confirmDeviceAction=async()=>true;
    }
    const phase=localStorage.getItem('mrt-runtime-phase');
    if(!phase){
      const tables=JSON.parse(JSON.stringify(window.__runtimeCloud));
      await deviceLibraryRecord('put',{format:LIBRARY_BACKUP_FORMAT,version:1,userId:runtimeOwner,createdAt:runtimeStamp,libraryTimestamp:runtimeStamp,syncBaseTables:JSON.parse(JSON.stringify(tables)),tables});
      await startOfflineLibrary();
      const book=localBookByTitle('Runtime Original'),key=bookRouteKey(book);
      openBookEditor(book.title,'',key);
      document.getElementById('book-editor-title').value='Runtime Offline Edit';
      document.getElementById('book-editor-thoughts').value='Persist across native app termination';
      await saveBookEditor(book.title,'',key);
      openReadingSessionEditor(key);
      document.getElementById('reading-session-finished').value='2026-12-15';
      document.getElementById('reading-session-notes').value='Runtime offline reread';
      await saveReadingSessionEditor();
      const copy=await deviceLibraryRecord('get');
      assert(copy.localDirty,'Offline edits not dirty');
      assert(copy.tables.books[0].title==='Runtime Offline Edit','Book editor did not persist');
      assert(copy.tables.reading_sessions.length===2,'Reading session did not persist');
      const historyBefore=JSON.stringify(copy.tables.reading_sessions);
      const edited=localBookByTitle('Runtime Offline Edit');
      openBookEditor(edited.title,'',key);
      document.getElementById('book-editor-genre').value='Mystery';
      await saveBookEditor(edited.title,'',key);
      assert(JSON.stringify((await deviceLibraryRecord('get')).tables.reading_sessions)===historyBefore,'Metadata-only book edits changed reading history');
      localStorage.setItem('mrt-runtime-phase','edited');
      report({pass:true,phase:'edited',checks:['IndexedDB commit','book editor','reading-history editor']});
    } else if(phase==='edited'){
      const persisted=await deviceLibraryRecord('get');
      assert(persisted.tables.books[0].title==='Runtime Offline Edit','Book lost after app restart');
      assert(persisted.tables.reading_sessions.length===2,'Session lost after restart');
      await startOfflineLibrary();
      assert(localBookByTitle('Runtime Offline Edit'),'Offline launch did not hydrate');
      offlineMode=false;guestMode=false;supabaseSession={access_token:'runtime-test',user:{id:runtimeOwner}};
      await reviewLibrarySync();
      assert(pendingLibrarySync,'Sync comparison failed: '+document.getElementById('library-sync-status').textContent);
      await confirmLibrarySync('upload');
      const synced=await deviceLibraryRecord('get');
      assert(!synced.localDirty,'Sync failed: '+document.getElementById('library-sync-status').textContent);
      assert(window.__runtimeCloud.books[0].title==='Runtime Offline Edit','Upload did not reach fixture cloud');
      assert(await deviceLibraryRecord('get',null,`sync-safety:${runtimeOwner}`),'Safety copies missing');
      localStorage.setItem('mrt-runtime-phase','synced');
      report({pass:true,phase:'synced',checks:['persistence after process termination','offline launch','sync preview','cloud upload using fixture transport','safety copies']});
    } else if(phase==='synced'){
      const copy=await deviceLibraryRecord('get');assert(copy&&!copy.localDirty,'Synced copy lost after restart');
      localStorage.setItem('mrt-runtime-phase','reload');
      location.reload();
    } else {
      assert(await deviceLibraryRecord('get'),'Device copy missing after reload');
      report({pass:true,phase:'reloaded',checks:['native page reload','persistent IndexedDB']});
    }
  } catch(error){report({pass:false,error:error.stack||error.message});}
};
