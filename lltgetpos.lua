local ltb = luatexbase
lltgetpos = {}; local lltgetpos = lltgetpos
require 'lualibs'

local uid_table = {}
if ltb.define_callback_rule then
   ltb.define_callback_rule('pre_shipout_filter', 'lltgetpos.main', 'after', 'ltj.direction')
end

-- stack
-- stack[level] = { lltgp_x, lltgp_y, pdf.getxpos, pdf.getypos, sx, rx, ry, sy }
local init_stack, push_stack, pop_stack, update_matrix
local calc_pos
do
local getpos, getmatrix, fastcopy = pdf.getpos, pdf.getmatrix, table.fastcopy
local stack, cur_stack = {}, nil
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
local function update_cur_stack()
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
end
end

-- late_lua node injection
do
local node_new = node.new
local traverse_id, traverse_list = node.traverse_id, node.traverse_list
local id_hlist, id_vlist, id_whatsit = node.id 'hlist', node.id 'vlist', node.id 'whatsit'
local sid_latelua = node.subtype 'late_lua'
local sid_save, sid_restore, sid_matrix 
  = node.subtype 'pdf_save', node.subtype 'pdf_restore', node.subtype 'pdf_setmatrix' 
local insert_after = node.insert_after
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

local setcount = tex.setcount
local function savepos_lua()
   local new_h, new_v = calc_pos()
   setcount('lltgplastxpos', new_h); setcount('lltgplastypos', new_v)
end
local node_write = node.write
function lltgetpos.savepos()
   local nn = node_new(id_whatsit, sid_latelua); nn.data = savepos_lua
   node_write(nn)
end

end

