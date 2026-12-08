# 发布 Release / 启用 CI 的操作手册

本仓库（`wangma/QtScrcpy`，public fork）的 **Release `v4.2.1-camera-dev.1` 已于 2026-12-08 发布**，Actions 也已启用；本手册保留为「换机 / token 过期 / 再发一版」时的操作流程，只需按需重做对应步骤。

> 2026-12-08 实测记录：细粒度 PAT 只给 `Contents: R/W` 时，Release 可正常创建；但 `GET /actions/workflows` 会返回空列表（`total_count: 0`，不报错）、`POST .../dispatches` 返回 `403 Resource not accessible by personal access token`。需要补 `Actions: Read and write`。

## 一、准备一个长期可用的 token

### 方案 A：经典 PAT（最简单，个人电脑推荐）

1. 打开 <https://github.com/settings/tokens/new>；
2. **Note**：`QtScrcpy release (orangepi)`；
3. **Expiration**：个人机器可长期使用，可选 `No expiration`；想稳妥选 `90 days`（到期重新生成即可）；
4. **Scopes**：只勾 **`repo`** 就够（`repo` 对自有仓库包含 Releases 与仓库设置的管理权限）；
5. 点 **Generate token**，复制 `ghp_...`（只显示一次）。

> 不需要 `workflow` scope：workflow 文件是通过 git 推送的，不走 API。

### 方案 B：细粒度 PAT（权限最小化）

1. 打开 <https://github.com/settings/personal-access-tokens/new>；
2. **Repository access** → *Only select repositories* → 只选 `wangma/QtScrcpy`；
3. **Repository permissions**：
   - **Contents**：`Read and write` —— 创建 Release 需要（官方文档：`POST /repos/{owner}/{repo}/releases` 要求 Contents(write)）；
   - **Administration**：`Read and write` —— 启用/修改 Actions 开关需要（官方文档：`PUT /repos/{owner}/{repo}/actions/permissions` 要求 Administration(write)）；
   - **Actions**：`Read and write` —— 列出 workflow 与手动触发（`POST /actions/workflows/{id}/dispatches`）需要。**缺这项时列表返回空 `total_count: 0`（不报错），触发返回 403**；
4. 生成后复制 `github_pat_...`。

## 二、把 token 存到本机（不进 shell 历史、不进聊天记录）

```bash
mkdir -p ~/.config/qtcsrcpy && chmod 700 ~/.config/qtcsrcpy
nano ~/.config/qtcsrcpy/gh_token      # 粘贴 token 后保存（Ctrl+O, Enter, Ctrl+X）
chmod 600 ~/.config/qtcsrcpy/gh_token
```

说明：

- 目录 `~/.config/qtcsrcpy/` 在仓库之外，不会被 git 提交；
- 用编辑器粘贴而不是 `export GH_TOKEN=...`，可以避免 token 留在 `~/.bash_history`；
- 脚本读取顺序：`$GH_TOKEN` → `$GH_TOKEN_FILE` → `~/.config/qtcsrcpy/gh_token` → `~/.gh_token`，并且**不会打印 token**；
- 若文件权限不是 600/400，脚本会告警提醒。

## 三、发布 Release

```bash
cd /home/orangepi/GithubProject/QtScrcpy
bash scripts/release/create-github-release.sh            # 默认标签 v4.2.1-camera-dev.1
```

成功时输出 `发布成功: https://github.com/wangma/QtScrcpy/releases/tag/v4.2.1-camera-dev.1`。
发布正文来自 `docs/release-notes/<标签>.md`；重复发布会返回 `already_exists`。

不想用脚本时：仓库页 → **Releases** → **Draft a new release** → Choose tag `v4.2.1-camera-dev.1` → 标题与正文粘贴该 md → **Publish release**。

## 四、启用 Actions 并跑一次 CI

```bash
bash scripts/release/enable-actions.sh              # 只启用
bash scripts/release/enable-actions.sh --dispatch   # 启用并在 camera-dev 上触发一次 ubuntu.yml
```

> 目前 `camera-dev` 分支上的 `ubuntu.yml` 已加 `workflow_dispatch`，所以 `--dispatch` 可以直接触发；`WORKFLOW_FILE` 可用环境变量覆盖，`REF` 默认 `camera-dev`。
>
> **`--dispatch` 要求 token 带 `Actions: Read and write`**（经典 PAT：`repo` + `workflow`）。只给 `Contents` 时 Release 能发、CI 触发不了（403）。细粒度 PAT 是可以直接**编辑权限**的，改完 token 字符串不变，`~/.config/qtcsrcpy/gh_token` 不用动。

等价的网页操作：仓库页 → **Actions** → 顶部横幅 *I understand my workflows, go ahead and enable them* → 左侧选 **Ubuntu** → **Run workflow** → 选分支 `camera-dev` → **Run**。

首次运行约 20~40 分钟（Qt 5.15 安装 + 容器内编译 + 打 AppImage）。产物在 run 页面的 **Artifacts** 里：`QtScrcpy-ubuntu-x64-<ref>-AppImage`。

## 五、安全与回收

- token 只存放在本机 `~/.config/qtcsrcpy/gh_token`（600），仓库与聊天记录里都没有；
- 怀疑泄露时：<https://github.com/settings/tokens> 点 **Delete**（或细粒度页面 **Revoke**），生成新的替换该文件即可，无需改任何脚本；
- 本机 `git push` 走的是 SSH key，与 token 无关，撤销 token 不影响代码推送。

## 六、常见问题

| 现象 | 原因 / 处理 |
|---|---|
| `发布失败: Bad credentials` | token 错误、已过期或被撤销 → 重新生成并覆盖 `~/.config/qtcsrcpy/gh_token` |
| `发布失败: Not Found` | token 没有该仓库权限（细粒度未勾选此仓库，或经典 PAT 未勾 `repo`） |
| `发布失败: already_exists` | 该标签已有 Release，到网页 Releases 页面编辑即可 |
| `Resource not accessible by personal access token`（enable-actions） | 细粒度 PAT 缺 `Administration: write`（改开关）或缺 `Actions: write`（触发 workflow）；用了非所有者账号的 token 也会如此 |
| `workflows 数量: 0` 但分支上确有 `.github/workflows` | 多半是 token 缺 `Actions: Read`：GitHub 对这种读取返回**空列表**而非报错。补 `Actions: Read and write` 后重跑（细粒度 PAT 改权限**不需要**换 token 字符串） |
| CI 里 `checkout` 报 submodule 无权限 | 已修复：workflow 不再依赖 `secrets.BOT_SSH_KEY`，子模块为公开仓库 |
