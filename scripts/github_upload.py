#!/usr/bin/env python3
"""把 ios/ 目录上传到 GitHub（不需要本机安装 git）。

令牌需要 classic token 的 repo + workflow 权限（或 fine-grained token 对目标仓库有
Contents 读写、Workflows 读写、Administration 读写权限）。

用法：
    GITHUB_TOKEN=ghp_xxx python scripts/github_upload.py --repo dsh-remote-ios --pages
    python scripts/github_upload.py --repo owner/repo --pages --token ghp_xxx
"""

import argparse
import base64
import json
import os
import sys
import urllib.error
import urllib.request

API = "https://api.github.com"
EXCLUDE_DIRS = {".git", "build", "DerivedData", "xcuserdata", ".swiftpm", "__pycache__", ".tmp"}
EXCLUDE_NAMES = {".DS_Store"}
EXCLUDE_SUFFIXES = (".ipa", ".xcresult", ".dSYM")


class ApiError(Exception):
    def __init__(self, status, payload):
        self.status = status
        self.payload = payload
        message = payload.get("message", "") if isinstance(payload, dict) else str(payload)
        super().__init__(f"HTTP {status}: {message}")


class GitHub:
    def __init__(self, token):
        self.token = token

    def request(self, method, path, payload=None):
        url = path if path.startswith("http") else API + path
        data = None if payload is None else json.dumps(payload).encode("utf-8")
        headers = {
            "Authorization": f"Bearer {self.token}",
            "Accept": "application/vnd.github+json",
            "X-GitHub-Api-Version": "2022-11-28",
            "User-Agent": "dsh-remote-ios-upload",
        }
        if data is not None:
            headers["Content-Type"] = "application/json"
        req = urllib.request.Request(url, data=data, method=method, headers=headers)
        try:
            with urllib.request.urlopen(req, timeout=60) as resp:
                raw = resp.read()
                return resp.status, (json.loads(raw) if raw else {})
        except urllib.error.HTTPError as e:
            raw = e.read().decode("utf-8", "replace")
            try:
                parsed = json.loads(raw)
            except Exception:
                parsed = {"message": raw}
            raise ApiError(e.code, parsed) from None


def collect_files(root):
    files = []
    for dirpath, dirnames, filenames in os.walk(root):
        dirnames[:] = sorted(d for d in dirnames if d not in EXCLUDE_DIRS)
        for name in sorted(filenames):
            if name in EXCLUDE_NAMES or name.endswith(EXCLUDE_SUFFIXES):
                continue
            full = os.path.join(dirpath, name)
            rel = os.path.relpath(full, root).replace(os.sep, "/")
            files.append((rel, full))
    return files


def ensure_pages(gh, owner, repo, branch):
    try:
        gh.request("GET", f"/repos/{owner}/{repo}/pages")
        gh.request("PUT", f"/repos/{owner}/{repo}/pages", {"build_type": "workflow"})
        print("GitHub Pages：已设置为 GitHub Actions 构建")
    except ApiError as e:
        if e.status != 404:
            print(f"读取 Pages 配置失败：{e}")
            return False
        try:
            gh.request("POST", f"/repos/{owner}/{repo}/pages", {"build_type": "workflow"})
            print("GitHub Pages：已创建（GitHub Actions 构建）")
        except ApiError as e2:
            try:
                gh.request(
                    "POST",
                    f"/repos/{owner}/{repo}/pages",
                    {"source": {"branch": branch, "path": "/docs"}},
                )
                print("GitHub Pages：已创建（从分支 /docs 目录构建）")
            except ApiError as e3:
                print(f"启用 Pages 失败：{e3.payload}")
                print("请到仓库 Settings → Pages → Source 手动选 GitHub Actions，然后运行 Pages workflow。")
                return False
    try:
        gh.request(
            "POST",
            f"/repos/{owner}/{repo}/actions/workflows/deploy-pages.yml/dispatches",
            {"ref": branch},
        )
        print("已触发 Pages 部署 workflow")
    except ApiError as e:
        print(f"触发 Pages workflow 失败（可稍后在 Actions 页手动运行 Pages）：{e}")
    return True


def main():
    parser = argparse.ArgumentParser(description="把 ios/ 目录上传到 GitHub（无需本地 git）")
    parser.add_argument("--repo", required=True, help="仓库名，或 owner/仓库名")
    parser.add_argument("--owner", default="", help="仓库所有者（默认是当前令牌账号）")
    parser.add_argument(
        "--dir",
        default=os.path.dirname(os.path.dirname(os.path.abspath(__file__))),
        help="要上传的目录，默认 ios/",
    )
    parser.add_argument("--token", default="", help="GitHub classic token，也可用环境变量 GITHUB_TOKEN")
    parser.add_argument("--pages", action="store_true", help="启用 GitHub Pages 并触发文档部署")
    args = parser.parse_args()

    token = args.token or os.environ.get("GITHUB_TOKEN", "")
    if not token:
        print("缺少 GitHub 令牌：请用 --token 或环境变量 GITHUB_TOKEN 提供（需要 repo + workflow 权限）。")
        return 2
    root = os.path.abspath(args.dir)
    if not os.path.isdir(root):
        print(f"目录不存在：{root}")
        return 2

    gh = GitHub(token)
    _, user = gh.request("GET", "/user")
    login = user["login"]
    if "/" in args.repo:
        owner, repo = args.repo.split("/", 1)
    else:
        owner, repo = args.owner or login, args.repo

    try:
        _, info = gh.request("GET", f"/repos/{owner}/{repo}")
        print(f"仓库已存在：{owner}/{repo}")
    except ApiError as e:
        if e.status != 404:
            raise
        body = {
            "name": repo,
            "private": False,
            "description": "DSH Remote：在手机上查看并指挥电脑上的 DeepSeek Harness",
            "has_issues": False,
            "has_wiki": False,
            "has_projects": False,
            "auto_init": False,
        }
        endpoint = "/user/repos" if owner == login else f"/orgs/{owner}/repos"
        _, info = gh.request("POST", endpoint, body)
        print(f"已创建仓库：{owner}/{repo}")

    branch = info.get("default_branch") or "main"
    files = collect_files(root)
    print(f"准备上传 {len(files)} 个文件（分支 {branch}）")

    entries = []
    for rel, full in files:
        with open(full, "rb") as f:
            data = f.read()
        _, blob = gh.request(
            "POST",
            f"/repos/{owner}/{repo}/git/blobs",
            {"content": base64.b64encode(data).decode("ascii"), "encoding": "base64"},
        )
        entries.append({"path": rel, "mode": "100644", "type": "blob", "sha": blob["sha"]})
    print("blob 上传完成")

    head_sha = None
    base_tree = None
    try:
        _, ref = gh.request("GET", f"/repos/{owner}/{repo}/git/ref/heads/{branch}")
        head_sha = ref["object"]["sha"]
        _, commit = gh.request("GET", f"/repos/{owner}/{repo}/git/commits/{head_sha}")
        base_tree = commit["tree"]["sha"]
    except ApiError as e:
        if e.status not in (404, 409):
            raise

    tree_body = {"tree": entries}
    if base_tree:
        tree_body["base_tree"] = base_tree
    _, tree = gh.request("POST", f"/repos/{owner}/{repo}/git/trees", tree_body)

    commit_body = {"message": "Upload DSH Remote iOS app", "tree": tree["sha"]}
    if head_sha:
        commit_body["parents"] = [head_sha]
    _, commit = gh.request("POST", f"/repos/{owner}/{repo}/git/commits", commit_body)

    if head_sha:
        gh.request("PATCH", f"/repos/{owner}/{repo}/git/refs/heads/{branch}", {"sha": commit["sha"]})
    else:
        gh.request(
            "POST",
            f"/repos/{owner}/{repo}/git/refs",
            {"ref": f"refs/heads/{branch}", "sha": commit["sha"]},
        )
    print(f"已推送到 {branch}：{commit['sha'][:7]}（{len(entries)} 个文件）")

    pages_ok = ensure_pages(gh, owner, repo, branch) if args.pages else False

    print()
    print(f"仓库：https://github.com/{owner}/{repo}")
    print(f"Actions：https://github.com/{owner}/{repo}/actions")
    if args.pages and pages_ok:
        base_url = f"https://{owner}.github.io/{repo}/"
        print(f"支持页：{base_url}support.html")
        print(f"隐私政策：{base_url}privacy.html")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except ApiError as e:
        print(f"GitHub API 出错：{e}")
        if e.status == 403 and "workflow" in str(e.payload).lower():
            print("提示：令牌需要勾选 workflow 权限（以及 repo 权限）。")
        sys.exit(1)
