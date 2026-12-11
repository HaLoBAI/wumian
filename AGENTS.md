# 《乌面》 — Antigravity 工作区开发规范与交接上下文

本项目为泉州清水祖师题材 1v1 3D 魂类 Boss 对决游戏，基于 **Godot `4.7.2-stable`（`Forward+`）** 构建。

## 1. 新电脑首次打开先检查资源
- 本仓库（`https://github.com/HaLoBAI/wumian.git`）采用 **GitHub（代码 + 场景 + `.tres` + `.import`/`.uid`）+ Google Drive（`assets/` 共 `173` 个二进制文件，拆分在私有目录 `wumian-godot-assets`，ID：`1aS7fDw_AqY_Byj9bajuy7Z7VuTDYa_nm`，共 8 个标准 `.zip`）** 分离托管。
- 如果 `assets/models/boss-zhang.glb`、`assets/models/hero-silverblade.glb` 或 `assets/audio/bgm_phase1.wav` 不存在：
  - 若当前 Antigravity 已连接 **Google Drive** 插件（账号 `wuyangzuqq@gmail.com`），可直接用 `gdrive readonly ls 1aS7fDw_AqY_Byj9bajuy7Z7VuTDYa_nm` 列出并并行 `gdrive readonly download <ID> --out ../wumian-zips/<name>` 下载全部 8 个 `.zip`，全部解压覆盖到仓库根目录（保留既有 `*.import` / `*.uid`）。
  - 否则提示用户从 `https://drive.google.com/drive/folders/1aS7fDw_AqY_Byj9bajuy7Z7VuTDYa_nm` 下载全部 8 个 `.zip` 解压合并到仓库根目录。
  - 解压后执行一次导入重建缓存：
    ```bash
    "${GODOT_BIN:-godot}" --headless --path . --import --quit
    ```
- 若改动/新增了 `assets/` 内的二进制文件，记得同步更新 Google Drive 素材包并把新生成的 `*.import` 提交到 Git。

## 2. 核心目录与模块
- `project.godot` / `scenes/main.tscn`：主入口，`audio/buses/default_bus_layout="res://default_bus_layout.tres"`（总线：`Master` ← `Music` / `SFX` / `Ambience` / `UI`）。
- `scripts/duel_main.gd`：对局主循环、镜头调度、HUD/暂停/画质与音量设置（持久化至 `user://settings.cfg`）、处决「断线绝杀」、丝笼致死斩首 CG、4 拍「独臂断魂」无文字刀系大招演出、4 拍「断线伏诛」Boss 击倒 CG、宽银幕黑边与 `ult_ink_slash.gdshader` 冲击帧触发。
- `scripts/hero_controller.gd`：90k `Silverblade Wanderer` 主角（`hero-silverblade.glb` + 烘焙库 `hero_mocap_lib.res`，32 键）、19 骨右手握刀与拇指分段 IK、四兵器「一兵一架」姿态层（`PoseComposer`）、受击瘸步（`is_limping`，播放原生 `walk_wounded`，翻滚/滑铲/鬼步解除）、免精力快走、滑铲独立精力与冷却（`26.0` / `0.78 s` 延迟 / `1.15 s` 冷却）、低耗连砍与近战真实刀距判定（配合 `duel_main.gd` 中 Boss 躯干受击半径 `0.72 m`）。
- `scripts/boss_controller.gd`：84k/8K Boss「张将」（`boss-zhang.glb` + 双 `3.136 m` 雁翎苗刀 `weapon-quanzhou-saber.glb`）、11 根 Verlet 木偶提线与悬吊勾牌、蓝光弹反杀招 / 红光不可格挡技、防滑步速度与 60 Hz 下跪循环。
- `scripts/systems/puppet_shatter.gd`：Boss 击倒主弦崩断时，按 52 根骨骼主权重将 `83,975` 面实时无拉伸拆分为 `11` 块刚体木偶部件（共享原材质零额外贴图显存、`CULL_DISABLED`、断口深色木榫球核），连同双苗刀、18 枚木屑/铜销与坠落勾牌散落弹跳，重开复用复原。
- `scripts/sfx_bank.gd`：14 声道 `SFX` 池、`Ambience` 循环风声，以及 `Music` 总线三段式自适应对战 BGM（`bgm_intro.wav` → 等功率无缝衔接 `bgm_phase1.wav` → 二阶段 `bgm_phase2.wav`，支持暂停/配装 `-8.5 dB` 与处决 `-4.5 dB` 闪避、胜负淡出、平方曲线音量调节）。
- `scripts/resources/`、`scripts/systems/`、`scripts/ui/`、`data/`：武器（`silver_blade` / `qingyan_staff` / `iron_jiedao` / `zhang_miaodao`）、道具（4 种消耗品）与技能/绝学（5 个 `.tres`，`stamina_cost = 0.0` 免精力；刀系绝学 `id = &"sword_judgment"`，无演出文字叠层）数据驱动系统及 16 枚透明 PNG 图标 HUD。
- `shaders/`：含 `hero_slash_arc.gdshader`（弯月剑气）、`floor_fracture.gdshader`（哑光无损自愈碎地与处决拖痕）、`ult_ink_slash.gdshader`（全屏木刻水墨斜裂/十字刀痕冲击帧）等。
- `tests/`：常驻无头校验脚本（`test_loadout_resources.gd`、`test_loadout_logic.gd`、`test_loadout_save.gd`、`test_ui_layout.gd`、`audit_bindings.gd`）。

## 3. 工程硬约束
- **Blender 武器导出轴向**：按 `(X 厚度, Y 刀身, Z 刃口)` 建模的武器 GLB 必须设置 `export_yup=False`；替换后删除 `.godot/imported/<name>.glb*` 并运行 `--headless --import --quit`。
- **动画播放防速度平方**：调用 `AnimationPlayer.play(aname, blend, 1.0)` 时 `custom_speed` 固定传 `1.0`，倍速只通过 `_anim.speed_scale` 控制，定位只用 `_anim.seek(t, true)`。
- **骨骼与画质底线**：严禁对 84k Boss 或 90k 主角躯干/四肢施加高权重暴力强拧；禁止降低既有画质预设效果；大招「独臂断魂」演出画面不叠加中文题字。
- **GDScript 类型**：变量与循环变量显式标类型，避免 Godot 4.7 类型推断解析报错。
- **临时文件**：所有临时验证场景/脚本统一命名为 `_qa_*`，验证结束立即删除，绝不提交进 Git。
- **生图默认规则**：对话中生成或编辑图片默认使用 Antigravity 内置 `image-generator` 子代理，除非用户明确指定才调用外部 Gemini API。
- **回复风格**：中文简洁回复，引用本地文件使用 basename 形式的可点击 `file://` 链接；仅报告实测结果。

## 4. 常用命令
```bash
# 重建导入缓存（拉取新资源或修改 .import 后）
"${GODOT_BIN:-godot}" --headless --path . --import --quit

# 启动游戏（macOS）
./play_mac.command

# 运行常驻无头测试（macOS / Linux）
for f in tests/test_*.gd tests/audit_bindings.gd; do
  "${GODOT_BIN:-godot}" --headless --audio-driver Dummy --path . --script "res://$f"
done

# 导出 macOS / Windows 发行包
./export_builds.sh
```
- Godot CLI 运行临时场景时 `res://_qa_xxx.tscn` 前不要加 `--`，`--quit-after` 单位为帧数。
- macOS 沙盒下 `--import` 与 Metal 窗口渲染可能受系统限制，需要时仅对单条 Godot 命令提权；无头 `--audio-driver Dummy` 测试可在沙盒内直接运行。
