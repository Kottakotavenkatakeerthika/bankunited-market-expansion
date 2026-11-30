-- Column widths for the data dictionary's seven-column tables (Column, Type, Unit, Definition,
-- Source and field, Released, Transformation). Without this, pandoc gives each column 1/7 of the
-- width, so in the PDF long rows run past the bottom of the page. Other tables are left alone.
-- Definition and Transformation hold the longest cells (up to about 740 characters), so they get
-- the most room; a PDF table row can't break across pages, so a narrow column with a long cell
-- runs off the bottom of the page. In the PDF the tables are also set in \footnotesize, and
-- plain-text paths and names such as data/reference/release_dates.csv may break after "/" or
-- "_", so they stay inside their column.
local widths = {0.16, 0.09, 0.09, 0.20, 0.12, 0.12, 0.22}
local header = {"Column", "Type", "Unit", "Definition", "Source and field", "Released", "Transformation"}

-- PDF only: allow a line break after each "/" or "_" in plain text. Inline code is left alone.
local function breakable(inlines)
  local out = pandoc.Inlines{}
  for _, el in ipairs(inlines) do
    if el.t == "Str" and el.text:find("[/_]") then
      local start = 1
      for i = 1, #el.text do
        local c = el.text:sub(i, i)
        if c == "/" or c == "_" then
          out:insert(pandoc.Str(el.text:sub(start, i)))
          out:insert(pandoc.RawInline("latex", "\\allowbreak{}"))
          start = i + 1
        end
      end
      if start <= #el.text then
        out:insert(pandoc.Str(el.text:sub(start)))
      end
    else
      out:insert(el)
    end
  end
  return out
end

function Table(tbl)
  if #tbl.colspecs ~= #widths or #tbl.head.rows == 0 then
    return nil
  end
  local cells = tbl.head.rows[1].cells
  for i, name in ipairs(header) do
    if cells[i] == nil or pandoc.utils.stringify(cells[i].contents) ~= name then
      return nil
    end
  end
  for i, spec in ipairs(tbl.colspecs) do
    tbl.colspecs[i] = {spec[1], widths[i]}
  end
  if FORMAT:match("latex") then
    tbl = tbl:walk({Inlines = breakable})
    return {
      pandoc.RawBlock("latex", "\\begingroup\\footnotesize"),
      tbl,
      pandoc.RawBlock("latex", "\\endgroup"),
    }
  end
  return tbl
end
