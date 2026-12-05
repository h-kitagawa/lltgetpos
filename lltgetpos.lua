local ltb = luatexbase
lltgetpos = (type(lltgetpos)=="table") and lltgetpos or {}; local lltgetpos = lltgetpos
require 'lualibs'

if ltb.define_callback_rule then
   ltb.define_callback_rule('pre_shipout_filter', 'lltgetpos.main', 'after', 'ltj.direction')
end

local id_whatsit, sid_latelua = node.id 'whatsit', node.subtype 'late_lua'
local sid_special = node.subtype "special"
local insert_after = node.insert_after
local node_new, node_write = node.new, node.write
function append_node(sid, data)
  local nn = node_new(id_whatsit, sid); nn.data = data; node_write(nn)
end

-- stack
-- stack[level] = { lltgp_x, lltgp_y, pdf.getxpos, pdf.getypos, sx, rx, ry, sy }
local init_stack, push_stack, pop_stack, update_matrix
local cur_stack, calc_pos, update_cur_stack
do
local getpos, getmatrix, fastcopy = pdf.getpos, pdf.getmatrix, table.fastcopy
local stack = {}
local stack_ptr
local round = tex.round
init_stack = function()
   local h, v = getpos(); stack_ptr = 1;  cur_stack = { h, v, h, v, 1, 0, 0, 1 }
   stack[1] = cur_stack
end
calc_pos = function()
   local pdfpos_h, pdfpos_v = getpos()
   local diff_h, diff_v = pdfpos_h - cur_stack[3], pdfpos_v - cur_stack[4]
   return round(diff_h * cur_stack[5] + diff_v * cur_stack[7]) + cur_stack[1], 
          round(diff_h * cur_stack[6] + diff_v * cur_stack[8]) + cur_stack[2], 
          pdfpos_h, pdfpos_v
end
update_cur_stack = function()
   cur_stack[1], cur_stack[2], cur_stack[3], cur_stack[4] = calc_pos()
end

push_stack = function()
   update_cur_stack(); stack_ptr = stack_ptr + 1
   local t = stack[stack_ptr]
   if t then for i,v in ipairs(cur_stack) do t[i]=v end
   else t = fastcopy(cur_stack); stack[stack_ptr] = t end
   cur_stack = t
end
pop_stack = function()
   stack_ptr = stack_ptr - 1; cur_stack = stack[stack_ptr]
   cur_stack[3], cur_stack[4] = getpos()
end
update_matrix = function()
   update_cur_stack(); cur_stack[5], cur_stack[6], cur_stack[7], cur_stack[8] = getmatrix()
   print(getmatrix())
end
end

local format = string.format
local function sp_to_bp(a) return a/65536*7200/7227 end
update_matrix_from_arg = function(arg)
   update_cur_stack();
   local a, b, c, d = cur_stack[5], cur_stack[6], cur_stack[7], cur_stack[8]
   local e, f, g, h = arg[1], arg[2], arg[3], arg[4]
   a, b, c, d = e*a+f*c, e*b+f*d, g*a+h*c, g*b+h*d
   cur_stack[5], cur_stack[6], cur_stack[7], cur_stack[8] = a, b, c, d
end

-- late_lua node injection
do
local traverse_id, traverse_list = node.traverse_id, node.traverse_list
local id_hlist, id_vlist = node.id 'hlist', node.id 'vlist'
local sid_save, sid_restore, sid_matrix 
  = node.subtype 'pdf_save', node.subtype 'pdf_restore', node.subtype 'pdf_setmatrix' 
local il_functions = {
  [sid_save] = push_stack, [sid_restore] = pop_stack,
  [sid_matrix] = update_matrix
}

local inject_latelua
inject_latelua = function(head)
   for n, subtype in traverse_id(id_whatsit, head) do
      local f = il_functions[subtype]
      if f then 
         local nn = node_new(id_whatsit, sid_latelua); nn.data = f
         insert_after(head, n, nn)
      end
   end
   for n, _, _, list in traverse_list(head) do
      if list then inject_latelua(n.list) end
   end
   return head
end
ltb.add_to_callback('pre_shipout_filter', 
   function(n)
      local head = n.head
      if head then
         local nn = node_new(id_whatsit, sid_latelua); nn.data = init_stack;
         n.head = insert_after(head, head, nn); return inject_latelua(n)
      else return n
      end
   end,
   'lltgetpos.main', 10000)
end

-- savepos
local setcount = tex.setcount
local function savepos_lua()
   local new_h, new_v = calc_pos()
   setcount('lltgplastxpos', new_h); setcount('lltgplastypos', new_v)
end
function lltgetpos.savepos()
   append_node(sid_latelua, savepos_lua)
end


-- dvipdfmx
do
   local scan_string = token.scan_string 
   local t = {}; lltgetpos.dvipdfmx = t
   t.save = function()
      append_node(sid_latelua, push_stack)
      append_node(sid_special, "pdf:literal q")
   end
   t.restore = function()
      append_node(sid_latelua, pop_stack)
      append_node(sid_special, "pdf:literal Q")
   end
   local gmatch = string.gmatch
   t.setmatrix = function()
      local arg = scan_string()
      local tx = {}; for n in gmatch(arg,"%S+") do tx[#tx+1]=tonumber(n) end
      if (#tx~=4) and not (tx[1] and tx[2] and tx[3] and tx[4]) then
         print('illigal argument "' .. arg .. '" to \\lltgpsetmatrix, ignored'); return
      end
      append_node(sid_latelua, function() update_matrix_from_arg(tx) end)
      append_node(sid_special, 'pdf:literal ' .. arg .. ' 0 0 cm')
  end
end


-- xdvipsk
do
   local scan_string = token.scan_string 
   local t = {}; lltgetpos.xdvipsk = t
   t.save = function()
      append_node(sid_latelua, push_stack)
      append_node(sid_special, "ps: gsave currentpoint")
   end
   t.restore = function()
      append_node(sid_latelua, pop_stack)
      append_node(sid_special, 'ps: currentpoint grestore neg exch neg exch translate translate')
   end
   local gmatch, format = string.gmatch, string.format
   t.setmatrix = function()
      local arg = scan_string()
      local tx = {}; for n in gmatch(arg,"%S+") do tx[#tx+1]=tonumber(n) end
      if (#tx~=4) and not (tx[1] and tx[2] and tx[3] and tx[4]) then
         print('illigal argument "' .. arg .. '" to \\lltgpsetmatrix, ignored'); return
      end
      append_node(sid_latelua, function() update_matrix_from_arg(tx) end)
      append_node(sid_special,
         format('ps: currentpoint currentpoint translate [ %f %f %f %f 0 0] concat neg exch neg exch translate',
         tx[1], -tx[2], -tx[3], tx[4])
      )
  end
end

