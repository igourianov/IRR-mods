-- guid.lua : FGuid helpers.
local M = {}

--- A plain Lua copy of an FGuid, which stays valid after the struct it was read from is gone.
function M.copy(g)
	return { A = g.A, B = g.B, C = g.C, D = g.D }
end

function M.equal(a, b)
	return a.A == b.A and a.B == b.B and a.C == b.C and a.D == b.D
end

function M.is_zero(g)
	return g.A == 0 and g.B == 0 and g.C == 0 and g.D == 0
end

--- An FGuid as 32 hex digits, for log lines and table keys.
function M.str(g)
	return string.format("%08x%08x%08x%08x", g.A & 0xffffffff, g.B & 0xffffffff, g.C & 0xffffffff, g.D & 0xffffffff)
end

return M
