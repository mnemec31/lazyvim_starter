-- Review mode for the current branch: <leader>gR points the git tooling at the merge-base with the local develop
-- (kept fresh by pulling it), <leader>gX switches back. While it is on:
--   - the gitsigns gutter, ]h/[h and <leader>ghp show everything the branch changed (plus uncommitted work);
--   - <leader>gq puts all those hunks into the quickfix list;
--   - <leader>gs lists the files the branch changed instead of `git status`;
--   - the Snacks explorer marks the files the branch changed, and ]g/[g in it jump between them.

---@class ReviewState
---@field root string repo root the review applies to
---@field base string merge-base sha with develop
---@field diff_cmd string shell command printing the branch's changed files (see branch_entries)

local review = nil ---@type ReviewState?

---@param args string[]
---@return string? output, string? error
local function git(args)
  local out = vim.trim(vim.fn.system(vim.list_extend({ "git" }, args)))
  if vim.v.shell_error ~= 0 then
    return nil, out
  end
  return out, nil
end

-- Status entries for the Snacks explorer, in the shape of its own `git status` results.
-- Runs inside a libuv callback, where Vim functions are off limits: hence io.popen with a command string
-- built in start_review instead of vim.fn.system.
---@param state ReviewState
---@return {status: string, file: string}[]
local function branch_entries(state)
  local pipe = io.popen(state.diff_cmd)
  if not pipe then
    return {}
  end
  local output = pipe:read("*a")
  pipe:close()
  -- --name-status -z --no-renames prints "<status>\0<path>\0" pairs.
  local fields = vim.split(output, "\0", { plain = true })
  local entries = {}
  for i = 1, #fields - 1, 2 do
    -- Second column of porcelain XY: the explorer shows these like ordinary unstaged changes.
    table.insert(entries, { status = " " .. fields[i], file = state.root .. "/" .. fields[i + 1] })
  end
  return entries
end

local explorer_hooked = false

-- Snacks has no option for the explorer's git base: it always runs `git status`. This wraps its internal
-- _update(cwd, results), which runs whenever the explorer re-reads git status (open, file change, commit),
-- and adds the branch's files to those results. A Snacks update may rename _update: then it reports an error
-- and the rest of review mode keeps working.
local function hook_explorer()
  if explorer_hooked then
    return
  end
  local explorer_git = require("snacks.explorer.git")
  local original_update = explorer_git._update
  if type(original_update) ~= "function" then
    vim.notify("Review mode: snacks.explorer.git._update is gone, explorer marks are off", vim.log.levels.ERROR)
    return
  end
  explorer_git._update = function(cwd, results)
    local state = review
    if state and (cwd == state.root or vim.startswith(cwd, state.root .. "/")) then
      vim.list_extend(results, branch_entries(state))
    end
    return original_update(cwd, results)
  end
  explorer_hooked = true
end

-- Makes open explorers re-read git status, so the marks follow review mode on and off right away.
---@param root string
local function refresh_explorer(root)
  require("snacks.explorer.git").refresh(root)
  for _, picker in ipairs(Snacks.picker.get({ source = "explorer", tab = false })) do
    picker:find()
  end
end

local function start_review()
  local root, root_error = git({ "rev-parse", "--show-toplevel" })
  if not root then
    vim.notify("Review mode: not a git repo: " .. root_error, vim.log.levels.ERROR)
    return
  end
  -- The merge-base, not develop itself: diffing against the moving tip would show develop commits
  -- that landed after branching as reversed changes.
  local base, base_error = git({ "merge-base", "develop", "HEAD" })
  if not base then
    vim.notify("Review mode: git merge-base failed: " .. base_error, vim.log.levels.ERROR)
    return
  end
  review = {
    root = root,
    base = base,
    diff_cmd = "git -C " .. vim.fn.shellescape(root) .. " diff --name-status -z --no-renames " .. base,
  }
  -- global=true: applies to every open buffer and to buffers opened later, until reset_base.
  require("gitsigns").change_base(base, true)
  hook_explorer()
  refresh_explorer(root)
  vim.notify("Review mode: merge-base with develop (" .. base:sub(1, 8) .. ")")
end

local function stop_review()
  if not review then
    return
  end
  local root = review.root
  review = nil
  require("gitsigns").reset_base(true)
  refresh_explorer(root)
  vim.notify("Review mode off")
end

local function git_status()
  if not review then
    require("fzf-lua").git_status()
    return
  end
  -- Runs `git diff --name-only <base>`: tracked files changed since the merge-base, committed or not.
  -- Untracked files do not show up here, unlike in git status.
  require("fzf-lua").git_diff({ ref = review.base, prompt = "Branch vs develop> " })
end

return {
  {
    "lewis6991/gitsigns.nvim",
    keys = {
      { "<leader>gR", start_review, desc = "Review: start (branch vs develop)" },
      -- "all" lists every changed file, not only open buffers, and diffs against the current gitsigns base.
      {
        "<leader>gq",
        function()
          require("gitsigns").setqflist("all")
        end,
        desc = "Review: hunks -> quickfix",
      },
      { "<leader>gX", stop_review, desc = "Review: stop" },
    },
  },
  {
    "ibhagwan/fzf-lua",
    keys = {
      { "<leader>gs", git_status, desc = "Status (branch files in review mode)" },
    },
  },
}
