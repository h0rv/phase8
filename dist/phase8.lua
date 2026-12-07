#!/usr/bin/env lua
package.preload["src.bundler"] = package.preload["src.bundler"] or function(...)
  local _local_24_ = require("src.lexer")
  local lex = _local_24_.lex
  local _local_66_ = require("src.parser")
  local parse = _local_66_.parse
  local _local_136_ = require("src.transform")
  local transform = _local_136_.transform
  local _local_139_ = require("src.codegen")
  local emit = _local_139_.emit
  local function diagnostic(tok, level, msg)
    return string.format("%s:%d:%d: %s: %s", tok.file, tok.line, tok.col, level, msg)
  end
  local function fail(tok, msg)
    return error(diagnostic(tok, "error", msg), 0)
  end
  local function read_file(path)
    local f = io.open(path, "rb")
    if f then
      local data, err = f:read("a")
      f:close()
      if not data then
        fail({file = path, line = 1, col = 1}, err)
      else
      end
      return data
    else
      return nil
    end
  end
  local function entry_returns(block, tokens, warn, root_3f)
    for i, stmt in ipairs(block) do
      if (stmt.tag == "return") then
        local tok = tokens[stmt.first]
        if not (root_3f and (i == #block)) then
          fail(tok, "non-trailing return in entry chunk")
        else
        end
        warn(tok, "stripping trailing return from entry chunk")
        for j = stmt.first, stmt.last do
          tokens[j]["text"] = ""
        end
        table.remove(block, i)
      else
        if stmt.body then
          entry_returns(stmt.body, tokens, warn, false)
        else
        end
        for _, branch in ipairs((stmt.branches or {})) do
          entry_returns(branch.body, tokens, warn, false)
        end
        if stmt.otherwise then
          entry_returns(stmt.otherwise, tokens, warn, false)
        else
        end
      end
    end
    return nil
  end
  local keywords = {}
  for word in string.gmatch("and break do else elseif end false for function goto if in local nil not or repeat return then true until while", "%S+") do
    keywords[word] = true
  end
  local function uses_chunk_dots_3f(node)
    if (type(node) ~= "table") then
      return false
    elseif ((node.tag == "function") or (node.tag == "funcstmt")) then
      return false
    elseif (node.tag == "vararg") then
      return true
    else
      local found = false
      for _, v in pairs(node) do
        if found then break end
        found = uses_chunk_dots_3f(v)
      end
      return found
    end
  end
  local function concat_shim(name)
    return ("local function " .. name .. "(t, sep, i, j)\n" .. "  local s = ''\n  i = i or 1\n  for k = i, j or #t do\n" .. "    if k > i then s = s .. (sep or '') end\n    s = s .. t[k]\n  end\n  return s\nend")
  end
  local function compile(entry, opts)
    local roots = {(entry:match("^(.*)/[^/]*$") or ".")}
    for _, path in ipairs((opts.paths or {})) do
      table.insert(roots, path)
    end
    local sources = {}
    local reserved = {}
    local exact = {}
    local function_origin = {file = entry, line = 1, col = 1}
    local function source(path)
      if (nil == sources[path]) then
        sources[path] = (read_file(path) or false)
      else
      end
      return sources[path]
    end
    local function resolve(name, tok)
      if name:find("%c") then
        fail(tok, "invalid control character in module name")
      else
      end
      local stem = name:gsub("%.", "/")
      local found = nil
      for _, root in ipairs(roots) do
        if found then break end
        for _0, tail in ipairs({".lua", "/init.lua"}) do
          if found then break end
          local path = (root .. "/" .. stem .. tail)
          if source(path) then
            found = path
          else
          end
        end
      end
      return (found or fail(tok, ("module not found: " .. name)))
    end
    if not source(entry) then
      fail(function_origin, "cannot read entry file")
    else
    end
    local retry = true
    local members
    if opts.lowercase then
      local function _151_(t, k, v)
        rawset(t, k, v)
        retry = true
        return nil
      end
      members = setmetatable({}, {__newindex = _151_})
    else
      members = nil
    end
    local output = nil
    local diagnostics = nil
    while retry do
      retry = false
      local warnings = {}
      local chunks = {}
      local active = {}
      local modules = {}
      local names = {}
      local used = {}
      local generated = {}
      local function allocate(base, helper_3f, _3foriginal)
        local id = base
        local n = 1
        while (used[id] or keywords[id] or (helper_3f and reserved[id]) or (exact[id] and (id ~= _3foriginal))) do
          n = (n + 1)
          id = (base .. "_" .. n)
        end
        used[id] = (_3foriginal or true)
        if helper_3f then
          generated[id] = true
        else
        end
        return id
      end
      local function fresh(base)
        local _154_
        if opts.lowercase then
          _154_ = base:lower()
        else
          _154_ = base
        end
        return allocate(_154_, true)
      end
      local function rename(name)
        if (not opts.lowercase and not keywords[name]) then
          return name
        else
          local or_156_ = names[name]
          if not or_156_ then
            local id = allocate(name:lower(), false, name)
            names[name] = id
            or_156_ = id
          end
          return or_156_
        end
      end
      local concat_3f = false
      local concat_name = fresh("_p8_concat")
      local function warn(tok, msg)
        return table.insert(warnings, diagnostic(tok, "warning", msg))
      end
      local function visit(path, entry_3f)
        active[path] = true
        local tokens = lex(source(path), path)
        local block = parse(tokens)
        for _, tok in ipairs(tokens) do
          if (tok.kind == "name") then
            local id
            if opts.lowercase then
              id = tok.text:lower()
            else
              id = tok.text
            end
            if generated[id] then
              retry = true
            else
            end
            reserved[id] = true
            if (tok.text == id) then
              exact[id] = true
              if (used[id] and (used[id] ~= id)) then
                retry = true
              else
              end
            else
            end
          else
          end
        end
        local function import(name, tok)
          local dep = resolve(name, tok)
          if active[dep] then
            fail(tok, ("circular import: " .. name))
          else
          end
          local or_165_ = modules[dep]
          if not or_165_ then
            local id = fresh(("_m_" .. name:gsub("[^%w_]", "_")))
            local body, dots_3f = visit(dep, false)
            modules[dep] = id
            local _167_
            if dots_3f then
              _167_ = "..."
            else
              _167_ = ""
            end
            local _169_
            if dots_3f then
              _169_ = string.format("%q", name)
            else
              _169_ = ""
            end
            table.insert(chunks, ("local " .. id .. " = (function(" .. _167_ .. ")\n" .. body .. "\nend)(" .. _169_ .. ")"))
            or_165_ = id
          end
          return or_165_
        end
        local function _171_()
          concat_3f = true
          return nil
        end
        transform(block, tokens, {warn = warn, fail = fail, rename = rename, fresh = fresh, members = members, shims = opts.shims, require_module = (not opts.no_bundle and import), concat_name = concat_name, use_concat = _171_})
        if entry_3f then
          entry_returns(block, tokens, warn, true)
        else
        end
        active[path] = nil
        return emit(tokens, true), (not entry_3f and uses_chunk_dots_3f(block))
      end
      local body = visit(entry, true)
      if concat_3f then
        table.insert(chunks, 1, concat_shim(concat_name))
      else
      end
      if ((#chunks > 0) and body:match("^%s*%(")) then
        table.insert(chunks, ";")
      else
      end
      table.insert(chunks, body)
      output = (table.concat(chunks, "\n") .. "\n")
      diagnostics = warnings
    end
    return output, diagnostics
  end
  return {compile = compile}
end
package.preload["src.lexer"] = package.preload["src.lexer"] or function(...)
  local keywords = {}
  for word in string.gmatch("and break do else elseif end false for function goto if in local nil not or repeat return then true until while", "%S+") do
    keywords[word] = true
  end
  local pairs_of_symbols = {[".."] = true, ["=="] = true, ["~="] = true, ["<="] = true, [">="] = true, ["//"] = true, ["<<"] = true, [">>"] = true, ["::"] = true}
  local function lex(source, file)
    local tokens = {}
    local pos = 1
    local line = 1
    local col = 1
    local function peek()
      return string.sub(source, pos, pos)
    end
    local function at_3f(pattern)
      return string.match(peek(), pattern)
    end
    local function skip(n)
      pos = (pos + n)
      col = (col + n)
      return nil
    end
    local function advance()
      local c = peek()
      skip(1)
      if ((c == "\r") or (c == "\n")) then
        local _1_
        if (c == "\n") then
          _1_ = "\r"
        else
          _1_ = "\n"
        end
        if (peek() == _1_) then
          skip(1)
        else
        end
        line = (line + 1)
        col = 1
        return nil
      else
        return nil
      end
    end
    local function fail(l, c, msg)
      return error(string.format("%s:%d:%d: error: %s", file, l, c, msg), 0)
    end
    local function bracket_size()
      local first, last = string.find(source, "^%[=*%[", pos)
      return (first and (1 + (last - first)))
    end
    local function long_body(size, what)
      local l = line
      local c = col
      local close = ("]" .. string.rep("=", (size - 2)) .. "]")
      local finish = string.find(source, close, (pos + size), true)
      if not finish then
        fail(l, c, ("unfinished long " .. what))
      else
      end
      skip(size)
      while (pos < finish) do
        advance()
      end
      return skip(size)
    end
    local function quoted()
      local delimiter = peek()
      local l = line
      local c = col
      skip(1)
      while (peek() ~= delimiter) do
        if ((pos > #source) or at_3f("[\r\n]")) then
          fail(l, c, "unfinished string")
        elseif (peek() == "\\") then
          skip(1)
          if (peek() == "z") then
            skip(1)
            while at_3f("%s") do
              advance()
            end
          elseif at_3f("%d") then
            local digits = string.match(source, "^%d%d?%d?", pos)
            if (tonumber(digits) > 255) then
              fail(line, (col - 1), "decimal escape exceeds 255")
            else
            end
            skip(#digits)
          elseif (pos <= #source) then
            advance()
          else
          end
        else
          advance()
        end
      end
      return skip(1)
    end
    local function numeral()
      local l = line
      local c = col
      local hex_3f = string.find(source, "^0[xX]", pos)
      local digit
      if hex_3f then
        digit = "%x"
      else
        digit = "%d"
      end
      if hex_3f then
        skip(2)
      else
      end
      local start = pos
      while at_3f(digit) do
        skip(1)
      end
      local integral = (pos - start)
      if (peek() == ".") then
        skip(1)
      else
      end
      local fraction = pos
      while at_3f(digit) do
        skip(1)
      end
      local function malformed()
        return fail(l, c, "malformed number")
      end
      if ((integral == 0) and (fraction == pos)) then
        malformed()
      else
      end
      local function _13_()
        if hex_3f then
          return "[pP]"
        else
          return "[eE]"
        end
      end
      if at_3f(_13_()) then
        skip(1)
        if at_3f("[+-]") then
          skip(1)
        else
        end
        if not at_3f("%d") then
          malformed()
        else
        end
        while at_3f("%d") do
          skip(1)
        end
      else
      end
      if at_3f("[%w_.]") then
        return malformed()
      else
        return nil
      end
    end
    if (string.sub(source, 1, 3) == string.char(239, 187, 191)) then
      pos = 4
    else
    end
    if (string.sub(source, pos, (pos + 1)) == "#!") then
      while ((pos <= #source) and not at_3f("[\r\n]")) do
        skip(1)
      end
    else
    end
    while (pos <= #source) do
      local start = pos
      local l = line
      local c = col
      local ch = peek()
      local pair = string.sub(source, pos, (pos + 1))
      local function emit(kind)
        return table.insert(tokens, {kind = kind, text = string.sub(source, start, (pos - 1)), file = file, line = l, col = c, end_line = line, end_col = col})
      end
      if at_3f("%s") then
        advance()
      elseif (pair == "--") then
        skip(2)
        local size = bracket_size()
        if size then
          long_body(size, "comment")
        else
          while ((pos <= #source) and not at_3f("[\r\n]")) do
            skip(1)
          end
        end
      elseif at_3f("[%a_]") then
        while at_3f("[%w_]") do
          skip(1)
        end
        local function _21_()
          if keywords[string.sub(source, start, (pos - 1))] then
            return "keyword"
          else
            return "name"
          end
        end
        emit(_21_())
      elseif (at_3f("%d") or string.match(pair, "^%.%d")) then
        numeral()
        emit("number")
      elseif ((ch == "\"") or (ch == "'")) then
        quoted()
        emit("string")
      elseif (ch == "[") then
        local size = bracket_size()
        if size then
          long_body(size, "string")
          emit("string")
        elseif (pair == "[=") then
          fail(l, c, "invalid long string delimiter")
        else
          skip(1)
          emit("symbol")
        end
      elseif (string.sub(source, pos, (pos + 2)) == "...") then
        skip(3)
        emit("symbol")
      elseif pairs_of_symbols[pair] then
        skip(2)
        emit("symbol")
      elseif string.find("+-*/%^#&~|<>=(){}];:,.", ch, 1, true) then
        skip(1)
        emit("symbol")
      else
        fail(l, c, ("unexpected character " .. string.format("%q", ch)))
      end
    end
    table.insert(tokens, {kind = "eof", text = "", file = file, line = line, col = col})
    return tokens
  end
  return {lex = lex}
end
package.preload["src.parser"] = package.preload["src.parser"] or function(...)
  local power = {["or"] = 1, ["and"] = 2, ["<"] = 3, [">"] = 3, ["<="] = 3, [">="] = 3, ["~="] = 3, ["=="] = 3, ["|"] = 4, ["~"] = 5, ["&"] = 6, ["<<"] = 7, [">>"] = 7, [".."] = 8, ["+"] = 9, ["-"] = 9, ["*"] = 10, ["/"] = 10, ["//"] = 10, ["%"] = 10, ["^"] = 12}
  local unary = {["not"] = true, ["-"] = true, ["#"] = true, ["~"] = true}
  local terminator = {["end"] = true, ["until"] = true, ["else"] = true, ["elseif"] = true}
  local function parse(tokens)
    local i = 1
    local loops = 0
    local allow_dots = true
    local function peek(_3fahead)
      return tokens[math.min((i + (_3fahead or 0)), #tokens)]
    end
    local function text()
      return peek().text
    end
    local function fail(msg, _3fidx)
      local t = tokens[(_3fidx or i)]
      return error(string.format("%s:%d:%d: error: %s", t.file, t.line, t.col, msg), 0)
    end
    local function take()
      local s = text()
      i = (i + 1)
      return s
    end
    local function eat(s)
      if (text() == s) then
        return take()
      else
        return nil
      end
    end
    local function need(s)
      return (eat(s) or fail(("expected '" .. s .. "'")))
    end
    local function node(tag, first, fields)
      fields.tag = tag
      fields.first = first
      fields.last = (i - 1)
      return fields
    end
    local function identifier_3f(t)
      return ((t.kind == "name") or (t.text == "global") or (t.text == "goto"))
    end
    local function ident()
      if identifier_3f(peek()) then
        return take()
      else
        return fail("expected identifier")
      end
    end
    local function name()
      local first = i
      return node("name", first, {name = ident()})
    end
    local function comma_list(read_one)
      local xs = {read_one()}
      while eat(",") do
        table.insert(xs, read_one())
      end
      return xs
    end
    local expr = nil
    local block = nil
    local function exprs()
      return comma_list(expr)
    end
    local function func(first)
      need("(")
      local params = {}
      local vararg = false
      local varname = nil
      if (text() ~= ")") then
        local more = true
        while more do
          if eat("...") then
            vararg = true
            if identifier_3f(peek()) then
              varname = name()
            else
            end
            more = false
          else
            table.insert(params, name())
            more = eat(",")
          end
        end
      else
      end
      need(")")
      local old_loops = loops
      local old_dots = allow_dots
      loops = 0
      allow_dots = vararg
      local body = block()
      need("end")
      loops = old_loops
      allow_dots = old_dots
      return node("function", first, {params = params, body = body, vararg = vararg, varname = varname})
    end
    local function constructor()
      local first = i
      need("{")
      local entries = {}
      while (text() ~= "}") do
        local pos = i
        local entry
        if eat("[") then
          local key = expr()
          need("]")
          need("=")
          entry = node("keyitem", pos, {key = key, value = expr()})
        elseif (identifier_3f(peek()) and (peek(1).text == "=")) then
          local n = ident()
          need("=")
          entry = node("nameditem", pos, {name = n, value = expr()})
        else
          entry = node("item", pos, {value = expr()})
        end
        table.insert(entries, entry)
        if not (eat(",") or eat(";") or (text() == "}")) then
          fail("expected ',' or '}'")
        else
        end
      end
      need("}")
      return node("table", first, {entries = entries})
    end
    local function string_lit()
      local pos = i
      return node("string", pos, {value = take()})
    end
    local function args()
      if eat("(") then
        local xs
        if (text() == ")") then
          xs = {}
        else
          xs = exprs()
        end
        need(")")
        return xs
      elseif (text() == "{") then
        return {constructor()}
      elseif (peek().kind == "string") then
        return {string_lit()}
      else
        return fail("expected call arguments")
      end
    end
    local function prefix()
      local first = i
      local e
      if eat("(") then
        local inner = expr()
        need(")")
        e = node("paren", first, {expr = inner})
      else
        e = name()
      end
      local more = true
      while more do
        if eat(".") then
          e = node("field", first, {base = e, name = ident()})
        elseif eat("[") then
          local key = expr()
          need("]")
          e = node("index", first, {base = e, key = key})
        elseif eat(":") then
          local method = ident()
          local xs = args()
          e = node("call", first, {callee = e, method = method, args = xs})
        elseif ((text() == "(") or (text() == "{") or (peek().kind == "string")) then
          e = node("call", first, {callee = e, args = args()})
        else
          more = false
        end
      end
      return e
    end
    local function primary()
      local pos = i
      local t = peek()
      if (t.kind == "number") then
        return node("number", pos, {value = take()})
      elseif (t.kind == "string") then
        return string_lit()
      elseif (t.text == "nil") then
        return node("nil", pos, {value = take()})
      elseif ((t.text == "true") or (t.text == "false")) then
        return node("boolean", pos, {value = take()})
      elseif eat("...") then
        if not allow_dots then
          fail("cannot use '...' outside a vararg function", pos)
        else
        end
        return node("vararg", pos, {})
      elseif eat("function") then
        return func(pos)
      elseif (t.text == "{") then
        return constructor()
      elseif ((t.text == "(") or identifier_3f(t)) then
        return prefix()
      else
        return fail("expected expression")
      end
    end
    local function _38_(_3fminimum)
      local first = i
      local left
      if unary[text()] then
        local op = take()
        local right = expr(11)
        left = node("unary", first, {op = op, operator = first, right = right})
      else
        left = primary()
      end
      while ((power[text()] or 0) >= (_3fminimum or 1)) do
        local operator = i
        local op = take()
        local p = power[op]
        local right
        local function _40_()
          if ((op == "..") or (op == "^")) then
            return p
          else
            return (p + 1)
          end
        end
        right = expr(_40_())
        left = node("binary", first, {op = op, operator = operator, left = left, right = right})
      end
      return left
    end
    expr = _38_
    local function attr()
      if eat("<") then
        local pos = i
        local a = ident()
        if not ((a == "close") or (a == "const")) then
          fail(("unknown attribute '" .. a .. "'"), pos)
        else
        end
        need(">")
        return a
      else
        return nil
      end
    end
    local function decl_name()
      local n = name()
      n.attr = attr()
      n.last = (i - 1)
      return n
    end
    local function funcstmt(first, _3fscope)
      local pos = i
      need("function")
      local target = name()
      local method = nil
      if not _3fscope then
        while eat(".") do
          target = node("field", target.first, {base = target, name = ident()})
        end
        if eat(":") then
          method = ident()
        else
        end
      else
      end
      local f = func(pos)
      return node("funcstmt", first, {target = target, func = f, method = method, scope = _3fscope})
    end
    local function declaration(first, scope)
      if (text() == "function") then
        return funcstmt(first, scope)
      else
        local a = attr()
        local star = ((scope == "global") and eat("*"))
        local names
        if star then
          names = {}
        else
          names = comma_list(decl_name)
        end
        local vals
        if (not star and eat("=")) then
          vals = exprs()
        else
          vals = {}
        end
        local _47_
        if star then
          _47_ = true
        else
          _47_ = nil
        end
        return node(scope, first, {names = names, values = vals, attr = a, star = _47_})
      end
    end
    local function loop_body()
      loops = (loops + 1)
      local body = block()
      loops = (loops - 1)
      return body
    end
    local function forstmt(first)
      local n = name()
      if eat("=") then
        local start = expr()
        local _ = need(",")
        local stop = expr()
        local step
        if eat(",") then
          step = expr()
        else
          step = nil
        end
        need("do")
        local body = loop_body()
        need("end")
        return node("fornum", first, {name = n, start = start, stop = stop, step = step, body = body})
      else
        local names = {n}
        while eat(",") do
          table.insert(names, name())
        end
        need("in")
        local vals = exprs()
        need("do")
        local body = loop_body()
        need("end")
        return node("forin", first, {names = names, values = vals, body = body})
      end
    end
    local function branch()
      local cond = expr()
      need("then")
      return {cond = cond, body = block()}
    end
    local function ifstmt(first)
      local branches = {branch()}
      while eat("elseif") do
        table.insert(branches, branch())
      end
      local otherwise
      if eat("else") then
        otherwise = block()
      else
        otherwise = nil
      end
      need("end")
      return node("if", first, {branches = branches, otherwise = otherwise})
    end
    local function target(e)
      if not ((e.tag == "name") or (e.tag == "field") or (e.tag == "index")) then
        fail("invalid assignment target", e.first)
      else
      end
      return e
    end
    local function assign_or_call(first)
      local e = prefix()
      if ((e.tag == "call") and (text() ~= ",") and (text() ~= "=")) then
        return node("callstmt", first, {expr = e})
      else
        local targets = {target(e)}
        while eat(",") do
          table.insert(targets, target(prefix()))
        end
        need("=")
        return node("assign", first, {targets = targets, values = exprs()})
      end
    end
    local function done_3f()
      return ((peek().kind == "eof") or terminator[text()])
    end
    local function statement()
      local first = i
      if eat("local") then
        return declaration(first, "local")
      else
        local and_55_ = (text() == "global")
        if and_55_ then
          local t = peek(1)
          and_55_ = (identifier_3f(t) or (t.text == "*") or (t.text == "<") or (t.text == "function"))
        end
        if and_55_ then
          take()
          return declaration(first, "global")
        elseif (text() == "function") then
          return funcstmt(first)
        elseif eat("if") then
          return ifstmt(first)
        elseif eat("for") then
          return forstmt(first)
        elseif eat("do") then
          local body = block()
          need("end")
          return node("do", first, {body = body})
        elseif eat("while") then
          local cond = expr()
          need("do")
          local body = loop_body()
          need("end")
          return node("while", first, {cond = cond, body = body})
        elseif eat("repeat") then
          local body = loop_body()
          need("until")
          return node("repeat", first, {body = body, cond = expr()})
        elseif eat("return") then
          local _57_
          if (done_3f() or (text() == ";")) then
            _57_ = {}
          else
            _57_ = exprs()
          end
          return node("return", first, {values = _57_})
        elseif eat("break") then
          if (loops == 0) then
            fail("break outside loop", first)
          else
          end
          return node("break", first, {})
        elseif eat("::") then
          local n = ident()
          need("::")
          return node("label", first, {name = n})
        elseif ((text() == "goto") and identifier_3f(peek(1))) then
          take()
          return node("goto", first, {name = ident()})
        else
          return assign_or_call(first)
        end
      end
    end
    local function _61_()
      local stmts = {}
      while not done_3f() do
        if not eat(";") then
          local s = statement()
          table.insert(stmts, s)
          if (s.tag == "return") then
            eat(";")
            if not done_3f() then
              fail("return must be the last statement in a block", s.first)
            else
            end
          else
          end
        else
        end
      end
      return stmts
    end
    block = _61_
    local stmts = block()
    if (peek().kind ~= "eof") then
      fail("unexpected block terminator")
    else
    end
    return stmts
  end
  return {parse = parse}
end
package.preload["src.transform"] = package.preload["src.transform"] or function(...)
  local literals = require("src.literals")
  local native = {["math.floor"] = "flr", ["math.ceil"] = "ceil", ["math.abs"] = "abs", ["math.sqrt"] = "sqrt", ["math.min"] = "min", ["math.max"] = "max", ["table.pack"] = "pack", ["table.unpack"] = "unpack", ["table.insert"] = "add", ["table.remove"] = "deli", ["string.sub"] = "sub", ["string.byte"] = "ord", ["string.char"] = "chr", tostring = "tostr", tonumber = "tonum"}
  local native_names = {}
  for _, id in pairs(native) do
    native_names[id] = true
  end
  local forbidden = {_G = true, io = true, os = true, debug = true, package = true, bit32 = true, utf8 = true, pcall = true, xpcall = true, dofile = true, loadfile = true, loadstring = true, ["string.match"] = true, ["string.gsub"] = true, ["string.find"] = true, ["string.gmatch"] = true, ["string.format"] = true}
  local trig = {["math.sin"] = true, ["math.cos"] = true, ["math.atan"] = true}
  local function child(parent)
    return setmetatable({}, {__index = parent})
  end
  local function transform(block, tokens, ctx)
    local function put(i, s)
      tokens[i]["text"] = s
      return nil
    end
    local function replace(first, last, text)
      put(first, text)
      for i = (first + 1), last do
        put(i, "")
      end
      return nil
    end
    local function rename(i, name)
      return put(i, ctx.rename(name))
    end
    local function literal(n)
      return literals.decode(tokens[n.first], ctx)
    end
    local masked_global = {}
    local function global_id(scope, id)
      local env = scope._ENV
      local _79_
      if (env and (env ~= masked_global)) then
        _79_ = env
      else
        _79_ = "_ENV"
      end
      return (_79_ .. "." .. id)
    end
    local function declare_global(scope, n)
      local id = ctx.rename(n.name)
      local old = scope[n.name]
      local masked = ((old == id) or (old == masked_global))
      scope[n.name] = (masked and masked_global)
      local function _81_()
        if masked then
          return global_id(scope, id)
        else
          return id
        end
      end
      return put(n.first, _81_())
    end
    local function bind(scope, n)
      local wanted = ctx.rename(n.name)
      local id
      if (ctx.fresh and native_names[wanted]) then
        id = ctx.fresh(("_p8_" .. wanted))
      else
        id = wanted
      end
      scope[n.name] = id
      put(n.first, id)
      return id
    end
    local function attr(a, first)
      if a then
        if (a == "close") then
          ctx.fail(tokens[(first + 1)], "<close> is not supported")
        else
        end
        return replace(first, (first + 2), "")
      else
        return nil
      end
    end
    local statements = nil
    local expr = nil
    local function expressions(xs, scope)
      for _, x in ipairs(xs) do
        expr(x, scope)
      end
      return nil
    end
    local function function_body(f, scope, method)
      local inner = child(scope)
      local init = ""
      if method then
        local name = ctx.rename("self")
        inner.self = name
        if (name ~= "self") then
          init = (" local " .. name .. "=self;")
        else
        end
      else
      end
      for _, n in ipairs(f.params) do
        bind(inner, n)
      end
      if f.varname then
        local n = f.varname
        local name = bind(inner, n)
        put(n.first, "")
        init = (init .. " local " .. name .. "=pack(...);")
      else
      end
      if (init ~= "") then
        local i = f.first
        while (tokens[i].text ~= ")") do
          i = (i + 1)
        end
        put(i, (")" .. init))
      else
      end
      return statements(f.body, inner)
    end
    local function check(key, n)
      if forbidden[key] then
        ctx.fail(tokens[n.first], (key .. " is not supported"))
      else
      end
      if trig[key] then
        return ctx.warn(tokens[n.first], (key .. ": Lua uses radians; PICO-8 uses turns"))
      else
        return nil
      end
    end
    local function swap_args(a, b)
      local texts = {}
      for i = b.first, b.last do
        table.insert(texts, tokens[i].text)
      end
      table.insert(texts, ",")
      for i = a.first, a.last do
        table.insert(texts, tokens[i].text)
      end
      for off, text in ipairs(texts) do
        put((a.first + off + -1), text)
      end
      return nil
    end
    local function constant_3f(n)
      return ((n.tag == "number") or (n.tag == "string") or (n.tag == "boolean") or (n.tag == "nil"))
    end
    local function bare(n)
      if (n.tag == "paren") then
        return bare(n.expr)
      else
        return n
      end
    end
    local function adapter(n, mode, body)
      local _92_
      if (mode == "statement") then
        _92_ = ";"
      else
        _92_ = ""
      end
      replace(n.callee.first, n.callee.last, (_92_ .. body))
      if (mode == "statement") then
        return put(n.last, (tokens[n.last].text .. ";"))
      else
        return nil
      end
    end
    local function call(n, scope, mode)
      local key = expr(n.callee, scope, "callee")
      if (n.method and (bare(n.callee).tag == "string")) then
        check(("string." .. n.method), n)
      else
      end
      if n.method then
        rename((n.callee.last + 2), n.method)
      else
      end
      expressions(n.args, scope)
      local count = #n.args
      local argc = n.args
      local direct = (not n.method and key)
      if ((direct == "require") and ctx.require_module) then
        local a = argc[1]
        if not ((count == 1) and (a.tag == "string")) then
          ctx.fail(tokens[n.first], "dynamic require: expected one string literal")
        else
        end
        local id = ctx.require_module(literal(a), tokens[n.first])
        local function _98_()
          if (mode == "statement") then
            return ""
          else
            return id
          end
        end
        return replace(n.first, n.last, _98_())
      elseif (direct == "table.create") then
        local needs_eval
        do
          local effect = false
          for _, arg in ipairs(argc) do
            effect = (effect or not (constant_3f(arg) or (arg.tag == "name")))
          end
          needs_eval = effect
        end
        if needs_eval then
          return adapter(n, mode, "(function(...) return {} end)")
        else
          local function _101_()
            if (mode == "statement") then
              return ""
            else
              local and_99_ = (nil ~= mode)
              if and_99_ then
                local m = mode
                and_99_ = ((m == "prefix") or (m == "callee"))
              end
              if and_99_ then
                local m = mode
                return "({})"
              else
                local _ = mode
                return "{}"
              end
            end
          end
          return replace(n.first, n.last, _101_())
        end
      elseif ((direct == "table.insert") and (count == 3)) then
        local i = argc[2]
        local v = argc[3]
        if (constant_3f(i) or constant_3f(v) or ((i.tag == "name") and (v.tag == "name"))) then
          return swap_args(i, v)
        else
          return adapter(n, mode, "(function(t,i,v) return add(t,v,i) end)")
        end
      elseif (((direct == "math.min") or (direct == "math.max")) and (count > 2)) then
        local open = (n.callee.last + 1)
        put(open, ("(" .. string.rep((native[direct] .. "("), (count - 2))))
        for i = 3, count do
          put((argc[i].first - 1), "),")
        end
        return nil
      else
        return nil
      end
    end
    local members = (ctx.members or {})
    local function collect_members(n)
      if ((n.tag == "field") or (n.tag == "nameditem")) then
        members[n.name] = true
      else
      end
      if n.method then
        members[n.method] = true
      else
      end
      for _, v in pairs(n) do
        if (type(v) == "table") then
          collect_members(v)
        else
        end
      end
      return nil
    end
    collect_members(block)
    local function index_key(n, scope)
      expr(n, scope)
      local k = n
      while (k.tag == "paren") do
        k = k.expr
      end
      if (k.tag == "string") then
        local name = literal(k)
        if members[name] then
          local id = ctx.rename(name)
          if (name ~= id) then
            put(k.first, ("\"" .. id .. "\""))
          else
          end
        else
        end
        return name
      else
        return nil
      end
    end
    local function walk_expr(n, scope, _3fmode)
      local case_111_ = n.tag
      if (case_111_ == "name") then
        local binding = scope[n.name]
        local masked = (binding == masked_global)
        local key = ((not binding or masked) and n.name)
        if key then
          check(key, n)
        else
        end
        put(n.first, ((key and native[key]) or (masked and global_id(scope, ctx.rename(n.name))) or binding or ctx.rename(n.name)))
        return key
      else
        local and_113_ = (nil ~= case_111_)
        if and_113_ then
          local tag = case_111_
          and_113_ = ((tag == "field") or (tag == "index"))
        end
        if and_113_ then
          local tag = case_111_
          local base = expr(n.base, scope, "prefix")
          local name = (n.name or index_key(n.key, scope))
          local key = (base and name and (base .. "." .. name))
          if key then
            check(key, n)
          else
          end
          if (key and native[key]) then
            replace(n.first, n.last, native[key])
          elseif (key == "table.concat") then
            if ctx.shims then
              ctx.use_concat()
              replace(n.first, n.last, ctx.concat_name)
            else
              ctx.fail(tokens[n.first], "table.concat requires --shims")
            end
          elseif n.name then
            rename(n.last, n.name)
          else
          end
          return key
        elseif (case_111_ == "paren") then
          return expr(n.expr, scope, _3fmode)
        elseif (case_111_ == "call") then
          call(n, scope, _3fmode)
          return nil
        elseif (case_111_ == "function") then
          function_body(n, scope, nil)
          return nil
        elseif (case_111_ == "table") then
          for _, e in ipairs(n.entries) do
            if e.key then
              index_key(e.key, scope)
            else
            end
            if e.name then
              rename(e.first, e.name)
            else
            end
            expr(e.value, scope)
          end
          return nil
        elseif (case_111_ == "binary") then
          expr(n.left, scope)
          expr(n.right, scope)
          do
            local case_120_ = n.op
            if (case_120_ == "//") then
              put(n.operator, "\\")
            elseif (case_120_ == "~") then
              put(n.operator, "^^")
            else
            end
          end
          return nil
        elseif (case_111_ == "unary") then
          local function _122_()
            if (n.op == "-") then
              return "negative"
            else
              return nil
            end
          end
          expr(n.right, scope, _122_())
          return nil
        elseif (case_111_ == "string") then
          put(n.first, literals.rewrite(tokens[n.first], false, ctx))
          return nil
        elseif (case_111_ == "number") then
          put(n.first, literals.rewrite(tokens[n.first], (_3fmode == "negative"), ctx))
          return nil
        else
          local _ = case_111_
          return nil
        end
      end
    end
    expr = walk_expr
    local function declaration(s, scope)
      attr(s.attr, (s.first + 1))
      expressions(s.values, scope)
      for _, n in ipairs(s.names) do
        attr(n.attr, (n.first + 1))
        if (s.tag == "local") then
          bind(scope, n)
        else
          declare_global(scope, n)
        end
      end
      if (s.tag == "global") then
        local _125_
        if (0 == #s.values) then
          _125_ = s.last
        else
          _125_ = s.first
        end
        return replace(s.first, _125_, "")
      else
        return nil
      end
    end
    local function walk_statements(stmts, scope)
      for _, s in ipairs(stmts) do
        local case_128_ = s.tag
        if ((case_128_ == "global") or (case_128_ == "local")) then
          declaration(s, scope)
        elseif (case_128_ == "assign") then
          expressions(s.targets, scope)
          expressions(s.values, scope)
        elseif (case_128_ == "funcstmt") then
          if (s.scope == "local") then
            bind(scope, s.target)
          elseif (s.scope == "global") then
            put(s.first, "")
            declare_global(scope, s.target)
          else
            expr(s.target, scope)
          end
          if s.method then
            rename((s.target.last + 2), s.method)
          else
          end
          function_body(s.func, scope, s.method)
        elseif (case_128_ == "callstmt") then
          expr(s.expr, scope, "statement")
        elseif (case_128_ == "return") then
          expressions(s.values, scope)
        elseif (case_128_ == "do") then
          statements(s.body, child(scope))
        elseif (case_128_ == "while") then
          expr(s.cond, scope)
          statements(s.body, child(scope))
        elseif (case_128_ == "repeat") then
          local inner = child(scope)
          statements(s.body, inner)
          expr(s.cond, inner)
        elseif (case_128_ == "if") then
          for _0, b in ipairs(s.branches) do
            expr(b.cond, scope)
            statements(b.body, child(scope))
          end
          if s.otherwise then
            statements(s.otherwise, child(scope))
          else
          end
        elseif (case_128_ == "fornum") then
          local inner = child(scope)
          expr(s.start, scope)
          expr(s.stop, scope)
          if s.step then
            expr(s.step, scope)
          else
          end
          bind(inner, s.name)
          statements(s.body, inner)
        elseif (case_128_ == "forin") then
          local inner = child(scope)
          expressions(s.values, scope)
          for _0, n in ipairs(s.names) do
            bind(inner, n)
          end
          statements(s.body, inner)
        else
          local and_133_ = (nil ~= case_128_)
          if and_133_ then
            local tag = case_128_
            and_133_ = ((tag == "goto") or (tag == "label"))
          end
          if and_133_ then
            local tag = case_128_
            rename((s.first + 1), s.name)
          elseif (case_128_ == "break") then
          else
          end
        end
      end
      return nil
    end
    statements = walk_statements
    return statements(block, {})
  end
  return {transform = transform}
end
package.preload["src.literals"] = package.preload["src.literals"] or function(...)
  local function decode(token, ctx)
    local source = token.text
    if ((source:sub(1, 1) ~= "[") and source:find("\\", 1, true)) then
      local function _67_(c)
        if c:match("^[abfnrtvzux%d\"'\\\r\n]$") then
          return ("\\" .. c)
        else
          return c
        end
      end
      source = source:gsub("\\(.)", _67_)
    else
    end
    local f, err = load(("return " .. source), "=string literal", "t", {})
    if f then
      return f()
    else
      return ctx.fail(token, err)
    end
  end
  local function quoted(token, ctx)
    local s = token.text
    if (s:find("[%z\1-\b\14-\31\127-\255]") or ((s:sub(1, 1) ~= "[") and s:find("\\", 1, true))) then
      local bytes = decode(token, ctx)
      local escaped
      local function _71_(c)
        return string.format("\\%03d", string.byte(c))
      end
      escaped = bytes:gsub("[%z\1-\31\127-\255\"\\]", _71_)
      return ("\"" .. escaped .. "\"")
    else
      return s
    end
  end
  local function number(token, negative_3f, ctx)
    local s = token.text
    local v = tonumber(s)
    local max = (32768 - (1 / 65536))
    local _73_
    if negative_3f then
      _73_ = ((v > 32768) or (v < ( - max)))
    else
      _73_ = ((v > max) or (v < -32768))
    end
    if _73_ then
      ctx.warn(token, "numeric literal overflows PICO-8's 16.16 fixed-point range")
    else
    end
    local hex_3f = s:match("^0[xX]")
    if (hex_3f and not s:find("[.pP]")) then
      return s
    elseif (not hex_3f and not s:find("[eE]") and (v <= 32768)) then
      return s
    else
      local short = tostring(v)
      if ((v <= 32768) and not short:find("[eE]") and (tonumber(short) == v)) then
        return (short:match("^(%d+)%.0$") or short)
      elseif (v == math.huge) then
        return "0"
      else
        local scaled = math.floor(((v % 65536) * 65536))
        return string.format("0x%04x.%04x", math.floor((scaled / 65536)), (scaled % 65536))
      end
    end
  end
  local function rewrite(token, negative_3f, ctx)
    if (token.kind == "string") then
      return quoted(token, ctx)
    else
      return number(token, negative_3f, ctx)
    end
  end
  return {rewrite = rewrite, decode = decode}
end
package.preload["src.codegen"] = package.preload["src.codegen"] or function(...)
  local function needs_space(left, right)
    local a = left:sub(-1)
    local b = right:sub(1, 1)
    return ((a:match("[%w_]") and b:match("[%w_]")) or (a:match("[%d.]") and (b == ".")) or ((a == ".") and b:match("%d")) or ((a == "-") and (b == "-")) or ((a == "[") and b:match("[%[=]")) or (a:match("[<>=~/^:+*%%&|\\%-]") and b:match("[<>=~/^:+*%%&|\\%-]")))
  end
  local function emit(tokens, _3fkeep_spacing)
    local parts = {}
    local prev = nil
    for _, tok in ipairs(tokens) do
      if ((tok.kind ~= "eof") and (tok.text ~= "")) then
        if (prev and (tok.line > prev.end_line)) then
          table.insert(parts, ("\n" .. string.rep(" ", (tok.col - 1))))
        elseif (prev and ((_3fkeep_spacing and (tok.col > prev.end_col)) or needs_space(prev.text, tok.text))) then
          table.insert(parts, " ")
        else
        end
        table.insert(parts, tok.text)
        prev = tok
      else
      end
    end
    return table.concat(parts)
  end
  return {emit = emit}
end
local _local_175_ = require("src.bundler")
local compile = _local_175_.compile
local usage = "usage: phase8 <entry.lua> -o <out.lua> [--path <dir>] [--shims] [--lowercase] [--no-bundle]\n       phase8 run <entry>"
local function die(msg)
  return error(("phase8:1:1: error: " .. msg), 0)
end
local function main(args)
  local entry = nil
  local output = nil
  local i = 1
  local opts = {paths = {}}
  while (i <= #args) do
    do
      local a = args[i]
      if ((a == "-o") or (a == "--path")) then
        i = (i + 1)
        local v = args[i]
        if (not v or (v:sub(1, 1) == "-")) then
          die((a .. " needs a path"))
        else
        end
        if (a == "-o") then
          output = v
        else
          table.insert(opts.paths, v)
        end
      elseif (a == "--shims") then
        opts.shims = true
      elseif (a == "--lowercase") then
        opts.lowercase = true
      elseif (a == "--no-bundle") then
        opts.no_bundle = true
      else
        local _ = a
        if (a:sub(1, 1) == "-") then
          die(("unknown option: " .. a))
        elseif entry then
          die(("unexpected argument: " .. a))
        else
          entry = a
        end
      end
    end
    i = (i + 1)
  end
  if not (entry and output) then
    die(usage)
  else
  end
  local code, warnings = compile(entry, opts)
  for _, msg in ipairs(warnings) do
    io.stderr:write(msg, "\n")
  end
  local f, err = io.open(output, "wb")
  if not f then
    die(err)
  else
  end
  local ok, write_err = f:write(code)
  local closed, close_err = f:close()
  if not (ok and closed) then
    return die((write_err or close_err))
  else
    return nil
  end
end
if ((1 == #arg) and ((arg[1] == "--help") or (arg[1] == "-h"))) then
  return print(usage)
elseif (arg[1] == "run") then
  if (2 ~= #arg) then
    io.stderr:write(usage, "\n")
    return os.exit(2)
  else
    local quoted = string.gsub(arg[2], "'", "'\\''")
    local ok, _, status = os.execute(("phase8-run '" .. quoted .. "'"))
    local function _183_(...)
      if ok then
        return 0
      else
        return (status or 1)
      end
    end
    return os.exit(_183_(...))
  end
else
  local ok, err = pcall(main, arg)
  if not ok then
    io.stderr:write(tostring(err), "\n")
    return os.exit(1)
  else
    return nil
  end
end
