#!/usr/bin/env bash
#
# 把汉化提交跟到官方最新发布版上。
#
# 用法:
#   tools/sync-upstream.sh              # 跟到官方最新 tag
#   tools/sync-upstream.sh v1.4.0       # 跟到指定 tag
#   tools/sync-upstream.sh --list       # 只列出官方 tag，不改动任何东西
#
# 汉化刻意做成低冲突结构：
#   - Config.zig 与上游一字不差，中文在 src/config/docs_zh_CN.zig，helpgen 查表
#   - macOS 界面文案在 Localizable.xcstrings 与 zh-Hans.lproj（纯新增文件）
# 因此 rebase 通常只会在少数 Swift 文件、po 文件和 Info.plist 上撞冲突。
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

UPSTREAM_URL="https://github.com/ghostty-org/ghostty.git"

if ! git remote get-url upstream >/dev/null 2>&1; then
  echo "==> 添加 upstream: $UPSTREAM_URL"
  git remote add upstream "$UPSTREAM_URL"
fi

echo "==> 拉取上游"
git fetch upstream --tags --prune

if [ "${1:-}" = "--list" ]; then
  echo
  echo "官方最近的 tag："
  git tag --sort=-creatordate | head -10
  exit 0
fi

TAG="${1:-}"
if [ -z "$TAG" ]; then
  # 只取形如 v1.2.3 的正式发布 tag，跳过 rc / beta 之类
  TAG="$(git tag --sort=-creatordate | grep -E '^v?[0-9]+\.[0-9]+\.[0-9]+$' | head -1)"
fi
[ -n "$TAG" ] || { echo "找不到可用的发布 tag，请用 --list 查看后手动指定" >&2; exit 1; }

BRANCH="$(git rev-parse --abbrev-ref HEAD)"
echo "==> 当前分支 ${BRANCH}，目标 ${TAG}"

# 当前分支可能基于上游 main，位置比最新发布 tag 更靠前。这种情况下 rebase 过去
# 等于把代码回退掉，必须拦住。
if git merge-base --is-ancestor "$TAG" HEAD 2>/dev/null; then
  AHEAD="$(git rev-list --count "$TAG..HEAD")"
  cat >&2 <<EOF

当前分支已经包含 ${TAG}，并领先 ${AHEAD} 个提交，无需同步。
继续 rebase 会把这些提交丢掉。

如果确实想退回到该发布 tag，明确执行：
  git reset --hard $TAG   然后重新应用汉化提交
否则等官方发布更新的 tag 再跑本脚本。
EOF
  exit 1
fi

if [ -n "$(git status --porcelain)" ]; then
  echo "工作区不干净，请先提交或 stash 后再同步" >&2
  git status --short >&2
  exit 1
fi

BACKUP="backup/${BRANCH}-$(git rev-parse --short HEAD)"
git branch -f "$BACKUP"
echo "==> 已留下回退点：${BACKUP}（出问题就 git reset --hard ${BACKUP}）"

echo "==> rebase 到 $TAG"
if ! git rebase "$TAG"; then
  cat >&2 <<'EOF'

rebase 有冲突，按下面的顺序处理：

  po/*.po                冲突通常是行号注释。解完后跑
                         msgfmt --check --statistics -o /dev/null po/zh_CN.po
  macos/**/*.swift       上游改了被 String(localized:) 包过的那几行，
                         保留上游逻辑、把字符串重新包回 String(localized:)
  macos/Ghostty-Info.plist
                         只保留自己的 SUPublicEDKey，其余跟上游
  UpdateDelegate.swift   只保留自己的 feedURLString，其余跟上游

解完执行 git rebase --continue；想放弃则 git rebase --abort。
EOF
  exit 1
fi

echo
echo "==> rebase 完成，检查汉化覆盖率"
python3 tools/check-config-translation.py || true

echo
echo "==> 检查 gettext 完整度"
for f in po/zh_CN.po po/zh_TW.po; do
  printf '%-16s ' "$f"
  msgfmt --statistics -o /dev/null "$f" 2>&1 || true
done

cat <<EOF

后续：
  1. 如果上面报了漏翻，补 src/config/docs_zh_CN.zig
  2. 上游若新增了界面文案，重新同步 String Catalog：
     xcrun xcstringstool sync macos/Sources/Localizable.xcstrings \\
       --stringsdata macos/build/Ghostty.build/Release*/Ghostty.build/Objects-normal/arm64/*.stringsdata
  3. 构建并发布：tools/release-zh.sh
EOF
