<p align="center">
  <img src="Assets/vista-icon.png" width="168" alt="Vista" />
</p>

<h1 align="center">Vista</h1>

<p align="center">
  <strong>两个文件夹并排打开，整理文件少切几次窗口。</strong><br/>
  <sub>Native macOS File Manager · Dual Pane · Quick Look</sub>
</p>

<p align="center"><b>简体中文</b> · <a href="README_EN.md">English</a></p>

<p align="center">
  <a href="https://github.com/mumu-workflow/vista-files/releases/download/v0.3.3/Vista-v0.3.3-macOS-arm64.zip"><b>下载 Vista v0.3.3</b></a> · <a href="https://github.com/mumu-workflow/vista-files/releases/tag/v0.3.3">版本说明与校验文件</a><br/>
  <sub>Apple Silicon · macOS 26+ · 本地签名，未经 Apple 公证</sub>
</p>

---

## 为什么用 Vista？

整理一份画册时，原稿、预览图和交付文件往往散在几个目录。按 **⌘2** 打开双栏，左边留着收件箱，右边打开交付目录。选中左侧的 PDF，按空格核对内容，再点「复制 →」。文件会出现在右栏，原稿留在左栏。

![Vista 双栏界面，左侧选中春季画册，右侧是交付目录](Assets/vista-dual.png)

*图中为 Vista 原生界面，路径和文件均为示例。*

## 和访达一起用

Vista 是独立的 macOS 应用，保留你现有的访达设置。右键选「在访达中显示」即可回到原文件所在的位置。

| 任务 | 访达 | Vista |
| --- | --- | --- |
| 整理两个目录 | 在窗口或标签页间切换，也可以并排放置窗口 | 同一窗口内左右独立导航，按箭头方向复制或移动 |
| 查找压缩包 | 搜索文件名并选择搜索范围 | 从侧栏一次查看下载、桌面和文稿中的压缩包，逐项显示来源 |
| 核对内容 | 空格键快速查看 | 单击查看侧栏预览，空格键放大查看 |

## 日常操作

- **目录树和标签页**　展开侧栏目录，点击地址栏输入路径。主栏标签路径保存在本机，下次启动时恢复可访问的目录。
- **预览和筛选**　按名称筛选当前列表，按大小或修改时间排序。图片、PDF 和纯文本有专用预览，文本显示开头 64 KiB，其他格式依赖系统 Quick Look。
- **批量复制和移动**　双栏中选中多个文件或文件夹，点击「批量复制」或「批量移动」。也可以用 ⌘C 复制、⌘V 粘贴，或 ⌥⌘V 移动到当前目录。
- **批量重命名**　选中多个文件，右键输入前缀。按原名排序后生成「画册-001.pdf」「画册-002.pdf」等名称，保留扩展名。
- **压缩包汇总**　递归查找 ZIP、7z、RAR、tar.gz 等文件。此视图不能新建或粘贴，移动和删除会作用于原文件。

## 文件安全与隐私

复制或移动前，Vista 检查整批项目。发现缺失、同名冲突或试图将文件夹放入自身或子目录时，整批不执行。执行中遇到磁盘或权限错误，会停止并区分已完成、失败和后续未执行的项目。已完成的项目不会自动回滚。删除前显示路径并要求确认。磁盘不支持废纸篓时停止操作，不会改为永久删除。

撤销记录仅在当前会话有效。撤销复制会把副本及其后续修改移到废纸篓。请等传输结束再退出。网络卷、跨卷移动及大规模传输尚未完整验证，重要文件请先备份。

## 下载与安装

下载 [Apple Silicon 版 ZIP](https://github.com/mumu-workflow/vista-files/releases/download/v0.3.3/Vista-v0.3.3-macOS-arm64.zip)，解压后把 Vista.app 拖到「应用程序」。应用使用本地临时签名，未经 Apple 公证，macOS 可能阻止启动。也可以按下方说明从源码构建。

从[同一版本](https://github.com/mumu-workflow/vista-files/releases/tag/v0.3.3)下载 `SHA256SUMS`，与 ZIP 放在同一目录，运行 `shasum -a 256 -c SHA256SUMS` 核对文件。

## 常用快捷键

| 快捷键 | 操作 |
| --- | --- |
| ⌘2 / ⌘I | 切换双栏 / 信息预览 |
| 空格 | 打开或关闭快速查看 |
| ⌘T / ⌘R | 新建标签页 / 刷新 |
| ⌘X / ⌘C / ⌘V | 剪切 / 复制 / 粘贴 |
| ⌘⌫ / ⌘Z | 移到废纸篓 / 请求撤销 |

## 从源码构建

在 macOS 26 上安装 Swift 6.4 命令行工具后，在仓库根目录执行以下命令。

```sh
./build.sh
open build/Vista.app
```

## 验证

```sh
mkdir -p build
swiftc Model.swift Transfer.swift Tests/Verify.swift -o build/verify
build/verify
# 可选，用独立样本验证实际移到废纸篓并恢复
build/verify --trash
swiftc -parse-as-library Model.swift Transfer.swift Tests/TransferCheck.swift -o build/transfer-check
build/transfer-check
swiftc -parse-as-library Model.swift Transfer.swift Browser.swift Preview.swift Tests/PreviewCheck.swift -o build/preview-check
build/preview-check
```

## License

[MIT](LICENSE)
