-- Keeps each table on one page in LaTeX output. Pandoc writes tables as
-- longtable, which breaks across pages and cannot float, so this reserves
-- room for the table, and for the heading just before it, ahead of time.

-- A table with set column widths wraps its cells, so each row is taller.
local function wraps(tbl)
  for _, spec in ipairs(tbl.colspecs) do
    if type(spec[2]) == "number" then
      return true
    end
  end
  return false
end

local function lines_needed(tbl)
  local rows = 0
  for _, body in ipairs(tbl.bodies) do
    rows = rows + #body.body
  end
  local per_row = wraps(tbl) and 3 or 1
  return rows * per_row + 5
end

local function reserve(tbl)
  return pandoc.RawBlock("latex", string.format("\\needspace{%d\\baselineskip}", lines_needed(tbl)))
end

function Blocks(blocks)
  local out = pandoc.Blocks({})
  for i, block in ipairs(blocks) do
    local next_block = blocks[i + 1]
    if block.t == "Header" and next_block and next_block.t == "Table" then
      out:insert(reserve(next_block))
    elseif block.t == "Table" and not (blocks[i - 1] and blocks[i - 1].t == "Header") then
      out:insert(reserve(block))
    end
    out:insert(block)
  end
  return out
end
