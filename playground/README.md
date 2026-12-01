# TOON v4.4 Playground

在支持 MoonBit 1.0.0-rc1 的 PowerShell 中，从仓库根目录执行以下两行。预览服务需要 Python 3。

```powershell
moon build --target js --release web_bridge; if ($LASTEXITCODE -eq 0) { Copy-Item _build/js/release/build/web_bridge/web_bridge.js playground/toon4.mjs }
python -B -m http.server 8000 --bind 127.0.0.1 --directory playground
```

打开 [http://127.0.0.1:8000/](http://127.0.0.1:8000/)。转换、诊断和成本估算均在浏览器本地运行。

首次发布时，在仓库的 **Settings → Pages → Build and deployment → Source** 选择 **GitHub Actions**。推送到 `main` 或手动运行 Pages 工作流后，访问 [Live Playground](https://waysyou.github.io/toon4/)。
