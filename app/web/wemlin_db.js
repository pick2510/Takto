// Bridge between the Flutter web app and sql.js-httpvfs (web/httpvfs/).
// SQLite runs in a web worker and fetches only the pages of the timetable a
// query needs, with HTTP range requests; fetched pages stay in memory.
window.wemlinDb = {
  _worker: null,
  async open(configUrl) {
    const base = new URL('httpvfs/', document.baseURI);
    this._worker = await createDbWorker(
      [{ from: 'jsonconfig', configUrl: new URL(configUrl, document.baseURI).toString() }],
      new URL('sqlite.worker.js', base).toString(),
      new URL('sql-wasm.wasm', base).toString(),
    );
  },
  async query(sql, params) {
    return await this._worker.db.query(sql, params);
  },
  async stats() {
    return await this._worker.worker.getStats();
  },
};
