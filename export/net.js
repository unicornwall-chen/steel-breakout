// 鋼鐵突圍 多人連線：PeerJS（WebRTC 手機直連）膠水層，由 autoload/network_manager.gd 呼叫。
// All results go back as text lines through poll(): Godot's bridge is most dependable with strings.
(function () {
  var PRE = 'steelbreakout-';
  var ICE = [
    { urls: ['stun:stun.l.google.com:19302', 'stun:stun.cloudflare.com:3478'] },
    { urls: ['turn:eu-0.turn.peerjs.com:3478', 'turn:us-0.turn.peerjs.com:3478'], username: 'peerjs', credential: 'peerjsp' }
  ];
  function opts() {
    var o = { config: { iceServers: ICE }, debug: 0 };
    // Testing only: ?peerhost=localhost&peerport=9000 uses a local matchmaking server.
    var q = new URLSearchParams(location.search);
    if (q.get('peerhost')) { o.host = q.get('peerhost'); o.port = +(q.get('peerport') || 9000); o.path = '/'; o.secure = false; }
    return o;
  }
  var N = {
    peer: null, links: {}, next: 2, out: [], role: '', code: '', opened: false, timer: 0, misses: 0, wake: null,
    _ev: function (s) { this.out.push(s); },
    _fresh: function () {
      var self = this, host = this.role === 'host';
      if (typeof Peer === 'undefined') { this._ev('x:unsupported'); return; }
      var p = host ? new Peer(PRE + this.code, opts()) : new Peer(opts());
      this.peer = p;
      p.on('open', function () {
        if (self.peer !== p) return;
        self.opened = true;
        self._ev('s:open');
        if (!host && !self.links[1]) self._dial();
      });
      p.on('connection', function (c) {
        if (self.peer !== p || !host) { c.close(); return; }
        self._link(c, self.next++);
      });
      p.on('disconnected', function () { if (self.peer === p) self._later(1500); });
      p.on('error', function (e) {
        if (self.peer !== p) return;
        var t = String(e && e.type || e);
        if (t === 'unavailable-id' && !self.opened) { self._ev('x:taken'); return; }
        if (t === 'browser-incompatible') { self._ev('x:unsupported'); return; }
        if (t === 'peer-unavailable') { self._ev('s:absent'); self._later(2500); return; }
        self._ev('s:retry');
        self._later(3000);
      });
    },
    _later: function (ms) {
      var self = this;
      clearTimeout(this.timer);
      this.timer = setTimeout(function () { self._recover(); }, ms);
    },
    // Switching to LINE to paste the link makes phones cut the matchmaking line: pick it up again.
    _recover: function () {
      if (!this.role) return;
      if (!this.peer || this.peer.destroyed) { this._fresh(); return; }
      if (this.peer.disconnected) { try { this.peer.reconnect(); } catch (e) { this._fresh(); } return; }
      if (this.role === 'guest' && !this.links[1]) this._dial();
    },
    _dial: function () {
      var self = this;
      if (this.trying) { try { this.trying.close(); } catch (e) {} }
      var c = this.peer.connect(PRE + this.code, { reliable: true, serialization: 'json' });
      if (!c) { this._later(2000); return; }
      this.trying = c;
      this._link(c, 1);
      setTimeout(function () {
        if (self.trying !== c || c.open || self.role !== 'guest') return;
        self.misses++;
        if (self.misses >= 2) self._ev('s:blocked');
        self._later(200);
      }, 12000);
    },
    _link: function (c, n) {
      var self = this, up = false;
      c.on('open', function () {
        if (!self.role) { c.close(); return; }
        up = true; self.links[n] = c; self.misses = 0;
        if (self.trying === c) self.trying = null;
        self._ev('o:' + n); self._awake();
      });
      c.on('data', function (d) { if (self.links[n] === c) self._ev('d:' + n + ':' + d); });
      function gone() { if (up && self.links[n] === c) { delete self.links[n]; self._ev('c:' + n); } up = false; }
      c.on('close', gone);
      c.on('error', function () { if (!c.open) gone(); });
    },
    host: function (code) { this.close(); this.role = 'host'; this.code = String(code); this._fresh(); },
    join: function (code) { this.close(); this.role = 'guest'; this.code = String(code); this._fresh(); },
    send: function (n, s, loose) {
      var c = this.links[n];
      if (!c || !c.open) return;
      // Positions go stale: on a slow line skip them rather than queue them up.
      if (loose === '1' && c.dataChannel && c.dataChannel.bufferedAmount > 32000) return;
      try { c.send(s); } catch (e) {}
    },
    drop: function (n) { var c = this.links[n]; if (c) { delete this.links[n]; setTimeout(function () { try { c.close(); } catch (e) {} }, 300); } },
    poll: function () { if (!this.out.length) return ''; var r = this.out.join('\n'); this.out = []; return r; },
    close: function () {
      clearTimeout(this.timer);
      for (var n in this.links) { try { this.links[n].close(); } catch (e) {} }
      try { if (this.peer) this.peer.destroy(); } catch (e) {}
      this.peer = null; this.links = {}; this.next = 2; this.out = []; this.role = ''; this.opened = false; this.misses = 0; this.trying = null;
      if (this.wake) { try { this.wake.release(); } catch (e) {} this.wake = null; }
    },
    _awake: function () {
      var self = this;
      if (navigator.wakeLock && !document.hidden) navigator.wakeLock.request('screen').then(function (w) { self.wake = w; }).catch(function () {});
    },
    base: function () { return location.origin + location.pathname.replace(/index\.html$/, ''); },
    share: function (url, text) {
      var self = this;
      if (navigator.share && matchMedia('(pointer: coarse)').matches) {
        navigator.share({ title: '鋼鐵突圍', text: text, url: url }).then(function () { self._ev('m:shared'); }).catch(function (e) {
          if (!e || e.name !== 'AbortError') self.copy(url);
        });
      } else this.copy(url);
    },
    copy: function (url) {
      var self = this;
      function old() {
        var t = document.createElement('textarea'), ok = false;
        t.value = url; t.style.cssText = 'position:fixed;top:0;opacity:0;font-size:16px'; document.body.appendChild(t); t.select();
        try { ok = document.execCommand('copy'); } catch (e) {}
        t.remove(); document.getElementById('canvas').focus(); self._ev(ok ? 'm:copied' : 'm:nocopy');
      }
      if (navigator.clipboard && navigator.clipboard.writeText) navigator.clipboard.writeText(url).then(function () { self._ev('m:copied'); }).catch(old);
      else old();
    }
  };
  window.SteelNet = N;
  document.addEventListener('visibilitychange', function () {
    if (document.hidden || !N.role) return;
    N._recover();
    if (Object.keys(N.links).length) N._awake();
  });
  // Closing the page tells the others straight away.
  window.addEventListener('pagehide', function (e) { if (!e.persisted) N.close(); });
})();
