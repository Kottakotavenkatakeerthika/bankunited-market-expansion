-- Layout of the data dictionary's seven-column tables (Column, Type, Unit, Definition, Source and
-- field, Released, Transformation), and line breaks in every table of the PDF.
--
-- Widths: without them pandoc gives each column 1/7 of the width. Definition and Transformation
-- hold the longest cells (up to about 740 characters), so they get the most room, and Column is
-- wide enough that most names break only at "_". Type is just wide enough for "string(5)", Unit
-- for "degrees" and Released for "reference/" (in data/reference/release_dates.csv). Other tables
-- keep their widths.
--
-- PDF only:
-- * The dictionary tables are set in \footnotesize.
-- * No text in any table may run into the next column. Paths and names may break after "/" or
--   "_", inline code also after "." or "-", and an identifier such as CHAR737URN may break between
--   any two characters, but only when it can't fit its column otherwise.
-- * A table row can't break across pages, and some dictionary rows are taller than a page. A
--   row estimated at more than SPLIT_ABOVE lines continues onto extra table rows: its tallest
--   cells are cut between words into pieces, and the other cells of the extra rows stay empty.
local widths = {0.195, 0.115, 0.095, 0.17, 0.115, 0.125, 0.185}
local header = {"Column", "Type", "Unit", "Definition", "Source and field", "Released", "Transformation"}

-- In a ragged-right table column any other way of breaking a cell costs LaTeX less than this
-- penalty, so a name breaks here only when it would otherwise run into the next column.
local LAST_RESORT = "\\penalty500{}"
local PREFERRED = "\\allowbreak{}"

-- Plain text: a break may follow each "/" or "_"; a last-resort break may follow a "." or "+"
-- inside a name such as alldata.csv or CBP+QCEW, or fall inside an identifier of six or more
-- letters and digits that has a digit or no lowercase letter. Words are left to hyphenation.
local function split_text(text)
  local breaks = {}
  for i = 1, #text do
    local c = text:sub(i, i)
    if c == "/" or c == "_" then
      breaks[i] = PREFERRED
    elseif (c == "." or c == "+") and text:sub(i + 1, i + 1):match("%a") then
      breaks[i] = LAST_RESORT
    end
  end
  for s, run, e in text:gmatch("()(%w+)()") do
    if #run >= 6 and (run:find("%d") or not run:find("%l")) then
      for i = s, e - 2 do
        breaks[i] = breaks[i] or LAST_RESORT
      end
    end
  end
  local out, start = pandoc.Inlines{}, 1
  for i = 1, #text do
    if breaks[i] then
      out:insert(pandoc.Str(text:sub(start, i)))
      out:insert(pandoc.RawInline("latex", breaks[i]))
      start = i + 1
    end
  end
  if start <= #text then
    out:insert(pandoc.Str(text:sub(start)))
  end
  return out
end

-- Inline code, written as LaTeX the way pandoc writes it: a break may follow each "/", "_", "."
-- or "-", and in code of more than six characters a last-resort break may fall between any
-- other two characters.
local escapes = {
  ["\\"] = "\\textbackslash{}", ["{"] = "\\{", ["}"] = "\\}", ["$"] = "\\$", ["&"] = "\\&",
  ["#"] = "\\#", ["%"] = "\\%", ["_"] = "\\_", ["^"] = "\\^{}", ["~"] = "\\textasciitilde{}",
  ["<"] = "\\textless{}", [">"] = "\\textgreater{}", ["|"] = "\\textbar{}",
  ["'"] = "\\textquotesingle{}", ["`"] = "\\textasciigrave{}", [" "] = "\\ ",
}
local function code_latex(text)
  local chars = {}
  for _, code in utf8.codes(text) do
    chars[#chars + 1] = utf8.char(code)
  end
  local out = {}
  for i, c in ipairs(chars) do
    out[#out + 1] = escapes[c] or c
    local nxt = chars[i + 1]
    if c == "/" or c == "_" or c == "." or c == "-" then
      out[#out + 1] = PREFERRED
    elseif #chars > 6 and nxt and c ~= " " and nxt ~= " " then
      out[#out + 1] = LAST_RESORT
    end
  end
  return "\\texttt{" .. table.concat(out) .. "}"
end

local function breakable(inlines)
  local out = pandoc.Inlines{}
  for _, el in ipairs(inlines) do
    if el.t == "Str" then
      out:extend(split_text(el.text))
    elseif el.t == "Code" and #el.classes == 0 then
      out:insert(pandoc.RawInline("latex", code_latex(el.text)))
    else
      out:insert(el)
    end
  end
  return out
end

-- Estimating a cell's height. The table is 315pt wide in the PDF (the 351pt text width less
-- twelve 3pt column gaps), and these are rough character widths of its 9pt type, so the
-- estimate is a little high: LaTeX also hyphenates.
local TABLE_WIDTH = 315
local SPLIT_ABOVE = 32 -- lines; a page holds about 37 under the table's heading
local PIECE_LINES = 14 -- lines in each extra row
local function text_width(s, code)
  if code then
    return (utf8.len(s) or #s) * 4.725
  end
  local w = 0
  for _, cp in utf8.codes(s) do
    local c = utf8.char(cp)
    if c:match("^%l$") then
      w = w + 4.4
    elseif c:match("^%u$") then
      w = w + 6.6
    elseif c:match("^%d$") then
      w = w + 4.6
    else
      w = w + 4.3
    end
  end
  return w
end

-- A cell as words (the inlines between spaces), each with the widths of the parts LaTeX can't
-- break apart; a part ends after a "/" or "_", or in code also after "." or "-".
local function cell_words(inlines)
  local words, word = {}, nil
  for _, el in ipairs(inlines) do
    if el.t == "Space" or el.t == "SoftBreak" or el.t == "LineBreak" then
      word = nil
    else
      if not word then
        word = {elements = {}, parts = {}, open = 0}
        words[#words + 1] = word
      end
      word.elements[#word.elements + 1] = el
      local code = el.t == "Code"
      local text = code and el.text or pandoc.utils.stringify(el)
      local stops = code and "[/_.-]" or "[/_]"
      local start = 1
      for i = 1, #text do
        if text:sub(i, i):match(stops) then
          word.open = word.open + text_width(text:sub(start, i), code)
          word.parts[#word.parts + 1] = word.open
          word.open, start = 0, i + 1
        end
      end
      word.open = word.open + text_width(text:sub(start), code)
    end
  end
  for _, w in ipairs(words) do
    if w.open > 0 then
      w.parts[#w.parts + 1] = w.open
    end
  end
  return words
end

-- Lines after adding a word to a ragged-right column, greedily, as {lines, x}.
local function place(state, word, width)
  local lines, x = state[1], state[2]
  for i, w in ipairs(word.parts) do
    local need = w + ((i == 1 and x > 0) and 3.1 or 0)
    if x + need <= width then
      x = x + need
    else
      if x > 0 then
        lines = lines + 1
      end
      while w > width do
        lines, w = lines + 1, w - width
      end
      x = w
    end
  end
  return {math.max(lines, 1), x}
end

local function cell_lines(words, width)
  local state = {0, 0}
  for _, word in ipairs(words) do
    state = place(state, word, width)
  end
  return state[1]
end

-- Cut a cell's words into pieces: the first of about `first` lines, the rest of PIECE_LINES.
local function cut_words(words, width, first)
  local pieces, current, state = {}, {}, {0, 0}
  local limit = first
  for _, word in ipairs(words) do
    local next_state = place(state, word, width)
    if next_state[1] > limit and #current > 0 then
      pieces[#pieces + 1] = current
      current, limit = {}, PIECE_LINES
      next_state = place({0, 0}, word, width)
    end
    current[#current + 1] = word
    state = next_state
  end
  if #current > 0 then
    pieces[#pieces + 1] = current
  end
  return pieces
end

local function piece_inlines(words)
  local out = pandoc.Inlines{}
  for i, word in ipairs(words) do
    if i > 1 then
      out:insert(pandoc.Space())
    end
    for _, el in ipairs(word.elements) do
      out:insert(el)
    end
  end
  return out
end

local function split_long_rows(tbl)
  local bodies = tbl.bodies
  for b, body in ipairs(bodies) do
    local rows = {}
    for _, row in ipairs(body.body) do
      local cells = row.cells
      local words, lines = {}, {}
      for j, cell in ipairs(cells) do
        local blocks = cell.contents
        if #blocks == 1 and (blocks[1].t == "Plain" or blocks[1].t == "Para") then
          words[j] = cell_words(blocks[1].content)
          lines[j] = cell_lines(words[j], widths[j] * TABLE_WIDTH)
        else
          lines[j] = 0
        end
      end
      -- The first piece is at least as tall as every cell that isn't cut, so that no cut cell
      -- shows a gap before its next piece.
      local tallest_kept = 0
      for j = 1, #cells do
        if lines[j] <= SPLIT_ABOVE then
          tallest_kept = math.max(tallest_kept, lines[j])
        end
      end
      local first = math.max(PIECE_LINES, tallest_kept + 2)
      local pieces, count = {}, 1
      for j = 1, #cells do
        if words[j] and lines[j] > SPLIT_ABOVE then
          pieces[j] = cut_words(words[j], widths[j] * TABLE_WIDTH, first)
          count = math.max(count, #pieces[j])
        end
      end
      if count == 1 then
        rows[#rows + 1] = row
      else
        for k = 1, count do
          local new_cells = {}
          for j, cell in ipairs(cells) do
            local contents = {}
            if pieces[j] then
              if pieces[j][k] then
                contents = {pandoc.Plain(piece_inlines(pieces[j][k]))}
              end
            elseif k == 1 then
              contents = cell.contents
            end
            new_cells[j] = pandoc.Cell(contents, cell.alignment, cell.row_span, cell.col_span, cell.attr)
          end
          rows[#rows + 1] = pandoc.Row(new_cells, row.attr)
        end
      end
    end
    body.body = rows
    bodies[b] = body
  end
  tbl.bodies = bodies
  return tbl
end

-- LaTeX doesn't hyphenate the first word of a paragraph, so a long first word in a narrow cell
-- (such as "Establishments") would run into the next column. A zero-width space before it lets
-- LaTeX hyphenate it like any other word. Body cells only; the headings stay whole.
local function hyphenate_first_words(tbl)
  local bodies = tbl.bodies
  for b, body in ipairs(bodies) do
    local rows = body.body
    for r, row in ipairs(rows) do
      local cells = row.cells
      for c, cell in ipairs(cells) do
        local blocks = cell.contents
        local first = blocks[1]
        if first and (first.t == "Plain" or first.t == "Para") then
          local content = first.content
          content:insert(1, pandoc.RawInline("latex", "\\hspace{0pt}"))
          first.content = content
          blocks[1] = first
          cell.contents = blocks
          cells[c] = cell
        end
      end
      row.cells = cells
      rows[r] = row
    end
    body.body = rows
    bodies[b] = body
  end
  tbl.bodies = bodies
  return tbl
end

local function is_dictionary(tbl)
  if #tbl.colspecs ~= #widths or #tbl.head.rows == 0 then
    return false
  end
  local cells = tbl.head.rows[1].cells
  for i, name in ipairs(header) do
    if cells[i] == nil or pandoc.utils.stringify(cells[i].contents) ~= name then
      return false
    end
  end
  return true
end

function Table(tbl)
  local dictionary = is_dictionary(tbl)
  if dictionary then
    for i, spec in ipairs(tbl.colspecs) do
      tbl.colspecs[i] = {spec[1], widths[i]}
    end
  end
  if not FORMAT:match("latex") then
    return dictionary and tbl or nil
  end
  if dictionary then
    tbl = split_long_rows(tbl)
  end
  tbl = tbl:walk({Inlines = breakable})
  if not dictionary then
    return tbl
  end
  tbl = hyphenate_first_words(tbl)
  return {
    pandoc.RawBlock("latex", "\\begingroup\\footnotesize"),
    tbl,
    pandoc.RawBlock("latex", "\\endgroup"),
  }
end
