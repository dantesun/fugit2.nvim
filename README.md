![Fugit2 logo](logo.png)

# Neovim git GUI powered by libgit2

![Neovim](https://camo.githubusercontent.com/eead1ee1a978cd0b8a41e94d79973e5f84a337858ce89db1b2c2084140c35a0b/68747470733a2f2f696d672e736869656c64732e696f2f62616467652f4e656f56696d2d2532333537413134332e7376673f267374796c653d666f722d7468652d6261646765266c6f676f3d6e656f76696d266c6f676f436f6c6f723d7768697465)
![Lua](https://img.shields.io/badge/Made%20with%20Lua-blueviolet.svg?style=for-the-badge&logo=lua)
![GitHub Workflow Status](https://img.shields.io/github/actions/workflow/status/ellisonleao/nvim-plugin-template/lint-test.yml?branch=main&style=for-the-badge)

Git plugin for Neovim (based on libgit2).

This repository is a fork of [SuperBo/fugit2.nvim](https://github.com/SuperBo/fugit2.nvim) with
additional integrations and workflow features (`external_codediff`, branch rename/delete, safer
remote-tracking checkout, worktree management, and libgit2 >= 1.7 auto-detection).


![Fugit2 Main View](https://raw.githubusercontent.com/SuperBo/fugit2.nvim/assets/assets/main_view.png)
![Fugit2 Graph View](https://raw.githubusercontent.com/SuperBo/fugit2.nvim/assets/assets/graph_view.png)

## ✨ Features

- ✔ Floating git source window.
- ✔ Magit style menu.
- ✔ Patch View.
- ✔ Stage/Unstage hunkes in patch view.
- ✔ Nice git graph.
- ✔ Native branch picker.
- ✔ Diff view.
- ✔ Git blame.
- ✔ Interactive in-memory rebase.
- ✔ Stash management.
- ☐ TODO: Allow remap default key binding.
- ☐ TODO: Proper help menu.

## 📦 Installation

Please install **libgit2 >= 1.7** before installing the plugin. This fork automatically probes
`libgit2_path` (if configured), common library names (`libgit2.so`, `libgit2.so.1`,
`libgit2.dylib`, `libgit2.dll`), and standard library directories (`/usr/local/lib`, `/usr/lib`,
`/usr/lib64`, `/lib`, `/lib64`, multiarch dirs, Homebrew/MacPorts prefixes). Run
`:checkhealth fugit2` to see the detected library, version, and installation guidance.

Ubuntu/Debian: `sudo apt install libgit2-dev` (or `libgit2-1.7`); Fedora: `sudo dnf install libgit2-devel`;
Arch: `sudo pacman -S libgit2`; macOS: `brew install libgit2`.

[Install GPGme](https://github.com/SuperBo/fugit2.nvim/wiki/GPG-Singing-and-SSH-Signing) if you use gpg key for commit signing.

Third party libraries:
  - Required: [libgit2](https://libgit2.org)
  - Optional (if use gpg signing): [GPGme](https://gnupg.org/software/gpgme/index.html)

### Neovim

[![LuaRocks](https://img.shields.io/luarocks/v/superbo/fugit2.nvim?logo=lua&color=purple)](https://luarocks.org/modules/SuperBo/fugit2.nvim)

#### Rocks.nvim

```
:Rocks install fugit2.nvim
```

The setup function must be called before using this plugin, see [Installation Guide](https://github.com/SuperBo/fugit2.nvim/wiki/%F0%9F%93%A6-Installation#rocksnvim).

#### Lazy

If you are using lazy, you can use this config


```lua
{
  'dantesun/fugit2.nvim',
  build = false,
  opts = {
    width = 100,
  },
  dependencies = {
    'MunifTanjim/nui.nvim',
    'nvim-tree/nvim-web-devicons',
    'nvim-lua/plenary.nvim',
    {
      'chrisgrieser/nvim-tinygit', -- optional: for Github PR view
      dependencies = { 'stevearc/dressing.nvim' }
    },
  },
  cmd = { 'Fugit2', 'Fugit2Diff', 'Fugit2Graph', 'Fugit2Rebase' },
  keys = {
    { '<leader>F', mode = 'n', '<cmd>Fugit2<cr>' }
  }
},
```

In case you want to use more stable [diffview.nvim](https://github.com/sindrets/diffview.nvim) for diff split view.

<details>

```lua
{
  'dantesun/fugit2.nvim',
  opts = {
    width = 70,
    external_diffview = true, -- tell fugit2 to use diffview.nvim instead of builtin implementation.
    -- external_codediff = true, -- use codediff.nvim (:CodeDiff) instead of the built-in diff view.
    -- layout = "tab", -- open status/graph as normal splits in a dedicated tabpage (default "float")
  },
  dependencies = {
    'MunifTanjim/nui.nvim',
    'nvim-tree/nvim-web-devicons',
    'nvim-lua/plenary.nvim',
    {
      'chrisgrieser/nvim-tinygit', -- optional: for Github PR view
      dependencies = { 'stevearc/dressing.nvim' }
    },
  },
  cmd = {
    'Fugit2', 'Fugit2Blame', 'Fugit2Diff', 'Fugit2Graph', 'Fugit2Rebase',
    'Gwrite',
  },
  keys = {
    { '<leader>F', mode = 'n', '<cmd>Fugit2<cr>' }
  }
},
{
  'sindrets/diffview.nvim',
  dependencies = { 'nvim-tree/nvim-web-devicons' },
  -- lazy, only load diffview by these commands
  cmd = {
    'DiffviewFileHistory', 'DiffviewOpen', 'DiffviewToggleFiles', 'DiffviewFocusFiles', 'DiffviewRefresh'
  }
}
```

</details>

#### pckr.nvim

TODO: add later

#### Default options/setup dictionary

```lua
---@class Fugit2Config
---@field width integer|string Main popup width
---@field max_width integer|string Main popup popup width when expand patch view
---@field min_width integer File view width when expand patch view
---@field content_width File view content width
---@field height integer|string Main popup height
---@field show_patch boolean show patch for active file when open fugit2 main window
---@field libgit2_path string? path to libgit2 lib; if omitted, auto-detected (requires >= 1.7)
---@field gpgme_path string? path to gpgme lib, default: "gpgme"
---@field external_diffview boolean whether to use external diffview.nvim or Fugit2 implementation
---@field external_codediff boolean whether to use codediff.nvim (:CodeDiff); falls back to built-in diff if missing
---@field layout "float"|"tab" main panel layout: floating popups or a dedicated tabpage with normal splits
---@field file_tree_maps { menu: { [string]: string }, direct: { [string]: string }? } file tree keymaps
---@field blame_priority integer priority of blame virtual text
---@field blame_info_width integer width of blame hunk detail popup
---@field blame_info_height integer height of blame hunk detail popup
---@field command_timeout integer timeout in milisecond of command like git pull / git push
---@field colorscheme string? custom color scheme override
local opts = {
  width = 100,
  min_width = 50,
  content_width = 60,
  max_width = "80%",
  height = "60%",
  external_diffview = false,
  external_codediff = false,
  layout = "float",
  blame_priority = 1,
  blame_info_height = 10,
  blame_info_width = 60,
  show_patch = false,
  command_timeout = 15000,
}
```

## Tested colorschemes

- [Catppuccin](https://github.com/catppuccin/nvim)
- [Nightfox](https://github.com/EdenEast/nightfox.nvim)
- [Tokyo Night](https://github.com/folke/tokyonight.nvim)
- [Kanagawa](https://github.com/rebelot/kanagawa.nvim)
- [Cyberdream](https://github.com/scottmckendry/cyberdream.nvim): please set `colorscheme = "cyberdream"` in plugin options.

## Usage and Keymap

Please refer to [Usage Guide](https://github.com/SuperBo/fugit2.nvim/wiki/%E2%8C%A8%EF%B8%8F-Usage-and-Keymap).

### Fork additions

#### libgit2 detection and health

- Requires libgit2 **>= 1.7**. If `libgit2_path` is set, it is tried first; otherwise common library
  names and standard library directories are scanned and the first loadable library with version
  >= 1.7 is used.
- `:checkhealth fugit2` reports the detected libgit2 path/version, git CLI availability, and
  whether `external_codediff` has `:CodeDiff` available. If a library is too old or cannot be
  loaded, the error includes the attempted paths and installation hints.

#### Tab layout (`layout`)

Set `layout = "tab"` to render the status and commit graph main panels as ordinary splits inside a
new tabpage instead of floating popups. Menus, prompts, branch pickers, and confirmation dialogs
remain temporary floats. Closing or unmounting the view restores the tab and window that were
active before opening it; `layout = "float"` keeps the upstream behavior.

#### codediff.nvim integration (`external_codediff`)

Set `external_codediff = true` to route diff actions to codediff.nvim instead of Fugit2's built-in
diff view. If `:CodeDiff` is not defined (codediff.nvim is lazy-loaded or absent), Fugit2 warns and
falls back to its built-in diff view.

- Status file tree `d` → `d`: runs `:CodeDiff --repo <repo-root> -- <selected-repo-relative-path>`
  so the diff opens in the selected file's repository even after changing the working directory.
- `:Fugit2Diff [path]`: with no argument runs `:CodeDiff --repo <repo-root>`; with a path runs
  `:CodeDiff --repo <repo-root> -- <path>`.
- Commit graph `d`: closes the graph and opens the selected commit with codediff, comparing it
  against its first parent. Root commits are compared against the empty tree; merge commits use
  their first parent. If codediff / `:CodeDiff` is unavailable, Fugit2 warns and stays usable.
- `external_diffview` remains supported and takes precedence when Diffview is available.

#### Branch menu additions

Status file tree `b` opens the Branching menu. In addition to upstream checkout/create entries:

| Key | Action |
|-----|--------|
| `m` | Rename a local branch (picker, then prompt for the new name; current branch allowed) |
| `d` | Delete a local branch (picker; current branch is refused; confirmation first; unmerged branches require a second force confirmation) |

Checking out a remote branch (`b` or `l` picker) now checks out the local branch with the same
name if it exists; otherwise it creates the local branch from the remote ref, sets its upstream,
and switches to it instead of detaching HEAD.

#### Worktree management

The status file tree key `W` opens the Worktrees menu (configurable with
`file_tree_maps.menu.worktree`):

| Key | Action |
|-----|--------|
| `l` | List worktrees (path, branch/detached HEAD, short HEAD, clean/dirty/missing status, `[main]`) |
| `c` | Create worktree: prompts for a path (relative to repo root, `~`, or absolute) and a branch (new from current HEAD, or an existing unused branch; errors if the path exists or the branch is already checked out) |
| `d` | Delete a linked worktree: picker, refuses the main worktree, confirmation, then a second confirmation + force removal when the worktree is dirty |
| `o` | Open worktree: picker; closes Fugit2 and opens a new tab with that tab's cwd (`:tcd`) set to the worktree, leaving the original tab unchanged |

Worktree operations and branch rename/delete use the `git` CLI under the hood; codediff
integration, remote-tracking checkout, and libgit2 detection live in the plugin.

### Interactive rebase

Open the rebase view from the status window (`Fugit2`) by pressing `r`, or directly with:

```
:Fugit2Rebase                  " rebase current branch onto its upstream
:Fugit2Rebase . origin/main    " rebase current branch onto origin/main
```

**Status window — Rebasing menu (`r`)**

| Key | Action |
|-----|--------|
| `i` | Rebase current branch onto upstream interactively |
| `e` | Rebase onto another branch (branch picker) |

**Rebase view keybindings**

| Key | Action |
|-----|--------|
| `p` | Pick |
| `r` / `w` | Reword commit message |
| `s` | Squash into parent |
| `f` | Fixup into parent (discard message) |
| `d` / `x` | Drop |
| `b` | Break (drop all following commits) |
| `gj` / `Ctrl-j` | Move commit down |
| `gk` / `Ctrl-k` | Move commit up |
| `<Enter>` | Execute rebase |
| `q` / `<Esc>` | Abort / close |

> **Note:** `g` refreshes the status window (previously `r`).

### Stash management

Open the stash menu from the status window (`Fugit2`) by pressing `z`.

**Status window — Stash menu (`z`)**

| Key | Action |
|-----|--------|
| `z` | Save current changes to a new stash (prompts for optional message) |
| `p` | Pop top stash (apply + remove) |
| `a` | Apply top stash (keep stash) |
| `d` | Drop top stash (with confirmation) |
| `l` | Open browsable stash list |

**Stash menu arguments (toggles)**

| Key | Argument |
|-----|----------|
| `-u` | Include untracked files |
| `-k` | Keep index (staged changes stay staged) |

**Stash list keybindings**

| Key | Action |
|-----|--------|
| `a` | Apply stash at cursor |
| `p` | Pop stash at cursor |
| `d` | Drop stash at cursor (with confirmation) |
| `q`/`<Esc>` | Close stash list |

## Issues

Upstream issues:

- Performance with large repo https://github.com/libgit2/libgit2/issues/4230.

## Credits

Very special thanks to these plugins and their authors.

- [nvim-tiny](https://github.com/chrisgrieser/nvim-tinygit) for Github integration.
- [diffview.nvim](https://github.com/sindrets/diffview.nvim) for Diffview integration.
- [nui.nvim](https://github.com/MunifTanjim/nui.nvim) for his great Nvim UI library.
- [plenary.nvim](https://github.com/nvim-lua/plenary.nvim) for utilities and testing framework.
- [libgit2](https://libgit2.org/) for lightweight and performance git library.
- [lazygit](https://github.com/jesseduffield/lazygit) for Git pane inspirations.
- [fugitive.vim](https://github.com/tpope/vim-fugitive) for a great vim git client.
- [magit](https://magit.vc/) for a great Git client.
- [neogit](https://github.com/NeogitOrg/neogit) for great Neovim git client.
- [vim-flog](https://github.com/rbong/vim-flog) for beautiful git graph.
- [blame.nvim](https://github.com/FabijanZulj/blame.nvim) for git blame inspiration.
