# 乌面（Wumian）

泉州清水祖师题材 1v1 3D 魂类 Boss 对决游戏（Godot `4.7.2-stable` / `Forward+`）。

> 本仓库仅托管**代码、场景、着色器、`.tres` 配置与 `*.import` / `*.uid` 元数据**（约 `1.5 MB`）；`assets/` 大体积模型、贴图与音频统一放在 Google Drive 压缩包中（`wumian-assets-v1.zip`），避免触发 GitHub 单文件 `100 MB` 上限或消耗 Git LFS 配额。

- **素材包下载地址（Google Drive，私有目录 `wumian-godot-assets`）**：https://drive.google.com/drive/folders/1aS7fDw_AqY_Byj9bajuy7Z7VuTDYa_nm

---

## 新电脑快速启动（macOS / Windows）

1. **安装引擎**：下载并安装同版本 **Godot `4.7.2-stable`**（Standard 版即可）。
   - macOS 建议拖入 `/Applications/Godot.app`（或设置环境变量 `GODOT_BIN` 指向可执行文件）。
2. **克隆仓库**：
   ```bash
   git clone https://github.com/HaLoBAI/wumian.git
   cd wumian
   ```
3. **放入素材包**：从 Google Drive 下载 `wumian-assets-v1.zip`，直接解压合并到仓库根目录（确认生成 `assets/models/boss-zhang.glb`、`assets/models/hero-silverblade.glb`、`assets/audio/bgm_phase1.wav` 等文件；**不要删除**仓库原有的 `*.import` 文件）。
   - macOS / Linux：`unzip -o ~/Downloads/wumian-assets-v1.zip -d .`
   - Windows PowerShell：`Expand-Archive -Path "$HOME\Downloads\wumian-assets-v1.zip" -DestinationPath "." -Force`
4. **首次导入缓存**（或直接在 Godot 项目管理器导入 `project.godot`）：
   ```bash
   # macOS（默认 /Applications/Godot.app）
   /Applications/Godot.app/Contents/MacOS/Godot --headless --path . --import --quit

   # Windows PowerShell
   & "C:\Path\To\Godot_v4.7.2-stable_win64.exe" --headless --path . --import --quit
   ```
5. **运行与在 Antigravity 中继续开发**：
   - 运行游戏：在 Godot 编辑器按 `F5`，或 macOS 直接双击 `./play_mac.command`。
   - 继续用 AI 开发：在 Antigravity 中直接将 `wumian-godot` 文件夹设为**活动工作区**，代理会自动读取根目录的 `AGENTS.md`。

---

## 日常两台电脑协同流程

- **只改代码 / 数值 / 着色器**（绝大多数情况）：
  - 开工前：`git pull`
  - 收工前：`git status` → `git add -A && git commit -m "说明" && git push`
- **新增或替换 `assets/` 里的模型 / 贴图 / 音频**：
  1. 用 Godot 执行一次 `--import --quit` 生成/更新 `*.import`。
  2. 把新 `assets/` 二进制文件重新打成新版 zip 上传 Google Drive，并在上方更新链接/版本号：
     ```bash
     zip -1 -r ../wumian-assets-v2.zip assets -x "*.import" "*.uid" "*.DS_Store" "*__MACOSX*"
     ```
  3. 提交代码与更新后的 `*.import` 到 GitHub。
- **请勿**把工程直接放进 iCloud / OneDrive / Google Drive 实时同步盘（实时同步 `.godot/` 容易损坏缓存）。

---

## 基础操作速查

| 动作 | 键鼠 |
| --- | --- |
| 移动 / 快走（免精力） | `WASD` / `Shift` |
| 轻击连段 / 处决（Boss 跪地） | 鼠标左键 / `J` |
| 蓄力重击 | 长按鼠标左键 / `K` |
| 格挡 / 弹反蓝光 | 鼠标右键 |
| 翻滚（可解除受击瘸步）/ 冲刺滑铲（耗精 `26`、冷却 `1.15 s`） | `Space` |
| 主动法印（免精力） | `Z` 乌面鬼步 / `X` 惊雷破丝 / `C` 莲华护体 |
| 武器绝学（免精力，需 ≥2 豆） | `V` |
| 切换兵器 / 打开行囊整备 | `1` / `2` / `` ` `` · `I` / `B` |
| 静音 / 暂停与画质音量设置 | `M` / `Esc` |

---

## 无头回归检查

```bash
GODOT="/Applications/Godot.app/Contents/MacOS/Godot"
for f in tests/test_*.gd tests/audit_bindings.gd; do
  "$GODOT" --headless --audio-driver Dummy --path . --script "res://$f"
done
```
