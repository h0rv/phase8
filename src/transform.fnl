;; All lookups use original AST names, never partially rewritten token text.
(local literals (require :src.literals))
(local native {:math.floor :flr
               :math.ceil :ceil
               :math.abs :abs
               :math.sqrt :sqrt
               :math.min :min
               :math.max :max
               :table.pack :pack
               :table.unpack :unpack
               :table.insert :add
               :table.remove :deli
               :string.sub :sub
               :string.byte :ord
               :string.char :chr
               :tostring :tostr
               :tonumber :tonum})

(local native-names {})
(each [_ id (pairs native)] (tset native-names id true))
(local forbidden {:_G true
                  :io true
                  :os true
                  :debug true
                  :package true
                  :bit32 true
                  :utf8 true
                  :pcall true
                  :xpcall true
                  :dofile true
                  :loadfile true
                  :loadstring true
                  :string.match true
                  :string.gsub true
                  :string.find true
                  :string.gmatch true
                  :string.format true})

(local trig {:math.sin true :math.cos true :math.atan true})
(fn child [parent] (setmetatable {} {:__index parent}))

(fn transform [block tokens ctx]
  (fn put [i s] (tset (. tokens i) :text s))

  (fn replace [first last text]
    (put first text)
    (for [i (+ first 1) last] (put i "")))

  (fn rename [i name] (put i (ctx.rename name)))

  (fn literal [n] (literals.decode (. tokens n.first) ctx))

  ;; A declared global may still have a physical Lua local of the same name
  ;; in scope after we erase the declaration. Qualify just those references.
  (local masked-global {})

  (fn global-id [scope id]
    ;; Lua resolves globals through the lexical environment, not necessarily
    ;; the chunk's original environment. Its local name may itself be renamed.
    (local env (. scope :_ENV))
    (.. (if (and env (not= env masked-global)) env :_ENV) "." id))

  (fn declare-global [scope n]
    (local id (ctx.rename n.name))
    (local old (. scope n.name))
    (local masked (or (= old id) (= old masked-global)))
    (tset scope n.name (and masked masked-global))
    (put n.first (if masked (global-id scope id) id)))

  (fn bind [scope n]
    (local wanted (ctx.rename n.name))
    ;; A local `flr` must not capture a later replacement of `math.floor`.
    (local id (if (and ctx.fresh (. native-names wanted))
                  (ctx.fresh (.. "_p8_" wanted))
                  wanted))
    (tset scope n.name id)
    (put n.first id)
    id)

  (fn attr [a first]
    (when a
      (when (= a :close)
        (ctx.fail (. tokens (+ first 1)) "<close> is not supported"))
      (replace first (+ first 2) "")))

  (var statements nil)
  (var expr nil)

  (fn expressions [xs scope]
    (each [_ x (ipairs xs)] (expr x scope)))

  (fn function-body [f scope method]
    (local inner (child scope))
    (var init "")
    (when method
      (local name (ctx.rename :self))
      (set inner.self name)
      (when (not= name :self) (set init (.. " local " name "=self;"))))
    (each [_ n (ipairs f.params)] (bind inner n))
    (when f.varname
      (let [n f.varname
            name (bind inner n)]
        (put n.first "")
        (set init (.. init " local " name "=pack(...);"))))
    (when (not= init "")
      (var i f.first)
      (while (not= (. tokens i :text) ")") (set i (+ i 1)))
      (put i (.. ")" init)))
    (statements f.body inner))

  (fn check [key n]
    (when (. forbidden key)
      (ctx.fail (. tokens n.first) (.. key " is not supported")))
    (when (. trig key)
      (ctx.warn (. tokens n.first)
                (.. key ": Lua uses radians; PICO-8 uses turns"))))

  (fn swap-args [a b]
    ;; Rotate the transformed token texts, including the separating comma.
    ;; Keep original token objects and locations for diagnostics.
    (local texts [])
    (for [i b.first b.last] (table.insert texts (. tokens i :text)))
    (table.insert texts ",")
    (for [i a.first a.last] (table.insert texts (. tokens i :text)))
    (each [off text (ipairs texts)] (put (+ a.first off -1) text)))

  (fn constant? [n]
    (or (= n.tag :number) (= n.tag :string) (= n.tag :boolean) (= n.tag :nil)))

  (fn bare [n] (if (= n.tag :paren) (bare n.expr) n))

  ;; Read original decimal integers only. Leave hex, fractions and nested
  ;; arithmetic alone; the literal checker handles out-of-range operands.

  (fn pico-integer [operand]
    (local outer (bare operand))
    (local negative? (and (= outer.tag :unary) (= outer.op "-")))
    (local n (if negative? (bare outer.right) outer))
    (when (= n.tag :number)
      (local text (. tokens n.first :text))
      (when (text:match "^%d+$")
        (local v (tonumber text))
        (when (<= v (if negative? 32768 32767)) (if negative? (- v) v)))))

  (fn check-arithmetic [n]
    (when (or (= n.op "+") (= n.op "-") (= n.op "*"))
      (let [a (pico-integer n.left)
            b (and a (pico-integer n.right))]
        (when b
          (local result (case n.op "+" (+ a b) "-" (- a b) "*" (* a b)))
          (when (or (< result -32768) (>= result 32768))
            (ctx.warn (. tokens n.operator)
                      (string.format "%d %s %d = %d overflows PICO-8's 16.16 range; rescale the operands to avoid wraparound"
                                     a n.op b result)))))))

  ;; Replace only the callee so that Lua still evaluates the original arguments
  ;; exactly once, in order. Delimit generated parenthesized call statements.

  (fn adapter [n mode body]
    (replace n.callee.first n.callee.last
             (.. (if (= mode :statement) ";" "") body))
    (when (= mode :statement)
      (put n.last (.. (. tokens n.last :text) ";"))))

  (fn call [n scope mode]
    (local key (expr n.callee scope :callee))
    (when (and n.method (= (. (bare n.callee) :tag) :string))
      (check (.. "string." n.method) n))
    (when n.method (rename (+ n.callee.last 2) n.method))
    (expressions n.args scope)
    (let [count (length n.args)
          argc n.args
          direct (and (not n.method) key)]
      (if (and (= direct :require) ctx.require_module)
          (let [a (. argc 1)]
            (when (not (and (= count 1) (= a.tag :string)))
              (ctx.fail (. tokens n.first)
                        "dynamic require: expected one string literal"))
            (local id (ctx.require_module (literal a) (. tokens n.first)))
            (replace n.first n.last (if (= mode :statement) "" id)))
          (= direct :table.create)
          (let [needs-eval (accumulate [effect false _ arg (ipairs argc)]
                             (or effect
                                 (not (or (constant? arg) (= arg.tag :name)))))]
            (if needs-eval (adapter n mode "(function(...) return {} end)")
                (replace n.first n.last
                         (case mode
                           :statement ""
                           (where m (or (= m :prefix) (= m :callee))) "({})"
                           _ "{}"))))
          (and (= direct :table.insert) (= count 3))
          (let [i (. argc 2)
                v (. argc 3)]
            (if (or (constant? i) (constant? v)
                    (and (= i.tag :name) (= v.tag :name)))
                (swap-args i v)
                (adapter n mode "(function(t,i,v) return add(t,v,i) end)")))
          (and (or (= direct :math.min) (= direct :math.max)) (> count 2))
          (do
            (local open (+ n.callee.last 1))
            (put open
                 (.. "(" (string.rep (.. (. native direct) "(") (- count 2))))
            (for [i 3 count]
              (put (- (. argc i :first) 1) "),"))))))

  ;; Literal keys share the identifier rename map only for spellings used as
  ;; named members. The bundler shares this set across chunks and retries on
  ;; additions so an earlier lookup can see a later module's member names.
  (local members (or ctx.members {}))

  (fn collect-members [n]
    (when (or (= n.tag :field) (= n.tag :nameditem)) (tset members n.name true))
    (when n.method (tset members n.method true))
    (each [_ v (pairs n)]
      (when (= (type v) :table) (collect-members v))))

  (collect-members block)

  (fn index-key [n scope]
    (expr n scope)
    (var k n)
    (while (= k.tag :paren) (set k k.expr))
    (when (= k.tag :string)
      (local name (literal k))
      (when (. members name)
        (local id (ctx.rename name))
        (when (not= name id) (put k.first (.. "\"" id "\""))))
      name))

  ;; Returns the qualified original name, when statically known, to its parent.

  (fn walk-expr [n scope ?mode]
    (case n.tag
      :name (let [binding (. scope n.name)
                  masked (= binding masked-global)
                  key (and (or (not binding) masked) n.name)]
              (when key (check key n))
              (put n.first
                   (or (and key (. native key))
                       (and masked (global-id scope (ctx.rename n.name)))
                       binding (ctx.rename n.name)))
              key)
      (where tag (or (= tag :field) (= tag :index)))
      (let [base (expr n.base scope :prefix)
            name (or n.name (index-key n.key scope))
            key (and base name (.. base "." name))]
        (when key (check key n))
        (if (and key (. native key))
            (replace n.first n.last (. native key))
            (= key :table.concat)
            (if ctx.shims
                (do
                  (ctx.use_concat)
                  (replace n.first n.last ctx.concat_name))
                (ctx.fail (. tokens n.first) "table.concat requires --shims"))
            n.name
            (rename n.last n.name))
        key)
      :paren (expr n.expr scope ?mode)
      :call (do
              (call n scope ?mode)
              nil)
      :function (do
                  (function-body n scope nil)
                  nil)
      :table (do
               (each [_ e (ipairs n.entries)]
                 (when e.key (index-key e.key scope))
                 (when e.name (rename e.first e.name))
                 (expr e.value scope))
               nil)
      :binary (do
                (check-arithmetic n)
                (expr n.left scope)
                (expr n.right scope)
                (case n.op "//" (put n.operator "\\") "~" (put n.operator "^^"))
                nil)
      :unary (do
               (expr n.right scope (when (= n.op "-") :negative))
               nil)
      :string (do
                (put n.first (literals.rewrite (. tokens n.first) false ctx))
                nil)
      :number (do
                (put n.first
                     (literals.rewrite (. tokens n.first) (= ?mode :negative)
                                       ctx))
                nil)
      _ nil))

  (set expr walk-expr)

  (fn declaration [s scope]
    (attr s.attr (+ s.first 1))
    ;; RHS names still refer to the enclosing bindings.
    (expressions s.values scope)
    (each [_ n (ipairs s.names)]
      (attr n.attr (+ n.first 1))
      (if (= s.tag :local) (bind scope n) (declare-global scope n)))
    (when (= s.tag :global)
      (replace s.first (if (= 0 (length s.values)) s.last s.first) "")))

  (fn walk-statements [stmts scope]
    (each [_ s (ipairs stmts)]
      (case s.tag
        (where (or :global :local)) (declaration s scope)
        :assign (do
                  (expressions s.targets scope)
                  (expressions s.values scope))
        :funcstmt (do
                    (if (= s.scope :local)
                        (bind scope s.target)
                        (= s.scope :global)
                        (do
                          (put s.first "")
                          (declare-global scope s.target))
                        (expr s.target scope))
                    (when s.method
                      (rename (+ s.target.last 2) s.method))
                    (function-body s.func scope s.method))
        :callstmt (expr s.expr scope :statement)
        :return (expressions s.values scope)
        :do (statements s.body (child scope))
        :while (do
                 (expr s.cond scope)
                 (statements s.body (child scope)))
        :repeat (let [inner (child scope)]
                  (statements s.body inner)
                  (expr s.cond inner))
        :if (do
              (each [_ b (ipairs s.branches)]
                (expr b.cond scope)
                (statements b.body (child scope)))
              (when s.otherwise
                (statements s.otherwise (child scope))))
        :fornum (let [inner (child scope)]
                  (expr s.start scope)
                  (expr s.stop scope)
                  (when s.step (expr s.step scope))
                  (bind inner s.name)
                  (statements s.body inner))
        :forin (let [inner (child scope)]
                 (expressions s.values scope)
                 (each [_ n (ipairs s.names)] (bind inner n))
                 (statements s.body inner))
        (where tag (or (= tag :goto) (= tag :label))) (rename (+ s.first 1)
                                                              s.name)
        :break nil)))

  (set statements walk-statements)
  (statements block {}))

{: transform}
