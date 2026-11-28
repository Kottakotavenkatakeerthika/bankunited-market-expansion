-- Column widths for the data dictionary's seven-column tables (Column, Type, Unit, Definition,
-- Source and field, Released, Transformation). Without this, pandoc gives each column 1/7 of the
-- width, so in the PDF long rows run past the bottom of the page. Other tables are left alone.
local widths = {0.17, 0.10, 0.09, 0.21, 0.14, 0.18, 0.11}
local header = {"Column", "Type", "Unit", "Definition", "Source and field", "Released", "Transformation"}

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
  return tbl
end
