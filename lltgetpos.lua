local ltb = luatexbase
lltgetpos = (type(lltgetpos)=="table") and lltgetpos or {}; local lltgetpos = lltgetpos
require 'lualibs'

local id_whatsit, sid_latelua = node.id 'whatsit', node.subtype 'late_lua'
local sid_special, sid_matrix = node.subtype "special", node.subtype 'pdf_setmatrix'
local sid_save, sid_restore = node.subtype 'pdf_save', node.subtype 'pdf_restore'
local insert_after = node.insert_after
local node_write = node.write
local make_whatsit
do
   local node_new = node.new
   function make_whatsit(sid, data)
      local nn = node_new(id_whatsit, sid); if data then nn.data = data end; return nn
   end
end
local message = texio.write_nl

-- stack
-- stack[level] = { lltgp_x, lltgp_y, pdf.getxpos, pdf.getypos, sx, rx, ry, sy }
local init_stack, push_stack, pop_stack, pop_stack_with_check, update_matrix
local update_matrix_from_arg, calc_pos
do
local getpos, getmatrix, fastcopy = pdf.getpos, pdf.getmatrix, table.fastcopy
local stack = { { 0, 0, 0, 0, 1, 0, 0, 1 }}
local cur_stack = stack[1]
local stack_ptr = 1
init_stack = function()
  local h, v = getpos(); stack_ptr = 1;  cur_stack = stack[1]
  cur_stack[1], cur_stack[2], cur_stack[3], cur_stack[4] = h, v, h, v
end
calc_pos = function()
   local pdfpos_h, pdfpos_v = getpos()
   local diff_h, diff_v = pdfpos_h - cur_stack[3], pdfpos_v - cur_stack[4]
   return diff_h * cur_stack[5] + diff_v * cur_stack[7] + cur_stack[1], 
          diff_h * cur_stack[6] + diff_v * cur_stack[8] + cur_stack[2], 
          pdfpos_h, pdfpos_v
end
update_cur_stack = function()
   cur_stack[1], cur_stack[2], cur_stack[3], cur_stack[4] = calc_pos()
end
push_stack = function()
   update_cur_stack(); local ph, pv = cur_stack[3], cur_stack[4]
   stack_ptr = stack_ptr + 1
   local t = stack[stack_ptr]
   if t then for i,v in ipairs(cur_stack) do t[i]=v end
   else t = fastcopy(cur_stack); stack[stack_ptr] = t end
   cur_stack = t; cur_stack[9], cur_stack[10] = ph, pv
end
pop_stack = function()
   if stack_ptr>1 then stack_ptr = stack_ptr - 1 end
   cur_stack = stack[stack_ptr]; cur_stack[3], cur_stack[4] = getpos()
end
pop_stack_with_check = function(n)
   local old_h, old_v = cur_stack[9], cur_stack[10]
  if stack_ptr==1 then
     message('warning: \\lltgprestore is missing a \\lltgpsave'); message(' ')
     local n = n.next
     if n.id==id_whatsit then if n.subtype==sid_special then n.data='' end end
     return
   else stack_ptr = stack_ptr - 1 end
   cur_stack = stack[stack_ptr]
   local ph, pv = getpos(); cur_stack[3], cur_stack[4] = ph, pv
   if (ph~=old_h) or (pv~=old_v) then 
     message('warning: misplaced \\lltgprestore by (' .. tostring(ph-old_h)
       .. 'sp, ' .. tostring(pv-old_v) .. 'sp)')
     message('')
   end
end
update_matrix = function()
   update_cur_stack(); cur_stack[5], cur_stack[6], cur_stack[7], cur_stack[8] = getmatrix()
end
update_matrix_from_arg = function(tx)
   update_cur_stack();
   local a, b, c, d = cur_stack[5], cur_stack[6], cur_stack[7], cur_stack[8]
   local e, f, g, h = tx[1], tx[2], tx[3], tx[4]
   cur_stack[5], cur_stack[6], cur_stack[7], cur_stack[8] = e*a+f*c, e*b+f*d, g*a+h*c, g*b+h*d
end
end

-- late_lua node injection
do
local traverse_id, traverse_list = node.traverse_id, node.traverse_list
local id_hlist, id_vlist = node.id 'hlist', node.id 'vlist'
local il_functions = {
  [sid_save] = push_stack, [sid_restore] = pop_stack,
  [sid_matrix] = update_matrix
}

local inject_latelua
inject_latelua = function(head)
   for n, subtype in traverse_id(id_whatsit, head) do
      local f = il_functions[subtype]
      if f then 
         insert_after(head, n, make_whatsit(sid_latelua, f))
      end
   end
   for n, _, _, list in traverse_list(head) do
      if list then inject_latelua(n.list) end
   end
   return head
end
ltb.declare_callback_rule('pre_shipout_filter', 'lltgetpos.main', 'after', 'ltj.direction')
ltb.add_to_callback('pre_shipout_filter', 
   function(n)
      if n then 
         local head = n.head
         if head then
            n.head = insert_after(head, head, make_whatsit(sid_latelua, init_stack))
            return inject_latelua(n)
         else return n
        end
      end
   end,
   'lltgetpos.main', 10000)
end

-- savepos
local setcount = tex.setcount
local round = tex.round
local function savepos_lua()
   local new_h, new_v = calc_pos()
   setcount('global', 'lltgplastxpos', round(new_h)); setcount('global', 'lltgplastypos', round(new_v))
end
local function ns() return make_whatsit(sid_latelua, savepos_lua) end
function lltgetpos.append_node_savepos() node_write(ns()) end
lltgetpos.node_savepos = ns
function lltgetpos.getpos() local x, y = calc_pos(); return round(x), round(y) end
function lltgetpos.gethpos() local x = calc_pos(); return round(x) end
function lltgetpos.getvpos() local _, y = calc_pos(); return round(y) end

-- \lltgpsave, \lltgprestore, \lltgpsetmatrix
do
   local gmatch = string.gmatch
   -- Lua side 
   local function save() -- return <node1> (, <node2>)
      if tex.outputmode==1 then
         return make_whatsit(sid_save), nil
      else
         return make_whatsit(sid_latelua, push_stack),
                make_whatsit(sid_special, lltgetpos[lltgetpos.driver].save)
      end
   end
   local function restore() -- return <node1> (, <node2>)
      if tex.outputmode==1 then
         return make_whatsit(sid_restore), nil
      else
         return make_whatsit(sid_latelua, pop_stack_with_check),
                make_whatsit(sid_special, lltgetpos[lltgetpos.driver].restore)
      end
   end
   local function setmatrix(spec) -- return <node1> (, <node2>)
      if tex.outputmode==1 then
         return make_whatsit(sid_matrix, spec), nil
      else
         local tx = {}; 
         if type(spec)=='string' then for n in gmatch(spec,"%S+") do tx[#tx+1]=tonumber(n) end end
         if (#tx~=4) and not (tx[1] and tx[2] and tx[3] and tx[4]) then return nil end
         return make_whatsit(sid_latelua, function() update_matrix_from_spec(tx) end ),
                make_whatsit(sid_special, lltgetpos[lltgetpos.driver].setmatrix(spec, tx))
      end
   end
   lltgetpos.node_save      = save
   lltgetpos.node_restore   = restore
   lltgetpos.node_setmatrix = setmatrix

   -- TeX side
   function lltgetpos.append_node_save()
      local n1, n2 = save()
      node_write(n1); if n2 then node_write(n2) end
   end
   function lltgetpos.append_node_restore()
      local n1, n2 = restore()
      node_write(n1); if n2 then node_write(n2) end
   end
   local scan_string = token.scan_string
   function lltgetpos.append_node_setmatrix()
      local spec = scan_string(); local n1, n2 = setmatrix(spec)
      if n1 then 
         node_write(n1); if n2 then node_write(n2) end
      else
         message('illigal argument "' .. spec .. '" to \\lltgpsetmatrix, ignored'); return
      end
   end
end

-- driver
lltgetpos.dvipdfmx = {
   save = "pdf:literal q",
   restore = "pdf:literal Q",
   setmatrix = function(spec,tx)
      return 'pdf:literal ' .. spec .. ' 0 0 cm'
   end
}
lltgetpos.xdvipsk = {
   save = "ps: gsave currentpoint",
   restore = 'ps: currentpoint grestore neg exch neg exch translate translate',
   setmatrix = function(spec, tx)
      return 'ps: currentpoint currentpoint translate [' .. tostring(tx[1])
        .. ' ' .. tostring(-tx[2]) .. ' ' .. tostring(-tx[3]) .. ' ' .. tostring(tx[4])
        .. ' 0 0] concat neg exch neg exch translate'
  end
}
  

