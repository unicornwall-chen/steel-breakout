# 鋼鐵突圍 STEEL BREAKOUT

鐵幕紀元的原創橫向射擊。Godot 4.5、單執行緒 Web 匯出、Compatibility / WebGL 2。

## 本地試玩

不要用 `file://` 開啟。解壓後讓 `index.html` 留在網站根目錄，再用靜態伺服器：

```bash
cd steel-breakout-web
python3 -m http.server 8080
```

瀏覽器打開 `http://127.0.0.1:8080/`。第一次點擊會解鎖音效。手機請橫向。

網址可加 `?demo=play&stage=1&touch=1` 直接進入第 1 關，或 `?demo=boss&stage=1` 直接打頭目。

## 線上試玩與自動發佈

推送到 `main` 後，GitHub Actions 會匯出網頁版並發佈到 GitHub Pages（Settings → Pages → Source 選 GitHub Actions）。

## 多人連線

標題 → 多人連線 → 開房間，把連結（`?room=房號`）或 QR 碼給隊友，最多 4 人。也可以輸入 4 位數房號加入。

- 配對用 PeerJS 的免費雲端，配對後由 WebRTC 手機直連；`export/net.js` 是膠水層，`autoload/network_manager.gd` 是房間與訊息。
- 房主（1 號）決定所有命中、敵人與魔王；隊友手機只送自己的位置與開火。關卡同步函式都在 `stage_root.gd` 的 `net_*`。
- 兩邊版本號不同會拒絕加入，請都重新整理。
- 桌面版走本機 TCP（連接埠 47124），只供開發測試。

## 原始碼

Godot 4.5.2。匯出預設 `Web`：`thread_support=false`、`extensions_support=false`、PWA 關閉、不送跨來源隔離標頭。自訂殼層是 `export/web_shell.html`。
