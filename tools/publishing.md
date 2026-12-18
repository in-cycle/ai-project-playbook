# 互动手册维护与发布

网站从 `main` 的 `docs/` 发布。[首页](https://in-cycle.github.io/ai-project-playbook/)和 [sitemap.xml](https://in-cycle.github.io/ai-project-playbook/sitemap.xml) 共用这一地址。站点是单页，章节、分享结果均使用片段定位，站点地图只列首页。

## 修改与验收

1. 在 [collaboration.md](../collaboration.md) 维护场景和分工建议。前三题选项按五阶段排列，网页展示时交错排列。结果编号 1 至 5 对应五种问法，6 为随场景切换，已分享的编号保持稳定。
2. 修改 [guide.template.html](guide.template.html)，用 PowerShell 7 运行 `pwsh -File tools/build.ps1`。提交源文件、`guide.html`、`docs/index.html`。模板压缩包也会更新。不要直接改生成页。
3. 对照手机和桌面布局，测试上一题、重答、同一问法出现两次和三题各不相同。打开结果链接，确认收到的人看不到答题明细。检查离线保存图片、复制提示词和模板下载。
4. 发布后查看线上首页的原始源代码，确认验证标签在显式的 `<head>` 和 `</head>` 之间。浏览器开发者工具可能自动补齐这些标签。
5. 分享预览用 [cover.png](../docs/cover.png)。调整 [cover.html](cover.html) 后，用装有微软雅黑的浏览器截取 1200 × 630 视口，像素倍率 1。五阶段长图仍用于正文下载。平台可能缓存预览，共用同一张封面。想展示个人结果时直接发保存的卡片。

## 搜索和流量

- 在 Google Search Console 用网址前缀添加 `https://in-cycle.github.io/ai-project-playbook/`，选择 HTML 标记。构建脚本的 `$verification` 仅写入线上首页头部，请保留标签。部署后验证所有权，再提交 `sitemap.xml`，用网址检查工具查看首页收录情况。迁移到自己的站点时替换或清空该变量。
- 仓库维护者可查看 [Insights → Traffic](https://github.com/in-cycle/ai-project-playbook/graphs/traffic)。这里记录仓库访问和克隆，无法据此计算手册网页阅读量或答题人数。
- 网页不请求第三方统计服务，作答保存在当前页面内存。只在主动分享时生成公开网址，链接片段只含章节或结果编号。
- 若迁移站点，同步更新页面 canonical、Open Graph、社交图片、结构化数据、站点地图和文档链接。分享链接与卡片地址从 canonical 读取。
