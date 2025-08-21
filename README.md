# Accounting Suite Template

This repository provides a minimal starter template for building a multi‑tenant accounting system using Go, gRPC, React Native, PostgreSQL, and Kubernetes.  It includes a basic monorepo layout with a sample general ledger (GL) service, database schema migrations, gRPC API definitions, a simple React Native client, Helm chart snippets for Kubernetes deployment, and a GitHub Actions workflow for continuous integration.

The goal of this template is to help you get an MVP running quickly.  You can extend each component to add accounts receivable/payable modules, tax calculation, reporting, and other features as your project evolves.

## Repository Structure

```
accounting-suite/
├─ apps/                 # Front‑end applications
│  └─ mobile/            # React Native app (Expo‑based)
├─ services/             # Back‑end microservices
│  └─ gl-ledger/         # General Ledger service (Go + gRPC)
├─ proto/                # Protocol Buffer definitions and code generation config
├─ db/
│  └─ migrations/        # Database schema migrations
├─ charts/               # Helm charts for Kubernetes deployment
├─ .github/workflows/    # CI/CD pipeline definitions
├─ docker-compose.yml    # Local development services (PostgreSQL, MinIO)
├─ Makefile              # Convenience tasks for building and running
└─ README.md
```

See the individual directories for more details.



以下是把 TTQS-K8s 的 Front_page 重構為現代前端樣式的可行方案與落地步驟，採「低風險漸進式升級」優先，必要時再規劃到 SPA。

目標
- 一致的設計與元件庫（按鈕、卡片、表單、表格）
- 響應式設計與行動優化
- 可維護的樣式與模板結構（降低重複、避免 inline style）
- 良好可近性（a11y）與效能

核心策略
1) 視圖/模板重構
- 建立單一 Layout（header/nav/main/footer）+ partials（navbar、footer、通知列），頁面只負責內容區塊。
- 在 utility/template.php 統一注入 head 內的 meta、CSS、JS；頁面用 slot/section（或簡單的 include）放內容。
- 移除 inline style，統一集中到樣式檔。

2) 樣式方案（擇一）
- Tailwind CSS：一致設計與快速開發最強，建議用 Vite + PostCSS；若要零建置，也可先用 CDN 試行。
- Bootstrap 5：快速把舊 UI 換成現代樣式（Grid、Card、Navbar、Form 都有），最適合短期快速改版。
- 自訂 SCSS：若想保留自家設計語言，使用 SCSS + CSS 變數建立色彩、間距、排版系統。

3) 互動與資料載入（漸進式）
- htmx + Alpine.js：在 PHP 基礎上做現代動態體驗（排序、分頁、即時搜尋、局部更新），無需重寫為 SPA。
- 將列表頁（如 front_page/bulletin.php、newclass.php）支援以 query 參數回傳 partial HTML 或 JSON，前端以 htmx/Alpine 接管互動。

4) 組建與資產管理
- 建議導入 Vite：打包 CSS/JS、產生指紋檔名做快取破壞、開發伺服器熱更新；舊頁面仍可直接引用 build 出的資產。
- 若不想先導入建置：先用 CDN 替換 UI 套件，後續再導入 Vite。

5) 可近性與 SEO
- 使用語意化標籤 header/nav/main/section/footer
- 針對鍵盤操作與焦點樣式、aria-*、對比度、跳至主內容連結
- 正確的 meta、Open Graph、語系、語言切換

針對 Front_page 的具體改造建議
- 導航：使用固定 Navbar（Bootstrap Navbar 或 Tailwind + HeadlessUI），手機版有漢堡選單。
- 版面：以 CSS Grid/Flex 取代 table 佈局；建立 container、grid、gap 的統一間距系統。
- 公告/課程列表（bulletin.php / newclass.php）：
  - 改成卡片或資料表（僅資料型使用 table），提供搜尋、排序、分頁
  - 支援 htmx 局部載入（點擊分頁不整頁刷新）
  - 行動端卡片式排版，桌面端表格或多欄卡片
- 表單：統一表單元件（輸入、選單、檢核訊息、按鈕區），加入即時驗證與清楚的錯誤提示
- 圖示與插圖：採用 SVG（Heroicons/Lucide），避免位圖造成糊化
- 主題化：建立 CSS 變數（primary、surface、text、success/warn/error），保留未來客製主題能力

效能優化
- 壓縮與指紋化資產、HTTP Cache-Control、Gzip/Brotli
- lazyload 圖片、defer 模組化 JS、預連線/預載關鍵資源
- 淡出 jQuery（若存在），以原生 JS 或 Alpine.js 取代

落地步驟（建議執行順序）
- 第1步：建立全站 Layout 與 partials，將 header/footer/navbar 從各頁抽出；清理 inline style
- 第2步：導入 UI 基礎（選 Tailwind 或 Bootstrap），替換全站按鈕、表單、色彩與間距
- 第3步：改造 Front_page 首屏與版頭（Hero、主導覽、常用入口卡片）
- 第4步：重做 bulletin.php/newclass.php 的列表樣式與互動（搜尋/分頁/排序），導入 htmx 局部更新
- 第5步：加入 Vite（若未導入），將 CSS/JS 打包並版本化；設定快取
- 第6步：可近性（a11y）檢查與 Lighthouse 調優；修正對比與焦點問題
- 第7步：建立設計規範與元件樣式文檔（Button/Card/Alert/Table/Form），避免回歸

備選方案：若需 SPA
- 使用 Vue 3 或 React + Vite；PHP 作為 API 層
- 或採用 Inertia.js（可逐頁面導入 SPA 體驗，保留伺服器端路由與驗證）
- 僅在需要高度互動的頁面改為 SPA，其餘維持 SSR

低風險快速成果（1～2天）
- 導入 Bootstrap 5 CDN 或 Tailwind CDN
- 抽出 Layout + partials
- 替換 Navbar、按鈕、表單、卡片、容器間距
- 列表頁先用簡單的卡片與響應式表格
- 啟用圖片 lazyload 與 JS defer

以上流程能在不大量改動 PHP 的前提下，快速把 Front_page 提升到現代外觀與體驗，並保留後續擴充成 SPA 的彈性。