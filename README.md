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

目前暫時隱藏：頭目、過關與斷線同步尚未完成。修好後把 `autoload/network_manager.gd` 的 `ENABLED` 改成 `true`。

建立房間會產生 4 位數房號。信令走公開 MQTT over WSS（HiveMQ，失敗時改 EMQX），不需要帳號或 API key。遊戲資料在 WebRTC 連上之後才傳送，只使用 STUN，沒有 TURN。嚴格的 NAT 可能配對失敗；這時用大廳裡的「手動配對」交換連線碼。

## 原始碼

Godot 4.5.2。匯出預設 `Web`：`thread_support=false`、`extensions_support=false`、PWA 關閉、不送跨來源隔離標頭。自訂殼層是 `export/web_shell.html`。
