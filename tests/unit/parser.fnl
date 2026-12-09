(local {: lex} (require :src.lexer))
(local {: parse} (require :src.parser))

(fn chunk [source] (parse (lex source "parser.lua")))
(fn tree [n]
  (case n.tag
    :binary (string.format "(%s %s %s)" (tree n.left) n.op (tree n.right))
    :unary (string.format "(%s %s)" n.op (tree n.right))
    :paren (string.format "(paren %s)" (tree n.expr))
    :name n.name))

(fn expression [src expected]
  (local actual (tree (. (chunk (.. "return " src)) 1 :values 1)))
  (assert (= actual expected)
          (string.format "%s: expected %s, got %s" src expected actual)))

(fn precedence []
  (local levels [["or"]
                 ["and"]
                 ["<" ">" "<=" ">=" "==" "~="]
                 ["|"]
                 ["~"]
                 ["&"]
                 ["<<" ">>"]
                 [".."]
                 ["+" "-"]
                 ["*" "/" "//" "%"]
                 ["^"]])
  (each [i level (ipairs levels)]
    (each [_ op (ipairs level)]
      (each [_ peer (ipairs level)]
        (expression (string.format "a %s b %s c" op peer)
                    (string.format (if (or (= op "^") (= op ".."))
                                       "(a %s (b %s c))"
                                       "((a %s b) %s c)")
                                   op peer)))
      (each [_ tighter (ipairs (or (. levels (+ i 1)) []))]
        (expression (string.format "a %s b %s c" op tighter)
                    (string.format "(a %s (b %s c))" op tighter))
        (expression (string.format "a %s b %s c" tighter op)
                    (string.format "((a %s b) %s c)" tighter op)))))
  (each [_ op (ipairs ["-" "~" "not" "#"])]
    (expression (string.format "%s a ^ b * c" op)
                (string.format "((%s (a ^ b)) * c)" op)))
  (expression "a ^ -b ^ c" "(a ^ (- (b ^ c)))")
  (expression "(a + b) * c" "((paren (a + b)) * c)"))

(fn plus-equals []
  (local generic "'+=' is PICO-8 shorthand; use an explicit assignment in Lua")
  (each [_ [source col message] (ipairs [["x += 1"
                                          5
                                          "'+=' is PICO-8 shorthand; use 'x = x + 1' in Lua"]
                                         ["get()[key()] += 1" 16 generic]
                                         ["x += 1 or f()" 5 generic]
                                         ["x + = 1" 5 "expected '='"]])]
    (local (ok err) (pcall chunk (.. "\n  " source)))
    (assert (and (not ok) (= err
                             (string.format "parser.lua:2:%d: error: %s" col
                                            message)))
            (tostring err))))

(fn test []
  (precedence)
  (plus-equals)
  (local [decl prefix star bare init method legacy]
         (chunk (.. "local a <const>,b <close> =0x1.fp2,false;local <const> x,y=nil,true;"
                    "global *;global p;global q=4;function a.b:c(x,...args)return ... end;goto=global")))
  (assert (and (= decl.tag :local) (= (. decl.names 1 :attr) :const)
               (= (. decl.names 2 :attr) :close)
               (= (. decl.values 1 :value) "0x1.fp2")
               (= (. decl.values 2 :tag) :boolean)))
  (assert (and (= prefix.attr :const) (= (. prefix.names 2 :name) :y)
               (= (. prefix.values 1 :tag) "nil")))
  (assert (and (= star.tag :global) star.star (= 0 (length star.names))
               (= (. bare.names 1 :name) :p) (= 0 (length bare.values))
               (= (. init.values 1 :value) "4")))
  (assert (and (= method.tag :funcstmt) (= method.method :c)
               (= method.target.name :b) (= method.target.base.name :a)
               (= (. method.func.params 1 :name) :x) method.func.vararg
               (= method.func.varname.name :args)
               (= (. method.func.body 1 :values 1 :tag) :vararg)))
  (assert (and (= (. legacy.targets 1 :name) :goto)
               (= (. legacy.values 1 :name) :global)))
  (local [loop gen label jump]
         (chunk (.. "for i=1,n,2 do while ok do break end end;"
                    "for k,v in iter(t) do repeat f(v) until k end;::done:: goto done")))
  (assert (and (= loop.tag :fornum) (= loop.name.name :i)
               (= loop.step.value "2") (= (. loop.body 1 :tag) :while)
               (= (. loop.body 1 :body 1 :tag) :break)))
  (assert (and (= gen.tag :forin) (= (. gen.names 2 :name) :v)
               (= (. gen.values 1 :tag) :call) (= (. gen.body 1 :tag) :repeat)
               (= (. gen.body 1 :cond :name) :k)))
  (assert (and (= label.tag :label) (= jump.tag :goto)
               (= label.name jump.name :done)))
  (local [branch]
         (chunk "if a then do f{} end elseif b then g's' else h() end"))
  (assert (and (= branch.tag :if) (= (. branch.branches 1 :body 1 :tag) :do)
               (= (. branch.branches 2 :body 1 :expr :args 1 :tag) :string)
               (= (. branch.otherwise 1 :expr :callee :name) :h)))
  (local [assignment]
         (chunk "t[k],r=obj.f(x):g{[k]=v;name=true, function(...)return ... end,},nil;"))
  (local call (. assignment.values 1))
  (local entries (. call.args 1 :entries))
  (assert (and (= (. assignment.targets 1 :tag) :index) (= call.method :g)
               (= call.callee.tag :call) (= call.callee.callee.tag :field)
               (= (. entries 1 :key :name) :k) (= (. entries 2 :name) :name)
               (= (. entries 3 :value :tag) :function)))
  (local [s] (chunk ";return -a+b;"))
  (local n (. s.values 1))
  (assert (and (= s.first 2) (= s.last 6) (= n.first 3) (= n.last 6)
               (= n.operator 5) (= n.left.operator 3)))
  (each [_ [src col fragment] (ipairs [["f()=x" 3 "assignment"]
                                       ["break" 3 "break"]
                                       ["function f() return ... end"
                                        23
                                        "vararg"]
                                       ["local a <oops>" 12 "attribute"]
                                       ["return x; f()" 3 "return"]
                                       ["if x then" 12 "end"]])]
    (local (ok err) (pcall chunk (.. "\n  " src)))
    (local prefix (string.format "parser.lua:2:%d: error: " col))
    (assert (and (not ok) (= prefix (err:sub 1 (length prefix)))
                 (err:find fragment 1 true))
            (.. src ": " (tostring err)))))

test
