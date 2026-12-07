# srtkit

一个用 MoonBit 写的 SRT 字幕处理工具包：解析、校验、时间轴平移、SRT → WebVTT 转换。
核心库零依赖（纯字符串处理），另带一个可读写文件的命令行工具。

A small MoonBit toolkit for SRT subtitle files: parse, validate, shift
timestamps, and convert SRT to WebVTT. The library itself is dependency-free;
a CLI with real file IO is included.

## 为什么做这个

剪辑和 AI 生成视频时，字幕经常要整体对齐（配音或片头时长变了）、要从 SRT 转成
WebVTT 上网页播放器、或者要检查有没有时间重叠这类低级错误。这些活现在多靠
Python 小脚本或在线网站（要上传文件）。MoonBit 生态里还没有一个现成的字幕
解析/处理库，srtkit 把这件小事做成可复用的包：纯函数、带完整测试、能直接
发布到 mooncakes 供其他项目引用。

## 功能

- `parse_srt`：SRT 文本 → 字幕条数组。容忍 CRLF、BOM；坏块跳过而不是整文件失败。
- `format_srt`：字幕条数组 → SRT 文本（自动重编号），与 `parse_srt` 往返稳定。
- `shift_cues` / `Cue::shifted`：全体时间戳平移毫秒数，负向平移钳制到 0。
- `to_vtt`：转换为 WebVTT 文档。
- `check_cues`：校验时间逆序、空文本、条目乱序、与上一条重叠，返回问题列表。
- `parse_timestamp` / `format_timestamp`：`HH:MM:SS,mmm`（或 `.mmm`）与毫秒互转。

## 库用法示例

```moonbit nocheck
///|
let cues = @srtkit.parse_srt(content) // 解析

///|
let issues = @srtkit.check_cues(cues) // 校验

///|
let shifted = @srtkit.shift_cues(cues, 1500) // 整体后移 1.5 秒

///|
let out = @srtkit.format_srt(shifted) // 写回 SRT

///|
let vtt = @srtkit.to_vtt(cues) // 或转 WebVTT
```

## 命令行用法

```bash
moon run cmd/main --target native -- check examples/sample.srt
# ok: 2 cues, no issues found

moon run cmd/main --target native -- shift examples/sample.srt -2500
# 输出平移后的 SRT（负向平移自动钳制到 00:00:00,000）

moon run cmd/main --target native -- vtt examples/sample.srt out.vtt
# wrote out.vtt

moon run cmd/main --target native -- demo
# 内置示例，无需任何文件即可跑通全流程
```

## 开发与验证

```bash
moon check --deny-warn   # 类型与警告检查
moon test                # 10 个测试：时间戳解析/格式化、往返稳定性、
                         # CRLF/BOM 容错、坏块跳过、平移钳制、VTT 转换、校验
moon fmt                 # 格式化
```

仓库带 GitHub Actions（`.github/workflows/stable_check.yml`），在
Ubuntu / macOS / Windows 上跑 check、fmt diff 与全目标测试。

## 路线图

- ASS 字幕格式解析
- 按标点/时长自动断句与合并
- 发布到 mooncakes.io 供其他 MoonBit 项目引用

## 许可证

Apache-2.0
