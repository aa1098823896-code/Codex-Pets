# Codex Pets · 本地宠物包

这组宠物包可以单独使用。桌面应用的动作菜单、抛接物理、小剧场和演示模式由独立应用提供，图集在宿主中按宿主的规则播放。

| 角色 | 像素艺术 | 立体手办 |
| --- | --- | --- |
| 桃桃云 | `taotaoyun-pixel` | `taotaoyun-toy` |
| 蓝绒结 | `lanrongjie-pixel` | `lanrongjie-toy` |
| 墨衡 | `moheng-pixel` | `moheng-toy` |

## 选择布局

- [经典版](经典版/)在待机行的第 7 格放一帧中性站姿。本项目的 `Tools/install-local` 安装这一套。
- [当前版](当前版/)将这一格留空。两套布局的其余有效帧相同。

按照宿主支持的布局选择 **一套**。两种布局里同一造型的标识相同，请勿把两套混进同一目录。每只宠物的文件夹包含 `pet.json` 和 `spritesheet.webp`，保留这两个文件及原目录名。

对于从本地目录加载宠物的 Codex（编程助手）客户端，把选中的角色文件夹复制到 `~/.codex/pets/`。如果自定义了 `CODEX_HOME`，则使用该目录下的 `pets/`。例如，桃桃云像素版的配置文件应位于 `~/.codex/pets/taotaoyun-pixel/pet.json`。如有同名宠物，请先保留原件。可用动作、选择入口及刷新方式取决于宿主版本。

## English guide

Pick one layout that your Codex client supports. The classic folder (`经典版`) includes a neutral pose in the seventh idle cell. The other layout (`当前版`) leaves it blank. All shared animation frames match. A character and style use the same identifier in both layouts.

For a client that reads local pet folders, place an individual character folder in `~/.codex/pets/` or the `pets/` directory under your custom `CODEX_HOME`. Keep `pet.json` and `spritesheet.webp` together. Preserve any existing folder with the same name. The client controls playback and selection.

[Codex Pets · 项目首页](https://github.com/aa1098823896-code/Codex-Pets)
