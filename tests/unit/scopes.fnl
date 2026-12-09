(local {: lex} (require :src.lexer))
(local {: parse} (require :src.parser))
(local {: transform} (require :src.transform))
(local {: emit} (require :src.codegen))

(fn lower [source ?rename ?members]
  (local tokens (lex source :scopes.lua))
  (transform (parse tokens) tokens
             {:rename (or ?rename (fn [s] s))
              :members ?members
              :warn error
              :fail error})
  (emit tokens))

(fn run [source ?rename ?env]
  ((assert (load (lower source ?rename) :scopes :t (or ?env {})))))

(fn test []
  (local seen [])
  (local env {:print (fn [v] (table.insert seen v))})
  (run "local x=10; do global x=4; print(x) end; print(x)" nil env)
  (assert (and (= env.x 4) (= (. seen 1) 4) (= (. seen 2) 10)))
  (local (captured shadow)
         (run "local x=10; global x=x+1; local function read() return x end; do global x; x=x+1 end; local x=6; return read(),x"))
  (assert (and (= captured 12) (= shadow 6)))
  (assert (= 64 (run "local math={floor=function() return 60 end}; local a=math.floor(); do global math; a=a+math.floor(4.5) end; return a"
                     nil {:flr math.floor})))
  (assert (= 15
             (run "local f=9; do global function f(n) if n==0 then return 1 end return n*f(n-1) end end; local a=f; global f; return a+f(3)")))
  (local (val label raw) (run "local x={Foo=7}; x[('F\\111o')]=x['Foo']+2; return x.Foo,'Foo',x['External']"
                              string.lower))
  (assert (and (= val 9) (= label :Foo) (= raw nil)))
  (assert (= 7 (run "local x={['Foo']=7}; return x.Foo" string.lower)))
  (assert (= 42 (run "return api['External']" string.lower
                     {:api {:External 42}})))
  ;; The consumer can be visited before the producer. Replay the consumer
  ;; with the same set, as the bundler does after discovering new members.
  (local members {})
  (local consumer "return api['Foo']")
  (assert (= "return api['Foo']" (lower consumer string.lower members)))
  (local producer (lower "api={Foo=7};" string.lower members))
  (assert (= 7 ((assert (load (.. producer
                                  (lower consumer string.lower members))
                              :modules :t {})))))
  ;; A lexical _ENV owns x even after --lowercase changes its local spelling.
  (local (inside outside) (run "local env={}; local x=10; do local _ENV=env; global x=4 end; return env.x,x"
                               string.lower))
  (assert (and (= inside 4) (= outside 10)))
  (local (upper lower)
         (run "local t={Foo=1,foo=2}; return t['Foo'],t['foo']"
              (fn [s] (if (= s :Foo) :foo_2 s))))
  (assert (and (= upper 1) (= lower 2))))

test
