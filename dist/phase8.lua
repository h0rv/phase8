#!/usr/bin/env lua
package.preload["src.bundler"] = package.preload["src.bundler"] or function(...)
  local _local_24_ = require("src.lexer")
  local lex = _local_24_.lex
  local _local_83_ = require("src.parser")
  local parse = _local_83_.parse
  local _local_200_ = require("src.transform")
  local transform = _local_200_.transform
  local callbacks = _local_200_.callbacks
  local _local_203_ = require("src.codegen")
  local emit = _local_203_.emit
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
        local _207_
        do
          local effect = false
          for _, v in ipairs(stmt.values) do
            effect = (effect or not ((v.tag == "name") or (v.tag == "nil") or (v.tag == "number") or (v.tag == "string") or (v.tag == "boolean") or (v.tag == "function")))
          end
          _207_ = effect
        end
        if _207_ then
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
      local function _217_(t, k, v)
        rawset(t, k, v)
        retry = true
        return nil
      end
      members = setmetatable({}, {__newindex = _217_})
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
        local _220_
        if opts.lowercase then
          _220_ = base:lower()
        else
          _220_ = base
        end
        return allocate(_220_, true)
      end
      local function rename(name)
        if (not opts.lowercase and not keywords[name]) then
          return name
        else
          local or_222_ = names[name]
          if not or_222_ then
            local id = allocate(name:lower(), false, name)
            names[name] = id
            or_222_ = id
          end
          return or_222_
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
          local or_231_ = modules[dep]
          if not or_231_ then
            local id = fresh(("_m_" .. name:gsub("[^%w_]", "_")))
            local body, dots_3f = visit(dep, false)
            modules[dep] = id
            local _233_
            if dots_3f then
              _233_ = "..."
            else
              _233_ = ""
            end
            local _235_
            if dots_3f then
              _235_ = string.format("%q", name)
            else
              _235_ = ""
            end
            table.insert(chunks, ("local " .. id .. " = (function(" .. _233_ .. ")\n" .. body .. "\nend)(" .. _235_ .. ")"))
            or_231_ = id
          end
          return or_231_
        end
        local function _237_()
          concat_3f = true
          return nil
        end
        transform(block, tokens, {entry = entry_3f, warn = warn, fail = fail, rename = rename, fresh = fresh, members = members, shims = opts.shims, require_module = (not opts.no_bundle and import), concat_name = concat_name, use_concat = _237_})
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
        local and_71_ = not _3fpico and (text() == "global")
        if and_71_ then
          local t = peek(1)
          and_71_ = (identifier_3f(t) or (t.text == "*") or (t.text == "<") or (t.text == "function"))
        end
        if and_71_ then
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
          local _73_
          if (done_3f() or (text() == ";")) then
            _73_ = {}
          else
            _73_ = exprs()
          end
          return node("return", first, {values = _73_})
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
    local function _77_()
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
    block = _77_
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
      local case_100_ = s.tag
      if (case_100_ == "funcstmt") then
        if s.scope then
          declare(s.target, (s.scope == "local"))
        else
        end
        if not s.method then
          define(s.target)
        else
        end
      else
        local and_103_ = (nil ~= case_100_)
        if and_103_ then
          local tag = case_100_
          and_103_ = ((tag == "local") or (tag == "global") or (tag == "assign"))
        end
        if and_103_ then
          local tag = case_100_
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
  local buttons = {down = 3, left = 0, o = 4, right = 1, up = 2, x = 5}
  local function owns_button_3f(block)
    local shadowed = false
    local owned = false
    for _, s in ipairs(block) do
      if owned then break end
      local names
      do
        local case_109_ = s.tag
        if ((case_109_ == "local") or (case_109_ == "global")) then
          names = s.names
        elseif (case_109_ == "assign") then
          names = s.targets
        elseif (case_109_ == "funcstmt") then
          names = {s.target}
        else
          local _0 = case_109_
          names = {}
        end
      end
      for _0, n in ipairs(names) do
        if ((n.tag == "name") and (n.name == "button") and not s.method) then
          local kind = (s.scope or s.tag)
          if (kind == "local") then
            shadowed = true
          elseif ((kind == "global") or not shadowed) then
            owned = true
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
    local function _113_()
      if ctx.entry then
        return block
      else
        return {}
      end
    end
    exported, private = entry_bindings(_113_())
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
      local _115_
      if (env and (env ~= masked_global)) then
        _115_ = env
      else
        _115_ = "_ENV"
      end
      return (_115_ .. "." .. id)
    end
    local function declare_global(scope, n)
      local id = ctx.rename(n.name)
      local old = scope[n.name]
      local masked = ((old == id) or (old == masked_global))
      scope[n.name] = ((masked and masked_global) or false)
      local function _117_()
        if masked then
          return global_id(scope, id)
        else
          return id
        end
      end
      return put(n.first, _117_())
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
      local _120_
      if promoted_3f(n) then
        _120_ = n
      else
        _120_ = id
      end
      scope[n.name] = _120_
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
          local _131_
          if negative_3f then
            _131_ = 32768
          else
            _131_ = 32767
          end
          if (v <= _131_) then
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
            local case_137_ = n.op
            if (case_137_ == "+") then
              result = (a + b)
            elseif (case_137_ == "-") then
              result = (a - b)
            elseif (case_137_ == "*") then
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
      local _142_
      if (mode == "statement") then
        _142_ = ";"
      else
        _142_ = ""
      end
      replace(n.callee.first, n.callee.last, (_142_ .. body))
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
        local function _148_()
          if (mode == "statement") then
            return ""
          else
            return id
          end
        end
        return replace(n.first, n.last, _148_())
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
          local function _151_()
            if (mode == "statement") then
              return ""
            else
              local and_149_ = (nil ~= mode)
              if and_149_ then
                local m = mode
                and_149_ = ((m == "prefix") or (m == "callee"))
              end
              if and_149_ then
                local m = mode
                return "({})"
              else
                local _ = mode
                return "{}"
              end
            end
          end
          return replace(n.first, n.last, _151_())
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
    local button_namespace = {}
    local game_button_3f = owns_button_3f(block)
    local function button_field(n, mode)
      local k = (n.key and bare(n.key))
      local name = (n.name or (k and (k.tag == "string") and literal(k)))
      local id = (name and buttons[name])
      local tok
      local _161_
      if k then
        _161_ = k.first
      else
        _161_ = n.last
      end
      tok = tokens[_161_]
      if not name then
        return ctx.fail(tok, "button requires a static button name")
      elseif not id then
        return ctx.fail(tok, ("unknown named button: " .. name))
      elseif (mode == "target") then
        return ctx.fail(tok, "cannot write a button constant")
      elseif ((mode == "prefix") or (mode == "callee")) then
        return ctx.fail(tok, "a button constant is a number, not a table or function")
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
      local case_165_ = n.tag
      if (case_165_ == "name") then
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
        if ((key == "button") and (binding == nil) and not game_button_3f and not scope._ENV) then
          if (_3fmode == "prefix") then
            return button_namespace
          else
            return ctx.fail(tokens[n.first], "button is a namespace, not a value")
          end
        else
          return key
        end
      else
        local and_170_ = (nil ~= case_165_)
        if and_170_ then
          local tag = case_165_
          and_170_ = ((tag == "field") or (tag == "index"))
        end
        if and_170_ then
          local tag = case_165_
          local base = expr(n.base, scope, "prefix")
          if (base == button_namespace) then
            return button_field(n, _3fmode)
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
        elseif (case_165_ == "paren") then
          return expr(n.expr, scope, _3fmode)
        elseif (case_165_ == "call") then
          call(n, scope, _3fmode)
          return nil
        elseif (case_165_ == "function") then
          function_body(n, scope, nil)
          return nil
        elseif (case_165_ == "table") then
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
        elseif (case_165_ == "binary") then
          check_arithmetic(n)
          expr(n.left, scope)
          expr(n.right, scope)
          do
            local case_178_ = n.op
            if (case_178_ == "//") then
              put(n.operator, "\\")
            elseif (case_178_ == "~") then
              put(n.operator, "^^")
            else
            end
          end
          return nil
        elseif (case_165_ == "unary") then
          local function _180_()
            if (n.op == "-") then
              return "negative"
            else
              return nil
            end
          end
          expr(n.right, scope, _180_())
          return nil
        elseif (case_165_ == "string") then
          put(n.first, literals.rewrite(tokens[n.first], false, ctx))
          return nil
        elseif (case_165_ == "number") then
          put(n.first, literals.rewrite(tokens[n.first], (_3fmode == "negative"), ctx))
          return nil
        else
          local _ = case_165_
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
        local function _184_()
          if (#helpers > 0) then
            return ("local " .. table.concat(helpers, ",") .. ";")
          else
            return ""
          end
        end
        put(s.first, _184_())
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
        local _188_
        if (0 == #s.values) then
          _188_ = s.last
        else
          _188_ = s.first
        end
        return replace(s.first, _188_, "")
      else
        return nil
      end
    end
    local function walk_statements(stmts, scope)
      for i, s in ipairs(stmts) do
        local case_191_ = s.tag
        if ((case_191_ == "global") or (case_191_ == "local")) then
          declaration(s, scope, stmts[(i + 1)])
        elseif (case_191_ == "assign") then
          for _, n in ipairs(s.targets) do
            expr(n, scope, "target")
          end
          expressions(s.values, scope)
        elseif (case_191_ == "funcstmt") then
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
        elseif (case_191_ == "callstmt") then
          expr(s.expr, scope, "statement")
        elseif (case_191_ == "return") then
          expressions(s.values, scope)
        elseif (case_191_ == "do") then
          statements(s.body, child(scope))
        elseif (case_191_ == "while") then
          expr(s.cond, scope)
          statements(s.body, child(scope))
        elseif (case_191_ == "repeat") then
          local inner = child(scope)
          statements(s.body, inner)
          expr(s.cond, inner)
        elseif (case_191_ == "if") then
          for _, b in ipairs(s.branches) do
            expr(b.cond, scope)
            statements(b.body, child(scope))
          end
          if s.otherwise then
            statements(s.otherwise, child(scope))
          else
          end
        elseif (case_191_ == "fornum") then
          local inner = child(scope)
          expr(s.start, scope)
          expr(s.stop, scope)
          if s.step then
            expr(s.step, scope)
          else
          end
          bind(inner, s.name)
          statements(s.body, inner)
        elseif (case_191_ == "forin") then
          local inner = child(scope)
          expressions(s.values, scope)
          for _, n in ipairs(s.names) do
            bind(inner, n)
          end
          statements(s.body, inner)
        else
          local and_197_ = (nil ~= case_191_)
          if and_197_ then
            local tag = case_191_
            and_197_ = ((tag == "goto") or (tag == "label"))
          end
          if and_197_ then
            local tag = case_191_
            rename((s.first + 1), s.name)
          elseif (case_191_ == "break") then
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
      local function _84_(c)
        if c:match("^[abfnrtvzux%d\"'\\\r\n]$") then
          return ("\\" .. c)
        else
          return c
        end
      end
      source = source:gsub("\\(.)", _84_)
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
      local function _88_(c)
        return string.format("\\%03d", string.byte(c))
      end
      escaped = bytes:gsub("[%z\1-\31\127-\255\"\\]", _88_)
      return ("\"" .. escaped .. "\"")
    else
      return s
    end
  end
  local function number(token, negative_3f, ctx)
    local s = token.text
    local v = tonumber(s)
    local max = (32768 - (1 / 65536))
    local _90_
    if negative_3f then
      _90_ = ((v > 32768) or (v < ( - max)))
    else
      _90_ = ((v > max) or (v < -32768))
    end
    if _90_ then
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
local _local_241_ = require("src.bundler")
local compile = _local_241_.compile
package.preload["src.importer"] = package.preload["src.importer"] or function(...)
  local _local_252_ = require("src.cartsource")
  local get_source = _local_252_["get-source"]
  local _local_279_ = require("src.picolex")
  local lex = _local_279_.lex
  local _local_294_ = require("src.picorewrite")
  local rewrite = _local_294_.rewrite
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
        local _245_
        if (text:sub(nl, (nl + 1)) == "\r\n") then
          _245_ = 2
        else
          _245_ = 1
        end
        next_pos = (nl + _245_)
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
    local function _254_()
      if (base == 16) then
        return 4
      else
        return 16
      end
    end
    for i = 1, math.min(#fraction, _254_()) do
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
        local _257_
        if (c == "\n") then
          _257_ = "\r"
        else
          _257_ = "\n"
        end
        if (peek() == _257_) then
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
            local _268_
            if (source:sub((start - 1), (start - 1)) == "-") then
              _268_ = " -- "
            else
              _268_ = "-- "
            end
            table.insert(edits, {first = start, last = (pos - 1), text = (_268_ .. rest)})
          else
          end
        end
      elseif ch:match("[%a_]") then
        local word = take("^[%w_]+")
        local _272_
        if keywords[word] then
          _272_ = "keyword"
        else
          _272_ = "name"
        end
        emit(_272_, word)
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
  local _local_280_ = require("src.parser")
  local parse = _local_280_.parse
  local function rewrite(source, tokens, edits)
    local _, nodes = parse(tokens, true)
    local spellings = {}
    local occupied = {}
    for i, t in ipairs(tokens) do
      occupied[t.text] = true
      local next_token = tokens[(i + 1)]
      local _281_
      if ((t.kind == "number") and (t.text:sub(1, 1) == "-")) then
        if (next_token and (next_token.text == "(")) then
          _281_ = (" " .. t.text)
        else
          _281_ = ("(" .. t.text .. ")")
        end
      elseif ((t.kind == "number") and next_token and (next_token.start == (t.stop + 1)) and next_token.text:match("^[%a_]")) then
        _281_ = (t.text .. " ")
      else
        _281_ = t.text
      end
      spellings[i] = _281_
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
      local function _287_()
        if simple then
          return ");"
        else
          return ") end;"
        end
      end
      return append(s.last, _287_())
    end
    for _0, s in ipairs(nodes) do
      local t = tokens[s.first]
      local last = tokens[s.last]
      if ((last.end_line or last.line) > t.line) then
        error(string.format("%s:%d:%d: error: shorthand must occupy one line", t.file, t.line, t.col), 0)
      else
      end
      local case_289_ = s.tag
      if (case_289_ == "compound") then
        compound(s)
      elseif (case_289_ == "shortprint") then
        spellings[s.first] = " print("
        append(s.last, ");")
      elseif (case_289_ == "then-keyword") then
        spellings[s.first] = "then"
      elseif (case_289_ == "if") then
        append(s.branches[1].cond.last, " then ")
        append(s.last, " end;")
      elseif (case_289_ == "while") then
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
    local function _293_(a, b)
      return (a.first < b.first)
    end
    table.sort(changes, _293_)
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
local _local_298_ = require("src.importer")
local convert = _local_298_.convert
local usage = "usage: phase8 <entry.lua> [-o <out.lua>] [--path <dir>] [--shims] [--lowercase] [--no-bundle]\n       phase8 <cart.p8|source.pico.lua> [-o <out.lua>]\n       phase8 --to-lua <source.lua> [-o <out.lua>]\n       phase8 build\n       phase8 types\n       phase8 run [entry]\n       phase8 dev [entry]"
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
local function render_sprite_types()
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
  if (lang == "fnl") then
    local _314_
    if (#fields > 0) then
      _314_ = " sprites"
    else
      _314_ = ""
    end
    return print(("{:extra-globals \"button " .. "abs add all assert atan2 band bnot bor btn btnp bxor camera cartdata ceil chr circ circfill clip cls cocreate color coresume cos costatus count cstore cursor del deli dget dir dset extcmd fget fillp flip flr foreach fset getmetatable inext ipairs line load ls lshr map mapdraw max memcpy memset menuitem mget mid min mset music next ord oval ovalfill pack pairs pal palt peek peek2 peek4 pget poke poke2 poke4 print printh pset rawequal rawget rawlen rawset rect rectfill reload reset rnd rotl rotr rrect rrectfill run select serial setmetatable sfx sget sgn shl shr sin split spr sqrt srand sset sspr stat stop sub t time tline tonum tostr trace type unpack yield" .. _314_ .. "\"}"))
  elseif (#fields > 0) then
    local lua_3f = ((lang == "lua") or (lang == "moon") or (lang == "yue"))
    if ((lang == "moon") or (lang == "yue")) then
      io.stderr:write("LuaLS declarations for the generated Lua, not the source language.\n")
    else
    end
    local function _317_()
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
    print(_317_())
    for _0, _318_ in ipairs(fields) do
      local name = _318_[1]
      local tiled_3f = _318_[2]
      local t
      if not tiled_3f then
        t = "number"
      elseif ((lang == "tl") or (lang == "luau")) then
        t = "{number}"
      else
        t = "number[]"
      end
      local function _325_()
        if lua_3f then
          return ("---@field " .. name .. " " .. t)
        else
          local _320_
          if (lang == "ts") then
            _320_ = ";"
          elseif (lang == "luau") then
            _320_ = ","
          else
            local _1 = lang
            _320_ = ""
          end
          return ("  " .. name .. ": " .. t .. _320_)
        end
      end
      print(_325_())
    end
    local function _326_()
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
    return print(_326_())
  else
    return nil
  end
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
          local _329_
          if (text:sub(i, i) == "\\") then
            _329_ = 2
          else
            _329_ = 1
          end
          i = (i + _329_)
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
          if ((text:sub(i, stop) == "button") and (prev ~= ".") and (prev ~= ":")) then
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
      return "left 0\nright 1\nup 2\ndown 3\no 4\nx 5\n"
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
if ((2 == #arg) and (arg[1] == "--native-probe")) then
  local ok, result = pcall(require("src.native").probe, arg[2])
  if ok then
    return io.write(result)
  else
    io.stderr:write(result, "\n")
    return os.exit(1)
  end
elseif ((1 == #arg) and (arg[1] == "types")) then
  return render_sprite_types()
elseif ((1 == #arg) and ((arg[1] == "--help") or (arg[1] == "-h"))) then
  return print(usage)
elseif ((2 == #arg) and ((arg[2] == "--help") or (arg[2] == "-h")) and ((arg[1] == "run") or (arg[1] == "build") or (arg[1] == "dev") or (arg[1] == "types"))) then
  local _337_
  if ((arg[1] == "run") or (arg[1] == "dev")) then
    _337_ = " [entry]"
  else
    _337_ = ""
  end
  return print(("Usage: phase8 " .. arg[1] .. _337_))
elseif ((arg[1] == "run") or (arg[1] == "build") or (arg[1] == "dev") or (arg[1] == "types")) then
  local command
  if (arg[1] == "dev") then
    local case_339_ = #arg
    if (case_339_ == 1) then
      command = "exec phase8-dev"
    elseif (case_339_ == 2) then
      command = ("exec phase8-dev '" .. string.gsub(arg[2], "'", "'\\''") .. "'")
    else
      command = nil
    end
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
  local function _343_(...)
    if ok then
      return 0
    else
      return (status or 1)
    end
  end
  return os.exit(_343_(...))
else
  local ok, err = pcall(main, arg)
  if not ok then
    io.stderr:write(tostring(err), "\n")
    return os.exit(1)
  else
    return nil
  end
end
