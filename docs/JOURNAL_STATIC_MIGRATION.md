# 氣味誌舊文章靜態化（第二階段待審）

2026-12-24 公開 CMS 已發布記錄共 13 篇；來源 public.posts（status=published），保留標題、摘要、正文、封面、內文圖片、原發布日期、分類及既有作者資料。沿用現有 publicCopy 顯示規則，不重新編造內容或資料。新頁面沿用第一階段文章 CSS 與既有品牌字體。

此分支只準備靜態頁與逐篇對照；正式切換前須確認：
1. CMS 改稿、下架、刪稿時能同步更新或移除 HTML、文章入口及 sitemap，失敗時不能保留已下架內容。指定內容來源及發布責任人。
2. GitHub Pages 現況需確認查詢字串 URL 的 HTTP 301/308 是否可由實際服務層處理；不能把 JavaScript 或 meta refresh 當 HTTP 301。遷移前逐篇驗證舊 URL、最終 canonical、HTTP、圖片與 Google Search Console。
3. 一次切換 sitemap，替換舊 11 筆 query URL 並補上其餘 2 篇；不重複提交新舊 canonical。既有 CMS 動態連結及分類頁使用逐篇 mapping，未知 slug 保留動態行為。切換後監測索引、錯誤及下架流程，保留回滾能力。
4. 本 PR 內含氣味誌與全部文章入口、JS 連結對照、sitemap 候選修正；它們只存在審查分支。未修改 blog.html、HTTP 轉址或部署設定。待安全切換方案確認後再合併並部署；不要先合併造成兩份可索引正文。
