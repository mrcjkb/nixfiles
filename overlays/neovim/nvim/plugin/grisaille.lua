local function ensure_session()
  local session = require('grisaille.ui.session')
  local buf = vim.api.nvim_get_current_buf()
  local is_file = vim.bo[buf].buftype == '' and vim.api.nvim_buf_get_name(buf) ~= ''
  if not session.current() and is_file then
    require('grisaille.ui').open()
  end
end

local function navigate(plug)
  return function()
    ensure_session()
    vim.api.nvim_feedkeys(vim.keycode(plug), 'm', false)
  end
end

local function hunk(plug, builtin)
  return function()
    if vim.wo.diff then
      return builtin
    end
    return plug
  end
end

vim.keymap.set('n', ']j', navigate('<Plug>(GrisailleNextFile)'), { desc = '[g]risaille: next file' })

vim.keymap.set('n', '[j', navigate('<Plug>(GrisaillePrevFile)'), {
  desc = '[g]risaille: previous file',
})

local function on_attach()
  local function map(mode, lhs, rhs, opts)
    opts = opts or {}
    opts.buffer = 0
    vim.keymap.set(mode, lhs, rhs, opts)
  end

  map('n', ']g', hunk('<Plug>(GrisailleNextHunk)', ']g'), {
    expr = true,
    desc = '[g]risaille: next hunk',
  })

  map('n', '[g', hunk('<Plug>(GrisaillePrevHunk)', '[g'), {
    expr = true,
    desc = '[g]risaille: previous hunk',
  })

  map('n', '<leader>gr', '<Plug>(GrisailleReset)', { desc = '[g]risaille: [r]eset hunk' })

  map('n', '<leader>gp', ':<C-U>Grisaille preview<CR>', { desc = '[g]risaille: [p]review hunk' })

  map('n', '<leader>glb', ':<C-U>Grisaille blame<CR>', { desc = '[g]risaille: toggle [l]ine [b]lame' })

  map('n', '<leader>gg', ':<C-U>Grisaille toggle<CR>', { desc = '[g]risaille: [gg] split' })

  map('n', '<leader>go', ':<C-U>Grisaille open<CR>', { desc = '[g]risaille: [o]pen' })

  map('n', '<leader>gDD', ':<C-U>Grisaille open ~<CR>', { desc = '[g]risaille: [DD]iff ~' })

  map({ 'o', 'x' }, 'ih', ':<C-U>Grisaille select<CR>', { desc = '[g]risaille: [i]nner [h]unk' })
end

vim.g.grisaille = {
  blame = { enabled = true, ignore_whitespace = true },
  on_attach = on_attach,
}
