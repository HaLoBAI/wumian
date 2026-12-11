# 乌面（Wumian）

泉州清水祖师题材 1v1 3D 魂类 Boss 对决游戏（Godot `4.7.2-stable` / `Forward+`）。

> 本仓库仅托管**代码、场景、着色器、`.tres` 配置与 `*.import` / `*.uid` 元数据**（约 `1.7 MB`）；`assets/` 的 `173` 个二进制模型、贴图与音频统一拆分在 Google Drive 的 `8` 个独立标准 zip 中，避免触发 GitHub 单文件 `100 MB` 上限或消耗 Git LFS 配额。

- **素材目录（Google Drive 私有，账号 `wuyangzuqq@gmail.com`）**：https://drive.google.com/drive/folders/1aS7fDw_AqY_Byj9bajuy7Z7VuTDYa_nm
- **目录 ID**：`1aS7fDw_AqY_Byj9bajuy7Z7VuTDYa_nm`

| 文件名 | 包含内容 | 体积 | Google Drive File ID |
| --- | --- | --- | --- |
| `scratch_test_uivfx.zip` | `assets/ui` + `assets/vfx` | `5.5 MB` | `1wwmFs2G1xQIQijidl_vRdMhywe2sxd7O` |
| `02-sfx.zip` | `assets/sfx` | `4.8 MB` | `1bmb_XjC-xU23tNOk4KBvpdOjpxUTy3YH` |
| `03-audio-bgm.zip` | `assets/audio`（融合 BGM） | `19.0 MB` | `1Jd-J8gCfg2bvB1L8tSMRB3KgBzuI9XQp` |
| `04-textures.zip` | `assets/textures` | `56.2 MB` | `1Lk5ezyJoZgrI43KQuLtPWFfgulrmF17L` |
| `05-models-hero-env-weapons.zip` | 主角、古树、兵器与动画库 | `78.3 MB` | `18LyodKt6sINhR-bYu2OdB2uaN_aMz3B-` |
| `06-boss-textures-misc.zip` | Boss 辅助贴图 | `37.3 MB` | `1Pr6w8NgyPEXVxSOrKpLHTLEUSjzhNO5K` |
| `07-boss-albedo-8k.zip` | Boss 8K 漫反射贴图 | `81.8 MB` | `1hp55D1Hk8xnJ5uvusp5Q3LVXYPejXwlz` |
| `08-boss-mesh.zip` | Boss 84k 主模型 | `119.3 MB` | `1XSH-dyvgvQs5ZG-QYUEwWLUFn_V7zRE5` |

---

## 新电脑快速启动（macOS / Windows）

1. **安装引擎**：下载并安装同版本 **Godot `4.7.2-stable`**（Standard 版即可）。
   - macOS 建议拖入 `/Applications/Godot.app`（或设置环境变量 `GODOT_BIN` 指向可执行文件）。
2. **克隆仓库**：
   ```bash
   git clone https://github.com/HaLoBAI/wumian.git
   cd wumian
   ```
3. **放入素材包**：从上方 Google Drive 目录下载全部 `8` 个 `.zip` 到同一文件夹（例如 `../wumian-zips/`；若另一台电脑的 **Antigravity** 也装了官方 Google Drive 插件，直接让它从目录 `1aS7fDw_AqY_Byj9bajuy7Z7VuTDYa_nm` 下载并解压即可），然后全部解压合并到仓库根目录（**不要删除**仓库原有的 `*.import` 文件）：
   - macOS / Linux：
     ```bash
     for z in ../wumian-zips/*.zip; do unzip -o "$z" -d .; done
     ```
   - Windows PowerShell：
     ```powershell
     Get-ChildItem ..\wumian-zips\*.zip | ForEach-Object { Expand-Archive -Path $_.FullName -DestinationPath "." -Force }
     ```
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
