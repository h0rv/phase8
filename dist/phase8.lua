#!/usr/bin/env lua
package.preload["src.bundler"] = package.preload["src.bundler"] or function(...)
  local _local_24_ = require("src.lexer")
  local lex = _local_24_.lex
  local _local_85_ = require("src.parser")
  local parse = _local_85_.parse
  local _local_205_ = require("src.transform")
  local transform = _local_205_.transform
  local callbacks = _local_205_.callbacks
  local _local_208_ = require("src.codegen")
  local emit = _local_208_.emit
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
        local _212_
        do
          local effect = false
          for _, v in ipairs(stmt.values) do
            effect = (effect or not ((v.tag == "name") or (v.tag == "nil") or (v.tag == "number") or (v.tag == "string") or (v.tag == "boolean") or (v.tag == "function")))
          end
          _212_ = effect
        end
        if _212_ then
          warn(tok, "the cartridge ignores this final return; its expression will not run")
        else
        end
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
    for word in string.gmatch("abs add all assert atan2 band bnot bor btn btnp bxor camera cartdata ceil chr circ circfill clip cls cocreate color coresume cos costatus count cstore cursor del deli dget dir dset extcmd fget fillp flip flr foreach fset getmetatable inext ipairs line load ls lshr map mapdraw max memcpy memset menuitem mget mid min mset music next ord oval ovalfill pack pairs pal palt peek peek2 peek4 pget poke poke2 poke4 print printh pset rawequal rawget rawlen rawset rect rectfill reload reset rnd rotl rotr rrect rrectfill run select serial setmetatable sfx sget sgn shl shr sin split spr sqrt srand sset sspr stat stop sub t time tline tonum tostr trace type unpack yield", "%S+") do
      exact[word] = true
    end
    for name in pairs(callbacks) do
      exact[name] = true
    end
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
      local function _222_(t, k, v)
        rawset(t, k, v)
        retry = true
        return nil
      end
      members = setmetatable({}, {__newindex = _222_})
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
        local _225_
        if opts.lowercase then
          _225_ = base:lower()
        else
          _225_ = base
        end
        return allocate(_225_, true)
      end
      local function rename(name)
        if (not opts.lowercase and not keywords[name]) then
          return name
        else
          local or_227_ = names[name]
          if not or_227_ then
            local id = allocate(name:lower(), false, name)
            names[name] = id
            or_227_ = id
          end
          return or_227_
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
          local or_236_ = modules[dep]
          if not or_236_ then
            local id = fresh(("_m_" .. name:gsub("[^%w_]", "_")))
            local body, dots_3f = visit(dep, false)
            modules[dep] = id
            local _238_
            if dots_3f then
              _238_ = "..."
            else
              _238_ = ""
            end
            local _240_
            if dots_3f then
              _240_ = string.format("%q", name)
            else
              _240_ = ""
            end
            table.insert(chunks, ("local " .. id .. " = (function(" .. _238_ .. ")\n" .. body .. "\nend)(" .. _240_ .. ")"))
            or_236_ = id
          end
          return or_236_
        end
        local function _242_()
          concat_3f = true
          return nil
        end
        transform(block, tokens, {entry = entry_3f, warn = warn, fail = fail, rename = rename, fresh = fresh, members = members, shims = opts.shims, require_module = (not opts.no_bundle and import), concat_name = concat_name, use_concat = _242_})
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
  local pairs_of_symbols = {["+="] = true, [".."] = true, ["=="] = true, ["~="] = true, ["<="] = true, [">="] = true, ["//"] = true, ["<<"] = true, [">>"] = true, ["::"] = true}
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
  local compound = {["+="] = "+", ["-="] = "-", ["*="] = "*", ["/="] = "/", ["\\="] = "//", ["%="] = "%", ["^="] = "^", ["..="] = "..", ["&="] = "&", ["|="] = "|", ["^^="] = "~", ["<<="] = "<<", [">>="] = ">>"}
  local function parse(tokens, _3fpico)
    local rewrites = {}
    local line_limit = nil
    local eof = tokens[#tokens]
    local function mark(n)
      table.insert(rewrites, n)
      return n
    end
    local i = 1
    local loops = 0
    local allow_dots = true
    local function peek(_3fahead)
      local t = tokens[math.min((i + (_3fahead or 0)), #tokens)]
      if (line_limit and (t.line > line_limit)) then
        return eof
      else
        return t
      end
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
      return ((t.kind == "name") or (t.text == "global") or (not _3fpico and (t.text == "goto")))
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
              if _3fpico then
                fail("named varargs are not supported in PICO-8")
              else
              end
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
    local function _40_(_3fminimum)
      local first = i
      local left
      if unary[text()] then
        local t = peek()
        local op = take()
        local _
        if (_3fpico and (op == "~") and (t.start ~= t.stop)) then
          _ = fail("'^^' is a binary operator", first)
        else
          _ = nil
        end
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
        local function _43_()
          if ((op == "..") or (op == "^")) then
            return p
          else
            return (p + 1)
          end
        end
        right = expr(_43_())
        left = node("binary", first, {op = op, operator = operator, left = left, right = right})
      end
      return left
    end
    expr = _40_
    local function attr()
      if eat("<") then
        if _3fpico then
          fail("declaration attributes are not supported in PICO-8", (i - 1))
        else
        end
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
        local _51_
        if star then
          _51_ = true
        else
          _51_ = nil
        end
        return node(scope, first, {names = names, values = vals, attr = a, star = _51_})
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
    local function short_3f(first, cond)
      return (_3fpico and (cond.tag == "paren") and (peek().kind ~= "eof") and (tokens[first].line == peek().line))
    end
    local function then_keyword()
      if (_3fpico and eat("do")) then
        return mark(node("then-keyword", (i - 1), {}))
      else
        return need("then")
      end
    end
    local function ifstmt(first)
      local cond = expr()
      local short = ((text() ~= "then") and (text() ~= "do") and short_3f(first, cond))
      local old = line_limit
      if short then
        line_limit = tokens[first].line
      else
        then_keyword()
      end
      local branches = {{cond = cond, body = block()}}
      while (not short and eat("elseif")) do
        local c = expr()
        then_keyword()
        table.insert(branches, {cond = c, body = block()})
      end
      if (short and (text() == "elseif")) then
        fail("elseif in shorthand if is unsupported")
      else
      end
      local otherwise
      if eat("else") then
        otherwise = block()
      else
        otherwise = nil
      end
      if short then
        line_limit = old
      else
        need("end")
      end
      local n = node("if", first, {branches = branches, otherwise = otherwise})
      if short then
        mark(n)
      else
      end
      return n
    end
    local function whilestmt(first)
      local cond = expr()
      local short = ((text() ~= "do") and short_3f(first, cond))
      local old = line_limit
      if short then
        line_limit = tokens[first].line
      else
        need("do")
      end
      local body = loop_body()
      if short then
        line_limit = old
      else
        need("end")
      end
      local n = node("while", first, {cond = cond, body = body})
      if short then
        mark(n)
      else
      end
      return n
    end
    local function printstmt(first)
      local old = line_limit
      line_limit = tokens[first].line
      local vals
      if (peek().kind == "eof") then
        vals = {}
      else
        vals = exprs()
      end
      if (peek().kind ~= "eof") then
        fail("'?' must end the line")
      else
      end
      line_limit = old
      return mark(node("shortprint", first, {values = vals}))
    end
    local function target(e)
      if not ((e.tag == "name") or (e.tag == "field") or (e.tag == "index")) then
        fail("invalid assignment target", e.first)
      else
      end
      return e
    end
    local function can_take_call_3f(e)
      local tail = e
      while ((tail.tag == "binary") or (tail.tag == "unary")) do
        tail = tail.right
      end
      return ((tail.tag == "name") or (tail.tag == "field") or (tail.tag == "index") or (tail.tag == "call") or (tail.tag == "paren"))
    end
    local function reject_plus_equals(lhs)
      local rhs = peek(1)
      local after = peek(2)
      local simple = ((lhs.tag == "name") and (rhs.kind == "number") and ((after.kind == "eof") or (after.text == ";") or terminator[after.text]))
      local hint
      if simple then
        hint = string.format("use '%s = %s + %s' in Lua", lhs.name, lhs.name, rhs.text)
      else
        hint = "use an explicit assignment in Lua"
      end
      return fail(("'+=' is PICO-8 shorthand; " .. hint))
    end
    local function assign_or_call(first)
      local e = prefix()
      if (_3fpico and compound[text()]) then
        local lhs = target(e)
        local operator = i
        local old = line_limit
        if (tokens[first].line ~= peek().line) then
          fail("compound assignment must occupy one line")
        else
        end
        local op = compound[take()]
        line_limit = tokens[first].line
        local rhs = expr()
        line_limit = old
        if (not old and (text() == "(") and can_take_call_3f(rhs)) then
          fail("ambiguous call after compound assignment; use a semicolon")
        else
        end
        return mark(node("compound", first, {lhs = lhs, operator = operator, op = op, rhs = rhs}))
      elseif ((e.tag == "call") and (text() ~= ",") and (text() ~= "=")) then
        return node("callstmt", first, {expr = e})
      else
        local targets = {target(e)}
        if (not _3fpico and (text() == "+=")) then
          reject_plus_equals(e)
        else
        end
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
        local and_73_ = not _3fpico and (text() == "global")
        if and_73_ then
          local t = peek(1)
          and_73_ = (identifier_3f(t) or (t.text == "*") or (t.text == "<") or (t.text == "function"))
        end
        if and_73_ then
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
          return whilestmt(first)
        elseif (_3fpico and eat("?")) then
          return printstmt(first)
        elseif eat("repeat") then
          local body = loop_body()
          need("until")
          return node("repeat", first, {body = body, cond = expr()})
        elseif eat("return") then
          local _75_
          if (done_3f() or (text() == ";")) then
            _75_ = {}
          else
            _75_ = exprs()
          end
          return node("return", first, {values = _75_})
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
    local function _79_()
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
    block = _79_
    local stmts = block()
    if (peek().kind ~= "eof") then
      fail("unexpected block terminator")
    else
    end
    if _3fpico then
      return stmts, rewrites
    else
      return stmts
    end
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
  local callbacks = {_init = true, _update = true, _update60 = true, _draw = true}
  local function bare(n)
    if (n.tag == "paren") then
      return bare(n.expr)
    else
      return n
    end
  end
  local function entry_bindings(block)
    local visible = {}
    local exported = {}
    local locals = {}
    local function declare(n, private_3f)
      if callbacks[n.name] then
        visible[n.name] = (private_3f and n)
        if private_3f then
          return table.insert(locals, n)
        else
          return nil
        end
      else
        return nil
      end
    end
    local function define(n)
      if ((n.tag == "name") and callbacks[n.name]) then
        exported[n.name] = visible[n.name]
        return nil
      else
        return nil
      end
    end
    for _, s in ipairs(block) do
      local case_102_ = s.tag
      if (case_102_ == "funcstmt") then
        if s.scope then
          declare(s.target, (s.scope == "local"))
        else
        end
        if not s.method then
          define(s.target)
        else
        end
      else
        local and_105_ = (nil ~= case_102_)
        if and_105_ then
          local tag = case_102_
          and_105_ = ((tag == "local") or (tag == "global") or (tag == "assign"))
        end
        if and_105_ then
          local tag = case_102_
          for i, n in ipairs((s.targets or s.names)) do
            if s.names then
              declare(n, (tag == "local"))
            else
            end
            local v = s.values[i]
            if ((v and (bare(v).tag == "function")) or (not visible[n.name] and ((tag == "assign") or (tag == "global")))) then
              define(n)
            else
            end
          end
        else
        end
      end
    end
    local private = {}
    for _, n in ipairs(locals) do
      local winner = exported[n.name]
      if (winner and (n.first < winner.first)) then
        private[n] = true
      else
      end
    end
    return exported, private
  end
  local namespaces = {button = {name = "button", fields = {down = 3, left = 0, o = 4, right = 1, up = 2, x = 5}}, screen = {name = "screen", fields = {height = 128, width = 128}}, palette = {name = "palette", fields = {black = 0, blue = 12, brown = 4, dark_blue = 1, dark_gray = 5, dark_green = 3, dark_purple = 2, green = 11, lavender = 13, light_gray = 6, orange = 9, peach = 15, pink = 14, red = 8, white = 7, yellow = 10}}}
  local function owned_namespaces(block)
    local shadowed = {}
    local owned = {}
    for _, s in ipairs(block) do
      local names
      do
        local case_111_ = s.tag
        if ((case_111_ == "local") or (case_111_ == "global")) then
          names = s.names
        elseif (case_111_ == "assign") then
          names = s.targets
        elseif (case_111_ == "funcstmt") then
          names = {s.target}
        else
          local _0 = case_111_
          names = {}
        end
      end
      for _0, n in ipairs(names) do
        if ((n.tag == "name") and namespaces[n.name] and not s.method) then
          local kind = (s.scope or s.tag)
          if (kind == "local") then
            shadowed[n.name] = true
          elseif ((kind == "global") or not shadowed[n.name]) then
            owned[n.name] = true
          else
          end
        else
        end
      end
    end
    return owned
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
    local exported, private
    local function _115_()
      if ctx.entry then
        return block
      else
        return {}
      end
    end
    exported, private = entry_bindings(_115_())
    local function promoted_3f(n)
      return (exported[n.name] == n)
    end
    local function check_env(scope, n)
      if scope._ENV then
        return ctx.fail(tokens[n.first], ("cannot promote " .. n.name .. " through a shadowed _ENV"))
      else
        return nil
      end
    end
    local function global_id(scope, id)
      local env = scope._ENV
      local _117_
      if (env and (env ~= masked_global)) then
        _117_ = env
      else
        _117_ = "_ENV"
      end
      return (_117_ .. "." .. id)
    end
    local function declare_global(scope, n)
      local id = ctx.rename(n.name)
      local old = scope[n.name]
      local masked = ((old == id) or (old == masked_global))
      scope[n.name] = ((masked and masked_global) or false)
      local function _119_()
        if masked then
          return global_id(scope, id)
        else
          return id
        end
      end
      return put(n.first, _119_())
    end
    local function bind(scope, n, _3ffresh)
      local wanted = ctx.rename(n.name)
      local id
      if (_3ffresh or private[n] or (ctx.fresh and native_names[wanted])) then
        id = ctx.fresh(("_p8_" .. wanted))
      else
        id = wanted
      end
      if promoted_3f(n) then
        check_env(scope, n)
      else
      end
      local _122_
      if promoted_3f(n) then
        _122_ = n
      else
        _122_ = id
      end
      scope[n.name] = _122_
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
    local function pico_integer(operand)
      local outer = bare(operand)
      local negative_3f = ((outer.tag == "unary") and (outer.op == "-"))
      local n
      if negative_3f then
        n = bare(outer.right)
      else
        n = outer
      end
      if (n.tag == "number") then
        local text = tokens[n.first].text
        if text:match("^%d+$") then
          local v = tonumber(text)
          local _133_
          if negative_3f then
            _133_ = 32768
          else
            _133_ = 32767
          end
          if (v <= _133_) then
            if negative_3f then
              return ( - v)
            else
              return v
            end
          else
            return nil
          end
        else
          return nil
        end
      else
        return nil
      end
    end
    local function check_arithmetic(n)
      if ((n.op == "+") or (n.op == "-") or (n.op == "*")) then
        local a = pico_integer(n.left)
        local b = (a and pico_integer(n.right))
        if b then
          local result
          do
            local case_139_ = n.op
            if (case_139_ == "+") then
              result = (a + b)
            elseif (case_139_ == "-") then
              result = (a - b)
            elseif (case_139_ == "*") then
              result = (a * b)
            else
              result = nil
            end
          end
          if ((result < -32768) or (result >= 32768)) then
            return ctx.warn(tokens[n.operator], string.format("%d %s %d = %d overflows PICO-8's 16.16 range; rescale the operands to avoid wraparound", a, n.op, b, result))
          else
            return nil
          end
        else
          return nil
        end
      else
        return nil
      end
    end
    local function adapter(n, mode, body)
      local _144_
      if (mode == "statement") then
        _144_ = ";"
      else
        _144_ = ""
      end
      replace(n.callee.first, n.callee.last, (_144_ .. body))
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
        local function _150_()
          if (mode == "statement") then
            return ""
          else
            return id
          end
        end
        return replace(n.first, n.last, _150_())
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
          local function _153_()
            if (mode == "statement") then
              return ""
            else
              local and_151_ = (nil ~= mode)
              if and_151_ then
                local m = mode
                and_151_ = ((m == "prefix") or (m == "callee"))
              end
              if and_151_ then
                local m = mode
                return "({})"
              else
                local _ = mode
                return "{}"
              end
            end
          end
          return replace(n.first, n.last, _153_())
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
    local owned = owned_namespaces(block)
    local function constant_field(ns, n, mode)
      local k = (n.key and bare(n.key))
      local name = (n.name or (k and (k.tag == "string") and literal(k)))
      local id = (name and ns.fields[name])
      local tok
      local _163_
      if k then
        _163_ = k.first
      else
        _163_ = n.last
      end
      tok = tokens[_163_]
      if not name then
        local function _165_()
          if (ns.name == "button") then
            return "button requires a static button name"
          else
            return (ns.name .. " requires a static field name")
          end
        end
        return ctx.fail(tok, _165_())
      elseif not id then
        local _166_
        if (ns.name == "button") then
          _166_ = "unknown named button: "
        else
          _166_ = ("unknown " .. ns.name .. " field: ")
        end
        return ctx.fail(tok, (_166_ .. name))
      elseif (mode == "target") then
        return ctx.fail(tok, ("cannot write a " .. ns.name .. " constant"))
      elseif ((mode == "prefix") or (mode == "callee")) then
        return ctx.fail(tok, ("a " .. ns.name .. " constant is a number, not a table or function"))
      else
        local first = tokens[n.first]
        local last = tokens[n.last]
        if (first.line == last.end_line) then
          first.end_col = last.end_col
        else
        end
        return replace(n.first, n.last, tostring(id))
      end
    end
    local function walk_expr(n, scope, _3fmode)
      local case_170_ = n.tag
      if (case_170_ == "name") then
        local binding = scope[n.name]
        local masked = (binding == masked_global)
        local key = ((not binding or masked) and n.name)
        if key then
          check(key, n)
        else
        end
        if (binding and (binding == exported[n.name])) then
          check_env(scope, n)
        else
        end
        put(n.first, ((key and native[key]) or (masked and global_id(scope, ctx.rename(n.name))) or ((type(binding) == "string") and binding) or ctx.rename(n.name)))
        if (key and namespaces[key] and (binding == nil) and not owned[key] and not scope._ENV) then
          if (_3fmode == "prefix") then
            return namespaces[key]
          else
            return ctx.fail(tokens[n.first], (key .. " is a namespace, not a value"))
          end
        else
          return key
        end
      else
        local and_175_ = (nil ~= case_170_)
        if and_175_ then
          local tag = case_170_
          and_175_ = ((tag == "field") or (tag == "index"))
        end
        if and_175_ then
          local tag = case_170_
          local base = expr(n.base, scope, "prefix")
          if (type(base) == "table") then
            return constant_field(base, n, _3fmode)
          else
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
          end
        elseif (case_170_ == "paren") then
          return expr(n.expr, scope, _3fmode)
        elseif (case_170_ == "call") then
          call(n, scope, _3fmode)
          return nil
        elseif (case_170_ == "function") then
          function_body(n, scope, nil)
          return nil
        elseif (case_170_ == "table") then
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
        elseif (case_170_ == "binary") then
          check_arithmetic(n)
          expr(n.left, scope)
          expr(n.right, scope)
          do
            local case_183_ = n.op
            if (case_183_ == "//") then
              put(n.operator, "\\")
            elseif (case_183_ == "~") then
              put(n.operator, "^^")
            else
            end
          end
          return nil
        elseif (case_170_ == "unary") then
          local function _185_()
            if (n.op == "-") then
              return "negative"
            else
              return nil
            end
          end
          expr(n.right, scope, _185_())
          return nil
        elseif (case_170_ == "string") then
          put(n.first, literals.rewrite(tokens[n.first], false, ctx))
          return nil
        elseif (case_170_ == "number") then
          put(n.first, literals.rewrite(tokens[n.first], (_3fmode == "negative"), ctx))
          return nil
        else
          local _ = case_170_
          return nil
        end
      end
    end
    expr = walk_expr
    local function immediate_function_3f(s, id)
      return (s and (((s.tag == "funcstmt") and not s.scope and not s.method and (s.target.tag == "name") and (s.target.name == id)) or ((s.tag == "assign") and (#s.targets == 1) and (s.targets[1].tag == "name") and (s.targets[1].name == id) and (#s.values == 1) and (bare(s.values[1]).tag == "function"))))
    end
    local function declaration(s, scope, following)
      attr(s.attr, (s.first + 1))
      expressions(s.values, scope)
      local split_3f
      do
        local found = false
        for _, n in ipairs(s.names) do
          found = (found or promoted_3f(n))
        end
        split_3f = found
      end
      local helpers = {}
      for _, n in ipairs(s.names) do
        attr(n.attr, (n.first + 1))
        if (s.tag ~= "local") then
          declare_global(scope, n)
        elseif (split_3f and not promoted_3f(n)) then
          if (n.name == "_ENV") then
            ctx.fail(tokens[n.first], "cannot split a callback declaration with _ENV")
          else
          end
          table.insert(helpers, bind(scope, n, true))
        else
          bind(scope, n)
        end
      end
      if split_3f then
        local function _189_()
          if (#helpers > 0) then
            return ("local " .. table.concat(helpers, ",") .. ";")
          else
            return ""
          end
        end
        put(s.first, _189_())
        if (0 == #s.values) then
          if ((#s.names == 1) and immediate_function_3f(following, s.names[1].name)) then
            replace(s.first, s.last, "")
          else
            put(s.last, (tokens[s.last].text .. "=nil"))
          end
        else
        end
      else
      end
      if (s.tag == "global") then
        local _193_
        if (0 == #s.values) then
          _193_ = s.last
        else
          _193_ = s.first
        end
        return replace(s.first, _193_, "")
      else
        return nil
      end
    end
    local function walk_statements(stmts, scope)
      for i, s in ipairs(stmts) do
        local case_196_ = s.tag
        if ((case_196_ == "global") or (case_196_ == "local")) then
          declaration(s, scope, stmts[(i + 1)])
        elseif (case_196_ == "assign") then
          for _, n in ipairs(s.targets) do
            expr(n, scope, "target")
          end
          expressions(s.values, scope)
        elseif (case_196_ == "funcstmt") then
          if (s.scope == "local") then
            if promoted_3f(s.target) then
              put(s.first, "")
            else
            end
            bind(scope, s.target)
          elseif (s.scope == "global") then
            put(s.first, "")
            declare_global(scope, s.target)
          else
            expr(s.target, scope, "target")
          end
          if s.method then
            rename((s.target.last + 2), s.method)
          else
          end
          function_body(s.func, scope, s.method)
        elseif (case_196_ == "callstmt") then
          expr(s.expr, scope, "statement")
        elseif (case_196_ == "return") then
          expressions(s.values, scope)
        elseif (case_196_ == "do") then
          statements(s.body, child(scope))
        elseif (case_196_ == "while") then
          expr(s.cond, scope)
          statements(s.body, child(scope))
        elseif (case_196_ == "repeat") then
          local inner = child(scope)
          statements(s.body, inner)
          expr(s.cond, inner)
        elseif (case_196_ == "if") then
          for _, b in ipairs(s.branches) do
            expr(b.cond, scope)
            statements(b.body, child(scope))
          end
          if s.otherwise then
            statements(s.otherwise, child(scope))
          else
          end
        elseif (case_196_ == "fornum") then
          local inner = child(scope)
          expr(s.start, scope)
          expr(s.stop, scope)
          if s.step then
            expr(s.step, scope)
          else
          end
          bind(inner, s.name)
          statements(s.body, inner)
        elseif (case_196_ == "forin") then
          local inner = child(scope)
          expressions(s.values, scope)
          for _, n in ipairs(s.names) do
            bind(inner, n)
          end
          statements(s.body, inner)
        else
          local and_202_ = (nil ~= case_196_)
          if and_202_ then
            local tag = case_196_
            and_202_ = ((tag == "goto") or (tag == "label"))
          end
          if and_202_ then
            local tag = case_196_
            rename((s.first + 1), s.name)
          elseif (case_196_ == "break") then
          else
          end
        end
      end
      return nil
    end
    statements = walk_statements
    return statements(block, {})
  end
  return {transform = transform, callbacks = callbacks}
end
package.preload["src.literals"] = package.preload["src.literals"] or function(...)
  local function decode(token, ctx)
    local source = token.text
    if ((source:sub(1, 1) ~= "[") and source:find("\\", 1, true)) then
      local function _86_(c)
        if c:match("^[abfnrtvzux%d\"'\\\r\n]$") then
          return ("\\" .. c)
        else
          return c
        end
      end
      source = source:gsub("\\(.)", _86_)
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
      local function _90_(c)
        return string.format("\\%03d", string.byte(c))
      end
      escaped = bytes:gsub("[%z\1-\31\127-\255\"\\]", _90_)
      return ("\"" .. escaped .. "\"")
    else
      return s
    end
  end
  local function number(token, negative_3f, ctx)
    local s = token.text
    local v = tonumber(s)
    local max = (32768 - (1 / 65536))
    local _92_
    if negative_3f then
      _92_ = ((v > 32768) or (v < ( - max)))
    else
      _92_ = ((v > max) or (v < -32768))
    end
    if _92_ then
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
local _local_246_ = require("src.bundler")
local compile = _local_246_.compile
package.preload["src.importer"] = package.preload["src.importer"] or function(...)
  local _local_257_ = require("src.cartsource")
  local get_source = _local_257_["get-source"]
  local _local_284_ = require("src.picolex")
  local lex = _local_284_.lex
  local _local_299_ = require("src.picorewrite")
  local rewrite = _local_299_.rewrite
  local function convert(file)
    local f = io.open(file, "rb")
    if not f then
      error((file .. ":1:1: error: cannot read input"), 0)
    else
    end
    local bytes, err = f:read("a")
    f:close()
    if not bytes then
      error((file .. ":1:1: error: " .. err), 0)
    else
    end
    local source, line = get_source(bytes, file)
    local tokens, edits = lex(source, file, line)
    local output = rewrite(source, tokens, edits)
    local chunk, syntax_error = load(output, ("@" .. file), "t", {})
    if not chunk then
      error((file .. ":1:1: error: invalid converted Lua: " .. syntax_error), 0)
    else
    end
    return output, {}
  end
  return {convert = convert}
end
package.preload["src.cartsource"] = package.preload["src.cartsource"] or function(...)
  local function fail(file, line, msg)
    return error(string.format("%s:%d:1: error: %s", file, line, msg), 0)
  end
  local function get_source(input, file)
    local ext = file:lower()
    if (ext:match("%.png$") or (input:sub(1, 4) == "\137PNG")) then
      fail(file, 1, "expected a text .p8 cartridge, not a PNG")
    else
    end
    if input:find("\0", 1, true) then
      fail(file, 1, "expected text input")
    else
    end
    if ext:match("%.lua$") then
      return input, 1
    elseif not ext:match("%.p8$") then
      return fail(file, 1, "expected a .p8 cartridge or .lua source file")
    else
      local text
      if (input:sub(1, 3) == string.char(239, 187, 191)) then
        text = input:sub(4)
      else
        text = input
      end
      local start = nil
      local first_line = nil
      local end_pos = nil
      local pos = 1
      local line = 1
      while (not end_pos and (pos <= #text)) do
        local nl = (text:find("[\r\n]", pos) or (#text + 1))
        local body = text:sub(pos, (nl - 1))
        local next_pos
        local _250_
        if (text:sub(nl, (nl + 1)) == "\r\n") then
          _250_ = 2
        else
          _250_ = 1
        end
        next_pos = (nl + _250_)
        if ((line == 1) and not body:match("^pico%-8 cartridge //")) then
          fail(file, line, "missing PICO-8 text cartridge header")
        else
        end
        do
          local section = body:match("^__([%w_:.-]+)__[ \t]*$")
          if section then
            if start then
              end_pos = (pos - 1)
            elseif (section == "lua") then
              start = next_pos
              first_line = (line + 1)
            else
            end
          else
          end
        end
        pos = next_pos
        line = (line + 1)
      end
      if not start then
        fail(file, 1, "cartridge has no __lua__ section")
      else
      end
      return text:sub(start, end_pos), first_line
    end
  end
  return {["get-source"] = get_source}
end
package.preload["src.picolex"] = package.preload["src.picolex"] or function(...)
  local keywords = {}
  for word in string.gmatch("and break do else elseif end false for function goto if in local nil not or repeat return then true until while", "%S+") do
    keywords[word] = true
  end
  local symbols = {["!="] = "~=", ["^^"] = "~", ["\\"] = "//"}
  for op in string.gmatch("+ - * / % ^ # & ~ | < > = ( ) { } [ ] ; : , . ? .. ... :: == ~= <= >= << >> += -= *= /= %= ^= &= |= ^^= \\= <<= >>= ..=", "%S+") do
    symbols[op] = op
  end
  local function fixed(base, whole, fraction)
    local n = 0
    for i = 1, #whole do
      n = (((n * base) + tonumber(whole:sub(i, i), base)) % 65536)
    end
    if (n >= 32768) then
      n = (n - 65536)
    else
    end
    local value = n
    local place = 1
    local function _259_()
      if (base == 16) then
        return 4
      else
        return 16
      end
    end
    for i = 1, math.min(#fraction, _259_()) do
      place = (place / base)
      value = (value + (tonumber(fraction:sub(i, i), base) * place))
    end
    if (value == math.floor(value)) then
      return string.format("%d", value)
    else
      return string.match(string.format("%.16f", value), "^(.-[1-9])0*$")
    end
  end
  local function lex(source, file, _3ffirst_line)
    local tokens = {}
    local edits = {}
    local pos = 1
    local line = (_3ffirst_line or 1)
    local col = 1
    local occupied_line = nil
    local function peek()
      return source:sub(pos, pos)
    end
    local function at_3f(pattern)
      return string.match(peek(), pattern)
    end
    local function skip(n)
      pos = (pos + n)
      col = (col + n)
      return nil
    end
    local function take(pattern)
      local s = source:match(pattern, pos)
      if s then
        skip(#s)
      else
      end
      return s
    end
    local function advance()
      local c = peek()
      skip(1)
      if ((c == "\n") or (c == "\r")) then
        local _262_
        if (c == "\n") then
          _262_ = "\r"
        else
          _262_ = "\n"
        end
        if (peek() == _262_) then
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
    local function long_body(opener, what)
      local close = ("]" .. opener:sub(2, -2) .. "]")
      local finish = source:find(close, (pos + #opener), true)
      if not finish then
        fail(line, col, ("unfinished long " .. what))
      else
      end
      while (pos < finish) do
        advance()
      end
      return skip(#close)
    end
    local function quoted(delimiter, l, c)
      skip(1)
      while (peek() ~= delimiter) do
        local ch = peek()
        if ((ch == "") or (ch == "\r") or (ch == "\n")) then
          fail(l, c, "unfinished string")
        elseif (ch == "\\") then
          local el = line
          local ec = col
          skip(1)
          if take("^[abfnrtv\"'\\]") then
          elseif take("^x%x%x") then
          elseif take("^z") then
            while at_3f("%s") do
              advance()
            end
          elseif at_3f("%d") then
            if (tonumber(take("^%d%d?%d?")) > 255) then
              fail(el, ec, "decimal escape exceeds 255")
            else
            end
          elseif at_3f("[\r\n]") then
            advance()
          elseif (peek() == "") then
            fail(l, c, "unfinished string")
          else
            fail(el, ec, ("unsupported or invalid string escape \\" .. peek()))
          end
        else
          advance()
        end
      end
      return skip(1)
    end
    local function numeral(l, c)
      local prefix = take("^0[xXbB]")
      local base
      if not prefix then
        base = 10
      elseif (prefix:lower() == "0x") then
        base = 16
      else
        base = 2
      end
      local digits
      if (base == 16) then
        digits = "^%x+"
      elseif (base == 2) then
        digits = "^[01]+"
      else
        digits = "^%d+"
      end
      local whole = (take(digits) or "")
      local fraction = ((take("^%.") and take(digits)) or "")
      if (((whole == "") and (fraction == "")) or at_3f("[%d.]") or source:match("^[eEpP][+-]?%d", pos)) then
        fail(l, c, "malformed or unsupported number")
      else
      end
      return (prefix and fixed(base, whole, fraction))
    end
    while (pos <= #source) do
      local start = pos
      local l = line
      local c = col
      local ch = peek()
      local pair = source:sub(pos, (pos + 1))
      local triple = source:sub(pos, (pos + 2))
      local function emit(kind, _3ftext)
        return table.insert(tokens, {kind = kind, text = (_3ftext or source:sub(start, (pos - 1))), file = file, start = start, stop = (pos - 1), line = l, col = c, end_line = line, end_col = col})
      end
      if ch:match("%s") then
        advance()
      elseif ((ch == "#") and (occupied_line ~= line) and (string.lower(source:sub(pos, (pos + 7))) == "#include") and source:match("^[ \t]", (pos + 8))) then
        fail(l, c, "unsupported #include directive; supply the expanded source")
      elseif ((pair == "--") or (pair == "//")) then
        skip(2)
        local opener = ((pair == "--") and source:match("^%[=*%[", pos))
        if opener then
          long_body(opener, "comment")
        else
          local rest = (take("^[^\r\n]+") or "")
          if (pair == "//") then
            local _273_
            if (source:sub((start - 1), (start - 1)) == "-") then
              _273_ = " -- "
            else
              _273_ = "-- "
            end
            table.insert(edits, {first = start, last = (pos - 1), text = (_273_ .. rest)})
          else
          end
        end
      elseif ch:match("[%a_]") then
        local word = take("^[%w_]+")
        local _277_
        if keywords[word] then
          _277_ = "keyword"
        else
          _277_ = "name"
        end
        emit(_277_, word)
      elseif (ch:match("%d") or pair:match("^%.%d")) then
        emit("number", numeral(l, c))
      elseif ((ch == "\"") or (ch == "'")) then
        quoted(ch, l, c)
        emit("string")
      elseif ((ch == "[") and ((pair == "[[") or (pair == "[="))) then
        local opener = source:match("^%[=*%[", pos)
        if not opener then
          fail(l, c, "invalid long string delimiter")
        else
        end
        long_body(opener, "string")
        emit("string")
      elseif ((triple == ">>>") or (triple == "<<>") or (triple == ">><")) then
        fail(l, c, ("unsupported operator " .. triple))
      else
        local op
        if symbols[triple] then
          op = triple
        elseif symbols[pair] then
          op = pair
        else
          op = ch
        end
        local text = symbols[op]
        if not text then
          fail(l, c, ("unsupported symbol " .. string.format("%q", ch)))
        else
        end
        skip(#op)
        emit("symbol", text)
      end
      if not ch:match("%s") then
        occupied_line = line
      else
      end
    end
    table.insert(tokens, {kind = "eof", text = "", file = file, start = pos, stop = (pos - 1), line = line, col = col, end_line = line, end_col = col})
    return tokens, edits
  end
  return {lex = lex}
end
package.preload["src.picorewrite"] = package.preload["src.picorewrite"] or function(...)
  local _local_285_ = require("src.parser")
  local parse = _local_285_.parse
  local function rewrite(source, tokens, edits)
    local _, nodes = parse(tokens, true)
    local spellings = {}
    local occupied = {}
    for i, t in ipairs(tokens) do
      occupied[t.text] = true
      local next_token = tokens[(i + 1)]
      local _286_
      if ((t.kind == "number") and (t.text:sub(1, 1) == "-")) then
        if (next_token and (next_token.text == "(")) then
          _286_ = (" " .. t.text)
        else
          _286_ = ("(" .. t.text .. ")")
        end
      elseif ((t.kind == "number") and next_token and (next_token.start == (t.stop + 1)) and next_token.text:match("^[%a_]")) then
        _286_ = (t.text .. " ")
      else
        _286_ = t.text
      end
      spellings[i] = _286_
    end
    local function temp(role)
      local n = ("__p8_" .. role)
      while occupied[n] do
        n = (n .. "_")
      end
      return n
    end
    local base = temp("base")
    local key = temp("key")
    local function prepend(i, text)
      spellings[i] = (text .. spellings[i])
      return nil
    end
    local function append(i, text)
      spellings[i] = (spellings[i] .. text)
      return nil
    end
    local function compound(s)
      local lhs = s.lhs
      local simple = (lhs.tag == "name")
      local slot
      if simple then
        slot = lhs.name
      elseif (lhs.tag == "field") then
        slot = (base .. "." .. lhs.name)
      else
        slot = (base .. "[" .. key .. "]")
      end
      if not simple then
        prepend(lhs.first, (" do local " .. base .. "="))
        local sep = (lhs.base.last + 1)
        if (lhs.tag == "field") then
          spellings[sep] = ("; " .. base .. ".")
        else
          spellings[sep] = ("; local " .. key .. "=")
          spellings[lhs.last] = ("; " .. slot)
        end
      else
      end
      spellings[s.operator] = (" = " .. slot .. " " .. s.op .. " (")
      local function _292_()
        if simple then
          return ");"
        else
          return ") end;"
        end
      end
      return append(s.last, _292_())
    end
    for _0, s in ipairs(nodes) do
      local t = tokens[s.first]
      local last = tokens[s.last]
      if ((last.end_line or last.line) > t.line) then
        error(string.format("%s:%d:%d: error: shorthand must occupy one line", t.file, t.line, t.col), 0)
      else
      end
      local case_294_ = s.tag
      if (case_294_ == "compound") then
        compound(s)
      elseif (case_294_ == "shortprint") then
        spellings[s.first] = " print("
        append(s.last, ");")
      elseif (case_294_ == "then-keyword") then
        spellings[s.first] = "then"
      elseif (case_294_ == "if") then
        append(s.branches[1].cond.last, " then ")
        append(s.last, " end;")
      elseif (case_294_ == "while") then
        append(s.cond.last, " do ")
        append(s.last, " end;")
      else
      end
    end
    local changes = {}
    for _0, e in ipairs(edits) do
      local text
      if ((e.first > 1) and (source:sub((e.first - 1), (e.first - 1)) == "-") and (e.text:sub(1, 2) == "--")) then
        text = (" " .. e.text)
      else
        text = e.text
      end
      table.insert(changes, {first = e.first, last = e.last, text = text})
    end
    for i, t in ipairs(tokens) do
      local text = spellings[i]
      if (source:sub(t.start, t.stop) ~= text) then
        table.insert(changes, {first = t.start, last = t.stop, text = text})
      else
      end
    end
    local function _298_(a, b)
      return (a.first < b.first)
    end
    table.sort(changes, _298_)
    local out = {}
    local pos = 1
    for _0, e in ipairs(changes) do
      table.insert(out, source:sub(pos, (e.first - 1)))
      table.insert(out, e.text)
      pos = (e.last + 1)
    end
    table.insert(out, source:sub(pos))
    return table.concat(out)
  end
  return {rewrite = rewrite}
end
local _local_303_ = require("src.importer")
local convert = _local_303_.convert
local usage = "usage: phase8 <entry.lua> [-o <out.lua>] [--path <dir>] [--shims] [--lowercase] [--no-bundle]\n       phase8 <cart.p8|source.pico.lua> [-o <out.lua>]\n       phase8 --to-lua <source.lua> [-o <out.lua>]\n       phase8 init LANGUAGE\n       phase8 completions SHELL\n       phase8 editor\n       phase8 build\n       phase8 types\n       phase8 run [entry]\n       phase8 dev [--terminal] [entry]"
local function die(msg)
  return error(("phase8:1:1: error: " .. msg), 0)
end
local function main(args)
  local entry = nil
  local output = nil
  local reverse = false
  local i = 1
  local opts = {paths = {}}
  while (i <= #args) do
    do
      local a = args[i]
      if ((a == "-o") or (a == "--path")) then
        i = (i + 1)
        local v = args[i]
        if (not v or ((v:sub(1, 1) == "-") and not ((a == "-o") and (v == "-")))) then
          die((a .. " needs a path"))
        else
        end
        if (a == "-o") then
          output = v
        else
          table.insert(opts.paths, v)
        end
      elseif (a == "--to-lua") then
        reverse = true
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
  if not entry then
    die(usage)
  else
  end
  local path = entry:lower()
  if (path:match("%.p8$") or path:match("%.pico%.lua$") or path:match("%.png$")) then
    reverse = true
  else
  end
  if (reverse and ((#opts.paths > 0) or opts.shims or opts.lowercase or opts.no_bundle)) then
    die("--path, --shims, --lowercase and --no-bundle apply only when compiling to PICO-8")
  else
  end
  if (output == entry) then
    die("input and output must be different files")
  else
  end
  local code, warnings
  if reverse then
    code, warnings = convert(entry)
  else
    code, warnings = compile(entry, opts)
  end
  for _, msg in ipairs(warnings) do
    io.stderr:write(msg, "\n")
  end
  if (not output or (output == "-")) then
    local ok, err = io.stdout:write(code)
    if not ok then
      return die(err)
    else
      return nil
    end
  else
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
end
local function render_sprite_types(editor_3f)
  local input = assert(io.popen("phase8-run --type-fields", "r"))
  local lang = input:read("l")
  local fields
  do
    local tbl_26_ = {}
    local i_27_ = 0
    for line in input:lines() do
      local val_28_
      do
        local name, shape = line:match("^([a-z][a-z0-9_]*) (%a+)$")
        val_28_ = {name, (shape == "array")}
      end
      if (nil ~= val_28_) then
        i_27_ = (i_27_ + 1)
        tbl_26_[i_27_] = val_28_
      else
      end
    end
    fields = tbl_26_
  end
  local ok, _, status = input:close()
  if not ok then
    os.exit((status or 1))
  else
  end
  if editor_3f then
    print(lang)
  else
  end
  if (lang == "fnl") then
    local _320_
    if (#fields > 0) then
      _320_ = " sprites"
    else
      _320_ = ""
    end
    return print(("{:extra-globals \"button screen palette " .. "abs add all assert atan2 band bnot bor btn btnp bxor camera cartdata ceil chr circ circfill clip cls cocreate color coresume cos costatus count cstore cursor del deli dget dir dset extcmd fget fillp flip flr foreach fset getmetatable inext ipairs line load ls lshr map mapdraw max memcpy memset menuitem mget mid min mset music next ord oval ovalfill pack pairs pal palt peek peek2 peek4 pget poke poke2 poke4 print printh pset rawequal rawget rawlen rawset rect rectfill reload reset rnd rotl rotr rrect rrectfill run select serial setmetatable sfx sget sgn shl shr sin split spr sqrt srand sset sspr stat stop sub t time tline tonum tostr trace type unpack yield" .. _320_ .. "\"}"))
  elseif (#fields > 0) then
    local lua_3f = ((lang == "lua") or (lang == "moon") or (lang == "yue"))
    if ((lang == "moon") or (lang == "yue")) then
      io.stderr:write("LuaLS declarations for the generated Lua, not the source language.\n")
    else
    end
    local function _323_()
      if (lang == "ts") then
        return "declare const sprites: {"
      elseif (lang == "tl") then
        return "local record Phase8Sprites"
      elseif (lang == "luau") then
        return "declare sprites: {"
      else
        local _0 = lang
        return "---@meta\n\n---@class (exact) Phase8Sprites"
      end
    end
    print(_323_())
    for _0, _324_ in ipairs(fields) do
      local name = _324_[1]
      local tiled_3f = _324_[2]
      local t
      if not tiled_3f then
        t = "number"
      elseif ((lang == "tl") or (lang == "luau")) then
        t = "{number}"
      else
        t = "number[]"
      end
      local function _331_()
        if lua_3f then
          return ("---@field " .. name .. " " .. t)
        else
          local _326_
          if (lang == "ts") then
            _326_ = ";"
          elseif (lang == "luau") then
            _326_ = ","
          else
            local _1 = lang
            _326_ = ""
          end
          return ("  " .. name .. ": " .. t .. _326_)
        end
      end
      print(_331_())
    end
    local function _332_()
      if (lang == "tl") then
        return "end\nglobal sprites: Phase8Sprites"
      elseif (lang == "ts") then
        return "};"
      elseif (lang == "luau") then
        return "}"
      else
        local _0 = lang
        return "---@type Phase8Sprites\nsprites = nil"
      end
    end
    return print(_332_())
  else
    return nil
  end
end
package.preload["src.resources"] = package.preload["src.resources"] or function(...)
  return {["bindings/fennel/phase8.lua"] = "-- fennel-ls docset, not game code. Install as\n-- ${XDG_DATA_HOME:-$HOME/.local/share}/fennel-ls/docsets/phase8.lua\n-- and enable :libraries {:phase8 true} in flsproject.fnl.\nlocal function constant(binding, value, doc)\n   return {\n      binding = binding,\n      definition = value,\n      metadata = {['fls/itemKind'] = 'Constant', ['fnl/docstring'] = doc},\n   }\nend\n\nlocal function button(name, value)\n   return constant('button.' .. name, value, 'Button ID ' .. value .. '.')\nend\n\nlocal palette = {}\nlocal colors = {\n   'black', 'dark_blue', 'dark_purple', 'dark_green', 'brown', 'dark_gray', 'light_gray', 'white',\n   'red', 'orange', 'yellow', 'green', 'blue', 'lavender', 'pink', 'peach',\n}\nfor index = 1, #colors do\n   local name = colors[index]\n   palette[name] = constant('palette.' .. name, index - 1, 'Color index ' .. (index - 1) .. '.')\nend\n\nreturn {\n   palette = {\n      binding = 'palette',\n      metadata = {['fls/itemKind'] = 'Module', ['fnl/docstring'] = 'Default PICO-8 colors.'},\n      fields = palette,\n   },\n   screen = {\n      binding = 'screen',\n      metadata = {['fls/itemKind'] = 'Module', ['fnl/docstring'] = 'Screen dimensions in pixels.'},\n      fields = {\n         width = constant('screen.width', 128, 'Screen width in pixels.'),\n         height = constant('screen.height', 128, 'Screen height in pixels.'),\n      },\n   },\n   button = {\n      binding = 'button',\n      metadata = {['fls/itemKind'] = 'Module', ['fnl/docstring'] = 'Button IDs for btn and btnp.'},\n      fields = {\n         left = button('left', 0),\n         right = button('right', 1),\n         up = button('up', 2),\n         down = button('down', 3),\n         o = button('o', 4),\n         x = button('x', 5),\n      },\n   },\n}\n", ["bindings/lua/phase8.config.d.lua"] = "---@meta\n\n---@class (exact) Phase8Asset\n---@field name string Unique sprite name matching `[a-z][a-z0-9_]*`, not a Lua keyword.\n---@field file string Source PNG path.\n---@field region? [integer, integer, integer, integer] Source rectangle in pixels: nonnegative x and y, then positive width and height.\n---@field tile? integer|[integer, integer] Positive tile size in pixels: a square side or {width, height}.\n---@field at? integer First sprite index (0 to 255).\n---@field replace? boolean Allow an occupied slot to be overwritten. Requires `at` when true.\n\n---@class (exact) Phase8PresetProcessor\n---@field preset 'shrinko8'\n---@field args? string[] If supplied, must include standalone `{input}` and `{output}` arguments.\n\n---@class (exact) Phase8CommandProcessor\n---@field command string Executable name or path.\n---@field args? string[] Defaults to `{'{input}', '{output}'}`. Both placeholders must be standalone arguments.\n\n---@class (exact) Phase8Tools\n---@field shrinko8? string\n---@field player? string\n---@field fennel? string\n---@field tl? string\n---@field moonc? string\n---@field yue? string\n---@field darklua? string\n---@field tstl? string\n\n---@class (exact) Phase8Config\n---@field entry string Entry file. Relative paths start at the config directory.\n---@field output? string Output .p8 path. Do not combine with `output_dir`.\n---@field output_dir? string Write game.p8 in this directory.\n---@field cartridge? string Base .p8 text cartridge supplying existing assets.\n---@field assets? Phase8Asset[] PNG imports in allocation order.\n---@field paths? string[] Extra module search paths.\n---@field bundle? boolean Bundle modules (default true).\n---@field shims? boolean Include compatibility helpers.\n---@field lowercase? boolean Lowercase identifiers.\n---@field stats? boolean Report cartridge statistics.\n---@field lint? boolean Run shrinko8 lint. Only with implicit shrinko8 or the preset without `args`.\n---@field minify? boolean Run shrinko8 safe minification. Same restrictions as `lint`.\n---@field processor? 'none'|'shrinko8'|string|Phase8PresetProcessor|Phase8CommandProcessor A preset, executable name or path, or processor table.\n---@field tools? Phase8Tools Executable names or paths.\n", ["bindings/lua/pico8.lua"] = "---@meta\n\n---@class (exact) Phase8Button\n---@field left 0\n---@field right 1\n---@field up 2\n---@field down 3\n---@field o 4\n---@field x 5\n---@type Phase8Button\nbutton = nil\n\n---@class (exact) Phase8Screen\n---@field width 128\n---@field height 128\n---@type Phase8Screen\nscreen = nil\n\n---@class (exact) Phase8Palette\n---@field black 0\n---@field dark_blue 1\n---@field dark_purple 2\n---@field dark_green 3\n---@field brown 4\n---@field dark_gray 5\n---@field light_gray 6\n---@field white 7\n---@field red 8\n---@field orange 9\n---@field yellow 10\n---@field green 11\n---@field blue 12\n---@field lavender 13\n---@field pink 14\n---@field peach 15\n---@type Phase8Palette\npalette = nil\n\n---@param filename string\n---@param breadcrumb? string\n---@param param_str? string\n---@return boolean success\n---@return string? error_message\nfunction load(filename, breadcrumb, param_str) end\n\n---@param directory? string\n---@return string[]? entries\nfunction ls(directory) end\n\n---@param directory? string\n---@return string[]? entries\nfunction dir(directory) end\n\n---@param param_str? string\nfunction run(param_str) end\n\n---@param message? any\nfunction stop(message) end\n\n---@param condition any\n---@param message? string\nfunction assert(condition, message) end\n\n---@overload fun(message?: string, level?: integer): string\n---@param co thread\n---@param message? string\n---@param level? integer\n---@return string traceback\nfunction trace(co, message, level) end\n\nfunction reset() end\n\nfunction flip() end\n\n---@param value? any\n---@param filename? string\n---@param overwrite? boolean\n---@param save_to_desktop? boolean\nfunction printh(value, filename, overwrite, save_to_desktop) end\n\n---@return number seconds\nfunction time() end\n\n---@return number seconds\nfunction t() end\n\n---@overload fun(id: 0|1|7|32|33|34|36|38|39): number\n---@overload fun(id: 4|6|31|124): string\n---@overload fun(id: 30|57|110|120|121): boolean\n---@overload fun(id: 100): string?\n---@param id integer\n---@return number|string|boolean|nil value\nfunction stat(id) end\n\n---@param command string\n---@param p1? number|string\n---@param p2? number\nfunction extcmd(command, p1, p2) end\n\n---@param index integer|nil\n---@param label? string\n---@param callback? fun(buttons: integer): boolean?\nfunction menuitem(index, label, callback) end\n\n---@overload fun(): number, number, number, number\n---@param x number\n---@param y number\n---@param width number\n---@param height number\n---@param intersect? boolean\n---@return number prev_x, number prev_y, number prev_width, number prev_height\nfunction clip(x, y, width, height, intersect) end\n\n---@param x number\n---@param y number\n---@param col? number\nfunction pset(x, y, col) end\n\n---@param x number\n---@param y number\n---@return integer colour\nfunction pget(x, y) end\n\n---@param x number\n---@param y number\n---@return integer colour\nfunction sget(x, y) end\n\n---@param x number\n---@param y number\n---@param col? number\nfunction sset(x, y, col) end\n\n---@overload fun(sprite: integer): integer\n---@param sprite integer\n---@param flag integer\n---@return boolean enabled\nfunction fget(sprite, flag) end\n\n---@overload fun(sprite: integer, flags: integer)\n---@param sprite integer\n---@param flag integer\n---@param enabled boolean\nfunction fset(sprite, flag, enabled) end\n\n---@overload fun(value?: any, col?: number): number, number\n---@param value any\n---@param x number\n---@param y number\n---@param col? number\n---@return number max_x, number max_y\nfunction print(value, x, y, col) end\n\n---@param x number\n---@param y number\n---@param col? number\n---@return number prev_x, number prev_y, number prev_col\nfunction cursor(x, y, col) end\n\n---@param col? number\n---@return number previous\nfunction color(col) end\n\n---@param col? number\nfunction cls(col) end\n\n---@overload fun(): number, number\n---@param x number\n---@param y number\n---@return number prev_x, number prev_y\nfunction camera(x, y) end\n\n---@param x number\n---@param y number\n---@param radius number\n---@param col? number\nfunction circ(x, y, radius, col) end\n\n---@param x number\n---@param y number\n---@param radius number\n---@param col? number\nfunction circfill(x, y, radius, col) end\n\n---@param x0 number\n---@param y0 number\n---@param x1 number\n---@param y1 number\n---@param col? number\nfunction oval(x0, y0, x1, y1, col) end\n\n---@param x0 number\n---@param y0 number\n---@param x1 number\n---@param y1 number\n---@param col? number\nfunction ovalfill(x0, y0, x1, y1, col) end\n\n---@overload fun()\n---@overload fun(x: number, y: number, col?: number)\n---@param x0 number\n---@param y0 number\n---@param x1 number\n---@param y1 number\n---@param col? number\nfunction line(x0, y0, x1, y1, col) end\n\n---@param x0 number\n---@param y0 number\n---@param x1 number\n---@param y1 number\n---@param col? number\nfunction rect(x0, y0, x1, y1, col) end\n\n---@param x0 number\n---@param y0 number\n---@param x1 number\n---@param y1 number\n---@param col? number\nfunction rectfill(x0, y0, x1, y1, col) end\n\n---@param x number\n---@param y number\n---@param width number\n---@param height number\n---@param radius? number\n---@param col? number\nfunction rrect(x, y, width, height, radius, col) end\n\n---@param x number\n---@param y number\n---@param width number\n---@param height number\n---@param radius? number\n---@param col? number\nfunction rrectfill(x, y, width, height, radius, col) end\n\n---@overload fun()\n---@overload fun(palette: integer)\n---@overload fun(colours: table<integer, integer>, palette?: integer)\n---@param source integer\n---@param target integer\n---@param palette? integer\n---@return integer previous\nfunction pal(source, target, palette) end\n\n---@overload fun(): integer\n---@overload fun(mask: integer): integer\n---@param colour integer\n---@param transparent boolean\n---@return boolean previous\nfunction palt(colour, transparent) end\n\n---@param pattern? number\n---@return number previous\nfunction fillp(pattern) end\n\n---@param n integer\n---@param x number\n---@param y number\n---@param width? number\n---@param height? number\n---@param flip_x? boolean\n---@param flip_y? boolean\nfunction spr(n, x, y, width, height, flip_x, flip_y) end\n\n---@param sx number\n---@param sy number\n---@param sw number\n---@param sh number\n---@param dx number\n---@param dy number\n---@param dw? number\n---@param dh? number\n---@param flip_x? boolean\n---@param flip_y? boolean\nfunction sspr(sx, sy, sw, sh, dx, dy, dw, dh, flip_x, flip_y) end\n\n---@param x number\n---@param y number\n---@return integer tile\nfunction mget(x, y) end\n\n---@param x number\n---@param y number\n---@param tile integer\nfunction mset(x, y, tile) end\n\n---@param tile_x? number\n---@param tile_y? number\n---@param sx? number\n---@param sy? number\n---@param tile_w? number\n---@param tile_h? number\n---@param layers? integer\nfunction map(tile_x, tile_y, sx, sy, tile_w, tile_h, layers) end\n\n---@param tile_x? number\n---@param tile_y? number\n---@param sx? number\n---@param sy? number\n---@param tile_w? number\n---@param tile_h? number\n---@param layers? integer\nfunction mapdraw(tile_x, tile_y, sx, sy, tile_w, tile_h, layers) end\n\n---@overload fun(fraction_bits: integer)\n---@param x0 number\n---@param y0 number\n---@param x1 number\n---@param y1 number\n---@param mx number\n---@param my number\n---@param mdx? number\n---@param mdy? number\n---@param layers? integer\nfunction tline(x0, y0, x1, y1, mx, my, mdx, mdy, layers) end\n\n---@overload fun(): integer\n---@param button integer\n---@param player? integer\n---@return boolean held\nfunction btn(button, player) end\n\n---@overload fun(): integer\n---@param button integer\n---@param player? integer\n---@return boolean pressed\nfunction btnp(button, player) end\n\n---@param n integer\n---@param channel? integer\n---@param offset? number\n---@param length? number\n---@return integer? played_on\nfunction sfx(n, channel, offset, length) end\n\n---@param pattern integer\n---@param fade_ms? number\n---@param channel_mask? integer\nfunction music(pattern, fade_ms, channel_mask) end\n\n---@param address integer\n---@param count? integer\n---@return integer ...\nfunction peek(address, count) end\n\n---@param address integer\n---@param count? integer\n---@return integer ...\nfunction peek2(address, count) end\n\n---@param address integer\n---@param count? integer\n---@return number ...\nfunction peek4(address, count) end\n\n---@param address integer\n---@param value integer\n---@param ... integer\nfunction poke(address, value, ...) end\n\n---@param address integer\n---@param value integer\n---@param ... integer\nfunction poke2(address, value, ...) end\n\n---@param address integer\n---@param value number\n---@param ... number\nfunction poke4(address, value, ...) end\n\n---@param dest integer\n---@param source integer\n---@param length integer\nfunction memcpy(dest, source, length) end\n\n---@param dest integer\n---@param value integer\n---@param length integer\nfunction memset(dest, value, length) end\n\n---@overload fun(): integer\n---@param dest integer\n---@param source integer\n---@param length integer\n---@param filename? string\n---@return integer bytes_read\nfunction reload(dest, source, length, filename) end\n\n---@overload fun(): integer\n---@param dest integer\n---@param source integer\n---@param length integer\n---@param filename? string\n---@return integer bytes_written\nfunction cstore(dest, source, length, filename) end\n\n---@param id string\n---@return boolean loaded\nfunction cartdata(id) end\n\n---@param index integer\n---@return number value\nfunction dget(index) end\n\n---@param index integer\n---@param value number\nfunction dset(index, value) end\n\n---@overload fun(channel: 255, delay_us: number): number\n---@param channel integer\n---@param address integer\n---@param length number\n---@return number transferred\nfunction serial(channel, address, length) end\n\n---@generic T\n---@param list T[]\n---@param value T\n---@param index? integer\n---@return T inserted\nfunction add(list, value, index) end\n\n---@generic T\n---@param list T[]\n---@param value T\n---@return T? removed\nfunction del(list, value) end\n\n---@generic T\n---@param list T[]\n---@param index? integer\n---@return T? removed\nfunction deli(list, index) end\n\n---@generic T\n---@param list T[]\n---@param value? T\n---@return integer count\nfunction count(list, value) end\n\n---@generic T\n---@param list T[]\n---@return fun(): T iterator\nfunction all(list) end\n\n---@generic T\n---@param list T[]\n---@param visit fun(value: T)\nfunction foreach(list, visit) end\n\n---@generic K, V\n---@param tbl table<K, V>\n---@param key? K\n---@return K? next_key, V? value\nfunction next(tbl, key) end\n\n---@generic T\n---@param list T[]\n---@param index? integer\n---@return integer? next_index, T? value\nfunction inext(list, index) end\n\n---@generic K, V\n---@param tbl table<K, V>\n---@return fun(state: table<K,V>, key?: K): K, V iterator\n---@return table<K,V> state\n---@return nil initial_key\nfunction pairs(tbl) end\n\n---@generic T\n---@param list T[]\n---@return fun(state: T[], index: integer): integer, T iterator\n---@return T[] state\n---@return integer initial_index\nfunction ipairs(list) end\n\n---@param ... any\n---@return { [integer]: any, n: integer } packed\nfunction pack(...) end\n\n---@generic T\n---@param list T[]\n---@param first? integer\n---@param last? integer\n---@return T ...\nfunction unpack(list, first, last) end\n\n---@overload fun(index: '#', ...: any): integer\n---@param index integer\n---@param ... any\n---@return any ...\nfunction select(index, ...) end\n\n---@generic T: table\n---@param tbl T\n---@param metatable table|nil\n---@return T\nfunction setmetatable(tbl, metatable) end\n\n---@param value any\n---@return any metatable\nfunction getmetatable(value) end\n\n---@generic T: table\n---@param tbl T\n---@param key any\n---@param value any\n---@return T tbl\nfunction rawset(tbl, key, value) end\n\n---@generic K, V\n---@param tbl table<K,V>\n---@param key K\n---@return V? value\nfunction rawget(tbl, key) end\n\n---@param a any\n---@param b any\n---@return boolean equal\nfunction rawequal(a, b) end\n\n---@param value string|table\n---@return integer length\nfunction rawlen(value) end\n\n---@param x? number\n---@param y? number\n---@return number\nfunction max(x, y) end\n\n---@param x? number\n---@param y? number\n---@return number\nfunction min(x, y) end\n\n---@param x? number\n---@param y? number\n---@param z? number\n---@return number\nfunction mid(x, y, z) end\n\n---@param x number\n---@return integer\nfunction flr(x) end\n\n---@param x number\n---@return integer\nfunction ceil(x) end\n\n---@param x number\n---@return number\nfunction abs(x) end\n\n---@param x number\n---@return integer\nfunction sgn(x) end\n\n---@param x number\n---@return number\nfunction sqrt(x) end\n\n---@param turns number\n---@return number\nfunction cos(turns) end\n\n---@param turns number\n---@return number\nfunction sin(turns) end\n\n---@param dx number\n---@param dy number\n---@return number turns\nfunction atan2(dx, dy) end\n\n---@generic T\n---@overload fun(limit?: number): number\n---@param list T[]\n---@return T? value\nfunction rnd(list) end\n\n---@param seed number\nfunction srand(seed) end\n\n---@param x number\n---@param y number\n---@return number\nfunction band(x, y) end\n\n---@param x number\n---@param y number\n---@return number\nfunction bor(x, y) end\n\n---@param x number\n---@param y number\n---@return number\nfunction bxor(x, y) end\n\n---@param x number\n---@return number\nfunction bnot(x) end\n\n---@param x number\n---@param bits integer\n---@return number\nfunction shl(x, bits) end\n\n---@param x number\n---@param bits integer\n---@return number\nfunction shr(x, bits) end\n\n---@param x number\n---@param bits integer\n---@return number\nfunction lshr(x, bits) end\n\n---@param x number\n---@param bits integer\n---@return number\nfunction rotl(x, bits) end\n\n---@param x number\n---@param bits integer\n---@return number\nfunction rotr(x, bits) end\n\n---@param value? any\n---@param flags? integer|boolean\n---@return string\nfunction tostr(value, flags) end\n\n---@param value any\n---@param flags? integer\n---@return number?\nfunction tonum(value, flags) end\n\n---@param first integer\n---@param ... integer\n---@return string\nfunction chr(first, ...) end\n\n---@param text string\n---@param index? integer\n---@param count? integer\n---@return integer? first\n---@return integer ...\nfunction ord(text, index, count) end\n\n---@param text string\n---@param first integer\n---@param last? any\n---@return string\nfunction sub(text, first, last) end\n\n---@overload fun(text: string, separator: string|integer|nil, convert_numbers: false): string[]\n---@param text string\n---@param separator? string|integer\n---@param convert_numbers? boolean\n---@return (number|string)[] fields\nfunction split(text, separator, convert_numbers) end\n\n---@param value any\n---@return string name\nfunction type(value) end\n\n---@param f function\n---@return thread co\nfunction cocreate(f) end\n\n---@param co thread\n---@param ... any\n---@return boolean success\n---@return any ...\nfunction coresume(co, ...) end\n\n---@param co thread\n---@return 'running'|'normal'|'suspended'|'dead' state\nfunction costatus(co) end\n\n---@param ... any\n---@return any ...\nfunction yield(...) end\n", ["bindings/luau/pico8.d.luau"] = "declare clip: (() -> (number, number, number, number)) & ((x: number, y: number, width: number, height: number, intersect: boolean?) -> (number, number, number, number))\ndeclare function cls(color: number?): ()\ndeclare camera: (() -> (number, number)) & ((x: number, y: number) -> (number, number))\ndeclare function cursor(x: number?, y: number?, color: number?): (number, number, number)\ndeclare function color(index: number?): number\ndeclare function pset(x: number, y: number, color: number?): ()\ndeclare function pget(x: number, y: number): number\ndeclare print: ((value: unknown?, color: number?) -> number) & ((value: unknown, x: number, y: number, color: number?) -> number)\ndeclare function fillp(pattern: number?): number\ndeclare pal: ((palette: number?) -> ()) & ((source: number, target: number, palette: number?) -> number) & ((mapping: {number}, palette: number?) -> ())\ndeclare palt: ((mask: number?) -> number) & ((color: number, transparent: boolean) -> boolean)\n\ndeclare line: ((color: number?) -> ()) & ((x: number, y: number, color: number?) -> ()) & ((x0: number, y0: number, x1: number, y1: number, color: number?) -> ())\ndeclare function circ(x: number, y: number, radius: number?, color: number?): ()\ndeclare function circfill(x: number, y: number, radius: number?, color: number?): ()\ndeclare function oval(x0: number, y0: number, x1: number, y1: number, color: number?): ()\ndeclare function ovalfill(x0: number, y0: number, x1: number, y1: number, color: number?): ()\ndeclare function rect(x0: number, y0: number, x1: number, y1: number, color: number?): ()\ndeclare function rectfill(x0: number, y0: number, x1: number, y1: number, color: number?): ()\ndeclare function rrect(x: number, y: number, width: number, height: number, radius: number?, color: number?): ()\ndeclare function rrectfill(x: number, y: number, width: number, height: number, radius: number?, color: number?): ()\n\ndeclare function sget(x: number, y: number): number\ndeclare function sset(x: number, y: number, color: number?): ()\ndeclare fget: ((sprite: number) -> number) & ((sprite: number, flag: number) -> boolean)\ndeclare fset: ((sprite: number, mask: number) -> ()) & ((sprite: number, flag: number, enabled: boolean) -> ())\ndeclare function spr(sprite: number, x: number, y: number, width: number?, height: number?, flipX: boolean?, flipY: boolean?): ()\ndeclare function sspr(sx: number, sy: number, sw: number, sh: number, dx: number, dy: number, dw: number?, dh: number?, flipX: boolean?, flipY: boolean?): ()\ndeclare function mget(x: number, y: number): number\ndeclare function mset(x: number, y: number, sprite: number): ()\ndeclare function map(tileX: number?, tileY: number?, x: number?, y: number?, width: number?, height: number?, layers: number?): ()\ndeclare mapdraw: typeof(map)\ndeclare tline: ((fractionBits: number) -> ()) & ((x0: number, y0: number, x1: number, y1: number, mapX: number, mapY: number, dx: number?, dy: number?, layers: number?) -> ())\n\n-- typeof keeps this declaration compatible with both Luau type solvers.\n-- The new solver infers read-only fields from table.freeze.\ndeclare button: typeof(table.freeze({ left = 0, right = 1, up = 2, down = 3, o = 4, x = 5 }))\ndeclare screen: typeof(table.freeze({ width = 128, height = 128 }))\ndeclare palette: typeof(table.freeze({\n    black = 0, dark_blue = 1, dark_purple = 2, dark_green = 3,\n    brown = 4, dark_gray = 5, light_gray = 6, white = 7,\n    red = 8, orange = 9, yellow = 10, green = 11,\n    blue = 12, lavender = 13, pink = 14, peach = 15,\n}))\ndeclare btn: (() -> number) & ((button: number, player: number?) -> boolean)\ndeclare btnp: (() -> number) & ((button: number, player: number?) -> boolean)\ndeclare function sfx(effect: number, channel: number?, offset: number?, length: number?): number?\ndeclare function music(pattern: number, fade: number?, channels: number?): ()\n\ndeclare function add<T>(list: {T}, item: T, index: number?): T\ndeclare function del<T>(list: {T}, item: T): T?\ndeclare function deli<T>(list: {T}, index: number?): T?\ndeclare function count<T>(list: {T}, item: T?): number\ndeclare function all<T>(list: {T}): () -> T?\ndeclare function foreach<T>(list: {T}, visit: (T) -> ()): ()\n\ndeclare function inext<T>(list: {T}, index: number?): (number?, T)\ndeclare function pack(...: unknown): { [number]: unknown, n: number }\ndeclare function rawlen(value: string | {}): number\n\ndeclare function abs(x: number): number\ndeclare function sgn(x: number): number\ndeclare function flr(x: number): number\ndeclare function ceil(x: number): number\ndeclare function sqrt(x: number): number\ndeclare function sin(turns: number): number\ndeclare function cos(turns: number): number\ndeclare function atan2(dx: number, dy: number): number\ndeclare function min(a: number, b: number): number\ndeclare function max(a: number, b: number): number\ndeclare function mid(a: number, b: number, c: number): number\ndeclare rnd: ((limit: number?) -> number) & (<T>(choices: {T}) -> T?)\ndeclare function srand(seed: number): ()\ndeclare function band(a: number, b: number): number\ndeclare function bor(a: number, b: number): number\ndeclare function bxor(a: number, b: number): number\ndeclare function bnot(x: number): number\ndeclare function shl(x: number, bits: number): number\ndeclare function shr(x: number, bits: number): number\ndeclare function lshr(x: number, bits: number): number\ndeclare function rotl(x: number, bits: number): number\ndeclare function rotr(x: number, bits: number): number\n\ndeclare peek: ((address: number) -> number) & ((address: number, count: number) -> ...number)\ndeclare peek2: ((address: number) -> number) & ((address: number, count: number) -> ...number)\ndeclare peek4: ((address: number) -> number) & ((address: number, count: number) -> ...number)\ndeclare function poke(address: number, value: number, ...: number): ()\ndeclare function poke2(address: number, value: number, ...: number): ()\ndeclare function poke4(address: number, value: number, ...: number): ()\ndeclare function memcpy(destination: number, source: number, bytes: number): ()\ndeclare function memset(address: number, value: number, bytes: number): ()\ndeclare function reload(destination: number?, source: number?, bytes: number?, filename: string?): number\ndeclare function cstore(destination: number?, source: number?, bytes: number?, filename: string?): number\ndeclare function cartdata(id: string): boolean\ndeclare function dget(index: number): number\ndeclare function dset(index: number, value: number): ()\ndeclare function serial(channel: number, address: number, bytes: number?): number\n\ndeclare function tostr(value: unknown?, flags: (number | boolean)?): string\ndeclare function tonum(value: unknown, flags: number?): number?\ndeclare function chr(...: number): string\ndeclare ord: ((text: string, index: number?) -> number?) & ((text: string, index: number?, count: number) -> ...number?)\ndeclare function sub(text: string, first: number, last: (number | boolean)?): string\ndeclare split: ((text: string, separator: (string | number)?, convert: false) -> {string}) & ((text: string, separator: (string | number)?, convert: boolean?) -> {string | number})\n\ndeclare function stat(selector: number): any\ndeclare function t(): number\ndeclare function time(): number\ndeclare function flip(): ()\ndeclare function reset(): ()\ndeclare function run(parameters: string?): ()\ndeclare function stop(message: unknown?): ()\ndeclare function load(filename: string, breadcrumb: string?, parameters: string?): ()\ndeclare function ls(directory: string?): {string}?\ndeclare dir: typeof(ls)\ndeclare trace: ((message: string?, skip: number?) -> string) & ((task: thread, message: string?, skip: number?) -> string)\ndeclare function printh(value: unknown?, filename: string?, overwrite: boolean?, desktop: boolean?): ()\ndeclare function extcmd(command: string, p1: unknown?, p2: unknown?): ()\ndeclare function menuitem(slot: number, label: string?, callback: ((buttons: number) -> ...boolean)?): ()\n\ndeclare function cocreate<A..., R...>(body: (A...) -> R...): thread\ndeclare function coresume(task: thread, ...: any): (boolean, ...any)\ndeclare function costatus(task: thread): string\ndeclare function yield(...: any): ...any\n", ["bindings/teal/pico8.d.tl"] = "global _init: function()\nglobal _update: function()\nglobal _update60: function()\nglobal _draw: function()\n\nglobal type Pico8Print = function(value: any, x_or_col?: number, y?: number, col?: number): number\nglobal type Pico8Load = function(filename: string, breadcrumb?: string, param_str?: string)\n\nlocal record Overloads\n   button: function(): integer\n   button: function(button: number, player?: number): boolean\n   fget: function(sprite: number): integer\n   fget: function(sprite: number, flag: number): boolean\n   fset: function(sprite: number, flags: number)\n   fset: function(sprite: number, flag: number, enabled: boolean)\n   line: function()\n   line: function(x: number, y: number, col?: number)\n   line: function(x0: number, y0: number, x1: number, y1: number, col?: number)\n   pal: function(palette?: number)\n   pal: function(src: number, dst: number, palette?: number): integer\n   pal: function(mapping: {number:number}, palette?: number)\n   palt: function(mask?: number): integer\n   palt: function(col: number, transparent: boolean): boolean\n   rnd: function(limit?: number): number\n   rnd: function<T>(items: {T}): T\n   tline: function(fraction_bits: number)\n   tline: function(x0: number, y0: number, x1: number, y1: number, mx: number, my: number, mdx?: number, mdy?: number, layers?: number)\n   menuitem: function(index: number, label?: string, callback?: function(buttons: integer))\n   menuitem: function(index: number, label: string, callback: function(buttons: integer): boolean)\n   trace: function(message?: string, skip?: number): string\n   trace: function(co: thread, message?: string, skip?: number): string\nend\n\nglobal ls: function(directory?: string): {string}\nglobal dir = ls\nglobal run: function(param_str?: string)\nglobal stop: function(message?: string)\nglobal reset: function()\nglobal flip: function()\nglobal printh: function(value: any, filename?: string, overwrite?: boolean, save_to_desktop?: boolean)\nglobal time: function(): number\nglobal t = time\nglobal stat: function(selector: number): any\nglobal extcmd: function(command: string, p1?: number | string, p2?: number)\nglobal trace = Overloads.trace\n\nglobal camera: function(x?: number, y?: number): number, number\nglobal clip: function(x?: number, y?: number, w?: number, h?: number, intersect?: boolean): number, number, number, number\nglobal cls: function(col?: number)\nglobal color: function(col?: number): integer\nglobal cursor: function(x?: number, y?: number, col?: number): number, number, integer\nglobal pget: function(x: number, y: number): integer\nglobal pset: function(x: number, y: number, col?: number)\nglobal sget: function(x: number, y: number): integer\nglobal sset: function(x: number, y: number, col?: number)\nglobal fget = Overloads.fget\nglobal fset = Overloads.fset\nglobal circ: function(x: number, y: number, radius?: number, col?: number)\nglobal circfill: function(x: number, y: number, radius?: number, col?: number)\nglobal oval: function(x0: number, y0: number, x1: number, y1: number, col?: number)\nglobal ovalfill = oval\nglobal rect: function(x0: number, y0: number, x1: number, y1: number, col?: number)\nglobal rectfill = rect\nglobal rrect: function(x: number, y: number, w: number, h: number, radius?: number, col?: number)\nglobal rrectfill = rrect\nglobal line = Overloads.line\nglobal pal = Overloads.pal\nglobal palt = Overloads.palt\nglobal fillp: function(pattern?: number): number\nglobal spr: function(sprite: number, x: number, y: number, w?: number, h?: number, flip_x?: boolean, flip_y?: boolean)\nglobal sspr: function(sx: number, sy: number, sw: number, sh: number, dx: number, dy: number, dw?: number, dh?: number, flip_x?: boolean, flip_y?: boolean)\n\nglobal add: function<T>(items: {T}, value: T, index?: number): T\nglobal del: function<T>(items: {T}, value: T): T\nglobal deli: function<T>(items: {T}, index?: number): T\nglobal count: function<T>(items: {T}, value?: T): integer\nglobal all: function<T>(items: {T}): function(): T\nglobal foreach: function<T>(items: {T}, visit: function(T))\nglobal inext: function<T>(items: {T}, index?: integer): integer, T\nlocal record Packed\n   {any}\n   n: integer\nend\nglobal pack: function(...: any): Packed\nglobal unpack: function<T>(items: {T}, first?: number, last?: number): T...\n\nlocal record Phase8Button\n   left: integer\n   right: integer\n   up: integer\n   down: integer\n   o: integer\n   x: integer\nend\nglobal button <const>: Phase8Button\nlocal record Phase8Screen\n   width: integer\n   height: integer\nend\nglobal screen <const>: Phase8Screen\nlocal record Phase8Palette\n   black: integer\n   dark_blue: integer\n   dark_purple: integer\n   dark_green: integer\n   brown: integer\n   dark_gray: integer\n   light_gray: integer\n   white: integer\n   red: integer\n   orange: integer\n   yellow: integer\n   green: integer\n   blue: integer\n   lavender: integer\n   pink: integer\n   peach: integer\nend\nglobal palette <const>: Phase8Palette\nglobal btn = Overloads.button\nglobal btnp = Overloads.button\nglobal sfx: function(effect: number, channel?: number, offset?: number, length?: number): integer\nglobal music: function(pattern: number, fade_ms?: number, channel_mask?: number)\n\nglobal mget: function(tile_x: number, tile_y: number): integer\nglobal mset: function(tile_x: number, tile_y: number, tile: number)\nglobal map: function(tile_x?: number, tile_y?: number, sx?: number, sy?: number, tile_w?: number, tile_h?: number, layers?: number)\nglobal mapdraw = map\nglobal tline = Overloads.tline\n\nglobal peek: function(address: number, count?: number): integer...\nglobal peek2 = peek\nglobal peek4: function(address: number, count?: number): number...\nglobal poke: function(address: number, value: number, ...: number)\nglobal poke2 = poke\nglobal poke4 = poke\nglobal memcpy: function(dest: number, src: number, length: number)\nglobal memset: function(dest: number, byte: number, length: number)\nglobal reload: function(dest?: number, src?: number, length?: number, filename?: string): integer\nglobal cstore = reload\n\nglobal abs: function(x: number): number\nglobal atan2: function(dx: number, dy: number): number\nglobal ceil: function(x: number): integer\nglobal cos: function(turns: number): number\nglobal flr: function(x: number): integer\nglobal max: function(x: number, y: number): number\nglobal mid: function(x: number, y: number, z: number): number\nglobal min: function(x: number, y: number): number\nglobal rnd = Overloads.rnd\nglobal sgn: function(x: number): integer\nglobal sin: function(turns: number): number\nglobal sqrt: function(x: number): number\nglobal srand: function(seed: number)\nglobal band: function(x: number, y: number): number\nglobal bor = band\nglobal bxor = band\nglobal bnot: function(x: number): number\nglobal shl: function(x: number, bits: number): number\nglobal shr = shl\nglobal lshr = shl\nglobal rotl = shl\nglobal rotr = shl\n\nglobal menuitem = Overloads.menuitem\nglobal tostr: function(value?: any, format_flags?: number | boolean): string\nglobal tonum: function(value: any, format_flags?: number): number\nglobal chr: function(code: number, ...: number): string\nglobal ord: function(text: string, index?: number, count?: number): integer...\nglobal sub: function(text: string, first: number, last?: any): string\nglobal split: function(text: string, separator?: string | number, convert_numbers?: boolean): {string | number}\n\nglobal cartdata: function(id: string): boolean\nglobal dget: function(index: number): number\nglobal dset: function(index: number, value: number)\nglobal serial: function(channel: number, address: number, length: number): number\nglobal cocreate: function(body: function): thread\nglobal coresume: function(co: thread, ...: any): boolean, any...\nglobal costatus: function(co: thread): string\nglobal yield: function(...: any): any...\n", ["bindings/typescript/pico8.d.ts"] = "/// <reference types=\"@typescript-to-lua/language-extensions\" />\n/** @noSelfInFile */\n\ndeclare function load(filename: string, breadcrumb?: string, parameters?: string): void;\ndeclare function ls(directory?: string): string[] | undefined;\ndeclare function dir(directory?: string): string[] | undefined;\ndeclare function run(parameters?: string): void;\ndeclare function stop(message?: string): void;\ndeclare function reset(): void;\ndeclare function flip(): void;\ndeclare function assert<T>(condition: T): Exclude<NonNullable<T>, false>;\ndeclare function assert<T, M extends string>(condition: T, message: M): LuaMultiReturn<[Exclude<NonNullable<T>, false>, M]>;\ndeclare function printh(value: unknown, filename?: string, overwrite?: boolean, desktop?: boolean): void;\ndeclare function time(): number;\ndeclare function t(): number;\ndeclare function stat(id: 4 | 6): string;\ndeclare function stat(id: 31 | 100): string | undefined;\ndeclare function stat(id: 30 | 57 | 110 | 120 | 121): boolean;\ndeclare function stat(id: 0 | 1 | 7 | 16 | 17 | 18 | 19 | 20 | 21 | 22 | 23 | 24 | 25 | 26 |\n    32 | 33 | 34 | 36 | 38 | 39 | 46 | 47 | 48 | 49 | 50 | 51 | 52 | 53 | 54 | 55 | 56 |\n    80 | 81 | 82 | 83 | 84 | 85 | 90 | 91 | 92 | 93 | 94 | 95): number;\ndeclare function stat(id: number): number | string | boolean | undefined;\ndeclare function extcmd(command: string, p1?: number | string, p2?: number): void;\ndeclare function menuitem(index: number | undefined, label?: string,\n    callback?: (this: void, buttons: number) => boolean | void): void;\n\ndeclare function camera(): LuaMultiReturn<[number, number]>;\ndeclare function camera(x: number, y: number): LuaMultiReturn<[number, number]>;\ndeclare function clip(): LuaMultiReturn<[number, number, number, number]>;\ndeclare function clip(x: number, y: number, w: number, h: number, intersect?: boolean): LuaMultiReturn<[number, number, number, number]>;\ndeclare function cursor(x?: number, y?: number, col?: number): LuaMultiReturn<[number, number, number]>;\ndeclare function color(col?: number): number;\ndeclare function cls(col?: number): void;\ndeclare function pget(x: number, y: number): number;\ndeclare function pset(x: number, y: number, col?: number): void;\ndeclare function sget(x: number, y: number): number;\ndeclare function sset(x: number, y: number, col?: number): void;\ndeclare function fget(sprite: number): number;\ndeclare function fget(sprite: number, flag: number): boolean;\ndeclare function fset(sprite: number, flags: number): void;\ndeclare function fset(sprite: number, flag: number, value: boolean): void;\ndeclare function print(value: unknown, col?: number): LuaMultiReturn<[number, number]>;\ndeclare function print(value: unknown, x: number, y: number, col?: number): LuaMultiReturn<[number, number]>;\ndeclare function circ(x: number, y: number, radius?: number, col?: number): void;\ndeclare function circfill(x: number, y: number, radius?: number, col?: number): void;\ndeclare function oval(x0: number, y0: number, x1: number, y1: number, col?: number): void;\ndeclare function ovalfill(x0: number, y0: number, x1: number, y1: number, col?: number): void;\ndeclare function rect(x0: number, y0: number, x1: number, y1: number, col?: number): void;\ndeclare function rectfill(x0: number, y0: number, x1: number, y1: number, col?: number): void;\ndeclare function rrect(x: number, y: number, w: number, h: number, radius?: number, col?: number): void;\ndeclare function rrectfill(x: number, y: number, w: number, h: number, radius?: number, col?: number): void;\ndeclare function line(): void;\ndeclare function line(x: number, y: number, col?: number): void;\ndeclare function line(x0: number, y0: number, x1: number, y1: number, col?: number): void;\ndeclare function pal(palette?: number): void;\ndeclare function pal(from: number, to: number, palette?: number): number;\ndeclare function pal(colors: Readonly<Record<number, number>>, palette?: number): void;\ndeclare function palt(mask?: number): number;\ndeclare function palt(col: number, transparent: boolean): boolean;\ndeclare function fillp(pattern?: number): number;\ndeclare function spr(sprite: number, x: number, y: number, w?: number, h?: number, flipX?: boolean, flipY?: boolean): void;\ndeclare function sspr(sx: number, sy: number, sw: number, sh: number, dx: number, dy: number,\n    dw?: number, dh?: number, flipX?: boolean, flipY?: boolean): void;\n\ndeclare function map(tileX?: number, tileY?: number, x?: number, y?: number, w?: number, h?: number, layers?: number): void;\ndeclare const mapdraw: typeof map;\ndeclare function mget(x: number, y: number): number;\ndeclare function mset(x: number, y: number, tile: number): void;\ndeclare function tline(fractionBits: number): void;\ndeclare function tline(x0: number, y0: number, x1: number, y1: number, mx: number, my: number,\n    mdx?: number, mdy?: number, layers?: number): void;\ndeclare const button: {\n    readonly left: 0;\n    readonly right: 1;\n    readonly up: 2;\n    readonly down: 3;\n    readonly o: 4;\n    readonly x: 5;\n};\ndeclare const screen: {\n    readonly width: 128;\n    readonly height: 128;\n};\ndeclare const palette: {\n    readonly black: 0;\n    readonly dark_blue: 1;\n    readonly dark_purple: 2;\n    readonly dark_green: 3;\n    readonly brown: 4;\n    readonly dark_gray: 5;\n    readonly light_gray: 6;\n    readonly white: 7;\n    readonly red: 8;\n    readonly orange: 9;\n    readonly yellow: 10;\n    readonly green: 11;\n    readonly blue: 12;\n    readonly lavender: 13;\n    readonly pink: 14;\n    readonly peach: 15;\n};\ndeclare function btn(): number;\ndeclare function btn(button: number, player?: number): boolean;\ndeclare function btnp(): number;\ndeclare function btnp(button: number, player?: number): boolean;\ndeclare function sfx(sound: number, channel?: number, offset?: number, length?: number): number | undefined;\ndeclare function music(pattern: number, fadeMs?: number, channelMask?: number): void;\n\ndeclare function peek(address: number): number;\ndeclare function peek(address: number, count: number): LuaMultiReturn<number[]>;\ndeclare function peek2(address: number): number;\ndeclare function peek2(address: number, count: number): LuaMultiReturn<number[]>;\ndeclare function peek4(address: number): number;\ndeclare function peek4(address: number, count: number): LuaMultiReturn<number[]>;\ndeclare function poke(address: number, first: number, ...rest: number[]): void;\ndeclare function poke2(address: number, first: number, ...rest: number[]): void;\ndeclare function poke4(address: number, first: number, ...rest: number[]): void;\ndeclare function memcpy(dest: number, source: number, length: number): void;\ndeclare function memset(dest: number, byte: number, length: number): void;\ndeclare function reload(): number;\ndeclare function reload(dest: number, source: number, length: number, filename?: string): number;\ndeclare function cstore(): number;\ndeclare function cstore(dest: number, source: number, length: number, filename?: string): number;\ndeclare function cartdata(id: string): boolean;\ndeclare function dget(index: number): number;\ndeclare function dset(index: number, value: number): void;\ndeclare function serial(channel: number, address: number, length: number): number;\ndeclare function serial(channel: 0xff, microseconds: number): void;\n\ndeclare function max(x: number, y: number): number;\ndeclare function min(x: number, y: number): number;\ndeclare function mid(x: number, y: number, z: number): number;\ndeclare function flr(x: number): number;\ndeclare function ceil(x: number): number;\ndeclare function cos(turns: number): number;\ndeclare function sin(turns: number): number;\ndeclare function atan2(dx: number, dy: number): number;\ndeclare function sqrt(x: number): number;\ndeclare function abs(x: number): number;\ndeclare function sgn(x: number): -1 | 1;\ndeclare function rnd(limit?: number): number;\ndeclare function rnd<T>(items: readonly [T, ...T[]]): T;\ndeclare function rnd<T>(items: readonly T[]): T | undefined;\ndeclare function srand(seed: number): void;\ndeclare function band(x: number, y: number): number;\ndeclare function bor(x: number, y: number): number;\ndeclare function bxor(x: number, y: number): number;\ndeclare function bnot(x: number): number;\ndeclare function shl(x: number, bits: number): number;\ndeclare function shr(x: number, bits: number): number;\ndeclare function lshr(x: number, bits: number): number;\ndeclare function rotl(x: number, bits: number): number;\ndeclare function rotr(x: number, bits: number): number;\n\ndeclare function tostr(value?: unknown, flags?: number | boolean): string;\ndeclare function tonum(value: number | boolean): number;\ndeclare function tonum(value: unknown, flags: 4 | 5 | 6 | 7): number;\ndeclare function tonum(value: unknown, flags?: number | boolean): number | undefined;\ndeclare function chr(first: number, ...rest: number[]): string;\ndeclare function ord(text: string, index?: number): number | undefined;\ndeclare function ord(text: string, index: number, count: number): LuaMultiReturn<(number | undefined)[]>;\ndeclare function sub(text: string, first: number, last?: number | boolean): string;\ndeclare function split(text: string, separator: string | number | undefined, convertNumbers: false): string[];\ndeclare function split(text: string, separator?: string | number, convertNumbers?: boolean): (string | number)[];\ndeclare function type(value: unknown): \"nil\" | \"boolean\" | \"number\" | \"string\" | \"table\" | \"function\" | \"thread\" | \"userdata\";\n\ndeclare function add<T>(items: T[], value: T, index?: number): T;\ndeclare function del<T>(items: T[], value: T): T | undefined;\ndeclare function deli<T>(items: T[], index?: number): T | undefined;\ndeclare function count<T>(items: readonly T[], value?: T): number;\ndeclare function all<T>(items: readonly T[]): LuaIterable<T>;\ndeclare function foreach<T>(items: readonly T[], fn: (this: void, value: T) => void): void;\ndeclare function pairs<T>(items: readonly T[]): LuaIterable<LuaMultiReturn<[number, T]>, readonly T[]>;\ndeclare function pairs<T extends object>(table: T): LuaIterable<LuaMultiReturn<[keyof T, T[keyof T]]>, T>;\ndeclare function ipairs<T>(items: readonly T[]): LuaIterable<LuaMultiReturn<[number, T]>, readonly T[]>;\ndeclare function inext<T>(items: readonly T[], index?: number): LuaMultiReturn<[number, T] | [undefined]>;\ndeclare function next<T>(items: readonly T[], index?: number): LuaMultiReturn<[number, T] | [undefined]>;\ndeclare function next<T extends object>(table: T, key?: keyof T): LuaMultiReturn<[keyof T, T[keyof T]] | [undefined]>;\ndeclare function pack<T extends unknown[]>(...args: T): T & { n: number };\ndeclare function unpack<T extends unknown[]>(items: readonly [...T]): LuaMultiReturn<T>;\ndeclare function unpack<T>(items: readonly T[], first: number, last?: number): LuaMultiReturn<T[]>;\ndeclare function select(index: \"#\", ...args: unknown[]): number;\ndeclare function select<T extends unknown[]>(index: number, ...args: T): LuaMultiReturn<T[number][]>;\n\ndeclare function setmetatable<T extends object>(table: T, meta: object | undefined): T;\ndeclare function getmetatable(table: object): unknown;\ndeclare function rawget<T extends object, K extends keyof T>(table: T, key: K): T[K] | undefined;\ndeclare function rawget(table: object, key: unknown): unknown;\ndeclare function rawset<T extends object>(table: T, key: unknown, value: unknown): T;\ndeclare function rawequal(a: unknown, b: unknown): boolean;\ndeclare function rawlen(value: object | string): number;\ninterface Pico8Coroutine { readonly __pico8Thread: unique symbol }\ndeclare function cocreate<A extends unknown[]>(fn: (this: void, ...args: A) => unknown): Pico8Coroutine;\ndeclare function coresume(thread: Pico8Coroutine, ...args: unknown[]): LuaMultiReturn<[true, ...unknown[]] | [false, string]>;\ndeclare function costatus(thread: Pico8Coroutine): \"running\" | \"suspended\" | \"normal\" | \"dead\";\ndeclare function trace(message?: string, skip?: number): string;\ndeclare function trace(thread: Pico8Coroutine, message?: string, skip?: number): string;\n/** @customName yield */\ndeclare function pico8Yield(...values: unknown[]): LuaMultiReturn<unknown[]>;\n", ["completions/_phase8"] = "#compdef phase8\n\nlocal -a subcommands help\nsubcommands=(init editor build types run dev completions)\nhelp=('(- *)-h[Show help]' '(- *)--help[Show help]')\n\nif (( CURRENT > 2 )); then\n  case $words[2] in\n    init|completions|run|dev|editor|build|types)\n      if [[ $words[2] == dev && $words[3] == --terminal ]] && (( CURRENT == 4 )); then _files; return; fi\n      (( CURRENT == 3 )) || return 1\n      local cmd=$words[2]\n      shift words\n      (( CURRENT-- ))\n      case $cmd in\n        init) _arguments $help '1:language:(lua pico8 teal fennel moonscript yuescript typescript luau)' ;;\n        completions) _arguments $help '1:shell:(bash zsh fish)' ;;\n        dev) _arguments $help '--terminal[Play with Cartty in the terminal]' '1:entry:_files' ;;\n        run) _arguments $help '1:entry:_files' ;;\n        *) _arguments $help ;;\n      esac\n      return ;;\n    -h|--help) return 1 ;;\n  esac\nfi\n\nlocal -a entries\nentries=('files:entry:_files')\nif (( CURRENT == 2 )); then\n  entries+=('commands:command:compadd -a subcommands')\nelse\n  help=()\nfi\n_arguments $help '-o[Write output to file]:output:_files' \\\n  '*--path[Add module search directory]:directory:_path_files -/' \\\n  '--shims[Include shims]' '--lowercase[Lowercase identifiers]' \\\n  '--no-bundle[Skip bundling]' '--to-lua[Convert to Lua]' \\\n  '1:entry:_alternative $entries'\n", ["completions/phase8.bash"] = "_phase8() {\n    local cur=${COMP_WORDS[COMP_CWORD]} commands='init editor build types run dev completions'\n    local help='-h --help' opts='-o --path --shims --lowercase --no-bundle --to-lua'\n    local words='' files='' entry='' value='' word i\n    COMPREPLY=()\n    if (( COMP_CWORD == 1 )); then\n        words=\"$commands $help $opts\"; files=-f\n    else\n        case ${COMP_WORDS[1]} in\n            dev)\n                if (( COMP_CWORD == 2 )); then words=\"$help --terminal\"; files=-f\n                elif (( COMP_CWORD == 3 )) && [[ ${COMP_WORDS[2]} == --terminal ]]; then files=-f\n                fi ;;\n            init|editor|build|types|run|completions)\n                (( COMP_CWORD == 2 )) || return 0\n                words=$help\n                case ${COMP_WORDS[1]} in\n                    init) words+=' lua pico8 teal fennel moonscript yuescript typescript luau' ;;\n                    completions) words+=' bash zsh fish' ;;\n                    run) files=-f ;;\n                esac ;;\n            -h|--help) return 0 ;;\n            *)\n                for ((i=1; i<COMP_CWORD; i++)); do\n                    word=${COMP_WORDS[i]}\n                    if [[ $value ]]; then value=''; continue; fi\n                    case $word in\n                        --path) value=-d ;;\n                        -o) value=-f ;;\n                        -*) ;;\n                        *) entry=1 ;;\n                    esac\n                done\n                if [[ $value ]]; then files=$value\n                else words=$opts; [[ $entry ]] || files=-f\n                fi ;;\n        esac\n    fi\n    for word in $words; do\n        [[ $word == \"$cur\"* ]] && COMPREPLY+=(\"$word\")\n    done\n    if [[ $files && $cur != -* ]]; then\n        while IFS= read -r word; do COMPREPLY+=(\"$word\"); done < <(compgen \"$files\" -- \"$cur\")\n    fi\n}\ncomplete -o filenames -F _phase8 phase8\n", ["completions/phase8.fish"] = "function __phase8_context\n    set -l words (commandline -opc)\n    if not set -q words[2]\n        contains -- root $argv; return\n    end\n    if test (count $words) -eq 3; and test \"$words[2]\" = dev; and test \"$words[3]\" = --terminal\n        contains -- terminal_entry $argv; return\n    end\n    switch $words[2]\n        case init editor build types run dev completions -h --help\n            not set -q words[3]; and contains -- $words[2] $argv; return\n    end\n    contains -- compile $argv; and return 0\n    contains -- entry $argv; or return 1\n    set -l value 0\n    for word in $words[2..]\n        if test $value = 1\n            set value 0\n        else\n            switch $word\n                case -o --path\n                    set value 1\n                case '-*'\n                case '*'\n                    return 1\n            end\n        end\n    end\n    test $value = 0\nend\n\ncomplete -c phase8 -f\ncomplete -c phase8 -n '__phase8_context root' -a 'init editor build types run dev completions'\ncomplete -c phase8 -n '__phase8_context init' -a 'lua pico8 teal fennel moonscript yuescript typescript luau'\ncomplete -c phase8 -n '__phase8_context completions' -a 'bash zsh fish'\ncomplete -c phase8 -n '__phase8_context root init editor build types run dev completions' -s h -l help\ncomplete -c phase8 -n '__phase8_context dev' -l terminal -d 'Play with Cartty in the terminal'\ncomplete -c phase8 -n '__phase8_context root entry run dev terminal_entry' -F\ncomplete -c phase8 -n '__phase8_context root compile' -s o -r -F\ncomplete -c phase8 -n '__phase8_context root compile' -l path -x -a '(__fish_complete_directories)'\nfor opt in to-lua shims lowercase no-bundle\n    complete -c phase8 -n '__phase8_context root compile' -l $opt\nend\n", ["examples/fennel"] = "main.fnl phase8.config.lua", ["examples/fennel/main.fnl"] = "(var x nil)\n(var dx nil)\n\n(fn _init []\n  (set (x dx) (values 8 2)))\n\n(fn _update []\n  (set x (+ x dx))\n  (when (>= (math.abs (- x 64)) 56)\n    (set dx (- dx))))\n\n(fn _draw []\n  (cls palette.dark_blue)\n  (circfill x 64 3 palette.yellow))\n", ["examples/fennel/phase8.config.lua"] = "return { entry = \"main.fnl\" }\n", ["examples/lua"] = "main.lua phase8.config.lua", ["examples/lua/main.lua"] = "local x, dx\n\nlocal function _init()\n  x, dx = 8, 2\nend\n\nlocal function _update()\n  x = x + dx\n  if math.abs(x - 64) >= 56 then\n    dx = -dx\n  end\nend\n\nlocal function _draw()\n  cls(palette.dark_blue)\n  circfill(x, 64, 3, palette.yellow)\nend\n", ["examples/lua/phase8.config.lua"] = "return { entry = \"main.lua\" }\n", ["examples/luau"] = "main.luau darklua.json phase8.config.lua", ["examples/luau/darklua.json"] = "{\"rules\": [\"remove_types\", \"remove_compound_assignment\"]}\n", ["examples/luau/main.luau"] = "local x: number\nlocal dx: number\n\nlocal function _init()\n  x = 8\n  dx = 2\nend\n\nlocal function _update()\n  x += dx\n  if math.abs(x - 64) >= 56 then\n    dx = -dx\n  end\nend\n\nlocal function _draw()\n  cls(palette.dark_blue)\n  circfill(x, 64, 3, palette.yellow)\nend\n", ["examples/luau/phase8.config.lua"] = "return { entry = \"main.luau\" }\n", ["examples/moonscript"] = "main.moon phase8.config.lua", ["examples/moonscript/main.moon"] = "local x, dx\n\n_init = ->\n  x, dx = 8, 2\n\n_update = ->\n  x += dx\n  dx = -dx if math.abs(x - 64) >= 56\n\n_draw = ->\n  cls palette.dark_blue\n  circfill x, 64, 3, palette.yellow\n", ["examples/moonscript/phase8.config.lua"] = "return { entry = \"main.moon\" }\n", ["examples/pico8"] = "ball.p8 phase8.config.lua", ["examples/pico8/ball.p8"] = "pico-8 cartridge // http://www.pico-8.com\nversion 42\n__lua__\nlocal x,dx\n\nfunction _init()\n  x,dx=8,2\nend\n\nfunction _update()\n  x+=dx\n  if abs(x-64)>=56 then\n    dx=-dx\n  end\nend\n\nfunction _draw()\n  cls(1)\n  circfill(x,64,3,10)\nend\n", ["examples/pico8/phase8.config.lua"] = "return { entry = \"ball.p8\" }\n", ["examples/teal"] = "main.tl tlconfig.lua phase8.config.lua", ["examples/teal/main.tl"] = "local x, dx: integer, integer\n\nlocal function _init()\n   x, dx = 8, 2\nend\n\nlocal function _update()\n   x = x + dx\n   if math.abs(x - 64) >= 56 then\n      dx = -dx\n   end\nend\n\nlocal function _draw()\n   cls(palette.dark_blue)\n   circfill(x, 64, 3, palette.yellow)\nend\n", ["examples/teal/phase8.config.lua"] = "return { entry = \"main.tl\" }\n", ["examples/teal/tlconfig.lua"] = "return { global_env_def = \"pico8\" }\n", ["examples/typescript"] = "main.ts package.json package-lock.json tsconfig.json phase8.config.lua", ["examples/typescript/main.ts"] = "let x: number;\nlet dx: number;\n\nfunction _init(): void {\n    x = 8;\n    dx = 2;\n}\n\nfunction _update(): void {\n    x += dx;\n    if (Math.abs(x - 64) >= 56) {\n        dx = -dx;\n    }\n}\n\nfunction _draw(): void {\n    cls(palette.dark_blue);\n    circfill(x, 64, 3, palette.yellow);\n}\n", ["examples/typescript/package-lock.json"] = "{\n  \"name\": \"phase8-typescript-starter\",\n  \"lockfileVersion\": 3,\n  \"requires\": true,\n  \"packages\": {\n    \"\": {\n      \"name\": \"phase8-typescript-starter\",\n      \"devDependencies\": {\n        \"typescript\": \"6.0.2\",\n        \"typescript-to-lua\": \"1.37.5\"\n      }\n    },\n    \"node_modules/@typescript-to-lua/language-extensions\": {\n      \"version\": \"1.19.0\",\n      \"resolved\": \"https://registry.npmjs.org/@typescript-to-lua/language-extensions/-/language-extensions-1.19.0.tgz\",\n      \"integrity\": \"sha512-Os5wOKwviTD4LeqI29N0btYOjokSJ97iCf45EOjIABlb5IwNQy7AE/AqZJobRw3ywHH8+KzJUMkEirWPzh2tUA==\",\n      \"dev\": true,\n      \"license\": \"MIT\"\n    },\n    \"node_modules/enhanced-resolve\": {\n      \"version\": \"5.8.2\",\n      \"resolved\": \"https://registry.npmjs.org/enhanced-resolve/-/enhanced-resolve-5.8.2.tgz\",\n      \"integrity\": \"sha512-F27oB3WuHDzvR2DOGNTaYy0D5o0cnrv8TeI482VM4kYgQd/FT9lUQwuNsJ0oOHtBUq7eiW5ytqzp7nBFknL+GA==\",\n      \"dev\": true,\n      \"license\": \"MIT\",\n      \"dependencies\": {\n        \"graceful-fs\": \"^4.2.4\",\n        \"tapable\": \"^2.2.0\"\n      },\n      \"engines\": {\n        \"node\": \">=10.13.0\"\n      }\n    },\n    \"node_modules/es-errors\": {\n      \"version\": \"1.3.0\",\n      \"resolved\": \"https://registry.npmjs.org/es-errors/-/es-errors-1.3.0.tgz\",\n      \"integrity\": \"sha512-Zf5H2Kxt2xjTvbJvP2ZWLEICxA6j+hAmMzIlypy4xcBg1vKVnx89Wy0GbS+kf5cwCVFFzdCFh2XSCFNULS6csw==\",\n      \"dev\": true,\n      \"license\": \"MIT\",\n      \"engines\": {\n        \"node\": \">= 0.4\"\n      }\n    },\n    \"node_modules/function-bind\": {\n      \"version\": \"1.1.2\",\n      \"resolved\": \"https://registry.npmjs.org/function-bind/-/function-bind-1.1.2.tgz\",\n      \"integrity\": \"sha512-7XHNxH7qX9xG5mIwxkhumTox/MIRNcOgDrxWsMt2pAr23WHp6MrRlN7FBSFpCpr+oVO0F744iUgR82nJMfG2SA==\",\n      \"dev\": true,\n      \"license\": \"MIT\",\n      \"funding\": {\n        \"url\": \"https://github.com/sponsors/ljharb\"\n      }\n    },\n    \"node_modules/graceful-fs\": {\n      \"version\": \"4.2.12\",\n      \"resolved\": \"https://registry.npmjs.org/graceful-fs/-/graceful-fs-4.2.12.tgz\",\n      \"integrity\": \"sha512-iuyGF2E4oafQfPsRrG2wtY2ILupMhvtdrhzrxB+0VcjsPpSPttpfYdjnGFGsTi5MaJFjI1jOKHPQ6UTbTj9TAw==\",\n      \"dev\": true,\n      \"license\": \"BlueOak-1.0.0\"\n    },\n    \"node_modules/hasown\": {\n      \"version\": \"2.0.4\",\n      \"resolved\": \"https://registry.npmjs.org/hasown/-/hasown-2.0.4.tgz\",\n      \"integrity\": \"sha512-T2UbfbBEF32wiepXIsMlTW9+dDYC6wMh/t/vYA4tuOMKqWz/n3vr1NFSxQiyP+zk2mXsoMA/i/7qV6LKut1t1A==\",\n      \"dev\": true,\n      \"license\": \"MIT\",\n      \"dependencies\": {\n        \"function-bind\": \"^1.1.2\"\n      },\n      \"engines\": {\n        \"node\": \">= 0.4\"\n      }\n    },\n    \"node_modules/is-core-module\": {\n      \"version\": \"2.18.0\",\n      \"resolved\": \"https://registry.npmjs.org/is-core-module/-/is-core-module-2.18.0.tgz\",\n      \"integrity\": \"sha512-qyax9fgaKOEC4qK8WZn7Q4IcoZC9RC1O1fFxRcRTq/oMMkWT/uXpqpXa12kzWR409zAt1drYN9N9BO26UmBCmw==\",\n      \"dev\": true,\n      \"license\": \"MIT\",\n      \"dependencies\": {\n        \"hasown\": \"^2.0.4\"\n      },\n      \"engines\": {\n        \"node\": \">= 0.4\"\n      },\n      \"funding\": {\n        \"url\": \"https://github.com/sponsors/ljharb\"\n      }\n    },\n    \"node_modules/path-parse\": {\n      \"version\": \"1.0.7\",\n      \"resolved\": \"https://registry.npmjs.org/path-parse/-/path-parse-1.0.7.tgz\",\n      \"integrity\": \"sha512-LDJzPVEEEPR+y48z93A0Ed0yXb8pAByGWo/k5YYdYgpY2/2EsOsksJrq7lOHxryrVOn1ejG6oAp8ahvOIQD8sw==\",\n      \"dev\": true,\n      \"license\": \"MIT\"\n    },\n    \"node_modules/picomatch\": {\n      \"version\": \"2.3.2\",\n      \"resolved\": \"https://registry.npmjs.org/picomatch/-/picomatch-2.3.2.tgz\",\n      \"integrity\": \"sha512-V7+vQEJ06Z+c5tSye8S+nHUfI51xoXIXjHQ99cQtKUkQqqO1kO/KCJUfZXuB47h/YBlDhah2H3hdUGXn8ie0oA==\",\n      \"dev\": true,\n      \"license\": \"MIT\",\n      \"engines\": {\n        \"node\": \">=8.6\"\n      },\n      \"funding\": {\n        \"url\": \"https://github.com/sponsors/jonschlinkert\"\n      }\n    },\n    \"node_modules/resolve\": {\n      \"version\": \"1.22.14\",\n      \"resolved\": \"https://registry.npmjs.org/resolve/-/resolve-1.22.14.tgz\",\n      \"integrity\": \"sha512-1ZjYvR9sbkiwC5+9QHetqW5HmA2pHRMaoupD01t2HlYnV/vydC2zPwLixhsMieSWVZt0JJRg5LVIk0Ow1D/TrA==\",\n      \"dev\": true,\n      \"license\": \"MIT\",\n      \"dependencies\": {\n        \"es-errors\": \"^1.3.0\",\n        \"is-core-module\": \"^2.18.0\",\n        \"path-parse\": \"^1.0.7\",\n        \"supports-preserve-symlinks-flag\": \"^1.0.0\"\n      },\n      \"bin\": {\n        \"resolve\": \"bin/resolve\"\n      },\n      \"engines\": {\n        \"node\": \">= 0.4\"\n      },\n      \"funding\": {\n        \"url\": \"https://github.com/sponsors/ljharb\"\n      }\n    },\n    \"node_modules/source-map\": {\n      \"version\": \"0.7.6\",\n      \"resolved\": \"https://registry.npmjs.org/source-map/-/source-map-0.7.6.tgz\",\n      \"integrity\": \"sha512-i5uvt8C3ikiWeNZSVZNWcfZPItFQOsYTUAOkcUPGd8DqDy1uOUikjt5dG+uRlwyvR108Fb9DOd4GvXfT0N2/uQ==\",\n      \"dev\": true,\n      \"license\": \"BSD-3-Clause\",\n      \"engines\": {\n        \"node\": \">= 12\"\n      }\n    },\n    \"node_modules/supports-preserve-symlinks-flag\": {\n      \"version\": \"1.0.0\",\n      \"resolved\": \"https://registry.npmjs.org/supports-preserve-symlinks-flag/-/supports-preserve-symlinks-flag-1.0.0.tgz\",\n      \"integrity\": \"sha512-ot0WnXS9fgdkgIcePe6RHNk1WA8+muPa6cSjeR3V8K27q9BB1rTE3R1p7Hv0z1ZyAc8s6Vvv8DIyWf681MAt0w==\",\n      \"dev\": true,\n      \"license\": \"MIT\",\n      \"engines\": {\n        \"node\": \">= 0.4\"\n      },\n      \"funding\": {\n        \"url\": \"https://github.com/sponsors/ljharb\"\n      }\n    },\n    \"node_modules/tapable\": {\n      \"version\": \"2.3.6\",\n      \"resolved\": \"https://registry.npmjs.org/tapable/-/tapable-2.3.6.tgz\",\n      \"integrity\": \"sha512-PLvwBVHOkT+I3o03s88ZTNf9xid1+7kS5qGKxIXUsC8iEfpmvRYCzptLiajDcpbS8tVmMUlAFQk9NdgF1UUQWA==\",\n      \"dev\": true,\n      \"license\": \"MIT\",\n      \"engines\": {\n        \"node\": \">=6\"\n      },\n      \"funding\": {\n        \"type\": \"opencollective\",\n        \"url\": \"https://opencollective.com/webpack\"\n      }\n    },\n    \"node_modules/typescript\": {\n      \"version\": \"6.0.2\",\n      \"resolved\": \"https://registry.npmjs.org/typescript/-/typescript-6.0.2.tgz\",\n      \"integrity\": \"sha512-bGdAIrZ0wiGDo5l8c++HWtbaNCWTS4UTv7RaTH/ThVIgjkveJt83m74bBHMJkuCbslY8ixgLBVZJIOiQlQTjfQ==\",\n      \"dev\": true,\n      \"license\": \"Apache-2.0\",\n      \"bin\": {\n        \"tsc\": \"bin/tsc\",\n        \"tsserver\": \"bin/tsserver\"\n      },\n      \"engines\": {\n        \"node\": \">=14.17\"\n      }\n    },\n    \"node_modules/typescript-to-lua\": {\n      \"version\": \"1.37.5\",\n      \"resolved\": \"https://registry.npmjs.org/typescript-to-lua/-/typescript-to-lua-1.37.5.tgz\",\n      \"integrity\": \"sha512-7Ec9cgreArR/h6aszCgJ3z67e//o6OAQCL86XSoWsTZgDXhUdV7nrk51v1AzRC+yMH5Im944G9NrlzkQlxG4FQ==\",\n      \"dev\": true,\n      \"license\": \"MIT\",\n      \"dependencies\": {\n        \"@typescript-to-lua/language-extensions\": \"1.19.0\",\n        \"enhanced-resolve\": \"5.8.2\",\n        \"picomatch\": \"^2.3.1\",\n        \"resolve\": \"^1.15.1\",\n        \"source-map\": \"^0.7.3\"\n      },\n      \"bin\": {\n        \"tstl\": \"dist/tstl.js\"\n      },\n      \"engines\": {\n        \"node\": \">=16.10.0\"\n      },\n      \"peerDependencies\": {\n        \"typescript\": \"6.0.2\"\n      }\n    }\n  }\n}\n", ["examples/typescript/package.json"] = "{\n  \"name\": \"phase8-typescript-starter\",\n  \"private\": true,\n  \"scripts\": {\n    \"build\": \"tstl\"\n  },\n  \"devDependencies\": {\n    \"typescript\": \"6.0.2\",\n    \"typescript-to-lua\": \"1.37.5\"\n  }\n}\n", ["examples/typescript/phase8.config.lua"] = "return { entry = \"main.ts\" }\n", ["examples/typescript/tsconfig.json"] = "{\n  \"compilerOptions\": {\n    \"strict\": true,\n    \"noEmitOnError\": true,\n    \"lib\": [\"ES2015\"],\n    \"types\": []\n  },\n  \"tstl\": {\n    \"luaTarget\": \"5.3\",\n    \"noHeader\": true,\n    \"noImplicitSelf\": true,\n    \"noImplicitGlobalVariables\": true,\n    \"luaLibImport\": \"require-minimal\"\n  },\n  \"files\": [\"pico8.d.ts\"],\n  \"include\": [\"**/*.ts\"]\n}\n", ["examples/yuescript"] = "main.yue phase8.config.lua", ["examples/yuescript/main.yue"] = "local x, dx\n\n_init = ->\n  x, dx = 8, 2\n\n_update = ->\n  x += dx\n  if math.abs(x - 64) >= 56\n    dx = -dx\n\n_draw = ->\n  cls palette.dark_blue\n  circfill x, 64, 3, palette.yellow\n", ["examples/yuescript/phase8.config.lua"] = "return { entry = \"main.yue\" }\n"}
end
package.preload["src.native"] = package.preload["src.native"] or function(...)
  local function scan(text)
    local i = 1
    local prev = ""
    local candidate = false
    local includes = false
    local function at_line_start_3f(pos)
      local j = (pos - 1)
      while ((j > 0) and string.match(text:sub(j, j), "[ \t]")) do
        j = (j - 1)
      end
      return ((j == 0) or string.match(text:sub(j, j), "[\r\n]"))
    end
    local function after_long(start)
      local eq = text:match("^%[(=*)%[", start)
      if eq then
        local _, stop = text:find(("]" .. eq .. "]"), (start + 2 + #eq), true)
        return ((stop or #text) + 1)
      else
        return nil
      end
    end
    while (not includes and (i <= #text)) do
      local c = text:sub(i, i)
      local pair = text:sub(i, (i + 1))
      if c:match("%s") then
        i = (i + 1)
      elseif ((pair == "--") or (pair == "//")) then
        i = (((pair == "--") and after_long((i + 2))) or text:find("[\r\n]", (i + 2)) or (1 + #text))
      elseif ((c == "\"") or (c == "'")) then
        i = (i + 1)
        while ((i <= #text) and (text:sub(i, i) ~= c)) do
          local _342_
          if (text:sub(i, i) == "\\") then
            _342_ = 2
          else
            _342_ = 1
          end
          i = (i + _342_)
        end
        i = (i + 1)
        prev = "string"
      elseif ((c == "[") and after_long(i)) then
        i = after_long(i)
        prev = "string"
      elseif ((c == "#") and text:match("^#include[ \t]", i) and at_line_start_3f(i)) then
        includes = true
      else
        local start, stop = text:find("^[%w_\30\31\128-\255]+", i)
        if start then
          local word = text:sub(i, stop)
          if (((word == "button") or (word == "screen") or (word == "palette")) and (prev ~= ".") and (prev ~= ":")) then
            candidate = true
          else
          end
          i = (stop + 1)
          prev = "word"
        else
          if ((pair == "..") or (pair == "::")) then
            prev = pair
          else
            prev = c
          end
          i = (i + #prev)
        end
      end
    end
    if includes then
      return "include\n"
    elseif candidate then
      return "button down 3\nbutton left 0\nbutton o 4\nbutton right 1\nbutton up 2\nbutton x 5\npalette black 0\npalette blue 12\npalette brown 4\npalette dark_blue 1\npalette dark_gray 5\npalette dark_green 3\npalette dark_purple 2\npalette green 11\npalette lavender 13\npalette light_gray 6\npalette orange 9\npalette peach 15\npalette pink 14\npalette red 8\npalette white 7\npalette yellow 10\nscreen height 128\nscreen width 128\n"
    else
      return ""
    end
  end
  local function probe(path)
    local f = assert(io.open(path, "rb"))
    local text, err = f:read("a")
    assert(f:close())
    return scan(assert(text, err))
  end
  return {probe = probe}
end
if ((2 == #arg) and (arg[1] == "--project-resource")) then
  local data = require("src.resources")[arg[2]]
  if not data then
    os.exit(1)
  else
  end
  return assert(io.write(data))
elseif (arg[1] == "completions") then
  local shell = arg[2]
  local file
  if (shell == "bash") then
    file = "completions/phase8.bash"
  elseif (shell == "zsh") then
    file = "completions/_phase8"
  elseif (shell == "fish") then
    file = "completions/phase8.fish"
  else
    file = nil
  end
  local help = "Usage: phase8 completions bash|zsh|fish"
  if ((#arg == 2) and file) then
    return assert(io.write(require("src.resources")[file]))
  elseif ((#arg == 2) and ((shell == "-h") or (shell == "--help"))) then
    return print(help)
  else
    io.stderr:write(help, "\n")
    return os.exit(2)
  end
elseif ((arg[1] == "init") or (arg[1] == "editor")) then
  local init_3f = (arg[1] == "init")
  local language = arg[2]
  local help
  if init_3f then
    help = "Usage: phase8 init LANGUAGE (lua, pico8, teal, fennel, moonscript, yuescript, typescript, luau)"
  else
    help = "Usage: phase8 editor"
  end
  if ((#arg == 2) and ((language == "-h") or (language == "--help"))) then
    return print(help)
  elseif (init_3f and (#arg == 2) and language:match("^[a-z0-9]+$")) then
    local ok, _, status = os.execute(("phase8-project init " .. language))
    local function _338_(...)
      if ok then
        return 0
      else
        return (status or 1)
      end
    end
    return os.exit(_338_(...))
  elseif (not init_3f and (#arg == 1)) then
    local ok, _, status = os.execute("phase8-project editor")
    local function _339_(...)
      if ok then
        return 0
      else
        return (status or 1)
      end
    end
    return os.exit(_339_(...))
  else
    io.stderr:write(help, "\n")
    return os.exit(2)
  end
elseif ((2 == #arg) and (arg[1] == "--native-probe")) then
  local ok, result = pcall(require("src.native").probe, arg[2])
  if ok then
    return io.write(result)
  else
    io.stderr:write(result, "\n")
    return os.exit(1)
  end
elseif ((1 == #arg) and ((arg[1] == "types") or (arg[1] == "--editor-types"))) then
  return render_sprite_types((arg[1] == "--editor-types"))
elseif ((1 == #arg) and ((arg[1] == "--help") or (arg[1] == "-h"))) then
  return print(usage)
elseif ((2 == #arg) and ((arg[2] == "--help") or (arg[2] == "-h")) and ((arg[1] == "run") or (arg[1] == "build") or (arg[1] == "types"))) then
  local _350_
  if (arg[1] == "run") then
    _350_ = " [entry]"
  else
    _350_ = ""
  end
  return print(("Usage: phase8 " .. arg[1] .. _350_))
elseif ((arg[1] == "run") or (arg[1] == "build") or (arg[1] == "dev") or (arg[1] == "types")) then
  local command
  if (arg[1] == "dev") then
    local _352_
    do
      local tbl_26_ = {}
      local i_27_ = 0
      for i, a in ipairs(arg) do
        local val_28_
        if (i > 1) then
          val_28_ = ("'" .. a:gsub("'", "'\\''") .. "'")
        else
          val_28_ = nil
        end
        if (nil ~= val_28_) then
          i_27_ = (i_27_ + 1)
          tbl_26_[i_27_] = val_28_
        else
        end
      end
      _352_ = tbl_26_
    end
    command = ("exec phase8-dev " .. table.concat(_352_, " "))
  elseif (#arg == 1) then
    command = ("phase8-run --project " .. arg[1])
  elseif ((arg[1] == "run") and (#arg == 2)) then
    command = ("phase8-run '" .. string.gsub(arg[2], "'", "'\\''") .. "'")
  else
    command = nil
  end
  if not command then
    io.stderr:write(usage, "\n")
    os.exit(2)
  else
  end
  local ok, _, status = os.execute(command)
  local function _357_(...)
    if ok then
      return 0
    else
      return (status or 1)
    end
  end
  return os.exit(_357_(...))
else
  local ok, err = pcall(main, arg)
  if not ok then
    io.stderr:write(tostring(err), "\n")
    return os.exit(1)
  else
    return nil
  end
end
