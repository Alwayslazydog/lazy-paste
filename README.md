<div align="center">

# LazyPaste

**开源免费、干净无污染、原生适配 Apple Silicon 与 Intel 芯片的 macOS 极简剪贴板历史工具**

**Open-source, free, clean, native macOS clipboard history manager for Apple Silicon & Intel**

**オープンソース・無料・クリーンな macOS ネイティブクリップボード履歴ツール（Apple Silicon & Intel 対応）**

[![Platform](https://img.shields.io/badge/macOS-13.0%2B-000000?logo=apple&logoColor=white)](https://github.com/Alwayslazydog/lazy-paste/releases)
[![Architecture](https://img.shields.io/badge/Arch-Apple%20Silicon%20%26%20Intel-0071E3)](https://github.com/Alwayslazydog/lazy-paste/releases)
[![Swift](https://img.shields.io/badge/Swift-Native%20AppKit%20%2B%20SwiftUI-F05138?logo=swift&logoColor=white)](Package.swift)
[![License](https://img.shields.io/badge/License-MIT-2ea44f)](LICENSE)
[![Release](https://img.shields.io/github/v/release/Alwayslazydog/lazy-paste?color=blue)](https://github.com/Alwayslazydog/lazy-paste/releases/latest)

[简体中文](#简体中文) · [English](#english) · [日本語](#日本語)

</div>

---

## 简体中文

**LazyPaste** 是一款纯粹的原生 macOS 剪贴板历史管理工具。它坚持**零第三方依赖、零网络请求、零后台遥测**，以极低的资源占用安静驻留于顶部菜单栏，在你需要回溯复制过的文字、截图或图文内容时，通过原生毛玻璃卡片弹窗瞬间召回。

### 下载与安装

1. 前往 [GitHub Releases](https://github.com/Alwayslazydog/lazy-paste/releases/latest) 下载最新版本：
   - **推荐**：`LazyPaste-1.0.0-universal.dmg`（打开后将 `LazyPaste.app` 拖入 `Applications` 文件夹）
   - 或下载：`LazyPaste-1.0.0-universal.zip`（解压后移至 `应用程序`）
2. 支持 **Apple Silicon（M1 / M2 / M3 / M4...）** 与 **Intel（x86_64）** 通用二进制，要求 **macOS 13.0 (Ventura) 及以上**。

> **关于 macOS 首次打开提示**：由于开源免费应用采用本地 Ad-hoc 签名（未接入付费 Apple Developer 公证），首次从网络下载打开时系统可能会提示“无法验证开发者”或“已损坏”。在终端执行以下单行命令移除下载隔离属性后即可正常打开：
>
> ```bash
> xattr -cr /Applications/LazyPaste.app
> ```

### 核心特性

- **1608 条本地持久化记录**：自动记录每一次复制的**纯文本、图片、图文混合（RTFD/HTML 含图）**内容；基于原生 SQLite WAL 与 ImageIO 缩略图缓存持久化存储，重复复制自动去重置顶，超出 **1608 条**时自动裁剪最旧记录并同步清理磁盘孤立图片缓存。
- **干净无污染**：100% 原生 Swift + AppKit + SwiftUI 开发，零外部包、零联网权限、无 Electron 体积膨胀，通用安装包仅约 4 MB。
- **顶部菜单栏驻留**：`LSUIElement` 纯菜单栏驻留，不占 Dock 空间；**左键**快速唤起/收起弹窗，**右键**弹出原生菜单（记录计数、暂停/恢复监听、二次确认清空全部、偏好设置、退出软件）。
- **原生毛玻璃卡片弹窗（`⌘ + ⇧ + N`）**：
  - 采用 Carbon `RegisterEventHotKey` 全局快捷键，**无需授予系统「辅助功能」权限**即可开箱即用（可在偏好设置中自由切换其他组合键）。
  - 严格遵循 macOS / iOS 视觉规范：实时背景毛玻璃、3 列缩略图文卡片网格、弹性弹簧动效、深浅色模式无缝自适应。
  - **点击卡片即重新复制**并平滑收起，支持全键盘操作与可选的「自动粘贴」功能。
- **隐私优先**：数据完全存于本机，自动跳过 1Password、Bitwarden、Apple 密码、钥匙串及携带 `Concealed` / `Transient` 标记的敏感剪贴板内容。

### 快捷键一览

| 快捷键 | 功能说明 |
| :--- | :--- |
| `⌘ + ⇧ + N` | 全局呼出 / 收起毛玻璃历史弹窗（可在偏好设置中更改） |
| 直接键入文字 | 实时过滤历史文本、代码片段与来源应用 |
| `↑` `↓` `←` `→` | 在卡片网格中切换选中条目 |
| `点击卡片` / `Return` | 重新复制该条内容到剪贴板并平滑收起弹窗 |
| `⌘ + Backspace` | 删除当前选中的历史卡片 |
| `ESC` | 清空搜索关键词，或关闭历史弹窗 |

### 本地存储路径

所有历史与缩略图缓存仅保存在本机，卸载即可彻底清理：

```text
~/Library/Application Support/LazyPaste/
├── history.sqlite        # 元数据与文本记录（SQLite WAL 模式）
└── media/
    ├── originals/        # 原始图片归档
    ├── thumbs/           # 卡片缩略图缓存
    └── rich/             # 富文本 / 图文载荷
```

### 从源码构建

```bash
git clone https://github.com/Alwayslazydog/lazy-paste.git
cd lazy-paste

# 运行核心单元测试
swift test

# 编译 Apple Silicon + Intel 通用应用 build/LazyPaste.app
bash scripts/build-app.sh

# 同时生成通用 DMG 安装包
bash scripts/build-app.sh --dmg
```

---

## English

**LazyPaste** is a pure, native macOS clipboard history manager designed with Apple HIG craftsmanship. Built with **zero third-party dependencies, zero network access, and zero telemetry**, it sits quietly in your menu bar and brings back your copied text, images, and rich content through a fluid frosted-glass card panel.

### Download & Installation

1. Download the latest release from [GitHub Releases](https://github.com/Alwayslazydog/lazy-paste/releases/latest):
   - **Recommended**: `LazyPaste-1.0.0-universal.dmg` (drag `LazyPaste.app` into `Applications`)
   - Or: `LazyPaste-1.0.0-universal.zip` (unzip and move to `Applications`)
2. Built as a **Universal Binary** supporting both **Apple Silicon (`arm64`)** and **Intel (`x86_64`)** on **macOS 13.0 (Ventura) or later**.

> **First-launch Gatekeeper note**: Because this open-source app is ad-hoc signed without a paid Apple Developer notarization certificate, macOS may show an "unverified developer" or "damaged" prompt on first launch. Remove the quarantine attribute with:
>
> ```bash
> xattr -cr /Applications/LazyPaste.app
> ```

### Key Features

- **Up to 1,608 Persistent History Items**: Automatically captures **plain text, images (screenshots & copied image files), and rich text+image payloads**. Persisted locally using native SQLite (WAL mode) and hardware-accelerated ImageIO thumbnails. Duplicates bump to the top automatically, and items beyond **1,608** are pruned cleanly along with orphaned media files.
- **Clean & Lightweight**: 100% native Swift, AppKit, and SwiftUI—no third-party packages, no Electron overhead, no analytics, ~4 MB Universal app bundle.
- **Menu Bar Residence**: Runs strictly as a menu bar utility (`LSUIElement = true`) without cluttering the Dock. **Left-click** toggles the history panel; **right-click** opens a native menu to view count, pause/resume monitoring, clear all history (with confirmation), open Preferences, or quit.
- **Frosted-Glass Card Panel (`⌘ + ⇧ + N`)**:
  - Powered by Carbon `RegisterEventHotKey`—works globally **without requiring Accessibility permissions** (customizable in Preferences).
  - Authentic macOS/iOS visual hierarchy: live `NSVisualEffectView` translucency, responsive 3-column thumbnail card grid, tactile spring animations, and seamless Light/Dark mode adaptation.
  - **Click any card to re-copy** and dismiss smoothly, with full keyboard navigation and an optional Auto-Paste toggle in Preferences.
- **Privacy First**: Everything stays on your Mac. Automatically ignores password managers (1Password, Bitwarden, Apple Passwords, Keychain) and pasteboard entries marked `Concealed` or `Transient`.

### Keyboard Shortcuts

| Shortcut | Action |
| :--- | :--- |
| `⌘ + ⇧ + N` | Globally toggle the frosted-glass history panel (customizable) |
| Type anywhere | Instantly filter history by text, code, or source app |
| `↑` `↓` `←` `→` | Navigate across the card grid |
| `Click` / `Return` | Re-copy the selected item to clipboard and dismiss |
| `⌘ + Backspace` | Delete the selected history card |
| `ESC` | Clear search query or close the panel |

### Local Data Directory

```text
~/Library/Application Support/LazyPaste/
├── history.sqlite        # Metadata & text records (SQLite WAL)
└── media/
    ├── originals/        # Original image archives
    ├── thumbs/           # Downsampled card thumbnails
    └── rich/             # RTF / RTFD / HTML payloads
```

### Build from Source

```bash
git clone https://github.com/Alwayslazydog/lazy-paste.git
cd lazy-paste

# Run core unit tests
swift test

# Build Universal Binary (arm64 + x86_64) app bundle
bash scripts/build-app.sh

# Build Universal DMG installer
bash scripts/build-app.sh --dmg
```

---

## 日本語

**LazyPaste** は、Apple のデザイン原則に沿って作られたオープンソース・無料の macOS ネイティブクリップボード履歴ツールです。**外部依存ゼロ・ネットワーク通信ゼロ・テレメトリゼロ**を徹底し、メニューバーに静かに常駐しながら、すりガラス調の美しいカード UI でコピー履歴を瞬時に呼び出せます。

### ダウンロードとインストール

1. [GitHub Releases](https://github.com/Alwayslazydog/lazy-paste/releases/latest) から最新版をダウンロードします：
   - **推奨**：`LazyPaste-1.0.0-universal.dmg`（開いて `LazyPaste.app` を `Applications` フォルダへドラッグ）
   - または：`LazyPaste-1.0.0-universal.zip`（解凍して `アプリケーション` へ移動）
2. **Apple Silicon（M1 / M2 / M3 / M4...）** および **Intel（x86_64）** 両対応のユニバーサルバイナリです（動作環境：**macOS 13.0 Ventura 以降**）。

> **初回起動時の Gatekeeper 警告について**：本アプリは無料オープンソースのアドホック署名ビルドのため、初回起動時に「開発元を検証できない」「壊れているため開けません」と表示される場合があります。ターミナルで以下のコマンドを実行してから起動してください：
>
> ```bash
> xattr -cr /Applications/LazyPaste.app
> ```

### 主な機能

- **最大 1,608 件のローカル永続履歴**：**テキスト・画像（スクリーンショットや画像ファイル）・画像付きリッチテキスト**を自動で記録します。SQLite（WAL モード）と ImageIO サムネイルキャッシュで高速に永続化し、重複コピーは自動で最上位へ更新。**1,608 件**を超えると最も古い履歴と不要な画像キャッシュを自動的にクリーンアップします。
- **クリーン＆超軽量**：Swift / AppKit / SwiftUI による 100% ネイティブ実装。外部ライブラリ・Electron・通信権限は一切不要で、ユニバーサル版でも約 4 MB の軽さです。
- **メニューバー常駐**：Dock を占有しない `LSUIElement` 構成。**左クリック**で履歴パネルを開閉し、**右クリック**から記録件数の確認、監視の一時停止／再開、全履歴のクリア（確認ダイアログ付き）、環境設定、アプリの終了が行えます。
- **すりガラス調カードパネル（`⌘ + ⇧ + N`）**：
  - Carbon `RegisterEventHotKey` により、**アクセシビリティ権限なしで**グローバルショートカットが動作します（環境設定で変更可能）。
  - macOS / iOS ライクなリアルタイムブラー、3 列のサムネイルカードグリッド、心地よいスプリングアニメーション、ライト／ダークモード自動対応。
  - **カードをクリックするだけで再コピー**してスムーズに閉じます。キーボード完結操作およびオプションの自動ペーストにも対応。
- **プライバシー重視**：データはすべてローカルのみに保存。1Password、Bitwarden、Apple パスワード、キーチェーンや `Concealed` / `Transient` 属性付きの機密データは自動的にスキップします。

### ショートカット一覧

| ショートカット | 動作 |
| :--- | :--- |
| `⌘ + ⇧ + N` | すりガラス履歴パネルをグローバル表示／非表示（変更可能） |
| 文字入力 | テキスト・コード・コピー元アプリ名でリアルタイム検索 |
| `↑` `↓` `←` `→` | カードグリッド内の選択移動 |
| `クリック` / `Return` | 選択した項目をクリップボードへ再コピーして閉じる |
| `⌘ + Backspace` | 選択中の履歴カードを削除 |
| `ESC` | 検索欄をクリア、またはパネルを閉じる |

### ローカルデータ保存先

```text
~/Library/Application Support/LazyPaste/
├── history.sqlite        # メタデータ・テキスト履歴（SQLite WAL）
└── media/
    ├── originals/        # オリジナル画像アーカイブ
    ├── thumbs/           # カード表示用サムネイルキャッシュ
    └── rich/             # リッチテキスト・画像付きデータ
```

### ソースからのビルド

```bash
git clone https://github.com/Alwayslazydog/lazy-paste.git
cd lazy-paste

# ユニットテストの実行
swift test

# ユニバーサルバイナリ（arm64 + x86_64）のビルド
bash scripts/build-app.sh

# 配布用 DMG の作成
bash scripts/build-app.sh --dmg
```

---

## License

Released under the [MIT License](LICENSE).
