--[[
solutions-manual.lua: typesets the book like a solutions manual.

Write each problem the plain way:

    ## 3.6
    Problem statement ...
    Solution:
    Worked solution ...

    ### a.            (optional parts: "a.", "a)" or "a")
    Part statement ...
    Solution:
    Part solution ...

and this filter turns it into:
  * a "Problem 3.6" heading,
  * the statement in a shaded box,
  * a bold run-in "Solution." label,
  * parts labelled (a), (b), ... at the start of their statement box,
  * an end-of-solution mark after each problem.
In the PDF it also puts the current problem in the running header.
--]]

local QED_HTML = '■'   -- same black square as the PDF

local function trim(s) return (s:gsub('^%s+', ''):gsub('%s+$', '')) end

local function is_solution_marker(b)
  if b.t ~= 'Para' and b.t ~= 'Plain' then return false end
  local s = trim(pandoc.utils.stringify(b)):lower()
  return s == 'solution' or s == 'solution:' or s == 'solution.'
end

local function latex(s) return pandoc.RawBlock('latex', s) end

local function label_inlines(label)
  return { pandoc.Span({ pandoc.Strong({ pandoc.Str(label) }) }, pandoc.Attr('', { 'part-label' })), pandoc.Space() }
end

-- Put "(a)" at the start of the statement (run in), or on its own line if the
-- statement opens with something other than text
local function with_label(blocks, label)
  if not label then return blocks end
  local first = blocks[1]
  if first and first.t == 'Para' then
    local inl = pandoc.Inlines(label_inlines(label)); inl:extend(first.content); first.content = inl
    return blocks
  end
  local out = { pandoc.Para(label_inlines(label)) }
  for _, b in ipairs(blocks) do out[#out + 1] = b end
  return out
end

local function statement_box(blocks)
  if FORMAT:match('latex') then
    local out = { latex('\\begin{problembox}') }
    for _, b in ipairs(blocks) do out[#out + 1] = b end
    out[#out + 1] = latex('\\end{problembox}')
    return out
  end
  return { pandoc.Div(blocks, pandoc.Attr('', { 'problem-statement' })) }
end

local function qed_block()
  if FORMAT:match('latex') then
    return latex('\\par\\nobreak\\hfill$\\blacksquare$\\par')
  end
  return pandoc.Div({ pandoc.Plain({ pandoc.Str(QED_HTML) }) }, pandoc.Attr('', { 'qed' }))
end

local function solution_label()
  return pandoc.Span({ pandoc.Strong({ pandoc.Str('Solution.') }) }, pandoc.Attr('', { 'solution-label' }))
end

-- "1.12" -> "Problem 1.12"; "Extra Problem 1" stays as it is
local function problem_title(h)
  local text = trim(pandoc.utils.stringify(h.content)):gsub('%.$', '')
  if text:match('^%d+%.%d+') then
    h.content = pandoc.Inlines('Problem ' .. text)
  end
  h.classes:insert('problem')
  return h, trim(pandoc.utils.stringify(h.content))
end

-- "a.", "a)", "a", "a. E step." -> "(a)", "(a) E step"; nil if it is not a part heading
local function part_label(h)
  local text = trim(pandoc.utils.stringify(h.content))
  local letter, rest = text:match('^%(?([a-z])[%.%)]?%s*(.-)%s*$')
  if letter and (rest == '' or text:match('^%(?[a-z][%.%)]')) then
    rest = rest:gsub('%.$', '')
    return '(' .. letter .. ')' .. (rest ~= '' and (' ' .. rest) or '')
  end
  return nil
end

-- PDF only: every display goes through \fitalign / \fitdisplay (manual-style.tex).
-- A single aligned block becomes align*, which (with \allowdisplaybreaks) can break
-- across pages; any display wider than the page is scaled down to fit.
local function breakable_math(blocks)
  local out = {}
  for _, b in ipairs(blocks) do
    if b.t == 'Para' then
      local run = {}
      local function flush_run()
        while #run > 0 and (run[#run].t == 'Space' or run[#run].t == 'SoftBreak') do table.remove(run) end
        local first = 1
        while first <= #run and (run[first].t == 'Space' or run[first].t == 'SoftBreak') do first = first + 1 end
        if first <= #run then
          local keep = {}
          for i = first, #run do keep[#keep + 1] = run[i] end
          out[#out + 1] = pandoc.Para(keep)
        end
        run = {}
      end
      local changed = false
      for _, il in ipairs(b.content) do
        local is_display = il.t == 'Math' and il.mathtype == 'DisplayMath'
        local body = is_display and il.text:match('^%s*\\begin{aligned}(.*)\\end{aligned}%s*$')
        if body and not body:match('\\begin{aligned}') then
          flush_run()
          out[#out + 1] = latex('\\fitalign{' .. body .. '}')
          changed = true
        elseif is_display then
          flush_run()
          out[#out + 1] = latex('\\fitdisplay{' .. il.text .. '}')
          changed = true
        else
          run[#run + 1] = il
        end
      end
      if changed then flush_run() else out[#out + 1] = b; run = {} end
    else
      out[#out + 1] = b
    end
  end
  return out
end

function Pandoc(doc)
  local out = {}
  local mode = 'none'          -- 'none' | 'statement' | 'solution'
  local buffer = {}
  local in_problem = false
  local pending_label = false
  local part = nil             -- label of the part whose statement is being collected

  local function emit(b) out[#out + 1] = b end

  local function flush_statement(boxed)
    if part and #buffer == 0 then             -- a part with no statement: label alone
      emit(pandoc.Para(label_inlines(part)))
      part = nil
    end
    buffer = with_label(buffer, part)
    part = nil
    if #buffer > 0 then
      if boxed then
        for _, b in ipairs(statement_box(buffer)) do emit(b) end
      else
        for _, b in ipairs(buffer) do emit(b) end
      end
    end
    buffer = {}
  end

  local function close_problem()
    if mode == 'statement' then flush_statement(false) end
    if pending_label then emit(pandoc.Para({ solution_label() })); pending_label = false end
    if in_problem and mode == 'solution' then emit(qed_block()) end
    in_problem = false
    mode = 'none'
  end

  for _, b in ipairs(doc.blocks) do
    if b.t == 'Header' and b.level <= 2 then
      close_problem()
      if b.level == 2 then
        local h, title = problem_title(b)
        emit(h)
        if FORMAT:match('latex') then emit(latex('\\markright{' .. title .. '}')) end
        in_problem = true
        mode = 'statement'
      else
        emit(b)
        if FORMAT:match('latex') and b.level == 1 then
          local t = trim(pandoc.utils.stringify(b.content))
          emit(latex('\\markboth{' .. t .. '}{' .. t .. '}'))
        end
      end
    elseif b.t == 'Header' and b.level == 3 and in_problem and part_label(b) then
      if mode == 'statement' then flush_statement(true) end  -- problem intro
      part = part_label(b)
      mode = 'statement'
    elseif in_problem and is_solution_marker(b) then
      flush_statement(true)
      mode = 'solution'
      pending_label = true
    elseif mode == 'statement' then
      buffer[#buffer + 1] = b
    else
      if pending_label then
        pending_label = false
        if b.t == 'Para' then
          local inl = pandoc.Inlines({ solution_label(), pandoc.Space() })
          inl:extend(b.content)
          b.content = inl
          emit(b)
        else
          emit(pandoc.Para({ solution_label() }))
          emit(b)
        end
      else
        emit(b)
      end
    end
  end
  close_problem()

  if FORMAT:match('latex') then out = breakable_math(out) end
  doc.blocks = out
  return doc
end
